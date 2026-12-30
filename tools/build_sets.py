"""Build Data/SetPath.lua: the way to the Tier 0.5 and Tier 1 set.

Quests, items, drops, recipes and places come from ForeverDB. The counts, the
gold and the bosses of the Hyjal and Barrow Deeps tokens are not in there, they
are facts from the guides named in DATA_SOURCES.md. The same file serves
HunterPilot and ShamanPilot.

    python tools/build_sets.py <ForeverDB folder>
"""
import sys
from pathlib import Path

from build_data import foreverdb, ids, lua_string, num, table

ROOT = Path(__file__).resolve().parents[1]
HUNTER = (ROOT / "HunterPilot").is_dir()
ADDON, SPACE = ("HunterPilot", "HP") if HUNTER else ("ShamanPilot", "SP")

# order of the pieces: wrists, belt, gloves, boots, legs, shoulders, helm, chest
SLOTS = ["Wrists", "Belt", "Gloves", "Boots", "Legs", "Shoulders", "Head", "Chest"]
if HUNTER:
    SET05, SET1 = 515, {"all": 2101}
    OLD = [16681, 16680, 16676, 16675, 16678, 16679, 16677, 16674]
    NEW = {"all": [226885, 226888, 226883, 226881, 226882, 226884, 226887, 226886]}
    OTHER = [[22011, 226897], [22010, 226898], [22015, 226902], [22061, 226903], [22017, 226900], [22016, 226899],
             [22013, 226901], [22060, 226904]]
    HAND_IN = [{"A": [84148, 8906], "H": [84156, 8914]}, {"A": [84164, 8931], "H": [84172, 8938]},
               {"A": [84180, 8952], "H": [84188, 9017]}, {"A": [84196, 9000], "H": [84204, 9008]}]
    TOKENS = {"Head": (279031, 98970), "Shoulders": (279028, 99004), "Chest": (279024, 99020),
              "Gloves": (279034, 99008), "Legs": (279037, 99033), "Boots": (279040, 99042)}
    TIER1 = {"all": {"Head": 280898, "Shoulders": 280897, "Chest": 280896, "Gloves": 280893, "Legs": 280895, "Boots": 280894}}
    CRAFTED = {"all": {"Legs": 273900, "Gloves": 273901, "Shoulders": 273902, "Boots": 273903}}
else:
    SET05, SET1 = 519, {"Elemental": 2111, "Enhancement": 2110, "Restoration": 2109}
    OLD = [16671, 16673, 16672, 16670, 16668, 16669, 16667, 16666]
    NEW = {"Elemental": [227001, 227008, 227006, 227007, 227005, 227003, 227002, 227004],
           "Restoration": [227009, 227010, 227014, 227015, 227012, 227011, 227013, 227016],
           "Enhancement": [227017, 227018, 227022, 227023, 227020, 227019, 227021, 227024]}
    OTHER = [[22095, 227033], [22098, 227034], [22099, 227038], [22096, 227039], [22100, 227036], [22101, 227035],
             [22097, 227037], [22102, 227040]]
    HAND_IN = [{"A": [97447], "H": [84160, 8918]}, {"A": [97448], "H": [84176, 8942]},
               {"A": [97449], "H": [84192, 8957]}, {"A": [97450], "H": [84208, 9011]}]
    TOKENS = {"Head": (279033, 98969), "Shoulders": (279030, 98981), "Chest": (279026, 99019),
              "Gloves": (279036, 99015), "Legs": (279039, 99027), "Boots": (279042, 99036)}
    TIER1 = {"Elemental": {"Head": 280963, "Shoulders": 280962, "Chest": 280961, "Gloves": 280958, "Legs": 280960, "Boots": 280959},
             "Enhancement": {"Head": 280957, "Shoulders": 280956, "Chest": 280955, "Gloves": 280952, "Legs": 280954, "Boots": 280953},
             "Restoration": {"Head": 280951, "Shoulders": 280944, "Chest": 280950, "Gloves": 280949, "Legs": 280947, "Boots": 280945}}
    CRAFTED = {"Elemental": {"Legs": 276538, "Gloves": 276539, "Shoulders": 276540, "Boots": 276541},
               "Enhancement": {"Legs": 273932, "Gloves": 273933, "Shoulders": 273934, "Boots": 273935},
               "Restoration": {"Legs": 273936, "Gloves": 273937, "Shoulders": 273938, "Boots": 273939}}

DELIANA, MOKVAR = 230319, 230317
START = {"A": DELIANA, "H": MOKVAR}
RELICS = [22226, 22227, 22228, 22229]

