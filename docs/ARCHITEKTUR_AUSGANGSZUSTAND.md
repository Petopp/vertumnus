# Architektur – Ausgangszustand vor Version 0.1.5

Stand: 21.12.2026, vor jeder Änderung für 0.1.5 (Sicherung: `_backup_2026-11-27/version_0_1_5/00_ausgangszustand/`).
Zahlen aus einer automatischen Auszählung aller 42 GDScript-Dateien (19 849 Zeilen).

## 1. Aufbau des Projekts

| Bereich | Dateien | Zeilen | Aufgabe |
|---|---|---:|---|
| Start | `scripts/main.gd` | 140 | Szenenwechsel Menü ↔ Lobby ↔ Ladebildschirm ↔ Welt, Testparameter |
| Autoloads | `game_data.gd`, `loc.gd`, `settings.gd`, `audio_manager.gd`, `network_manager.gd` (Net), `quit_guard.gd` | 2 085 | Spieldaten, Sprache, Einstellungen, Ton, Netz/Partieeinstellungen, Beenden |
| Welt | `scripts/game/world.gd` | **9 677** | fast die gesamte Spiellogik, siehe Abschnitt 2 |
| Spielregeln (ausgelagert) | `combat_rules.gd`, `teams.gd`, `civ_bonus.gd`, `game_end.gd`, `takeover.gd`, `player_remap.gd`, `start_layout.gd`, `map_shape.gd` | 989 | reine Regeln/Berechnungen, gut getestet |
| KI | `ai_player.gd` | 1 053 | Computergegner, liest/schreibt Weltzustand über `world._…` |
| Spielstände | `save_game.gd` | 380 | Format Version 2, Sammeln/Schreiben/Anwenden |
| Darstellung | `model_visual.gd`, `unit_visual.gd`, `building_visual.gd`, `explosion_effect.gd`, `fog_of_war.gd`, `terrain_pads.gd`, `building_plate.gd`, `nature_assets.gd`, `navigation.gd` | 2 523 | Modelle, Animation, Effekte, Nebel, Wegfindung |
| Netz | `network_manager.gd`, `sync_check.gd` | 1 254 | ENet, Lobby, Befehle, Wiedereinstieg; Diagnose |
| Oberfläche | 14 Dateien in `scripts/ui/` | 3 284 | Lobby, Menüs, Minikarte, Ladebildschirm, Galerie |

```mermaid
graph TD
  main[main.gd] --> lobby[ui/lobby.gd]
  main --> world[game/world.gd]
  main --> loading[ui/loading_screen.gd]
  Net[Autoload Net<br/>network_manager.gd] --> world
  world --> ai[ai_player.gd]
  world --> save[save_game.gd]
  world --> rules[combat_rules / teams / civ_bonus / game_end / takeover]
  world --> visuals[model_visual / unit_visual / building_visual / explosion_effect]
  world --> fog[fog_of_war.gd]
  world --> nav[navigation.gd]
  world --> ui[HUD im world.gd + ui/*]
  ai -->|ruft world._… direkt| world
  save -->|liest/schreibt world.entities| world
  Net -->|RPCs, Spieler| world
```

## 2. Verantwortlichkeiten in `world.gd` (440 Funktionen, 38 RPCs)

| Zeilen (ca.) | Bereich |
|---|---|
| 1–250 | Konstanten, Zustandsvariablen (`entities`, `players`, `nodes`, `entity_visuals`, …) |
| 250–1 520 | Weltaufbau: Gelände, Wasser, Kamera, HUD, Rohstoffe, Wälder, Szenarien, Startaufstellung |
| 1 517–1 825 | Hauptschleife `_process`, Kamera |
| 1 825–2 600 | Eingabe: Auswahl, Gruppen, Kontextbefehle, `_order_*` und deren RPCs |
| 2 600–2 890 | Bewegungsaufträge, Marsch/Formation, Sammeln, Angriff |
| 2 890–3 900 | Barrieren, Tore, Mauern, Platzierung, Ausbau, Bauaufträge |
| 3 357–3 520 | Spielende, Speichern aus dem Menü, Pausenmenü |
| 4 050–4 500 | Erzeugung von Einheiten/Gebäuden und ihren Modellen |
| 4 490–4 600 | Suchraster, `_simulate` (Simulationsschritt) |
| 4 576–5 300 | Flugzeuge, Flughäfen, Landung, Sammelpunkte (`_simulate_plane` 289 Zeilen) |
| 5 300–5 530 | Einheiten-, Gebäude-, Warteschlangen-, Spielersimulation |
| 5 530–5 900 | Angriffszustand, Bomben, Geschosse |
| 5 900–6 560 | Fischerei, Transport, Schiffe, U-Boote |
| 6 565–7 010 | Freund/Feind, Schaden, Treffer, Wracks, Leichen, Tod |
| 7 006–7 340 | Bewegung, Blockaden, Platz machen, Tiere |
| 7 342–7 890 | Sammeln, Wirtschaft, Produktion, Forschung, Zeitalter |
| 7 887–8 300 | Netz: Vollzustand, Momentaufnahmen, Entfernen, Spielerwerte |
| 8 296–8 480 | Sichtbarkeit, Animationen |
| 8 477–9 360 | HUD und Befehlsleiste |
| 9 358–9 677 | Netzpause, Meldungen, Effekte, Atomschlag, Hilfsfunktionen |

