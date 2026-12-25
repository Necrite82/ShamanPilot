"""Build ShamanPilot/Data/Spells.lua and Data/Quests.lua.

Spells come from the client tables on wago.tools (SkillLineAbility, SpellName,
SpellLevels, SpellEffect, Talent) for the Forever build. The totem quests come
from ForeverDB (quest, qg, qx, qflag and spm tables).

    python tools/build_data.py <wago folder> <ForeverDB folder>
"""
import collections
import csv
import json
import re
import sys
from collections import defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools" / "luachk"))
from lupa import lua51  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "ShamanPilot" / "Data"
BUILD = "1.60.1.71346"
SHAMAN = 64
SCHOOLS = {373: "enhancement", 374: "restoration", 375: "elemental"}
# SummonProperties of the four totem slots: fire, earth, water, air
TOTEM_SLOT = {63: 1, 81: 2, 82: 3, 83: 4}
IMBUES = ("Rockbiter Weapon", "Flametongue Weapon", "Frostbrand Weapon", "Windfury Weapon")
SHIELDS = ("Lightning Shield", "Water Shield", "Earth Shield")
ZONES = None
ELEMENTS = {"Call of Earth": 2, "Call of Fire": 1, "Call of Water": 3, "Call of Air": 4}
TOTEM_ITEMS = {5175, 5176, 5177, 5178}       # Earth, Fire, Water and Air Totem


# Trainers teach these although their numbers lie among the rune abilities; Riptide and the first Mana Tide Totem are
# talents (the client table gives the talent level 1)
TAUGHT = {408341, 408342, 408343, 408344, 408345, 437009, 408521, 16190}
TALENT_SPELLS = {"Riptide", "Mana Tide Totem"}
LEVELS = {16190: 25}


def rows(folder, name):
    with open(Path(folder) / f"{name}.csv", encoding="utf-8") as handle:
        yield from csv.DictReader(handle)


def num(value):
    try:
        return int(value)
    except (TypeError, ValueError):
        return 0


def lua_string(text):
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"') + '"'


def spells(wago):
    names = {num(r["ID"]): r["Name_lang"] for r in rows(wago, "SpellName")}
    levels = {}
    for r in rows(wago, "SpellLevels"):
        if num(r["DifficultyID"]) == 0:
            levels[num(r["SpellID"])] = num(r["BaseLevel"]) or num(r["SpellLevel"])
    levels.update(LEVELS)
    talents = {num(r["SpellID"]) for r in rows(wago, "Talent")}
    for r in rows(wago, "Talent"):
        for i in range(9):
            talents.add(num(r.get(f"SpellRank_{i}")))
    slots = {}
    for r in rows(wago, "SpellEffect"):
        if num(r["Effect"]) == 28 and num(r["EffectMiscValue_1"]) in TOTEM_SLOT:
            slots[num(r["SpellID"])] = TOTEM_SLOT[num(r["EffectMiscValue_1"])]
    found = defaultdict(set)
    school = {}
    talented = set()
    for r in rows(wago, "SkillLineAbility"):
        line, spell = num(r["SkillLine"]), num(r["Spell"])
        if line not in SCHOOLS or not num(r["ClassMask"]) & SHAMAN:
            continue
        name = names.get(spell)
        # 400000-999999 are rune abilities Forever does not hand out
        if name and spell in talents:
            talented.add(name)
        if not name or spell not in TAUGHT and (spell in talents or 400000 <= spell < 1000000):
            continue
        if not levels.get(spell):
            continue
        found[name].add(spell)
        school[name] = SCHOOLS[line]
    result = []
    for name in sorted(found):
        ids, taken = [], set()
        # a second spell at the same level is a passive helper, not a rank
        for spell in sorted(found[name], key=lambda s: (levels.get(s, 0), s)):
            if levels[spell] not in taken:
                taken.add(levels[spell])
                ids.append(spell)
        kind = "spell"
        slot = slots.get(ids[0])
        if slot:
            kind = "totem"
        elif name in IMBUES:
            kind = "imbue"
        elif name in SHIELDS:
            kind = "shield"
        result.append({"name": name, "kind": kind, "slot": slot, "school": school[name], "talent": name in talented or name in TALENT_SPELLS,
                       "ranks": [(s, levels.get(s, 0)) for s in ids]})
    return result


def foreverdb(folder):
    lua = lua51.LuaRuntime()
    for part in ("ForeverDB.lua", "ForeverDB_2.lua", "ForeverDB_3.lua", "ForeverDB_4.lua", "ForeverDB_5.lua", "ForeverDB_6.lua"):
        lua.execute(Path(folder, part).read_text(encoding="utf-8"))
    return lua.globals().ForeverDB


