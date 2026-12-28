# Architektur (Stand 27.12.2026)

Ausgangszustand vor 0.1.5: `ARCHITEKTUR_AUSGANGSZUSTAND.md`. Module im Einzelnen: `MODULUEBERSICHT.md`,
Abhängigkeiten: `ABHAENGIGKEITEN.md`.

## Schichten

| Schicht | Dateien | Aufgabe |
|---|---|---|
| Start und Menüs | `scripts/main.gd`, `scripts/ui/*`, `scripts/settings.gd`, `scripts/quit_guard.gd` | Hauptmenü, Lobby, Laden, Einstellungen, Beenden |
| Netz | `scripts/net/network_manager.gd` (Autoload `Net`), `snapshot_system.gd`, `sync_check.gd` | Verbindung, Lobby, Befehle, Zustandsabgleich |
| Spielwelt (Zustand + Ablauf) | `scripts/game/world.gd` (`GameWorld`) | `entities`, `players`, `nodes`; `_process`, `_simulate`, Eingabe, RPCs |
| Fachmodule | `scripts/game/<bereich>/*_system.gd`, `setup/world_builder.gd` | Logik ohne eigenen Zustand |
| Regeln und Daten | `game_data.gd`, `combat_rules.gd`, `civ_bonus.gd`, `teams.gd`, `data/` | eigene Werte |
| Computergegner | `ai_player.gd`, `takeover.gd` | KI je Spieler, Übernahme bei Abbruch |
| Darstellung | `model_visual.gd`, `unit_visual.gd`, `building_visual.gd`, `fog_of_war.gd`, `explosion_effect.gd` | Modelle, Animation, Nebel |
| Ton | `scripts/audio/audio_manager.gd` | Musik, Klänge (`data/sounds.json`) und lokale Einheitensprachclips nach Spielsprache und Rolle |
| Spielstände | `save_game.gd`, `player_remap.gd` | Schreiben, Prüfen, Laden, Zuordnung |
| Diagnose | `scripts/diagnostics/diagnose.gd` | F9-Anzeige, Protokoll |

## Grundsätze

1. Ein Zustand, ein Ort: nur `world.gd` hält Spielzustand.
2. Gastgeber-Autorität: nur der Gastgeber verändert Zustand; Gäste senden Befehle.
3. RPCs nur in `world.gd` und `network_manager.gd`.
4. Module über `w.<modul>_sys` ansprechen; von außen gerufene Funktionen haben Übergänge in `world.gd`.
5. Keine Szenenbaumzugriffe aus Hintergrundthreads.
