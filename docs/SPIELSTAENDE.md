# Spielstände (Version 0.1.5)

Datei: `user://saves/<Datum_Uhrzeit>.vsave` (Godot `store_var`, binär, ein Wörterbuch).
Modul: `scripts/game/save_game.gd`.

## Inhalt

| Schlüssel | Inhalt |
|---|---|
| `version` | Formatversion, aktuell **2** (`VERSION`); älteste lesbare **1** (`OLDEST`) |
| `name` | Titel des Spielstands |
| `config` | Partieeinstellungen inkl. `seed`, Karte, `peers` (Platz → Name, Volk, Farbe, Team, `uid`, `ai`) |
| `players` | Spielerwerte (Rohstoffe, Epoche, Forschung, Team, `out`) |
| `entities`, `next_entity_id` | alle Einheiten/Gebäude mit allen Feldern (siehe `DATENMODELL.md`) |
| `nodes`, `removed_nodes`, `next_node_id` | Rohstoffe |
| `ai_state` | Gedächtnis der Computergegner |
| `local_id`, `match_time`, `pending_hits` | Spielernummer am speichernden Rechner, Spielzeit, fliegende Geschosse |

Pflichtfelder: `REQUIRED` (fehlt eines, wird der Stand mit verständlicher Meldung abgelehnt).

## Prüfungen beim Laden (`read_checked`)

leer/kurz → „leer oder beschädigt“; kein Wörterbuch → „beschädigt“; neuere Version → „aus einer neueren
Spielversion“; zu alt; Pflichtfeld fehlt; falsche Typen. Danach `migrate()` ergänzt fehlende Felder
**nur im Speicher** – die Datei wird nicht ungefragt umgeschrieben.

## Mehrspieler

Nur der Gastgeber lädt. Alte Spielernummern werden den anwesenden Menschen zugeordnet
(`auto_assign` nach `uid`/Name, Dialog `load_assign_dialog.gd`, `check_assignment`, `remap`).

## Integrität (Test `speicher`)

Objekt-für-Objekt-Vergleich nach dem Laden: keine fehlenden/zusätzlichen Objekte, alle Felder gleich
(Position mit 0,6 Toleranz), Spielerwerte gleich, `next_id` erhalten, Transportinsassen und geparkte
Flugzeuge erhalten, 10 Zyklen ohne Knotenwachstum, beschädigte Datei (erste 400 Byte) abgelehnt.

## Sicheres Schreiben (seit 0.1.5)

`write()` schreibt zuerst `<name>.vsave.tmp`, liest diese Datei mit `read_checked` zur Prüfung, löscht erst dann
einen vorhandenen Stand und benennt die Zwischendatei um. Schlägt etwas fehl, bleibt der alte Stand erhalten
und die Zwischendatei wird entfernt. `.tmp`-Dateien erscheinen nicht in der Liste.
