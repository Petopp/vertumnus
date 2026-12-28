#!/usr/bin/env python3
"""Zeichnet die Bodentexturen und das Wasser: 512 x 512, nahtlos, alles selbst berechnet (keine fremden Vorlagen).

Aufruf: python3 -B tools/terrain_textures.py"""
from math import cos, exp, hypot, pi, sin
from multiprocessing import get_context
from pathlib import Path
import random
import struct
import zlib

from building_textures import noise, rough

FOLDER = Path(__file__).resolve().parents[1] / "assets/terrain"
SIZE = 512


def ground(low, high, seed, lumps=6):
    """Grundton zwischen zwei Farben, wolkig."""
    rows = []
    for j in range(SIZE):
        for i in range(SIZE):
            x, y = (i + 0.5) / SIZE, (j + 0.5) / SIZE
            k = 0.55 * rough(x, y, lumps, seed) + 0.25 * noise(x, y, 40, 40, seed + 1) + 0.2 * noise(x, y, 120, 120, seed + 2)
            rows.append([low[c] + (high[c] - low[c]) * k for c in range(3)])
    return rows


def dab(rows, x, y, color, share):
    p = rows[(int(y) % SIZE) * SIZE + int(x) % SIZE]
    for c in range(3):
        p[c] += (color[c] - p[c]) * share


def blades(rows, count, colors, seed, long=(6, 16), share=0.55):
    """Einzelne Halme, die ueber den Rand hinaus weiterlaufen."""
    rnd = random.Random(seed)
    for _ in range(count):
        x, y, a, n = rnd.random() * SIZE, rnd.random() * SIZE, rnd.uniform(0, 2 * pi), rnd.uniform(*long)
        color, bend = rnd.choice(colors), rnd.uniform(-0.06, 0.06)
        for step in range(int(n)):
            dab(rows, x, y, [c * (0.75 + 0.45 * step / n) for c in color], share)
            x, y, a = x + cos(a), y + sin(a), a + bend


def stones(rows, count, color, seed, size=(1.5, 4)):
    rnd = random.Random(seed)
    for _ in range(count):
        cx, cy, r, k = rnd.random() * SIZE, rnd.random() * SIZE, rnd.uniform(*size), rnd.uniform(0.8, 1.15)
        reach = int(r) + 2
        for dy in range(-reach, reach + 1):
            for dx in range(-reach, reach + 1):
                d = hypot(dx, dy * 1.25)
                if d < r:
                    dab(rows, cx + dx, cy + dy, [c * k * (1.0 - 0.28 * (dx + dy) / r) for c in color], 0.85)
                elif d < r + 1.2 and dx + dy > 0:
                    dab(rows, cx + dx, cy + dy, (40, 36, 30), 0.3)


def grass():
    rows = ground((92, 116, 58), (140, 162, 92), 701)
    blades(rows, 15000, [(98, 130, 58), (126, 156, 78), (144, 168, 92), (84, 112, 52)], 702)
    return rows


def meadow():
    """Durchmischte Wiese mit Erdflecken."""
    rows = ground((108, 104, 62), (152, 150, 92), 711, 4)
    for j in range(SIZE):
        for i in range(SIZE):
            bare = min(1.0, max(0.0, (rough(i / SIZE, j / SIZE, 5, 712) - 0.52) * 7))
            dab(rows, i, j, (142, 118, 82), bare * 0.7)
    blades(rows, 9000, [(112, 128, 64), (140, 150, 82), (156, 146, 88)], 713, (5, 13), 0.5)
    stones(rows, 90, (150, 144, 130), 714)
    return rows


def bloom():
    """Dichter Bewuchs mit hellen Spitzen."""
    rows = ground((88, 104, 46), (142, 156, 78), 721, 7)
    blades(rows, 12000, [(104, 122, 52), (148, 162, 78), (170, 176, 92), (80, 98, 42)], 722, (4, 11), 0.6)
    return rows


def rock():
    rows = []
    for j in range(SIZE):
        for i in range(SIZE):
            x, y = (i + 0.5) / SIZE, (j + 0.5) / SIZE
            a = rough(x, y, 5, 731)
            seam = abs(rough(x, y, 4, 732) - 0.5)
            layer = 0.5 + 0.5 * sin((y * 7 + rough(x, y, 3, 733) * 2.4) * 2 * pi)
            k = 92 + 62 * a + 22 * layer + 16 * noise(x, y, 90, 90, 734)
            k *= 0.62 + 0.38 * min(1.0, seam * 22)
            rows.append([k * 1.0, k * 0.985, k * 0.95])
    return rows


def sand():
    rows = []
    for j in range(SIZE):
        for i in range(SIZE):
            x, y = (i + 0.5) / SIZE, (j + 0.5) / SIZE
            ripple = 0.5 + 0.5 * sin((y * 14 + rough(x, y, 4, 741) * 3) * 2 * pi)
            k = 0.86 + 0.08 * ripple + 0.1 * rough(x, y, 6, 742) + 0.08 * noise(x, y, 170, 170, 743)
            rows.append([202 * k, 180 * k, 144 * k])
    stones(rows, 130, (186, 172, 150), 744, (1.2, 2.6))
    return rows


def water():
    """Helle Wellenkaemme auf dunklem Blau; der Shader liest vor allem den Rotanteil."""
    rows = []
    for j in range(SIZE):
        for i in range(SIZE):
            x, y = (i + 0.5) / SIZE, (j + 0.5) / SIZE
            a = 1 - abs(2 * rough(x, y, 5, 751) - 1) ** 0.6
            b = 1 - abs(2 * rough(x, y, 11, 752) - 1) ** 0.7
            k = max(0.0, 0.62 * a + 0.38 * b) ** 2.4
            rows.append([22 + 128 * k, 78 + 104 * k, 122 + 88 * k])
    return rows


DRAW = {"gras": grass, "wiese": meadow, "bewuchs": bloom, "fels": rock, "sand": sand, "wasser": water}


def save(name):
    rows = DRAW[name]()
    raw = b"".join(b"\0" + bytes(min(255, max(0, round(c))) for p in rows[j * SIZE:(j + 1) * SIZE] for c in p) for j in range(SIZE))
    chunk = lambda kind, body: struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))
    path = FOLDER / (name + ".png")
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))
    mean = [round(sum(p[c] for p in rows) / len(rows)) for c in range(3)]
    return "%s %s Mittel %s %d KB" % (name, path.name, mean, path.stat().st_size // 1024)


if __name__ == "__main__":
    FOLDER.mkdir(exist_ok=True)
    with get_context("fork").Pool(6) as pool:
        for line in pool.imap(save, DRAW):
            print(line)
