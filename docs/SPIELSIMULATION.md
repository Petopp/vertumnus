# Spielsimulation (Version 0.1.5)

Nur der Gastgeber (bzw. Einzelspieler) simuliert. Ablauf je Bild in `world.gd _process`:

1. Kamera, Bauvorschau.
2. Gastgeber: KI-Übernahme-Countdown (`takeover.process`, steht bei Pause still), dann `_simulate(delta)`
   wenn nicht pausiert; Zustand senden alle 0,1 s (ab 300 Objekten 0,2 s) → `snap_sys._broadcast_snapshot`.
3. Gast: `snap_sys._interpolate_visuals`.
4. Sichtbarkeit (`view_sys`), Auswahlringe, Lebensbalken (gestaffelt), Befehlsleiste, Animationen
   (`view_sys._animate_visuals`), HUD alle 0,2 s.

## `_simulate(delta)`

| Teil | Zuständig | Hinweis |
|---|---|---|
| Einheiten | `_simulate_unit` → Zustände `idle/move/attack/gather/build/repair/patrol/board…` | bei vielen Objekten gestaffelt (`crowd_stride`, längerer Zeitschritt) |
| Flugzeuge | `flight_sys._simulate_plane` | |
| Gebäude | `_simulate_building` → `economy_sys._process_queue`, Türme schießen | |
| Treffer | `combat_sys._resolve_hits` | Geschosse mit Flugzeit, Flächenschaden |
| Abstand | `move_sys._separate_units` | nicht jedes Bild bei Gedränge |
| Tiere | `move_sys._wander_animals` | |
| Spieler | `_simulate_player`, KI `_simulate_ai` → `ai_player.gd` | |
| Tote | `_collect_dead` | |

## Gedränge-Stufen

- `crowd_stride` (1, 2, 4 …) nach Objektzahl: Simulation, Ringe, Balken werden auf mehrere Bilder verteilt.
- `anim_slices` (seit 0.1.5 unabhängig von `crowd_stride`): Anzahl nah animierter Figuren / `ANIM_BUDGET` (45).
  Ab 3 Scheiben spielen Figuren eine zwischengespeicherte Pose statt jedes Bild die volle Formschlüssel-Animation.

## Zufall und Gleichlauf

Gäste simulieren nicht, daher ist kein deterministischer Zufall nötig. Die Karte entsteht auf allen Rechnern
aus demselben Seed (`config.seed`).
