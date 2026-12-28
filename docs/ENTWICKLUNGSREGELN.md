# Entwicklungsregeln (Version 0.1.5)

Kurz und verbindlich. Projektregeln des Nutzers stehen in `CLAUDE.md` und gelten immer zuerst
(kein Git, Sicherung vor Änderungen, keine Sprachsynthese zur Laufzeit, nichts herunterladen ohne Rückfrage, nichts veröffentlichen).

## Wo steht was?

| Frage | Antwort |
|---|---|
| Neue Einheit definieren | Werte in `data/` (über `GameData.units`), Modell in `assets/`, Zuordnung in `model_visual.gd`/`unit_visual.gd`. Keine Codeänderung für reine Werte. |
| Bewegung einer Einheit | `scripts/game/movement/movement_system.gd` (`_move_entity`, Marsch, Platz machen); Wegfindung `navigation.gd` |
| Schaden | `scripts/game/combat/combat_system.gd` (`_damage`, `_apply_hit`, `_apply_splash_damage`); Grundregeln (Rüstung, Reichweite, Ziele) in `combat_rules.gd` |
| Neue Waffe | Geschossart in `combat_system.gd` (`_resolve_hits` → `weapon`, Darstellung `_spawn_projectile`), Werte in den Einheitendaten |
| Flugzeuge | `scripts/game/aviation/flight_system.gd` (Start, Flug, Kurven, Landung, Sammelpunkte) |
| Schiffe, Transport, Fischerei, U-Boote | `scripts/game/naval/naval_system.gd` |
| Wirtschaft, Produktion, Forschung, Zeitalter | `scripts/game/economy/economy_system.gd` |
| KI-Entscheidungen | `scripts/game/ai_player.gd` (eine Instanz je Computergegner), Übernahme `takeover.gd` |
| Effekte, Explosionen, Atomschlag, Wracks | `scripts/game/effects/effect_system.gd`, Darstellung `explosion_effect.gd` |
| HUD, Befehlsleiste, Anzeigen | `scripts/game/hud/hud_system.gd` |
| Sichtbarkeit, Animationen | `scripts/game/view/visibility_system.gd`, Nebel `fog_of_war.gd` |
| Weltaufbau (Gelände, Wälder, Startaufstellung) | `scripts/game/setup/world_builder.gd` |
| Netz: Momentaufnahmen | `scripts/net/snapshot_system.gd`; RPC-Rümpfe in `world.gd`; Verbindungen `network_manager.gd` |
| Spielstand | `scripts/game/save_game.gd` (siehe `DATENMODELL.md`, Abschnitt 4) |
| Diagnose | `scripts/diagnostics/diagnose.gd` (F9 oder `--diagnose`) |

## Wie ein Modul aufgebaut ist

```gdscript
extends RefCounted
var w: GameWorld            # die Welt; Zustand nur dort
func _init(world: GameWorld) -> void:
	w = world
```

- Zugriff auf Weltzustand und andere Systeme über `w.` (`w.entities`, `w.combat_sys._damage(...)`).
- **RPC-Funktionen bleiben in `world.gd`** (Godot ordnet RPCs dem Knotenpfad zu).
- Funktionen, die KI, Spielstand oder Tests als `world._name` aufrufen, haben in `world.gd` einen
  einzeiligen Übergang. Neue Aufrufer sollen direkt das Modul nutzen.
- Weitere Auslagerungen mit `tools/auslagern.py` (siehe Kopf der Datei); danach immer `skripte` prüfen.

## Neue Spieloption synchronisieren

1. In der Lobby setzen (`network_manager.gd`, Teil von `config`).
2. `config` geht mit `_start_game` an alle; im Spiel aus `w.config` lesen.
3. Wirkt sie auf den Spielzustand: nur der Gastgeber rechnet; Gäste sehen das Ergebnis über Momentaufnahmen.

## Neue Spielstandfelder

In `SaveGame.collect()` aufnehmen, in `apply()` mit Standardwert lesen. Danach `python3 tests/run.py speicher`.

## Fehler reproduzieren

1. Eigener Testfall in `tests/t_<name>.gd` (Muster: `t_phase2.gd` für Einzelspieler, `t_mp.gd` für mehrere Fenster).
2. In `SINGLE` in `tests/run.py` eintragen; `python3 tests/run.py <name>`.
3. Protokolle unter `tests/_work/ergebnisse/`. Ein Test gilt als fehlgeschlagen bei „T FEHLER“,
   „SCRIPT ERROR“, fehlender Abschlussmeldung oder Zeitüberschreitung.

## Sicherungen

Vor Änderungen: `_backup_2026-11-27/<thema>/` (für 0.1.5: `version_0_1_5/<schritt>/`), mit Prüfsummen
(`shasum -a 256`). Wiederherstellen: Dateien zurückkopieren.

## Neue Version bauen

1. `python3 tests/run.py alles` muss bestehen.
2. `python3 -B tools/paket_bauen.py <neu> <alt>` (z. B. `0_4 0_3`), dann `LIESMICH.txt` schreiben. Aufbau: Ordner `Vertumnus_<version>/`: `spiel/` (project.godot, assets, data, locale, scripts,
   scenes, .godot ohne editor/shader_cache), `godot/windows`, `godot/mac`, Start-/Installierdateien, `LIESMICH.txt`.
3. Kopie kurz starten: `godot --headless --path Vertumnus_<version>/spiel --quit-after 600`.
4. Ältere Versionsordner nie verändern.
