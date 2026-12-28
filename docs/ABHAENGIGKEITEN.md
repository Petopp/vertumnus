# Abhängigkeiten (Version 0.1.5)

```mermaid
graph TD
  Main[main.gd] --> World[world.gd GameWorld]
  Net[Net = network_manager.gd] <--> World
  World --> AI[ai_player.gd]
  World --> Save[save_game.gd]
  World --> Take[takeover.gd]
  World --> Flight[flight_sys]
  World --> Effect[effect_sys]
  World --> Combat[combat_sys]
  World --> Naval[naval_sys]
  World --> Economy[economy_sys]
  World --> Hud[hud_sys]
  World --> Snap[snap_sys]
  World --> Move[move_sys]
  World --> View[view_sys]
  World --> Build[build_sys]
  World -.F9.-> Diag[diagnose.gd]
  Flight --> Combat & Effect & Naval & View
  Effect --> Combat & Economy & View
  Combat --> Effect & Move & View
  Naval --> Combat & Economy & Move
  Economy --> Combat & Effect & Flight & Hud & Move
  Hud --> Build & Economy & Flight
  Snap --> Effect & Hud
  Move --> Naval
  View --> Effect
  Build --> Economy & Flight & Hud & Naval & View
```

## Regeln

- Module rufen einander **immer über die Welt** (`w.combat_sys._damage(...)`), nie über eigene Verweise.
  Dadurch gibt es keine Ladezyklen zwischen Modulen; nur `world.gd` lädt Module (`preload(...).new(self)`).
- Gegenseitige Aufrufe (z. B. combat ↔ effect) sind erlaubt, weil kein Modul Zustand hält.
- `ai_player.gd` und `save_game.gd` sprechen nur mit der Welt (über Übergangsfunktionen).
- Nur `world.gd` und `network_manager.gd` senden RPCs.
- Typprüfung: Module deklarieren `var w: GameWorld`. Nach Änderung von `class_name` muss der
  Klassenspeicher neu erzeugt werden (`Godot --headless --path . --import`), sonst meldet der Parser
  „Could not resolve external class member“.

## Kritische Kopplungen

| Kopplung | Risiko |
|---|---|
| `economy_sys` → `hud_sys` | Spiellogik ruft Anzeige (Aktualisierung nach Kauf). Bei headless harmlos, sollte in 0.2 über ein Signal laufen. |
| `build_sys` baut HUD und Kamera | Aufbau und Anzeige vermischt; erst nach weiterer Trennung von `hud_sys` sinnvoll lösbar. |
| `entities`-Wörterbuch | Alle Module lesen/schreiben dieselben Felder (siehe `DATENMODELL.md`). Feldnamen nicht umbenennen. |