def table(value):
    if value is None or isinstance(value, (int, float, str)):
        return value
    keys = list(value.keys())
    if keys and all(isinstance(k, int) for k in keys) and sorted(keys) == list(range(1, len(keys) + 1)):
        return [table(value[k]) for k in sorted(keys)]
    return {k: table(value[k]) for k in keys}


def field(row, index):
    return row[index] if row is not None else None


def ids(value):
    value = table(value)
    if isinstance(value, dict):
        value = list(value.values())
    return value if isinstance(value, list) else ([value] if value else [])


class Zones:
    """Turns a server world position into a zone map and a spot on it (UiMapAssignment)."""

    def __init__(self, wago):
        kinds = {num(r["ID"]): num(r["Type"]) for r in rows(wago, "UiMap")}
        self.areas = []
        for r in rows(wago, "UiMapAssignment"):
            ui = num(r["UiMapID"])
            if kinds.get(ui) != 3 or num(r["OrderIndex"]) != 0:
                continue
            self.areas.append((num(r["MapID"]), ui, float(r["Region_0"]), float(r["Region_1"]),
                               float(r["Region_3"]), float(r["Region_4"])))

    def locate(self, instance, x, y):
        best = None
        for map_id, ui, min_x, min_y, max_x, max_y in self.areas:
            if map_id == instance and min_x <= x <= max_x and min_y <= y <= max_y:
                size = (max_x - min_x) * (max_y - min_y)
                if not best or size < best[0]:
                    best = (size, ui, (max_y - y) / (max_y - min_y), (max_x - x) / (max_x - min_x))
        return best and best[1:]


def giver_of(qg, spots, world, qid):
    """Map spot of the quest giver, else the server's world spawn."""
    sources = [source for source in ids(qg[qid]) if isinstance(source, str)]
    for source in sources:
        spot = table(spots[source])
        if isinstance(spot, dict) and spot:
            area = min(spot)
            return {"npc": num(source[1:]), "map": area, "x": spot[area][0] / 1000, "y": spot[area][1] / 1000}
    for source in sources:
        spawn = table(world[source])
        if isinstance(spawn, list) and spawn and isinstance(spawn[0], list):
            first = spawn[0]
            place = ZONES.locate(num(first[0]), first[1], first[2]) if ZONES else None
            if place:
                return {"npc": num(source[1:]), "map": place[0], "x": place[1], "y": place[2]}
            return {"npc": num(source[1:]), "world": (num(first[0]), first[1], first[2])}


def quests(db):
    """Every shaman quest chain: the four totem chains and the rest."""
    quest, qx, qg, flags, spots, world = db.quest, db.qx, db.qg, db.qflag, db.spm, db.spw
    shaman = {}
    for qid in qx.keys():
        row, extra = quest[qid], qx[qid]
        if row is None:
            continue
        flag = flags[qid] or ""
        # unobtainable and repeatable turn-ins are no quest line
        if "u" in flag or "p" in flag:
            continue
        if num(field(extra, 2)) & SHAMAN or row[1] in ELEMENTS:
            shaman[qid] = (row[1], num(row[2]), num(row[3]), flag)
    chains = []
    for qid, (title, level, minimum, flag) in shaman.items():
        extra = qx[qid]
        pre = ids(field(extra, 3)) + ids(field(extra, 4))
        if any(p in shaman for p in pre):
            continue
        steps, seen, current = [], set(), qid
        while current in shaman and current not in seen:
            seen.add(current)
            steps.append(current)
            current = field(qx[current], 7)
        rewards = {}
        for step in steps:
            reward = field(db.qrw[step], 4) if db.qrw[step] is not None else None
            for item in ids(reward):
                if item in TOTEM_ITEMS:
                    rewards[step] = item
        chains.append({"element": ELEMENTS.get(title, 0), "title": title, "level": minimum or level,
                       "rewards": rewards,
                       "races": num(field(extra, 1)), "faction": "A" if "A" in flag else "H" if "H" in flag else "",
                       "steps": steps, "giver": giver_of(qg, spots, world, qid),
                       "givers": {step: giver_of(qg, spots, world, step) for step in steps[1:]}})
    chains.sort(key=lambda c: (c["element"] == 0, c["element"] != 2, c["level"], c["steps"][0]))
    return chains, str(db.meta.build)


