#!/usr/bin/env python3
"""Zeichnet die gemeinsame Texturtafel der Schiffe: 4 x 4 Felder, alles selbst berechnet.

Aufruf: python3 -B tools/fleet_textures.py
Die Felder 0 bis 10 wiederholen sich nahtlos, die uebrigen zeigen Fenster, Luken und Zeichen."""
from math import floor, hypot, pi, sin
from multiprocessing import Pool
from pathlib import Path
import struct
import zlib

from building_textures import CELL, PAD, chance, mix, noise, rough, tone, wood

TARGET = Path(__file__).resolve().parents[1] / "assets/ships/textures/schiffe.png"
GRID = 4
SIZE = CELL * GRID
NAMES = ["strake", "deck", "beam", "sail", "steel", "grip", "net", "reed",
         "cloth", "ribs", "plaster", "wood_parts", "steel_parts", "glass_parts", "signs", "gilt"]


def strake(x, y):
    """Rumpfplanken, laengs."""
    n = floor(y * 7)
    f = y * 7 - n
    if f < 0.05:
        return (62, 42, 27)
    color = [(152, 106, 66), (138, 94, 58), (164, 118, 74)][int(chance(n, 301) * 3)]
    grain = noise(x, y, 3, 60, 302) * 0.6 + noise(x, y, 8, 130, 303) * 0.4
    k = (0.7 + 0.5 * grain) * (1.12 if f < 0.18 else 0.84 if f > 0.9 else 1.0)
    if abs((x + chance(n, 304)) % 1 - 0.5) < 0.004:
        k *= 0.5
    return tone(color, k)


def deck(x, y):
    """Helle Decksplanken, laengs zum Schiff."""
    n = floor(x * 9)
    f = x * 9 - n
    if f < 0.055:
        return (92, 72, 50)
    grain = noise(x, y, 80, 3, 311) * 0.6 + noise(x, y, 30, 5, 312) * 0.4
    k = 0.8 + 0.26 * grain + 0.1 * (chance(n, 313) - 0.5)
    return tone((208, 176, 126), k * (0.6 if (y + chance(n, 314)) % 1 < 0.008 else 1.0))


def beam(x, y):
    return wood(x, y, (112, 78, 50), 81, 14)


def sail(x, y):
    """Segeltuch mit Bahnen, Naehten und Reffband."""
    f = x * 5 % 1
    k = 0.92 + 0.07 * sin(f * pi) + 0.05 * (rough(x, y, 6, 321) - 0.5) + 0.03 * noise(x, y, 90, 90, 322)
    if f < 0.03:
        k *= 0.84
    if abs(y - 0.3) < 0.014:
        k *= 0.88
    return tone(mix((238, 228, 200), (214, 196, 156), (noise(x, y, 4, 4, 323) - 0.62) * 2), k)


def steel(x, y):
    """Glatter Schiffsstahl: grosse Bleche mit feinen Naehten, leichte Laufspuren."""
    row = floor(y * 3)
    f, g = (x * 2 + 0.5 * (row % 2)) % 1, y * 3 % 1
    k = 0.92 + 0.05 * (chance(row, floor(x * 2 + 0.5 * (row % 2)) % 2, 331) - 0.5) + 0.09 * (rough(x, y, 5, 332) - 0.5)
    k -= 0.05 * max(0.0, noise(x, y, 40, 2, 333) - 0.6)
    if min(f, 1 - f) < 0.006 or min(g, 1 - g) < 0.01:
        k *= 0.88
    return tone((226, 230, 232), k)


def grip(x, y):
    """Rauer Decksbelag."""
    k = 0.86 + 0.12 * noise(x, y, 120, 120, 341) + 0.14 * (rough(x, y, 4, 342) - 0.5)
    if x % 0.5 < 0.008:
        k *= 0.86
    return tone((214, 218, 222), k)


def net(x, y):
    a, b = (x * 9 + y * 9) % 1, (x * 9 - y * 9) % 1
    if min(a, 1 - a) < 0.1 or min(b, 1 - b) < 0.1:
        return tone((196, 170, 122), 0.8 + 0.3 * noise(x, y, 60, 60, 351))
    return tone((92, 78, 58), 0.75 + 0.4 * rough(x, y, 9, 352))


