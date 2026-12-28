# Datenmodell (Version 0.1.5)

Der verbindliche Spielzustand liegt **nur beim Gastgeber** in der Welt (`scripts/game/world.gd`).
Gäste halten eine Kopie, die ausschließlich aus Momentaufnahmen entsteht. Ausgelagerte Module (`*_sys`)
besitzen **keinen eigenen Spielzustand**; sie lesen und ändern `w.entities`, `w.players`, `w.nodes`.

## 1. `entities: Dictionary[int → Dictionary]` – Einheiten und Gebäude

| Feld | Typ | Bedeutung | Standard | Zuständig | Spielstand | Netz |
|---|---|---|---|---|---|---|
| id | int | Kennung, nie wiederverwendet (`next_entity_id`) | – | Welt | ja | ja |
| owner | int | Spielernummer | – | Welt, `player_remap` | ja | ja |
| type | String | Schlüssel in `GameData.units/buildings` | – | Welt | ja | ja |
| kind | String | `unit` / `building` | – | Welt | ja | ja |
| role | String | infantry, armor, siege, air, naval, citizen, … | aus Daten | Welt | ja | ja |
| pos | Vector3 | Position auf dem Boden (Flughöhe getrennt) | – | Bewegung, Flug, Seefahrt | ja | ja (×10 gerundet) |
| target / target_id | Vector3 / int | Bewegungsziel / Angriffs- oder Sammelziel | pos / 0 | Befehle, Kampf | ja | teilweise |
| state | String | idle, move, attack, gather, build, board, … | idle | alle Systeme | ja | ja |
| hp / max_hp | int | Lebenspunkte | aus Daten | Kampf | ja | ja |
| attack, range, vision, speed | int/float | Kampf- und Bewegungswerte (mit Volksboni) | aus Daten | Welt (`_apply_civ`) | ja | nein |
| build_progress | float 0–1 | Baufortschritt | 1.0 | Bau | ja | ja |
| queue / queue_time | Array / float | Produktionsaufträge (`unit`, `tech:<id>`, `epoch`) | [] | Wirtschaft | ja | Gebäude ja |
| air_state | String | hangar, takeoff, fly, attack, return, landing, … | – | Flug | ja | ja |
| home, fuel, air_time, heading, speed_now, turn_now | | Flugzustand | | Flug | ja | heading ja |
| cargo | Array[Dictionary] | Insassen (vollständige Einheitendaten) | [] | Seefahrt | ja | nur Anzahl |
| gather_node, carry, carry_type, gather_type | | Sammeln | 0/0.0/"" | Wirtschaft | ja | carry_type |
| path, waypoints, march | | Wegfindung und Marsch | | Bewegung | ja | nein |
| attack_cd, swing, engaged | | Angriffstakt | | Kampf | ja | swing |
| submerged | bool | U-Boot getaucht | false | Seefahrt | ja | ja |

Lebensdauer: Erzeugt über `_create_unit` / `_create_building` (setzt auch das Modell und die Bevölkerung),
entfernt über `_collect_dead` (Leiche/Wrack/Absturz/Untergang) oder beim Einsteigen (Eintrag wandert in
`cargo` des Transporters). Beim Gast über `_drop_synced_entity` (Momentaufnahme oder `_sync_removed`).

## 2. `players: Dictionary[int → Dictionary]`

| Feld | Bedeutung | Zuständig |
|---|---|---|
| name, civ, color, team | Lobby-Angaben | Net, `teams.gd` |
| food, wood, gold, stone, iron | Rohstoffe | Wirtschaft |
| epoch, techs, research, effects | Zeitalter, erforschte Techniken, Boni | Wirtschaft |
| pop, pop_cap | Bevölkerung | Welt (`_recalc_player`) |
| ai, difficulty | Computergegner (auch nach Übernahme) | Welt, `takeover.gd` |
| out, out_at | ausgeschieden | `game_end.gd` |
| dropped | Verbindung verloren | `takeover.gd` |

Spielstand: vollständig. Netz: `_sync_player` (Rohstoffe, Zeitalter, Techs, Bevölkerung, Team, out).

## 3. Weitere Zustände

| Variable | Inhalt | Spielstand |
|---|---|---|
| `nodes` / `removed_nodes` | Rohstoffknoten (Bäume, Gold, Tiere …) | ja |
| `pending_hits` | fliegende Geschosse/Bomben | ja |
| `ai_state` | Gedächtnis der Computergegner | ja |
| `fog.explored` | erkundete Felder | ja |
| `control_groups`, `seen_buildings`, Kamera | lokale Bedienung | ja |
| `entity_visuals` | Darstellung je Objekt (Wurzelknoten, Modell, letzte Position) | nein (wird neu aufgebaut) |
| `config` | Partieeinstellungen (Karte, Seed, Größe, Abbruchregel …) | ja |

## 4. Spielstandformat

`save_game.gd`, `VERSION = 2`, ältestes ladbares `OLDEST = 1`, Pflichtfelder `REQUIRED`.
Neue Felder: in `collect()` aufnehmen, in `apply()` mit Standardwert lesen (`data.get(feld, standard)`),
damit ältere Stände ladbar bleiben. Bei inkompatibler Änderung `VERSION` erhöhen und in `read_checked()`
umwandeln oder kontrolliert ablehnen. Prüfung: `python3 tests/run.py speicher`.

## 5. Regeln

- Kein Modul hält eine zweite Kopie von `entities`/`players`. Zwischenspeicher (Suchraster `seek_grid`,
  Posen-Zwischenspeicher) werden in jedem Schritt neu aufgebaut oder sind reine Darstellung.
- Spielzustand ändern nur beim Gastgeber (`Net.is_host`); Gäste schicken Befehle als RPC.
