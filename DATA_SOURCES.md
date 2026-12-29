# Datenquellen

- **Spieldaten von WoW Forever, Build 1.60.1.71346, über [wago.tools](https://wago.tools).** Aus den Tabellen SkillLineAbility, SpellName, SpellLevels, SpellEffect und Talent stammen alle Schamanenzauber mit Rang und Stufe sowie die Zuordnung der Totems zu Feuer, Erde, Wasser und Luft. Runen-Fähigkeiten (Zauber-IDs 400000–999999) bleiben draußen, weil Forever sie nicht vergibt. Die Spieldaten gehören Blizzard Entertainment.
- **ForeverDB, GPL-3.0, Stand 2026-12-13.** Liefert die Totemquests (Ruf der Erde, des Feuers, des Wassers und der Luft) mit Questketten, Völkern, Fraktion und Startpunkt (Tabellen `quest`, `qx`, `qg`, `qflag` und `spm`). [Quelle](https://github.com/foreverfraddons/forever-db) · [Datenlizenz](ThirdParty/FDB-LICENSE.txt)

`tools/build_data.py` erzeugt daraus `ShamanPilot/Data/Spells.lua` und `ShamanPilot/Data/Quests.lua`:

    python tools/build_data.py <Ordner mit den wago-CSV-Dateien> <Ordner mit ForeverDB>

Die deutschen und englischen Zaubernamen kommen im Spiel direkt aus dem Client.

## Talente

- **Talentbaum:** aus den Spieldaten (TraitTree 1082, TraitNode, TraitNodeEntry, TraitDefinition, TraitEdge) von Build 1.60.1.71346. 50 Talente in drei Spalten, freigeschaltet nach 5, 10, 15, 20, 25 und 30 Punkten in der Spalte.
- **Builds:** `tools/talent_builds.json`, nur Talentnamen und Punkte, keine Guide-Texte. Das Datenskript prüft jeden Build gegen den Baum: höchstens 51 Punkte, Freischaltungen und Voraussetzungen.
  - [Leprestore, Elemental Shaman Guide](https://leprestore.com/guides/world-of-warcraft-forever/wow-forever-elemental-shaman-guide-best-builds-race-professions/) (Graham Smith): Level-Reihenfolge Elementar und PvE-Build 31/7/13.
  - [RankedBoost, Forever Shaman Builds](https://rankedboost.com/world-of-warcraft/forever/build/shaman/): Elementar 35/5/11, Verstärkung 0/43/8 und 8/33/10, Wiederherstellung 0/10/41.
  - Wo ein Guide keine Reihenfolge nennt oder Punkte offenlässt, ergänzt ShamanPilot sie. Die Quellenzeile jedes Builds sagt das dazu. Die Builds sind Empfehlungen.

## Gegner-Scan und Boss-Journal

- **Zauber der Gegner:** ForeverDB, Tabelle `nspell` (GPL-3.0). Sie sagt, welche Zauber ein NPC wirkt.
- **Was diese Zauber tun:** aus den Spieldaten (SpellEffect, SpellCategories, SpellMisc): Furcht, Bezauberung und Schlaf über Mechanik und Aura, Gift und Krankheit über den Bannungstyp, Feuer-, Frost- und Naturschaden über die Schule bei Schadenseffekten.
- **Dungeons, Schlachtzüge und Bosse:** aus den Spieldaten (Map, DungeonEncounter). Die Bosse werden über den Namen mit den NPCs aus ForeverDB verbunden.
- Die Empfehlungen sind Vorschläge. Gewirkt wird jedes Totem weiter per eigenem Klick.

## Ausrüstung

- **Ranglisten:** eigene Berechnung mit dem Kampfsimulator [WoWSims Forever](https://github.com/wowsims/forever) (MIT-Lizenz). Ganze Ausrüstungen kämpfen gegeneinander, deshalb zählen Setboni, Effekte und die Trefferobergrenze. Die Prozentzahl sagt, was die ganze Ausrüstung mit einem anderen Gegenstand verliert. Die Skripte liegen im Repository von [GearPilot](https://github.com/Necrite82/GearPilot) unter `tools/sim`.
- **Berufe:** Anlegebedingungen aus den Tabellen des Spiels (ItemSparse).
- **Namen und Herkunft der Gegenstände:** WoWSims Forever, MIT-Lizenz. Raid-Gegenstände sind eine Vorschau. [Lizenztext](ThirdParty/WOWSIMS-LICENSE.txt)
- **Weg zu Tier 0,5 und Tier 1.** Quests, verlangte Gegenstände, Beute, Rezepte und Fundorte stammen aus [ForeverDB](https://github.com/foreverfraddons/forever-db) (GPL-3.0, Stand 2026-12-29). `tools/build_sets.py` erzeugt daraus `Data/SetPath.lua` und bricht ab, wenn eine Quest andere Gegenstände verlangt. Mengen, Goldkosten und Hinweise zum Ablauf sind Fakten aus den Guides von [Zockify](https://www.zockify.com/forever/tier-0-5/) und [wowforever.be](https://wowforever.be/guides/dungeon-set-2/), die Bosse der Tier-1-Marken und der Zugang zu den Raids zum Teil aus [Timesaver](https://timesaver.gg/guides/wow-forever/tier-tokens), [Gamingcy](https://gamingcy.com/blog/wow-forever-tier-sets) und [bigdps](https://bigdps.com/wiki/game/loot-rules/). Übernommen sind keine Guide-Texte. Noch nicht sicher belegt: die Bosse für Handschuhe und Beine und wie viele hergestellte Teile man tragen darf.

`tools/build_gear.py` erzeugt daraus `ShamanPilot/Data/Gear.lua`.