def reed(x, y):
    """Schilfbuendel mit Bindungen."""
    k = 0.55 + 0.35 * noise(x, y, 4, 70, 361) + 0.3 * noise(x, y, 7, 30, 362)
    if x * 3 % 1 < 0.09:
        return tone((120, 82, 48), k + 0.1)
    return tone((212, 178, 104), k)


def cloth(x, y):
    k = 0.9 + 0.07 * sin(x * 2 * pi * 3) + 0.04 * noise(x, y, 60, 60, 121)
    return tone((250, 250, 250), k)


def ribs(x, y):
    """Gerippte Containerwand."""
    f = x * 10 % 1
    k = 0.72 if f < 0.12 else 1.0 if f < 0.55 else 0.86
    return tone((236, 236, 232), k * (0.7 if min(y % 1, 1 - y % 1) < 0.03 else 0.96 + 0.08 * (rough(x, y, 6, 371) - 0.5)))


def plaster(x, y):
    """Schlichter Anstrich, wird im Modell eingefaerbt."""
    return tone((240, 240, 238), 0.93 + 0.1 * (rough(x, y, 5, 381) - 0.5) + 0.03 * noise(x, y, 40, 4, 382))


def split(x, y):
    return x < 0.5, y < 0.5, x * 2 % 1, y * 2 % 1


def wood_parts(x, y):
    left, top, x, y = split(x, y)
    if left and top:                                         # Heckfenster mit vergoldetem Rahmen
        if max(abs(x - 0.5), abs(y - 0.5)) > 0.42:
            return tone((214, 164, 70), 0.72 + 0.35 * rough(x, y, 8, 391))
        if min(x * 5 % 1, y * 5 % 1) < 0.14:
            return (226, 212, 180)
        return tone((250, 204, 112), 0.78 + 0.35 * noise(x, y, 4, 4, 392))
    if top:                                                  # Geschuetzpforte, offen
        if max(abs(x - 0.5), abs(y - 0.5)) > 0.36:
            return tone((126, 40, 30), 0.8 + 0.3 * rough(x, y, 8, 393))
        return tone((30, 24, 20), 0.6 + 0.5 * y)
    if left:                                                 # Graeting ueber der Ladeluke
        if max(abs(x - 0.5), abs(y - 0.5)) > 0.43:
            return tone((120, 82, 50), 0.85 + 0.25 * rough(x, y, 9, 394))
        return tone((168, 126, 80), 0.95) if min(x * 9 % 1, y * 9 % 1) < 0.42 else (36, 27, 20)
    r = hypot(x - 0.5, y - 0.5)                              # Auge am Bug
    r2 = hypot((x - 0.5) * 0.62, (y - 0.5) * 1.15)
    return (24, 22, 24) if r < 0.13 else (52, 104, 156) if r < 0.21 else (244, 240, 226) if r2 < 0.27 else (30, 26, 26)


def steel_parts(x, y):
    left, top, x, y = split(x, y)
    if left and top:                                         # zwei Bullaugen
        r = hypot((x * 2 % 1 - 0.5), (y - 0.5) * 2)
        return tone((58, 78, 94), 1.2 - y * 0.5) if r < 0.2 else (120, 126, 130) if r < 0.29 else tone((226, 230, 232), 0.93)
    if top:                                                  # Stahltuer
        d = max(abs(x - 0.5) * 1.25, abs(y - 0.5))
        if d > 0.44:
            return tone((226, 230, 232), 0.93)
        return tone((150, 156, 160), 0.7 if d > 0.4 or hypot(x - 0.7, y - 0.5) < 0.05 else 1.0)
    if left:                                                 # Startluken fuer Flugkoerper
        a, b = x * 3 % 1, y * 3 % 1
        if min(a, b) < 0.08 or max(a, b) > 0.92:
            return (70, 76, 82)
        return tone((206, 212, 216), 0.72 if max(abs(a - 0.5), abs(b - 0.5)) > 0.34 else 0.96)
    a, b = x * 8 % 1, y * 8 % 1                              # Radarflaeche
    return (96, 110, 122) if min(a, b) < 0.14 else tone((170, 186, 196), 0.85 + 0.2 * chance(floor(x * 8), floor(y * 8), 401))


