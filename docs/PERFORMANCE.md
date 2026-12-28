# Leistung (Version 0.1.5)

Messung: `python3 tests/run.py profil` – Mac, Fenster 1600×900, Karte plains, Epoche 12, 2 Computergegner,
~288 Objekte, Renderer gl_compatibility. Werte schwanken je Lauf um etwa ±5 %.

## Vorher / nachher

| Situation | 0.1 (Ausgang) | nach Animations-Fix | nach Modularisierung |
|---|---:|---:|---:|
| leer (18 Einheiten) | 60 fps | 59,9 fps | 59,8 fps |
| A 270 Einheiten ruhend, KI an | 8,9 | 48,4 | 49,8 |
| B ruhend, KI aus | 9,2 | 51,7 | 50,4 |
| C Angriffsbewegung | 8,3 | 29,3 | 27,9 |
| D Schlacht im Bild | 7,6 | 29,1 | 28,2 |
| E Kamera abgewandt | 60 | 60 | 60,1 |
| F0 Welt-_process aus | 60 | 60 | 60 |

Mehrspieler-Gastgeber mit 272 Einheiten (`mp last250`): vorher 12,2 fps, jetzt 24,2 fps.
Große Karte mit 6 Spielern: Median 15 fps (Langlauf).

## Ursache und Behebung

Skriptzeit war nur 2–7 ms je Bild. Die Zeit fiel in der Engine an: 222 Figuren mit Formschlüsseln
(blend shapes), davon 150 laufende Animationen, wurden jedes Bild voll berechnet. Der vorhandene
Posen-Zwischenspeicher (`model_visual._show_pose`, ab 3 Animationsscheiben) war nie aktiv, weil
`anim_slices` nur bei `crowd_stride > 1` (erst ab 450 Objekten) berechnet wurde. Seit 0.1.5 richtet sich
`anim_slices` nach der Zahl nah animierter Figuren (`ANIM_BUDGET` = 45 je Bild). Grafikqualität, Modelle
und Sichtweite sind unverändert.

## Rangliste der Engpässe (gemessen)

| Rang | Engpass | Anteil / Beleg | Status |
|---:|---|---|---|
| 1 | Formschlüssel-Animationen in der Engine | F0/E 60 fps, A 8,9 fps | behoben (Scheiben) |
| 2 | Schlacht: Zeichenaufrufe, Effekte, Geschosse | C/D ~29 fps, Skript `_simulate` ~6 ms | offen, Ziel 0.2 |
| 3 | Simulation bei Gedränge (`_simulate`, `_separate_units`) | 2–6 ms je Bild | gestaffelt |
| 4 | Zustandsversand bei >300 Objekten | ~650 KB Vollzustand, Teile ~1 KB | ausreichend |
| 5 | KI | <1 ms je Bild | unkritisch |

## Diagnose im Spiel

F9 (oder `--diagnose`) zeigt FPS, Bildzeit, P99, Zeiten von Simulation/Kampf/Bewegung/KI/Animation,
Objekte, Knoten, Speicher, Zeichenaufrufe und Netzwerte. Ohne Anzeige wird nichts gemessen.