## 3. Ablauf

**Spielstart:** Lobby (`Net.start_*`) → `main.gd` lädt Ladebildschirm und `world.tscn` → `world.setup()`
baut in Stufen (mit `await _progress`) Gelände, Kamera, HUD, Nebel, Rohstoffe, Landschaft, Wälder, Fische →
Startaufstellung → `set_process(true)`, `setup_done = true`.

**Simulationsschritt (nur Gastgeber/Einzelspieler):** `_process` → `_simulate(delta)`: Suchraster,
Einheiten (bei Massen gestaffelt `crowd_stride`), Gebäude, Treffer, Platz machen, Tiere, Spieler, KI, Tote.
Danach alle 0,1 s (ab 300 Objekten 0,2 s) Momentaufnahme an die Gäste.

**Gast:** keine Simulation; `_interpolate_visuals`, Momentaufnahmen in Teilen (`_sync_state`),
Entfernen gesichert über `_sync_removed`, Spielerwerte `_sync_player`.

**Darstellung (alle):** Nebel alle `FOG_INTERVAL`, `_animate_visuals`, HUD-Aktualisierung, Minikarte.

**Szenenwechsel/Beenden:** `main.gd` ersetzt die Welt; Beenden über `QuitGuard.shutdown()`.

## 4. Netzwerk

Gastgeber-autoritativ (ENet, Port 27100). Befehle als zuverlässige `any_peer`-RPCs, geprüft über
`Net.pid_of(sender)` und Besitzerprüfung in der jeweiligen `_apply_*`/`_train`/… Funktion (Test `phase2`).
Zustand: unzuverlässige Momentaufnahmen in ~1 000-Byte-Teilen, Vollzustand zuverlässig beim (Wieder-)Einstieg.

## 5. Datenmodell (Kurzfassung, ausführlich in `DATENMODELL.md`)

- `entities: Dictionary[int → Dictionary]` – Einheiten und Gebäude (Felder u. a. id, owner, type, kind, role, pos,
  target, target_id, state, hp/max_hp, attack, range, vision, pop, build_progress, queue, air_state …).
- `players: Dictionary[int → Dictionary]` – Rohstoffe, Zeitalter, Techs, Team, KI-Kennzeichen, Bevölkerung.
- `nodes` – Rohstoffknoten; `entity_visuals` – Darstellung je Objekt (Wurzelknoten, Modell, letzte Position).
- Spielstand: `save_game.gd` Version 2 (Spieler, Objekte, Knoten, Karte, Spielzeit).

## 6. Bekannte technische Risiken

1. `world.gd` vereint Simulation, Darstellung, Eingabe, HUD und Netz; KI, Spielstand und Tests greifen direkt
   auf über 100 interne `_…`-Funktionen zu. Jede Umbenennung bricht diese Aufrufer.
2. 38 RPCs hängen am Knotenpfad der Welt: RPC-Funktionen müssen in `world.gd` bleiben.
3. 46 Lambdas, 11 `await`: Gefahr veralteter Weltverweise nach Szenenwechsel.
4. **Leistung:** Bei ~270 sichtbaren Einheiten nur 8–13 fps. Messung (`tests/run.py profil`):
   Skriptzeit nur 2–7 ms, mit abgeschalteter Welt-Hauptschleife 60 fps. Ursache: unter 450 Objekten wird jede
   Figur mit Formschlüssel-Animation (222 Netze) in jedem Bild voll durch die Engine animiert; der vorhandene
   Posen-Zwischenspeicher springt erst ab `crowd_stride > 1` (über 450 Objekte) an.

## 7. Vorgeschlagene Reihenfolge der Modularisierung

1. Reine Hilfsfunktionen und Regeln (bereits teilweise ausgelagert: `combat_rules`, `teams`, …).
2. Effekte und Atomschlag (wenig Abhängigkeiten).
3. Flugzeuge (großer, zusammenhängender Block, gut testbar mit `air`, `flug`).
4. Seefahrt, Transporte, Fischerei.
5. Wirtschaft, Produktion, Forschung.
6. HUD/Befehlsleiste (rein lokal, kein Netz).
7. Netz-Momentaufnahmen (RPC-Rümpfe bleiben in `world.gd`, Logik wandert).

Grundsatz: Ausgelagerte Module sind `RefCounted`-Klassen mit Verweis auf die Welt (`w`). Funktionen, die
von außen (KI, Spielstand, Tests) als `world._name` aufgerufen werden, behalten in `world.gd` einen
einzeiligen Übergang, damit nichts bricht.