# What an enemy's spells mean for a shaman. Letters: f fear, charm or sleep;
# p poison; d disease; F fire, R frost, N nature damage; C casts damage spells.
FEAR_MECHANICS = {1, 5, 10, 24}          # charm, fear, sleep, horror
FEAR_AURAS = {6, 7}                      # MOD_CHARM, MOD_FEAR


def spell_traits(wago):
    school, dispel, mechanic = {}, {}, collections.defaultdict(set)
    for r in rows(wago, "SpellMisc"):
        if num(r["DifficultyID"]) == 0:
            school[num(r["SpellID"])] = num(r["SchoolMask"])
    for r in rows(wago, "SpellCategories"):
        if num(r["DifficultyID"]) == 0:
            spell = num(r["SpellID"])
            dispel[spell] = num(r["DispelType"])
            if num(r["Mechanic"]):
                mechanic[spell].add(num(r["Mechanic"]))
    damage, fear = set(), set()
    for r in rows(wago, "SpellEffect"):
        spell = num(r["SpellID"])
        if num(r["EffectMechanic"]):
            mechanic[spell].add(num(r["EffectMechanic"]))
        if num(r["Effect"]) == 2 or num(r["EffectAura"]) == 3:
            damage.add(spell)
        if num(r["EffectAura"]) in FEAR_AURAS:
            fear.add(spell)

    def traits(spell):
        out = set()
        if fear_spell(spell):
            out.add("f")
        if dispel.get(spell) == 4:
            out.add("p")
        if dispel.get(spell) == 3 or 22 in mechanic[spell]:
            out.add("d")
        if spell in damage:
            mask = school.get(spell, 0)
            if mask & 4:
                out.add("F")
            if mask & 16:
                out.add("R")
            if mask & 8:
                out.add("N")
        return out

    def fear_spell(spell):
        return spell in fear or bool(mechanic[spell] & FEAR_MECHANICS)

    return traits, damage


def enemies(db, wago):
    """Per enemy the traits of its spells and the spells behind them; dungeons with their bosses."""
    traits, damage = spell_traits(wago)
    spells_of, npc = db.nspell, db.npc
    result = {}
    for npc_id in spells_of.keys():
        found, why, casts = set(), [], 0
        table = spells_of[npc_id]
        for spell in table.keys():
            spell_traits_ = traits(spell)
            if spell in damage and table[spell][1] == "c":
                casts += 1
            if spell_traits_:
                found |= spell_traits_
                if len(why) < 4:
                    why.append(spell)
        if casts >= 2:
            found.add("C")
        if found:
            result[num(npc_id)] = ("".join(sorted(found)), why)
    by_name = collections.defaultdict(list)
    for npc_id in npc.keys():
        row = npc[npc_id]
        if row is not None and row[1]:
            by_name[row[1]].append(num(npc_id))
    # dungeons and raids with their bosses, from the client's encounter table
    kinds = {num(r["ID"]): (r["MapName_lang"], num(r["InstanceType"])) for r in rows(wago, "Map")}
    bosses, seen = collections.defaultdict(list), set()
    for r in sorted(rows(wago, "DungeonEncounter"), key=lambda r: (num(r["MapID"]), num(r["OrderIndex"]), num(r["ID"]))):
        instance, name = num(r["MapID"]), r["Name_lang"]
        if kinds.get(instance, ("", 0))[1] not in (1, 2) or (instance, name) in seen or name.lower().startswith(("test", "no longer")):
            continue
        seen.add((instance, name))
        candidates = by_name.get(name, [])
        best = next((c for c in candidates if c in result), candidates[0] if candidates else None)
        level = 0
        if best and npc[best] is not None:
            level = num(npc[best][4]) or num(npc[best][3])
        # bosses marked "??" carry a placeholder level
        level = level if level <= 63 else 63
        bosses[instance].append({"name": name, "npc": best, "level": level})
    dungeon_list = []
    for instance, boss_list in bosses.items():
        name, kind = kinds[instance]
        if name.lower().startswith("test") or not any(b["npc"] for b in boss_list):
            continue
        levels = [b["level"] for b in boss_list if b["level"]]
        dungeon_list.append({"name": name, "map": instance, "raid": kind == 2, "level": max(levels) if levels else 0, "bosses": boss_list})
    dungeon_list.sort(key=lambda d: (d["raid"], d["level"] or 99, d["name"]))
    return result, dungeon_list


