# Teststrategie (Stand 27.12.2026)

Alle Tests über `python3 tests/run.py <name> …` aus dem Projektordner. Jeder Test arbeitet in einer
eigenen Kopie unter `tests/_work/<platz>/` und schreibt sein Protokoll nach `tests/_work/ergebnisse/`.
**Nie zwei Läufe gleichzeitig** (gleiche Arbeitskopien, Port 27100). Frühere Ergebnisse vor großen Läufen
nach `tests/_ergebnisse_archiv/<name>/` kopieren.

## Bewertung durch `report()`

Ein Lauf ist fehlgeschlagen bei: Zeile `T FEHLER`, `SCRIPT ERROR`, Zeitüberschreitung (`T FEHLER Zeitgrenze`),
fehlender Abschlussmeldung (`T Fehler gesamt` bzw. fallabhängig), Godot-Fehlermeldungen außer den
bekannten harmlosen Meldungen des Headless-Renderers (`mesh_get_surface_count`, `Parameter "m" is null`).

## Gruppen

| Befehl | Inhalt | Dauer |
|---|---|---|
| `skripte` | alle Skripte unter `scripts/` und `tests/t_*.gd` laden (Kompilierfehler) | 1 min |
| `rpc` | alle RPC-Aufrufe passen zu Deklarationen | Sekunden |
| `alles` | skripte, rpc, air, phase15, phase2, neu, todo, dock, play, save, crowd, react, gruppen, teams, heli, island, game, stress | ~2 h |
| `speicher` | Speichern/Laden Objekt für Objekt, 10 Zyklen, beschädigter Stand | 5 min |
| `phase2` | Gastgeber-Autorität (fremde Befehle, doppelte Aufträge) | 1 min |
| `mp <fälle>` | sichtbare Mehrfenster-Tests (`standard`, `teams6`, `ueber60`, `ueber15`, `pause`, `last250` …) | je 2–6 min |
| `mp_sync [N1..N10]` | Zustandsvergleich Gastgeber/Gast über Netzvermittler mit Verzögerung/Verlust | je 2 min |
| `vermittler` | Vermittler für Internetpartien allein: Räume, Ausweise, Grenzen, Ablauf | Sekunden |
| `krypto` | Verschlüsselung der Internetpartien: falsche und abgelaufene Zertifikate, Mitschnitt ohne Klartext, Weiterleiter | halbe Minute |
| `internet D0 D1` | Direkte Verbindung am langsamen Vermittler vorbei, `D1` mit Störung mitten in der Partie | je 1 bis 2 min |
| `internet VPS VPSR` | Partie mit dem echten Vermittler im Internet, direkt oder erzwungen über ihn, nur auf Wunsch | 1 bis 2 min |
| `internet [menue I0..I3]` | Internetpartie per Code über lokalen Vermittler: Bedienung über das Menü mit Wiedereinstieg, Gefechte mit Störungen und Datenmenge | je 1 bis 2 min |
| `profil` | Zeitmessung der Teilschritte im Fenster, Engine-Werte, Schaltversuche | 3 min |
| `flug` | Flugbewegungen, Luftkampf, Bomben im Fenster mit Bewegungsauswertung | 10 min |
| `beenden` | reguläres Beenden mit/ohne Fenster, Freigabewarnungen | 1 min |
| `menue`, `lobby`, `oberflaeche` | Hauptmenü, Lobby und Auflösungen im Fenster | – |
| `intro`, `stimmen` | Startintro und Einheitensprüche im Fenster | – |
| `start` | Ruckeln messen: Programmstart, Intro, Menü, zwei Partien im Fenster | 3 min |
| `hinweise` | Hinweistexte in vier Sprachen, echte Mauszeiger-Hinweise im Fenster | 1 min |
| `lan-host`, `lan-gast <IP>` | echter Test zwischen zwei Rechnern | je Fall 2 min |

## Klangtest (ohne `run.py`)

`Godot --path . res://tests/klangtest.tscn` zum Anhören. Prüfung ohne Fenster in vier Teilen, die gleichzeitig laufen dürfen:
`Godot --headless --path . res://tests/klangtest.tscn -- --pruefen --teil=1/4` (bis `4/4`), zusammen unter zwei Minuten.
Geprüft wird, ob jede Einheit trifft und der passende Ton startet, nicht wie laut oder gut er klingt.

## Was nach welcher Änderung

| Geändert | Mindestens |
|---|---|
| beliebiges Skript | `skripte`, `rpc` |
| Geräusche, Waffen, Reichweiten | Klangtest |
| Flug | `air`, `flug`, `phase15` |
| Kampf, Effekte | `crowd`, `react`, `game`, `stress` |
| Seefahrt/Transport | `dock`, `island`, `heli` |
| Wirtschaft/Produktion | `neu`, `todo`, `play`, `phase2` |
| HUD/Eingabe | `gruppen`, `play`, Fenstertest `mp standard` |
| Netz/Momentaufnahmen | `mp standard pause last250`, `mp_sync N1 N9 N10`, `krypto`, `internet` |
| Spielstand | `save`, `speicher`, `mp last250` |
| vor einer neuen Version | `alles`, `speicher`, `mp …`, `mp_sync`, `profil` |

## Leistungsvergleich

Gleiche Bedingungen: `profil` (Karte plains, Seed 7, Epoche 12, 2 Computergegner, ~270 Einheiten,
Fenster 1600×900, Fenster im Vordergrund). Werte schwanken je Lauf um etwa ±5 %; Vergleich nur zwischen
Läufen am selben Rechner ohne parallele Last.