# (part, quests, who takes the quest, [(item, count)], gold, what to do)
STEPS = [
    (1, HAND_IN[0], START, [("old", 0), ({"A": 21928, "H": 22381}, 15)], 20,
     "Hand in the wrists of the old set, the samples and the gold. Everything before that can be done alone."),
    (2, {"A": [8922], "H": [8923]}, 16014, [], 0, "Bring the sealed container to Mux in Gadgetzan."),
    (2, [8921], 16014, [(16006, 1), (16203, 4), (13423, 10), (22338, 25)], 40, "Bring Mux the parts for the distiller."),
    (2, [8924], 16014, [(21935, 12), (21936, 12), (21937, 12)], 0,
     "Set up the distiller next to the ghosts and kill them close to it. Each time you set it up costs one Goblin Rocket Fuel, so take some spares."),
    (2, [8925], 16014, [(21938, 1)], 0, "Kill Magma Lord Bokk in the lava of the Burning Steppes."),
    (2, [8928], 16014, [(21939, 1)], 40, "Buy the rod from Vi'el in the cave in southern Winterspring and take it to Mux."),
    (2, {"A": [8977], "H": [8978]}, START, [], 0, "Take the ghost revealer back to the capital."),
    (2, HAND_IN[1], START, [("old", 1), ("old", 2)], 0, "Hand in the belt and gloves of the old set."),
    (3, {"A": [8929], "H": [8930]}, 16016, [], 0, "Use the ghost revealer in front of Stratholme to see Anthion."),
    (3, [8945], 16031, [], 0,
     "Take the quest first, then free Ysida: beat Baron Rivendare in Stratholme within 45 minutes. Needs a group and reputation with the Argent Dawn (guides say Honored)."),
    (3, [8946], 16016, [], 0, "Take Ysida's locket from Stratholme to Anthion."),
    (3, [8947], 16016, [(11371, 3), (12810, 20), (14342, 3), (15407, 4)], 0, "Bring Anthion the crafted materials."),
    (3, [8948], 16032, [], 0, "Take the banner to Falrin in the library of Dire Maul. The Crescent Key from Pusillin opens the way."),
    (3, [8949], 16032, [(21982, 25)], 0, "Collect the warbeads from ogres in Dire Maul or Blackrock Spire."),
    (3, [8950], 16032, [(22224, 1), (20520, 4), (14344, 8)], 0, "Bring Falrin the reagents for the banner."),
    (3, [9015], 16016, [(22047, 1)], 0,
     "Place the banner in the Ring of the Law in Blackrock Depths before Grimstone starts his speech, then beat Theldren and his team."),
    (3, HAND_IN[2], START, [("old", 3), ("old", 4), ("old", 5)], 0, "Hand in the boots, legs and shoulders of the old set."),
    (4, [8960, 9032], 16033, [], 0, "Use the ghost revealer in front of Blackrock Spire to see Bodley."),
    (4, [8961], 16033, [(21987, 1), (21988, 1), (279415, 1), (22014, 1)], 120,
     "Bring Bodley the three remains and the brazier. The quartermasters of the Argent Dawn sell the brazier."),
    (4, [8962, 8963, 8964, 8965], 16033, [(RELICS, 0)], 0,
     "Bodley asks for one of four relics, your quest log says which one and how many."),
    (4, [8966, 8967, 8968, 8969], 16033, [(21984, 1)], 0,
     "Call the spirit with the brazier in the room your quest names, and beat it. Needs a group."),
    (4, [8970], 16033, [(22094, 20)], 0, "Collect the bloodkelp on Alcaz Island, from the naga or the baskets."),
    (4, [8985, 8986, 8987, 8988], 16033, [(RELICS, 0)], 0,
     "Bodley asks for a second relic, your quest log says which one and how many."),
    (4, [8989, 8990, 8991, 8992], 16033, [(22048, 1)], 0,
     "Beat the second spirit in the room your quest names, then put the three pieces of the amulet together."),
    (4, [8994], 16033, [(22138, 40), (13512, 1)], 0, "Collect the bracers from the orcs in Blackrock Spire and bring a flask."),
    (4, [8995], 16073, [], 0,
     "Up to ten players: kill The Beast in Upper Blackrock Spire, call Lord Valthalak in its room and beat him. Then use the amulet on his body."),
    (4, [8996], 16033, [], 0, "Bring the brazier back to Bodley."),
    (4, {"A": [8997], "H": [8998]}, START, [], 0, "Return to the capital."),
    (4, HAND_IN[3], START, [("old", 6), ("old", 7)], 0, "Hand in the helm and chest of the old set."),
]