def glass_parts(x, y):
    left, top, x, y = split(x, y)
    if left and top:                                         # Brueckenfenster
        if y < 0.14 or y > 0.86 or min(x * 5 % 1, 1 - x * 5 % 1) < 0.09:
            return tone((210, 214, 216), 0.92)
        return tone((52, 82, 104), 1.5 - y * 0.9 + 0.15 * noise(x, y, 5, 3, 411))
    if top:                                                  # Leuchtband
        d = abs(y - 0.5) * 2
        return mix((206, 255, 255), (28, 164, 204), d * 1.1)
    if left:                                                 # Cockpitglas
        return tone(mix((120, 190, 214), (18, 44, 66), y * 1.1), 0.95 + 0.1 * noise(x, y, 4, 4, 412))
    d = hypot(x - 0.5, y - 0.5)                              # Energiekern
    return mix((236, 255, 255), (20, 116, 178), d * 2.2) if d < 0.4 else tone((70, 80, 90), 0.9)


def signs(x, y):
    left, top, x, y = split(x, y)
    base = tone((196, 200, 204), 0.42 + 0.08 * noise(x, y, 60, 60, 421))
    white = (236, 234, 222)
    if left and top:                                         # Landekreis
        r = hypot(x - 0.5, y - 0.5)
        h = abs(abs(x - 0.5) - 0.12) < 0.035 and abs(y - 0.5) < 0.19 or abs(y - 0.5) < 0.035 and abs(x - 0.5) < 0.12
        return white if 0.38 < r < 0.43 or h else base
    if top:                                                  # Warnstreifen
        return (232, 186, 52) if (x * 4 + y * 4) % 1 < 0.5 else (40, 40, 42)
    if left:                                                 # Aufzug
        d = max(abs(x - 0.5), abs(y - 0.5))
        return (222, 188, 70) if 0.42 < d < 0.46 else tone(base, 1.25) if d < 0.42 else base
    d = max(abs(x - 0.5), abs(y - 0.5))                      # Holzkiste
    if d > 0.4 or abs(abs(x - 0.5) - abs(y - 0.5)) < 0.05:
        return tone((156, 112, 68), 0.85 + 0.25 * rough(x, y, 9, 422))
    return tone((190, 146, 94), (0.6 if y * 5 % 1 < 0.08 else 0.9) + 0.15 * noise(x, y, 5, 40, 423))


def gilt(x, y):
    """Vergoldetes Schnitzwerk auf dunklem Grund."""
    a, b = x * 4 % 1 - 0.5, y * 4 % 1 - 0.5
    r = hypot(a, b)
    wave = abs(r - 0.3 - 0.08 * sin(6 * (a + b) * pi)) < 0.07 or r < 0.11
    edge = max(abs(a), abs(b)) > 0.45
    return tone((226, 178, 76), 0.85 + 0.25 * rough(x, y, 9, 431)) if wave or edge else tone((92, 34, 26), 0.8 + 0.3 * rough(x, y, 7, 432))


def cell(number):
    paint, inner = globals()[NAMES[number]], CELL - 2 * PAD
    whole = number < 11 or number == 15
    rows = []
    for j in range(CELL):
        row = bytearray()
        for i in range(CELL):
            x, y = (i - PAD + 0.5) / inner, (j - PAD + 0.5) / inner
            x, y = (x % 1, y % 1) if whole else (min(0.9999, max(0, x)), min(0.9999, max(0, y)))
            row += bytes(paint(x, y))
        rows.append(bytes(row))
    return rows


def main():
    with Pool(6) as pool:
        cells = pool.map(cell, range(GRID * GRID), 1)
    raw = b"".join(b"\0" + b"".join(cells[r * GRID + c][j] for c in range(GRID)) for r in range(GRID) for j in range(CELL))
    chunk = lambda kind, body: struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))
    TARGET.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, 2, 0, 0, 0))
                       + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))
    print(TARGET, TARGET.stat().st_size)


if __name__ == "__main__":
    main()
