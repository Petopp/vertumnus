#!/usr/bin/env python3
"""Arbeits- und Fertigstellungstoene der Betriebe auf gleiche Lautstaerke bringen.

Eingabe: Ordner mit Rohfassungen aus ElevenLabs als WAV, 44,1 kHz, mono. Stille am Rand faellt weg, Anfang und Ende blenden weich."""
import array
import math
import sys
import wave
from pathlib import Path

FOLDER = Path(__file__).resolve().parents[1] / "assets/sounds_elevenlabs"
RATE = 44100
QUIET = ("power_hum", "wind_turbine")

for path in sorted(Path(sys.argv[1]).glob("*.wav")):
    with wave.open(str(path)) as f:
        rows = [x / 32768 for x in array.array("h", f.readframes(f.getnframes()))]
    top = max(map(abs, rows))
    loud = [i for i, x in enumerate(rows) if abs(x) > top * 0.02]
    rows = rows[max(0, loud[0] - 400):loud[-1] + 2000]
    steady = path.stem.startswith(QUIET)
    fade_in, fade_out = (RATE // 2, RATE // 2) if steady else (200, RATE // 8)
    for i in range(fade_in):
        rows[i] *= i / fade_in
    for i in range(fade_out):
        rows[-1 - i] *= i / fade_out
    k = min((0.05 if steady else 0.08) / math.sqrt(sum(x * x for x in rows) / len(rows)), 0.85 / max(map(abs, rows)))
    with wave.open(str(FOLDER / path.name), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(array.array("h", [int(x * k * 32767) for x in rows]).tobytes())
    parts = [rows[i:i + 8820] for i in range(0, len(rows) - 8820, 8820)]
    print("%-18s %.2f s" % (path.stem, len(rows) / RATE), [round(100 * k * math.sqrt(sum(x * x for x in p) / len(p))) for p in parts])