DIRE_MAUL, SPIRE, DEPTHS, SCHOLO, STRAT = 429, 229, 230, 289, 329
# people without a place on a map: Falrin, Ysida, Lord Valthalak's spirit
INSIDE = {16032: DIRE_MAUL, 16031: STRAT, 16073: SPIRE}
# how to get an item: kind (craft: buy or craft early, farm: for the quest), npc or object with the spot, instance, hint
SOURCES = {
    21928: ("farm", ["c7431", "c7444"], None, "Frostsabers and bears"),
    22381: ("farm", ["c11736", "c11738"], None, "Scorpions and spiders"),
    16006: ("craft", [], None, None), 13423: ("craft", [], None, None),
    16203: ("craft", [], None, "From disenchanting or the auction house"),
    22338: ("farm", ["o181098"], None, "Lies around at the lava"),
    21935: ("farm", ["c8538"], None, "Ghosts"), 21936: ("farm", ["c7524"], None, "Ghosts"), 21937: ("farm", ["c12179"], None, "Ghosts"),
    21938: ("farm", ["c16043"], None, "Magma Lord Bokk"),
    21939: ("farm", ["c16015"], None, "Vi'el sells it"),
    11371: ("craft", [], None, None), 12810: ("craft", [], None, None), 14342: ("craft", [], None, None), 15407: ("craft", [], None, None),
    21982: ("farm", [], DIRE_MAUL, "Ogres"),
    22224: ("farm", [], DIRE_MAUL, "Ghosts in the west wing"),
    20520: ("craft", [], SCHOLO, "Drops here, or from the auction house"),
    14344: ("craft", [], None, "From disenchanting or the auction house"),
    22047: ("farm", [], DEPTHS, "Theldren in the arena"),
    21987: ("farm", [], DEPTHS, "Lord Incendius"), 21988: ("farm", [], SPIRE, "Pyroguard Emberseer"),
    279415: ("farm", ["c270451"], None, "Executor Asharell, elite"),
    22014: ("farm", ["c11536"], None, "Quartermaster of the Argent Dawn"),
    21984: ("farm", [], None, "From the spirit you call"), 22048: ("farm", [], None, "From the spirit you call"),
    22226: ("farm", ["c11730"], None, "Silithid in Hive'Regal"), 22227: ("farm", ["c7428"], None, "Frostmaul giants"),
    22228: ("farm", ["c9448"], None, "Scarlet Praetorians"), 22229: ("farm", ["c7068"], None, "Undead on Purgation Isle"),
    22094: ("farm", ["o181053"], None, "Naga and baskets on Alcaz Island"),
    22138: ("farm", [], SPIRE, "Orcs"), 13512: ("craft", [], None, None),
}

ONYXIA, HYJAL, BARROW, TERRACE = 249, 2981, 3052, 3001
# slot, raid, boss, the items of the quest with instance and who has them
TOKEN_WAY = [
    ("Head", ONYXIA, "Onyxia", [(285808, SPIRE, "Warchief Rend Blackhand"), (285868, SPIRE, "General Drakkisath")]),
    ("Shoulders", HYJAL, "Kathris", [(285872, STRAT, "Balnazzar"), (285873, STRAT, "Baron Rivendare")]),
    ("Chest", HYJAL, "The Wild King", [(285951, TERRACE, "Direhorn Matriarch"), (285952, TERRACE, "Nanaya")]),
    ("Gloves", BARROW, "Ravus, Darlissa", [(285949, DIRE_MAUL, "Immol'thar")]),
    ("Legs", BARROW, "Sonya Darkhallow", [(285953, DIRE_MAUL, "Gordok Tribute")]),
    ("Boots", HYJAL, "Tracker Stillwind", [(285960, SCHOLO, "Ras Frostwhisper"), (285962, SCHOLO, "Darkmaster Gandling")]),
]
LOREN, RECIPES = 268044, 264797
# profession: a spell whose name the client knows in its own language
SKILLS = {165: (2108, "Leatherworking"), 171: (2259, "Alchemy"), 186: (2575, "Mining"), 197: (3908, "Tailoring"),
          202: (4036, "Engineering"), 333: (7411, "Enchanting")}


