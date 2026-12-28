# Modulübersicht (Version 0.1.5)

`world.gd` (`class_name GameWorld`, 4 723 Zeilen statt 9 679) hält den **gesamten Spielzustand**
(`entities`, `players`, `nodes`, Sichtbarkeit, Auswahl) und die Ablaufsteuerung (`_ready`, `_process`,
`_simulate`, Eingabe, Befehle, **alle RPCs**). Die Fachlogik liegt in zehn Modulen. Jedes Modul ist
`extends RefCounted`, hält nur `var w: GameWorld` und **keinen eigenen Spielzustand**.

| Modul | Variable in world.gd | Zeilen | Aufgabe | Wichtige Funktionen | nutzt Module |
|---|---|---:|---|---|---|
| `scripts/game/aviation/flight_system.gd` | `flight_sys` | 636 | Flugzeuge: Start, Landung, Hangar, Flugbahn, Sammelpunkte | `_simulate_plane`, `_launch`, `_land_planes`, `_park_plane`, `_set_air_rally` | combat, effect, naval, view |
| `scripts/game/effects/effect_system.gd` | `effect_sys` | 320 | Explosionen, Kamerawackeln, Atomschlag, Wracks, Kielwasser | `_spawn_effect`, `_nuclear_strike`, `_leave_corpse`, `_sink_ship` | combat, economy, view |
| `scripts/game/combat/combat_system.gd` | `combat_sys` | 585 | Ziele finden, Schaden, Flächenschaden, Geschosse, Vergeltung | `_resolve_hits`, `_apply_hit`, `_damage`, `_find_enemy`, `_auto_attack` | effect, move, view |
| `scripts/game/naval/naval_system.gd` | `naval_sys` | 499 | Schiffe, Fischerei, Ein-/Ausladen, U-Boot tauchen | `_move_ship`, `_apply_board`, `_unload`, `_simulate_fishing`, `_toggle_dive` | combat, economy, move |
| `scripts/game/economy/economy_system.gd` | `economy_sys` | 446 | Sammeln, Abliefern, Kosten, Ausbildung, Forschung, Epochen | `_gather_resource`, `_train`, `_process_queue`, `_advance_epoch`, `_recalc_player` | combat, effect, flight, hud, move |
| `scripts/game/hud/hud_system.gd` | `hud_sys` | 819 | Befehlsleiste, Auswahlinfo, Lebensbalken, Gruppenleiste | `_rebuild_commands`, `_refresh_hud`, `_update_health_bars`, `_update_selection_rings` | build, economy, flight |
| `scripts/net/snapshot_system.gd` | `snap_sys` | 262 | Zustand senden (Gastgeber) und übernehmen (Gast), Interpolation | `_broadcast_snapshot`, `_apply_snapshot_part`, `_finish_snapshot`, `_drop_synced_entity` | effect, hud |
| `scripts/game/movement/movement_system.gd` | `move_sys` | 417 | Laufen, Blockaden, Abstand halten, Formation, Tiere | `_move_entity`, `_separate_units`, `_formation_slots`, `_start_path` | naval |
| `scripts/game/view/visibility_system.gd` | `view_sys` | 208 | Nebel, Sichtbarkeit, Animationen nach Kameranähe | `_animate_visuals`, `_update_entity_visibility`, `_cull_animations` | effect |
| `scripts/game/setup/world_builder.gd` | `build_sys` | 1 091 | Gelände, Wasser, Kamera, HUD-Aufbau, Wälder, Rohstoffe, Szenarien | `_build_terrain`, `_build_forests`, `_build_scenery`, `_create_node`, `_spawn_initial` | economy, flight, hud, naval, view |
| `scripts/diagnostics/diagnose.gd` | `diag` (nur wenn an) | 116 | Diagnoseanzeige F9, Protokoll | `measure`, `report_text`, `log_event` | – |

## Schon vorher eigene Dateien

`ai_player.gd` (Computergegner), `save_game.gd`, `takeover.gd` (KI-Übernahme), `teams.gd`, `game_end.gd`,
`navigation.gd`, `fog_of_war.gd`, `model_visual.gd`/`unit_visual.gd`/`building_visual.gd`, `game_data.gd`,
`combat_rules.gd`, `civ_bonus.gd`, `player_remap.gd`, `start_layout.gd`, `map_shape.gd`,
`scripts/net/network_manager.gd` (Autoload `Net`), `scripts/net/relay_client.gd` (Vermittler für Internetpartien), `scripts/net/relay_tunnel.gd` (Weiterleiter der verschlüsselten Pakete, direkte Verbindung), `scripts/net/sync_check.gd`, `scripts/ui/*`, `scripts/audio/*`.

## Übergangsfunktionen

Von außen (KI, Spielstand, Tests, andere Skripte) gerufene Funktionen behalten in `world.gd` eine einzeilige
Weiterleitung, z. B. `func _train(...): return economy_sys._train(...)`. So brauchten `ai_player.gd`,
`save_game.gd` und die Tests keine Änderung. Neue Aufrufe bitte direkt über das Modul schreiben.

## Warum die RPCs in world.gd bleiben

Godot bindet RPCs an Knotenpfad und Skript. Ein RefCounted-Modul hat keinen Pfad. Jede RPC-Funktion in
`world.gd` prüft Absender/Rolle und ruft dann das Modul.