def write_enemies(found, dungeons, build):
    out = ["-- Generated by tools/build_data.py from ForeverDB " + build + " (GPL-3.0) and the client spell data. Do not edit.",
           "local _, SP = ...",
           "-- npc = { traits, spells behind them }; f fear/charm/sleep, p poison, d disease, F fire, R frost, N nature, C caster",
           "SP.Enemies = {"]
    for npc_id in sorted(found):
        traits_, why = found[npc_id]
        out.append("    [%d] = { %s, {%s} }," % (npc_id, lua_string(traits_), ",".join(str(w) for w in why)))
    out.append("}")
    out.append("SP.Dungeons = {")
    for dungeon in dungeons:
        bosses = ", ".join("{ name = %s, npc = %s, level = %d }" % (lua_string(b["name"]), b["npc"] or "nil", b["level"]) for b in dungeon["bosses"])
        out.append("    { name = %s, map = %d, level = %d, raid = %s, bosses = { %s } }," % (
            lua_string(dungeon["name"]), dungeon["map"], dungeon["level"], "true" if dungeon["raid"] else "false", bosses))
    out.append("}")
    (DATA / "Enemies.lua").write_text("\n".join(out) + "\n", encoding="utf-8")


TREE = 1082          # the shaman's talent tree in Forever (SkillLineXTraitTree, skill line 373)
SECTIONS = ((0, 4000, "elemental"), (4000, 8000, "enhancement"), (8000, 99999, "restoration"))


def talents(wago):
    """The talent tree: one node per talent, its column (section), tier and prerequisite."""
    spells = {num(r["ID"]): r["Name_lang"] for r in rows(wago, "SpellName")}
    nodes = {num(r["ID"]): r for r in rows(wago, "TraitNode") if num(r["TraitTreeID"]) == TREE}
    entries = {num(r["ID"]): r for r in rows(wago, "TraitNodeEntry")}
    definitions = {num(r["ID"]): r for r in rows(wago, "TraitDefinition")}
    entry_of, first = {}, {}
    for r in rows(wago, "TraitNodeXTraitNodeEntry"):
        node_id, index = num(r["TraitNodeID"]), num(r["_Index"])
        if node_id in nodes and index <= first.get(node_id, index):
            first[node_id] = index
            entry_of[node_id] = num(r["TraitNodeEntryID"])
    tiers = sorted({round(float(n["PosY"])) for n in nodes.values()})
    result = {}
    for node_id, node in nodes.items():
        entry = entries[entry_of[node_id]]
        definition = definitions[num(entry["TraitDefinitionID"])]
        spell = num(definition["SpellID"])
        x = round(float(node["PosX"]))
        section = next(name for low, high, name in SECTIONS if low <= x < high)
        result[node_id] = {"node": node_id, "entry": entry_of[node_id], "name": definition["OverrideName_lang"] or spells.get(spell, "?"),
                           "spell": spell, "max": num(entry["MaxRanks"]), "section": section,
                           "tier": tiers.index(round(float(node["PosY"]))) + 1, "column": x, "requires": None}
    for r in rows(wago, "TraitEdge"):
        left, right = num(r["LeftTraitNodeID"]), num(r["RightTraitNodeID"])
        if right in result and left in result:
            result[right]["requires"] = left
    return result


def check_build(build, tree):
    """Resolve a build's talent names to nodes and check it can be learned in that order."""
    by_name = {n["name"]: n for n in tree.values()}
    spent, ranks, order = {}, {}, []
    for step in build["order"]:
        name, count = step if isinstance(step, list) else (step, 1)
        node = by_name.get(name)
        if not node:
            raise SystemExit(f"{build['key']}: unknown talent {name!r}")
        for _ in range(count):
            section = node["section"]
            if spent.get(section, 0) < 5 * (node["tier"] - 1):
                raise SystemExit(f"{build['key']}: {name} needs {5 * (node['tier'] - 1)} points in {section}")
            if node["requires"] and ranks.get(node["requires"], 0) < tree[node["requires"]]["max"]:
                raise SystemExit(f"{build['key']}: {name} needs {tree[node['requires']]['name']} first")
            ranks[node["node"]] = ranks.get(node["node"], 0) + 1
            if ranks[node["node"]] > node["max"]:
                raise SystemExit(f"{build['key']}: {name} has only {node['max']} ranks")
            spent[section] = spent.get(section, 0) + 1
            order.append(node["node"])
    if len(order) > 51:
        raise SystemExit(f"{build['key']}: {len(order)} points, Forever gives 51")
    return order