class Build:
    def __init__(self, folder):
        self.db = foreverdb(folder)
        self.items = {}

    def get(self, name, key):
        return table(self.db[name][key])

    def cell(self, name, key, index):
        row = self.get(name, key)
        if isinstance(row, list):
            return row[index - 1] if len(row) >= index else None
        return row.get(index) if row else None

    def item(self, key):
        name = self.cell("item", key, 1)
        assert name, f"item {key} is not in ForeverDB"
        self.items[key] = (name, self.cell("item", key, 2) or 1)
        return key

    def spot(self, source):
        spots = self.get("spm", source)
        assert spots, f"no place for {source}"
        area = max(spots, key=lambda k: (k not in (1414, 1415), len(spots[k])))
        return f"{{ map = {area}, x = {spots[area][0] / 1000:.3f}, y = {spots[area][1] / 1000:.3f} }}"

    def person(self, npc):
        where = f"spot = {self.spot(f'c{npc}')}" if self.get("spm", f"c{npc}") else f"instance = {INSIDE[npc]}"
        return f"{{ name = {lua_string(self.cell('npc', npc, 1))}, {where} }}"

    def giver(self, quests, who, side):
        """Who offers the quest, when that is somebody else than the one who takes it."""
        found = {int(source[1:]) for source in ids(self.db.qg[quests[0]]) if source.startswith("c")}
        found.discard(START["H" if side == "A" else "A"])
        assert found, quests
        if who in found:
            return who
        known = [npc for npc in sorted(found) if npc in INSIDE or self.get("spm", f"c{npc}")]
        assert known, quests
        return known[0]

    def check_taker(self, quest, who):
        enders = {int(source[1:]) for source in ids(self.db.qe[quest]) if source.startswith("c")}
        assert who in enders, (quest, who, enders)

    def recipe(self, key):
        spells = ids(self.db.rmade[key])
        if not spells:
            return None
        data = self.get("recipe", spells[0])
        spell, name = SKILLS[data["s"]]
        level = data["l"] if data["l"] > 1 else data["y"]
        parts = ", ".join(f"{{ {self.item(k)}, {n} }}" for k, n in sorted(data["re"].items()))
        return f"{{ skill = {spell}, name = {lua_string(name)}, level = {level}, {{ {parts} }} }}"

    def drops(self, key):
        """The best three places an old piece drops at, bosses included."""
        row = self.get("drop", key) or []
        row = row if isinstance(row, list) else list(row.values())
        pairs = sorted(((row[i + 1], row[i]) for i in range(0, len(row), 2)), reverse=True)
        out = []
        for chance, npc in pairs:
            spawn = self.get("spw", f"c{npc}")
            if chance > 0 and spawn and len(out) < 3:
                out.append(f"{{ {lua_string(self.cell('npc', npc, 1))}, {num(spawn[0][0])} }}")
        assert out, f"no drop for {key}"
        return ", ".join(out)

    def required(self, quest):
        extra = self.get("qx", quest)
        return set(extra.get(10) or []) if isinstance(extra, dict) else set()


def sides(value, write):
    if isinstance(value, dict):
        return f"{{ A = {write(value['A'])}, H = {write(value['H'])} }}"
    return write(value)


def number_list(values):
    return "{ " + ", ".join(map(str, values)) + " }"


