# Objektlebensdauer (Version 0.1.5)

## Spielobjekte

| Schritt | Wo | Was passiert |
|---|---|---|
| Entstehen | `_create_unit`, `_create_building`, `build_sys._create_node` | Eintrag in `entities[id]` (bzw. `nodes`), `next_id` steigt, Darstellung in `entity_visuals[id]` |
| Leben | `_simulate` | Felder werden nur im Wörterbuch geändert; Darstellung folgt in `view_sys._animate_visuals` |
| Sterben | `hp <= 0` → Liste `dead` → `_collect_dead` | Eintrag gelöscht, Wege freigegeben, Ton/Effekt, Leiche (`effect_sys._leave_corpse`) oder `queue_free` der Darstellung, Auswahl/Gruppen bereinigt |
| Gast | `snap_sys._drop_synced_entity` | bei `_sync_removed` sofort, sonst nach vollständiger Generation |

Regel: **Kein Code hält Knoten über ein Bild hinaus**, ohne vor Benutzung `is_instance_valid` zu prüfen
(Leichen, Rauch, Wracks entfernen sich selbst per Timer bzw. `Tween`).

## Welt

- Neue Partie / Laden: `main.gd` gibt die alte Welt mit `queue_free()` frei, baut eine neue.
  Test `speicher`: alte Welt ist im nächsten Bild ungültig, Knotenzahl bleibt nach 10 Ladezyklen stabil,
  0 verwaiste Knoten.
- Wichtig für Tests und Lambdas: **keine Welt in Lambdas einfangen**, die nach einem Ladevorgang weiterlaufen
  (Godot meldet dann „Lambda capture at index 0 was freed“). Stattdessen `get_instance_id()` vergleichen.

## Beenden (`quit_guard.gd`)

1. Fensterkreuz / Cmd+Q / Alt+F4 / Menüknopf → Sicherheitsabfrage (Abbrechen hat den Fokus).
2. `shutdown()`: Netz zurücksetzen (`Net._reset()`), aktuelle Szene `queue_free`, auf `tree_exited` und ein
   weiteres Bild warten, dann Musik/Umgebung stoppen und Klänge freigeben, dann `get_tree().quit()`.
3. Ziel: keine „ObjectDB leaked“ / „resources still in use“ beim regulären Beenden. Im Headless-Testbetrieb
   meldet Godot beim **erzwungenen** Testende (Prozess beendet ohne `shutdown`) diese Warnung weiterhin; das ist
   kein Fehler des Spiels, `report()` wertet diese Zeile nicht als Fehlschlag.

## Netz

- Ein getrennter Gast wird aus `world_clients` entfernt, bevor die Welt Nachrichten an ihn schickt
  (`_on_player_dropped`).
- Nach Wiedereinstieg hat der Gast eine neue Netznummer; die Zuordnung in `Net.aliases` bleibt seit 0.1.5
  auch über das Laden eines Spielstands erhalten.
