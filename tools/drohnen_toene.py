#!/usr/bin/env python3
"""Dauertoene der kleinen Drohnen: gleichmaessig und ohne hoerbare Naht.

Grundlage sind zwei Aufnahmen aus ElevenLabs: das ruhige Summen drone_heavy_01.wav und der Schwarm (Argument: Rohfassung als WAV,
44,1 kHz, mono). Kleine Drohnen klingen hoeher, deshalb wird das Summen schneller abgespielt."""
import array
import math
import sys
import wave
from pathlib import Path

FOLDER = Path(__file__).resolve().parents[1] / "assets/sounds_elevenlabs"
RATE = 44100


def read(path):
    with wave.open(str(path)) as f:
        return [x / 32768 for x in array.array("h", f.readframes(f.getnframes()))]


def write(name, rows, level):
    k = min(level / math.sqrt(sum(x * x for x in rows) / len(rows)), 0.89 / max(map(abs, rows)))
    with wave.open(str(FOLDER / name), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(array.array("h", [int(x * k * 32767) for x in rows]).tobytes())
    parts = [rows[i:i + 8820] for i in range(0, len(rows) - 8820, 8820)]
    print(name, "%.2f s" % (len(rows) / RATE), "Lautstaerke je 0,2 s:", [round(100 * k * math.sqrt(sum(x * x for x in p) / len(p))) for p in parts])


def faster(rows, turns, length):
    """Schleife `turns`-mal in `length` Werten abspielen: ganze Umlaeufe, also ohne Naht."""
    n = len(rows)
    out = []
    for i in range(length):
        t = i * n * turns / length
        a = int(t)
        out.append(rows[a % n] * (1 - t + a) + rows[(a + 1) % n] * (t - a))
    return out


base = read(FOLDER / "drone_heavy_01.wav")
write("drone_fly_01.wav", faster(base, 2, int(len(base) * 2 / 1.55)), 0.12)
raw = read(sys.argv[1])
step = 2205
loud = [math.sqrt(sum(x * x for x in raw[max(0, i - 4410):i + 4410]) / len(raw[max(0, i - 4410):i + 4410])) for i in range(0, len(raw) + step, step) if raw[max(0, i - 4410):i + 4410]]
middle = sorted(loud)[len(loud) // 2]
flat = []
for i, x in enumerate(raw):
    k, t = i // step, i % step / step
    flat.append(x * min(4.0, middle / max(1e-4, loud[min(k, len(loud) - 1)] * (1 - t) + loud[min(k + 1, len(loud) - 1)] * t)))
fade = 8000
flat = flat[3000:-3000]
flat = [flat[len(flat) - fade + i] * math.cos(i / fade * math.pi / 2) + flat[i] * math.sin(i / fade * math.pi / 2) for i in range(fade)] + flat[fade:len(flat) - fade]
n = len(flat)
deep = faster(base, 2, n)
top = math.sqrt(sum(x * x for x in flat) / n)
low = math.sqrt(sum(x * x for x in deep) / n)
write("drone_swarm_01.wav", [a / top + 0.45 * b / low for a, b in zip(flat, deep)], 0.12)