def main():
    b = Build(sys.argv[1])
    out = [f"-- Generated by tools/build_sets.py from ForeverDB {b.db.meta.build} (GPL-3.0) and guide facts (DATA_SOURCES.md). Do not edit.",
           f"local _, {SPACE} = ...", f"{SPACE}.SetPath = {{"]
    out.append(f"    name = {lua_string(b.get('iset', SET05)['n'])}, set = {SET05},")

    out.append("    pieces = {")
    for index, slot in enumerate(SLOTS):
        new = ", ".join(f"{spec} = {b.item(NEW[spec][index])}" for spec in sorted(NEW))
        others = OTHER[index] + [NEW[spec][index] for spec in sorted(NEW)]
        out.append(f'        {{ slot = "{slot}", old = {b.item(OLD[index])}, new = {{ {new} }}, any = {number_list(others)}, '
                   f"from = {{ {b.drops(OLD[index])} }} }},")
    out.append("    },")

    out.append("    steps = {")
    for part, quests, who, needs, gold, text in STEPS:
        first = quests["A"] if isinstance(quests, dict) else quests
        everything = first + (quests["H"] if isinstance(quests, dict) else [])
        title = b.cell("quest", first[0], 1)
        names = title
        if isinstance(quests, dict):
            names = {side: b.cell("quest", quests[side][0], 1) for side in quests}
            names = names if names["A"] != names["H"] else title
        givers = {side: b.giver(quests[side] if isinstance(quests, dict) else quests, who[side] if isinstance(who, dict) else who, side)
                  for side in "AH"}
        for side in "AH":
            first_quest = (quests[side] if isinstance(quests, dict) else quests)[0]
            b.check_taker(first_quest, who[side] if isinstance(who, dict) else who)
        givers = givers if givers["A"] != givers["H"] else givers["A"]
        for quest in everything:
            assert b.cell("quest", quest, 1), quest
        lines = []
        for key, count in needs:
            if key == "old":
                key, count = OLD[count], 1
                for quest in everything:
                    assert key in b.required(quest), (quest, key)
                b.item(key)
                lines.append(f"{{ {key}, 1, old = true }}")
            elif isinstance(key, dict):
                for side, value in key.items():
                    assert all(value in b.required(q) for q in quests[side]), value
                    b.item(value)
                lines.append(f"{{ {{ A = {key['A']}, H = {key['H']} }}, {count} }}")
            elif isinstance(key, list):
                assert {k for q in first for k in b.required(q)} <= set(key)
                lines.append(f"{{ {number_list(map(b.item, key))}, {count}, one = true }}")
            else:
                wanted = {k for q in first for k in b.required(q)}
                assert key in wanted, (title, key, wanted)
                lines.append(f"{{ {b.item(key)}, {count} }}")
        need = f" need = {{ {', '.join(lines)} }}," if lines else ""
        cost = f" gold = {gold}," if gold else ""
        giver = f" giver = {sides(givers, b.person)}," if givers != who else ""
        out.append(f"        {{ part = {part}, title = {sides(names, lua_string)}, quests = {sides(quests, number_list)}, "
                   f"who = {sides(who, b.person)},{giver}{need}{cost}\n            text = {lua_string(text)} }},")
    out.append("    },")

    out.append("    sources = {")
    for key, (kind, places, instance, hint) in SOURCES.items():
        fields = [f'kind = "{kind}"']
        if hint:
            fields.append(f"hint = {lua_string(hint)}")
        if places:
            fields.append(f"spots = {{ {', '.join(b.spot(p) for p in places)} }}")
        if instance:
            fields.append(f"instance = {instance}")
        recipe = b.recipe(key) if kind == "craft" else None
        if recipe:
            fields.append(f"recipe = {recipe}")
        out.append(f"        [{b.item(key)}] = {{ {', '.join(fields)} }},")
    out.append("    },")

    out.append("    tier1 = {")
    names = ", ".join(f"{spec} = {{ {SET1[spec]}, {lua_string(b.get('iset', SET1[spec])['n'])} }}" for spec in sorted(SET1))
    out.append(f"        sets = {{ {names} }},")
    out.append(f"        turnIn = {b.person(LOREN)}, recipes = {b.person(RECIPES)},")
    out.append(f"        drakefire = {{ item = {b.item(16309)}, quests = {{ A = {{ 6502 }}, H = {{ 6602 }} }} }},")
    out.append(f"        brooch = {{ item = {b.item(277136)}, quests = {{ 97252 }}, who = {b.person(268606)} }},")
    out.append("        slots = {")
    for slot, raid, boss, wanted in TOKEN_WAY:
        token, quest = TOKENS[slot]
        assert b.required(quest) == {token} | {key for key, _, _ in wanted}, (slot, quest, b.required(quest))
        gear = ", ".join(f"{spec} = {b.item(TIER1[spec][slot])}" for spec in sorted(TIER1))
        needs = ", ".join(f"{{ {b.item(key)}, {place}, {lua_string(who)} }}" for key, place, who in wanted)
        out.append(f'            {{ slot = "{slot}", token = {b.item(token)}, quest = {quest}, title = {lua_string(b.cell("quest", quest, 1))}, '
                   f"raid = {raid}, boss = {lua_string(boss)},\n                gear = {{ {gear} }}, need = {{ {needs} }} }},")
    out.append("        },")
    out.append("        crafted = {")
    for spec in sorted(CRAFTED):
        out.append(f"            {spec} = {{")
        for slot, key in CRAFTED[spec].items():
            pattern = b.get("recipe", ids(b.db.rmade[key])[0])["i"][0]
            assert RECIPES in ids(b.db.vend[pattern]), pattern
            out.append(f'                {{ slot = "{slot}", item = {b.item(key)}, recipe = {b.recipe(key)} }},')
        out.append("            },")
    out.append("        },")
    out.append("    },")

    out.append("    items = {")
    for key in sorted(b.items):
        name, quality = b.items[key]
        out.append(f"        [{key}] = {{ {lua_string(name)}, {quality} }},")
    out.append("    },")
    out.append("}")
    path = ROOT / ADDON / "Data" / "SetPath.lua"
    path.write_text("\n".join(out) + "\n", encoding="utf-8", newline="\n")
    print(f"{path.name}: {len(STEPS)} steps, {len(b.items)} items")


if __name__ == "__main__":
    main()
