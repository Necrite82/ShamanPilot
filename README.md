# ShamanPilot

Kostenloses Schamanen-Addon für **World of Warcraft: Forever** (Interface 16001): Totem-Leiste, Totem-Sets, Warnungen, Radar, beste Ausrüstung, Totemquests und Talentplan.

## Was es kann

- **Totem-Leiste:** pro Element eine Zeile mit Totem, Restzeit und Balken. Ein Linksklick legt das Totem, ein Rechtsklick öffnet die Auswahl. Fehlt das Totem-Werkzeug in der Tasche, wird die Zeile orange.
- **Totem-Sets:** Solo, Gruppe und Heilen. Jedes Set merkt sich ein Totem pro Element und nimmt immer den höchsten gelernten Rang.
- **Alle legen:** Mit „Ruf der Elemente“ (ab Stufe 20) legt ein Klick alle vier Totems. ShamanPilot trägt dein Set dafür in Blizzards Mehrfach-Totemleiste ein. Vorher legt der Knopf die Totems nacheinander, ein Totem pro Klick.
- **Warnung:** Wird ein Totem zerstört, bevor seine Zeit abläuft, meldet die Leiste es. Rückruf und normales Ablaufen lösen keine Warnung aus.
- **Waffe, Schild, Ankh:** Restzeit der Waffenverzauberung, Ladungen von Blitzschlagschild, Ankh-Vorrat und Abklingzeit der Reinkarnation. Waffe und Schild lassen sich direkt aus der Leiste neu wirken. Ein Klick auf Fischöl oder Fischschuppen wirkt Wasserwandeln oder Wasseratmung auf dich, die Restzeit steht dann auf dem Symbol.
- **Klassenquests:** die vier Totemquests mit Stufe, Fortschritt und Wegpunkt zum Questgeber (TomTom oder Kartenmarkierung).
- **Einzelne Totem-Leiste:** Set-Umschalter (auch im Kampf), ein Knopf pro Element mit laufendem Timer, Alle legen, Rückruf und Totemischer Ruf (holt deine stehenden Totems zu dir). Rot hinterlegt, wenn du außer Reichweite des Totems bist. Rechtsklick auf ein Element klappt alle seine Totems auf (nach oben oder unten, einstellbar), so legst du auch abweichend vom Set das passende Totem. Ein Rechtsklick auf ein Totem darin wählt es nur aus, ohne es zu legen: Es wird das Totem des Elements im aktiven Set (bei „Kein Set“ das gemerkte), auch im Kampf. Genauso bei Waffenverzauberung und Schild in der Waffenleiste: Linksklick wirkt, Rechtsklick wählt nur aus.
- **Ruf der Urahnen und Ruf der Geister:** haben je eigene vier Totems, unabhängig vom aktiven Set. Einstellbar unter Einstellungen, Totem-Leiste: ein eigener Knopf in der einzelnen Totem-Leiste (Rechtsklick darauf wählt die Totems) oder eine eigene Leiste mit vier Totems und Ausklappleisten. Der Ruf der Geister erscheint, sobald du ihn gelernt hast (Stufe 40). Vor Stufe 30 legt der Knopf für den Ruf der Urahnen die vier nacheinander.
- **Gegner-Scan:** Nimmst du einen Gegner ins Ziel, zeigt ein kleiner Hinweis, was seine Zauber für deine Totems bedeuten, etwa „Furcht → Totem des Erdstoßes“ oder „Gift → Totem der Giftreinigung“. Ein Klick macht daraus ein Gegner-Set. Der Reiter „Gegner“ listet alle Dungeons und Schlachtzüge mit ihren Bossen und den passenden Totems.
- **Zeigt, was wirklich steht:** Legst du spontan ein anderes Totem als im Set, zeigen beide Leisten genau dieses Totem mit seinem Timer, mit goldenem Rand. Das Set „Kein Set“ legt je Element einfach das Totem, das du zuletzt gelegt hast.
- **Tastenbelegung:** Erde, Feuer, Wasser, Luft (immer aus dem aktiven Set), Alle legen, Ruf der Urahnen, Ruf der Geister, Rückruf, Totemischer Ruf, Set vor und zurück, Waffenverzauberung und Schild – unter Optionen, Tastaturbelegung, AddOns.
- **Ton und Aufblinken** bei zerstörtem Totem, außer Reichweite und auslaufender Waffenverzauberung.
- **Automatische Sets:** je ein Set für Dungeons und Schlachtzüge.
- **Große Warnungen:** Totem zerstört oder läuft aus, Schild oder Waffenzauber fehlt, Reagenzien werden knapp. Platz und Größe bestimmst du.
- **Schwungtimer:** Balken bis zum nächsten Schlag, rot bei zu viel Abstand, mit Markierung, wann noch ein Blitzschlag dazwischenpasst.
- **Radar:** Reichweite deiner Totems und deine Gruppe um dich herum. Nur in der offenen Welt, in Dungeons, Schlachtzügen und auf Schlachtfeldern gibt WoW Addons keine Positionen.
- **Totem-Bilanz:** was deine Totems im letzten Kampf an Schaden und Heilung gebracht haben und was der Rückruf an Mana gespart hat.
- **Ausrüstung:** die besten Items für Stufe 60, vor Raids und mit Raids, für jeden Talentbaum aus simulierten Kämpfen, samt Herkunft. [Alle Listen als Seiten](https://github.com/Necrite82/GearPilot/blob/main/docs/bis/README.md).
- **Weg zu Tier 0,5 und Tier 1:** alle Quests in Reihenfolge mit Questgeber auf der Karte, benötigte Gegenstände mit deinem Bestand, Berufe, Fundorte und Goldkosten. Eine Materialliste zeigt, was noch fehlt.
- **Dual-Spec:** Jede Talentgruppe behält ihr eigenes Set.
- **Händler-Erinnerung:** Werden Ankh, Fischöl oder Fischschuppen knapp, erinnert dich ShamanPilot bei einem Händler, der sie verkauft.
- **Skillbar:** zeigt bei freien Talentpunkten das nächste empfohlene Talent. Der Reiter „Talente“ hat Builds für Leveln, Dungeons und Schlachtzug aus Forever-Guides. Alles nur Empfehlungen, gelernt wird in Blizzards Talentfenster.
- **Fischöl und Fischschuppen:** Zähler für Wasserwandeln und Wasseratmung, in den Einstellungen abschaltbar.
- **Trainer:** welche Ränge du jetzt lernen kannst und welche in den nächsten Stufen kommen. Die Kosten merkt sich ShamanPilot beim ersten Besuch beim Lehrer.

Im Kampf zeigt die Leiste die Totemzeiten über Blizzards eigene Abklinganzeige, weil die Werte dann geschützt sind. Änderungen an Sets und Knöpfen gelten erst nach dem Kampf.

## Sprachen

Deutsch, Englisch und Spanisch (Spanien und Lateinamerika). Jede Sprache liegt in einer eigenen Datei unter `ShamanPilot/Locales`.

## Befehle

- `/shamanpilot` oder `/spilot`: Fenster öffnen
- `/shamanpilot bar`: Leiste ein- oder ausblenden
- `/shamanpilot lock`: Leiste fixieren oder lösen
- `/shamanpilot tier`: Weg zu Tier 0,5 und Tier 1 öffnen

## Lizenz

GPL-3.0. Datenquellen und Lizenzen stehen in [DATA_SOURCES.md](DATA_SOURCES.md).