def write_talents(tree, builds):
    out = ["-- Generated by tools/build_data.py from the client data of build " + BUILD + " and tools/talent_builds.json. Do not edit.",
           "local _, SP = ...", "SP.TalentTree = %d" % TREE, "SP.Talents = {"]
    for node in sorted(tree.values(), key=lambda n: (n["section"], n["tier"], n["column"])):
        requires = ", requires = %d" % node["requires"] if node["requires"] else ""
        out.append("    [%d] = { name = %s, spell = %d, max = %d, section = %s, tier = %d%s }," % (
            node["node"], lua_string(node["name"]), node["spell"], node["max"], lua_string(node["section"]), node["tier"], requires))
    out.append("}")
    out.append("SP.TalentBuilds = {")
    for build in builds:
        order = check_build(build, tree)
        out.append("    { key = %s, name = %s, use = %s, spec = %s, source = %s, url = %s, order = {%s} }," % (
            lua_string(build["key"]), lua_string(build["name"]), lua_string(build["use"]), lua_string(build["spec"]),
            lua_string(build.get("source", "")), lua_string(build.get("url", "")), ",".join(str(n) for n in order)))
    out.append("}")
    (DATA / "Talents.lua").write_text("\n".join(out) + "\n", encoding="utf-8")


def write_spells(entries):
    out = ["-- Generated by tools/build_data.py from the client data of build " + BUILD + ". Do not edit.",
           "local _, SP = ...", "SP.Spells = {"]
    for e in entries:
        ranks = ",".join("{%d,%d}" % r for r in e["ranks"])
        slot = ", slot = %d" % e["slot"] if e["slot"] else ""
        if e["talent"]:
            slot += ", talent = true"
        out.append("    { name = %s, kind = %s, school = %s%s, ranks = {%s} }," % (
            lua_string(e["name"]), lua_string(e["kind"]), lua_string(e["school"]), slot, ranks))
    out.append("}")
    (DATA / "Spells.lua").write_text("\n".join(out) + "\n", encoding="utf-8")


def giver_lua(g):
    if g and "map" in g:
        return "{ npc = %d, map = %d, x = %.3f, y = %.3f }" % (g["npc"], g["map"], g["x"], g["y"])
    if g:
        return "{ npc = %d, world = { %d, %g, %g } }" % ((g["npc"],) + g["world"])
    return "nil"


def write_quests(chains, build):
    out = ["-- Generated by tools/build_data.py from ForeverDB " + build + " (GPL-3.0). Do not edit.",
           "local _, SP = ...", "SP.TotemQuests = {"]
    for c in chains:
        if c["element"] == 0 and out[-1] != "SP.ClassQuestChains = {":
            if out[-1] != "}" and "SP.ClassQuestChains = {" not in out:
                out += ["}", "SP.ClassQuestChains = {"]
        out.append("    { element = %d, level = %d, races = %d, faction = %s, title = %s, steps = {%s}, giver = %s }," % (
            c["element"], c["level"], c["races"], lua_string(c["faction"]), lua_string(c["title"]),
            ",".join(str(s) for s in c["steps"]), giver_lua(c["giver"])))
    out.append("}")
    # who gives the later steps of a chain, so the map shows the next one
    givers = {}
    for c in chains:
        for step, g in c["givers"].items():
            if g:
                givers[step] = g
    out.append("-- givers of the later steps from ForeverDB " + build)
    out.append("SP.StepGivers = {")
    for step in sorted(givers):
        out.append("    [%d] = %s," % (step, giver_lua(givers[step])))
    out.append("}")
    # the quests that hand out the totem of their element: later steps are optional
    rewards = {}
    for c in chains:
        rewards.update(c["rewards"])
    out.append("SP.TotemRewards = {")
    for step in sorted(rewards):
        out.append("    [%d] = %d," % (step, rewards[step]))
    out.append("}")
    (DATA / "Quests.lua").write_text("\n".join(out) + "\n", encoding="utf-8")


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    DATA.mkdir(parents=True, exist_ok=True)
    entries = spells(sys.argv[1])
    write_spells(entries)
    global ZONES
    ZONES = Zones(sys.argv[1])
    db = foreverdb(sys.argv[2])
    chains, build = quests(db)
    write_quests(chains, build)
    found, dungeons = enemies(db, sys.argv[1])
    write_enemies(found, dungeons, build)
    print(f"{len(found)} enemies with totem hints, {len(dungeons)} dungeons")
    tree = talents(sys.argv[1])
    builds_file = ROOT / "tools" / "talent_builds.json"
    builds = json.loads(builds_file.read_text(encoding="utf-8")) if builds_file.exists() else []
    write_talents(tree, builds)
    print(f"{len(tree)} talents, {len(builds)} talent builds")
    totems = sum(1 for e in entries if e["kind"] == "totem")
    print(f"{len(entries)} spells ({totems} totems), {len(chains)} quest chains")


if __name__ == "__main__":
    main()
