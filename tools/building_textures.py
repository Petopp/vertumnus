#!/usr/bin/env python3
"""Zeichnet die gemeinsame Texturtafel der Gebaeude: 4 x 6 Felder, alles selbst berechnet.

Aufruf: python3 -B tools/building_textures.py
Die Felder 0 bis 12 und 16 bis 21 wiederholen sich nahtlos, die uebrigen zeigen Tueren, Fenster und Verzierungen."""
from math import atan2, floor, hypot, pi, sin
from multiprocessing import Pool
from pathlib import Path
import struct
import zlib

TARGET = Path(__file__).resolve().parents[1] / "assets/buildings/textures/buildings.png"
SIZE, GRID, PAD = 2048, 4, 32
ROWS = 6
TALL = SIZE // GRID * ROWS
CELL = SIZE // GRID
NAMES = ["ashlar", "rubble", "brick", "plaster", "tiles", "slate", "thatch", "planks",
         "beam", "paving", "concrete", "metal", "cloth", "door", "windows", "extras",
         "pantile", "glaze", "logs", "felt", "mosaic", "marble", "windows2", "portals"]


def chance(*key):
    n = 2166136261
    for k in key:
        n = ((n ^ (int(k) & 0xFFFFFFFF)) * 16777619) & 0xFFFFFFFF
        n ^= n >> 13
    return ((n * 1274126177) & 0xFFFFFFFF) / 4294967296


def noise(x, y, nx, ny, seed=0):
    """Weiches Rauschen, wiederholt sich nach einer Kachel."""
    x, y = x * nx, y * ny
    i, j = floor(x), floor(y)
    fx, fy = x - i, y - j
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    at = lambda a, b: chance(a % nx, b % ny, seed)
    top = at(i, j) * (1 - fx) + at(i + 1, j) * fx
    low = at(i, j + 1) * (1 - fx) + at(i + 1, j + 1) * fx
    return top * (1 - fy) + low * fy


def rough(x, y, n, seed=0):
    return 0.55 * noise(x, y, n, n, seed) + 0.3 * noise(x, y, n * 3, n * 3, seed + 1) + 0.15 * noise(x, y, n * 9, n * 9, seed + 2)


def tone(color, k):
    return tuple(max(0, min(255, int(c * k))) for c in color)


def mix(a, b, t):
    return tuple(int(p + (q - p) * max(0.0, min(1.0, t))) for p, q in zip(a, b))


def courses(x, y, rows, cols, joint, colors, mortar, seed, vary=0.3):
    """Mauer aus versetzten Steinen, Kanten oben hell und unten dunkel."""
    row = floor(y * rows)
    shift = 0.5 * (row % 2) + 0.18 * (chance(row, seed) - 0.5)
    col = floor(x * cols + shift)
    fx, fy = x * cols + shift - col, y * rows - row
    dx, dy = min(fx, 1 - fx) / cols, min(fy, 1 - fy) / rows
    edge = min(dx, dy) + (noise(x, y, 40, 40, seed) - 0.5) * joint * 0.9
    who = chance(row, col % cols, seed)
    color = colors[int(who * len(colors))]
    k = 0.86 + vary * (chance(row, col % cols, seed + 7) - 0.5) + 0.26 * rough(x, y, 9, seed)
    if edge < joint:
        return tone(mortar, 0.85 + 0.3 * rough(x, y, 14, seed + 4))
    if edge < joint * 2.4:
        k *= 1.13 if fy < 0.5 and dy < dx or fx < 0.5 and dx <= dy else 0.8
    return tone(color, k)


def stones(x, y, n, joint, colors, mortar, seed):
    """Unregelmaessige Steine: naechster Punkt eines gestoerten Rasters."""
    best = second = 9.0
    who = near = None
    i, j = floor(x * n), floor(y * n)
    for a in range(i - 1, i + 2):
        for b in range(j - 1, j + 2):
            px = (a + 0.15 + 0.7 * chance(a % n, b % n, seed)) / n
            py = (b + 0.15 + 0.7 * chance(a % n, b % n, seed + 1)) / n
            d = hypot(x - px, (y - py) * 1.25)
            if d < best:
                best, second, who, near = d, best, (a % n, b % n), (x - px, y - py)
            elif d < second:
                second = d
    gap = second - best
    if gap < joint:
        return tone(mortar, 0.8 + 0.3 * rough(x, y, 14, seed))
    k = 0.8 + 0.3 * chance(*who, seed + 5) + 0.22 * rough(x, y, 12, seed) - (near[0] + near[1]) * n * 0.16
    return tone(colors[int(chance(*who, seed + 9) * len(colors))], k * (0.86 if gap < joint * 2 else 1.0))


def shingles(x, y, rows, cols, colors, round_end, seed):
    """Dachdeckung, untere Kante rund oder gerade; jede Reihe wirft Schatten auf die naechste."""
    y0 = y * rows
    row = floor(y0)
    for back in (0, -1):                       # die obere Reihe reicht ueber die untere
        r = row + back
        shift = 0.5 * (r % 2)
        col = floor(x * cols + shift)
        fx, fy = x * cols + shift - col, y0 - r
        end = 1.22 - (0.42 * (2 * fx - 1) ** 2 if round_end else 0.06 * chance(r % rows, col % cols, seed + 3))
        if back == -1 and fy > end:
            continue
        if back == -1 or fy >= 0:
            top = back == -1
            if not top and y0 - (row - 1) <= end_of(x, row - 1, cols, round_end, rows, seed):
                continue
            k = 0.78 + 0.32 * chance(r % rows, col % cols, seed) + 0.2 * rough(x, y, 11, seed)
            k *= 0.72 if min(fx, 1 - fx) < 0.055 else 1.0
            over = y0 - (row - 1) - end_of(x, row - 1, cols, round_end, rows, seed)
            if not top:
                k *= 0.6 + 0.4 * min(1.0, over / 0.3)
            if end - fy < 0.09:
                k *= 1.16
            return tone(colors[int(chance(r % rows, col % cols, seed + 5) * len(colors))], k)
    return colors[0]


def end_of(x, r, cols, round_end, rows, seed):
    shift = 0.5 * (r % 2)
    col = floor(x * cols + shift)
    fx = x * cols + shift - col
    return 1.22 - (0.42 * (2 * fx - 1) ** 2 if round_end else 0.06 * chance(r % rows, col % cols, seed + 3))


def wood(x, y, color, seed, lines=26):
    grain = noise(x, y, lines, 3, seed) * 0.6 + noise(x, y, lines * 3, 6, seed + 1) * 0.4
    return tone(color, 0.66 + 0.55 * grain)


def ashlar(x, y):
    return courses(x, y, 6, 3, 0.007, [(203, 192, 168), (192, 180, 156), (211, 201, 180), (184, 176, 160)], (138, 128, 110), 3)


def rubble(x, y):
    return stones(x, y, 7, 0.016, [(158, 150, 138), (140, 134, 126), (172, 160, 140), (150, 138, 118)], (104, 96, 84), 11)


def brick(x, y):
    return courses(x, y, 16, 6, 0.005, [(164, 82, 60), (150, 72, 54), (176, 96, 70), (138, 68, 54)], (190, 176, 154), 21, 0.22)


def plaster(x, y):
    k = 0.84 + 0.2 * rough(x, y, 5, 31) + 0.06 * noise(x, y, 22, 2, 33)
    worn = noise(x, y, 6, 6, 35) * 0.6 + noise(x, y, 17, 17, 36) * 0.4
    return tone(mix((234, 220, 190), (205, 184, 146), (worn - 0.6) * 5), k)


def tiles(x, y):
    return shingles(x, y, 9, 9, [(176, 88, 58), (160, 76, 52), (188, 102, 66), (146, 72, 54)], True, 41)


def slate(x, y):
    return shingles(x, y, 11, 8, [(92, 104, 120), (80, 92, 108), (104, 114, 126), (88, 96, 104)], False, 51)


def thatch(x, y):
    strand = noise(x, y, 90, 5, 61) * 0.55 + noise(x, y, 40, 3, 62) * 0.45
    layer = (y * 4 + 0.12 * noise(x, y, 14, 4, 63)) % 1
    return tone((206, 168, 94), 0.5 + 0.62 * strand + 0.16 * (1 - layer) - (0.2 if layer > 0.93 else 0))


def planks(x, y):
    n = floor(x * 6)
    f = x * 6 - n
    if f < 0.035 or f > 0.975:
        return (52, 36, 24)
    color = [(150, 106, 66), (136, 94, 58), (160, 118, 76)][int(chance(n, 71) * 3)]
    nail = hypot((abs(f - 0.5) - 0.32) / 6, (y % 0.5) - 0.06) < 0.007
    return (60, 52, 46) if nail else tone(wood(x, y, color, 72 + n), 0.95 if (y + chance(n, 5)) % 1 > 0.012 else 0.5)


def beam(x, y):
    return wood(x, y, (112, 78, 50), 81, 14)


def paving(x, y):
    return stones(x, y, 6, 0.012, [(164, 156, 142), (148, 142, 132), (176, 166, 148)], (112, 102, 86), 91)


def concrete(x, y):
    joint = min(x % 0.5, 0.5 - x % 0.5, y % 0.5, 0.5 - y % 0.5) < 0.004
    return tone((172, 172, 166), (0.6 if joint else 0.86) + 0.24 * rough(x, y, 6, 101))


def metal(x, y):
    f = (x * 8) % 1
    return tone((150, 158, 166), (0.62 if f < 0.08 else 0.8 + 0.22 * sin(f * pi)) + 0.14 * rough(x, y, 5, 111))


def cloth(x, y):
    k = 0.86 + 0.1 * sin(x * 2 * pi * 3) + 0.05 * noise(x, y, 60, 60, 121)
    return tone((250, 250, 250), k)


def arch(x, y, half, spring, pointed=False):
    """Abstand zum Rand einer Bogenoeffnung in der Kachel: negativ = innen. Unterkante y = 1."""
    dx = abs(x - 0.5)
    if y >= spring:
        return dx - half
    if pointed:
        return hypot(dx + half, y - spring) - 2 * half
    return hypot(dx, y - spring) - half


def door(x, y):
    d = arch(x, y, 0.36, 0.44)
    if d > 0.1:
        return ashlar(x, y)
    if d > 0:
        turn = int((x * 13 + y * 9)) % 2 if y > 0.44 else int((1.571 + atan2(x - 0.5, 0.44 - y)) * 4.2) % 2
        return tone((214, 204, 184) if turn else (190, 178, 154), (0.7 if d < 0.014 or d > 0.088 else 0.92) + 0.16 * rough(x, y, 12, 131))
    if d > -0.02 or abs(x - 0.5) < 0.006:
        return (38, 27, 19)
    for bar in (0.4, 0.62, 0.86):
        if abs(y - bar) < 0.017 and abs(abs(x - 0.5) - 0.2) < 0.15:
            return tone((92, 92, 98), 1.25 if y < bar else 0.8)
    if abs(hypot(abs(x - 0.5) - 0.06, y - 0.7) - 0.026) < 0.008:
        return (206, 172, 92)
    return tone(planks(x * 1.4 % 1, y), 0.92)


GLASS = [(66, 98, 158), (176, 62, 56), (212, 168, 74), (74, 138, 104), (130, 78, 142)]


def windows(x, y):
    left, top = x < 0.5, y < 0.5
    x, y = x * 2 % 1, y * 2 % 1
    if left and top:                                         # Spitzbogenfenster mit Buntglas
        d = arch(x, y, 0.27, 0.42, True)
        if y > 0.93:
            return tone((206, 196, 174), 1.05)
        if d > 0.0:
            return tone((212, 202, 180) if d < 0.09 else (196, 185, 162), 0.72 if d < 0.02 else 0.86 + 0.24 * rough(x, y, 8, 141))
        if abs(x - 0.5) < 0.026 or d > -0.03 or abs(y - 0.5) < 0.016:
            return (150, 142, 126)
        if (x * 9 + y * 11) % 1 < 0.12 or (x * 9 - y * 11) % 1 < 0.12:
            return (34, 32, 36)
        return tone(GLASS[int(chance(floor(x * 9 + y * 11), floor(x * 9 - y * 11), 7) * 5)], 0.9 + 0.3 * noise(x, y, 4, 4, 9))
    if top:                                                  # Bleiglasfenster mit Laeden
        dx, dy = abs(x - 0.5), abs(y - 0.5)
        if dx > 0.27:
            if dx > 0.485 or dy > 0.42:
                return (72, 50, 34)
            return tone(planks((x * 1.5) % 1, y), 0.8 if abs(y % 0.6 - 0.2) < 0.03 else 1.05)
        if dx > 0.23 or dy > 0.4 or dx < 0.02:
            return tone(beam(x, y), 0.9)
        if (x * 8 + y * 8) % 1 < 0.12 or (x * 8 - y * 8) % 1 < 0.12:
            return (48, 46, 44)
        return tone((250, 208, 120) if chance(floor(x * 8 + y * 8), floor(x * 8 - y * 8), 3) > 0.45 else (226, 176, 92), 0.95)
    if left:                                                 # Schiessscharte
        slit = abs(x - 0.5) < 0.045 and 0.14 < y < 0.86 or abs(y - 0.45) < 0.04 and abs(x - 0.5) < 0.17
        frame = abs(x - 0.5) < 0.12 and 0.07 < y < 0.93
        return (24, 21, 20) if slit else tone((212, 202, 180) if frame else (196, 185, 162), 0.84 + 0.24 * rough(x, y, 8, 145))
    r, turn = hypot(x - 0.5, y - 0.5), atan2(y - 0.5, x - 0.5) / (2 * pi)
    if r > 0.4:                                              # Rosette
        return tone((212, 202, 180), 0.7 if r < 0.42 or 0.47 < r < 0.485 else 0.95)
    if r < 0.07 or abs(r - 0.24) < 0.016 or abs((turn * 12) % 1 - 0.5) > 0.44 and r > 0.09:
        return (166, 157, 138)
    return tone(GLASS[floor(turn * 12 + 0.5) % 5 if r > 0.24 else (floor(turn * 12 + 0.5) + 2) % 5], 0.85 + 0.35 * noise(x, y, 5, 5, 4))


def extras(x, y):
    left, top = x < 0.5, y < 0.5
    x, y = x * 2 % 1, y * 2 % 1
    if left and top:
        return tone((226, 178, 72), 0.82 + 0.3 * rough(x, y, 4, 151))
    if top:
        return tone(mix((74, 140, 122), (120, 112, 78), (noise(x, y, 5, 5, 153) - 0.62) * 3), 0.84 + 0.3 * rough(x, y, 6, 152))
    if left:
        return tone((40, 33, 28), 0.8 + 0.4 * rough(x, y, 6, 155))
    r = hypot(x - 0.5, y - 0.5)
    ring = int(r * 10)
    return tone([(196, 52, 44), (232, 222, 196), (196, 52, 44), (232, 222, 196), (190, 154, 88)][min(4, ring)], 0.8 + 0.3 * noise(x, y, 40, 8, 157))


def barrels(x, y, cols, rows, color, seed):
    """Hohlziegel: runde Bahnen von oben nach unten, je Reihe ein Absatz."""
    c, f = floor(x * cols), x * cols % 1
    g = (y * rows) % 1
    who = (c, floor(y * rows))
    k = 0.34 + 0.3 * f if f >= 0.62 else 0.62 + 0.42 * sin(f / 0.62 * pi)
    k *= 0.86 + 0.26 * chance(*who, seed) + 0.12 * (rough(x, y, 9, seed) - 0.5)
    k *= 0.62 if g > 0.93 else 1.1 if g > 0.84 else 1.0
    return tone(color, k)


def pantile(x, y):
    n = noise(x, y, 5, 5, 201)
    return barrels(x, y, 9, 4, mix((206, 118, 74), (222, 158, 104), (n - 0.5) * 2.4), 200)


def glaze(x, y):
    return barrels(x, y, 9, 5, (236, 236, 236), 210)


def logs(x, y):
    row, f = floor(y * 5), y * 5 % 1
    if f < 0.07 or f > 0.95:
        return tone((196, 178, 146), 0.55 + 0.3 * rough(x, y, 12, 221))
    k = 0.52 + 0.62 * sin((f * 0.86 + 0.12) * pi) ** 0.7
    grain = noise(x, y, 3, 60, 222) * 0.6 + noise(x, y, 9, 120, 223) * 0.4
    if hypot((x - chance(row, 9)) * 5, (f - 0.5) * 1.6) < 0.16:
        k *= 0.66
    return tone([(156, 108, 68), (142, 98, 62), (166, 120, 78)][int(chance(row, 224) * 3)], k * (0.72 + 0.42 * grain))


def felt(x, y):
    k = 0.86 + 0.2 * rough(x, y, 7, 231)
    f = y % 1
    if 0.08 < f < 0.3:                                       # Schmuckband
        if f < 0.105 or f > 0.275:
            return tone((150, 62, 44), k)
        a, b = (x * 6) % 1 - 0.5, (f - 0.19) / 0.17
        shape = abs(a) + abs(b) < 0.42 and not abs(a) + abs(b) < 0.2 or abs(abs(a) - 0.5) + abs(b) < 0.16
        return tone((52, 92, 142) if shape else (222, 206, 170), k)
    if abs(f - 0.55) < 0.012 or abs(f - 0.9) < 0.012:
        return tone((146, 108, 70), 0.75 + 0.4 * ((x * 60 + y * 60) % 1))
    return tone((232, 222, 198), k * (0.97 if (x * 5) % 1 > 0.02 else 0.8))


def mosaic(x, y):
    a, b = (x * 4) % 1 - 0.5, (y * 4) % 1 - 0.5
    square, turned = max(abs(a), abs(b)), (abs(a) + abs(b)) * 0.75
    star = min(square, turned)
    k = 0.86 + 0.2 * rough(x, y, 9, 241)
    if abs(star - 0.3) < 0.025 or max(abs(a), abs(b)) > 0.485:
        return tone((236, 226, 196), k)
    if star < 0.12:
        return tone((226, 176, 74), k)
    return tone((44, 88, 152) if star < 0.3 else (52, 154, 158), k)


def marble(x, y):
    f, g = (x * 2 + 0.5 * (floor(y * 4) % 2)) % 1, y * 4 % 1
    vein = abs(noise(x, y, 4, 4, 251) + 0.4 * noise(x, y, 11, 11, 252) - 0.7)
    k = 0.93 + 0.08 * rough(x, y, 5, 253) - (0.14 if vein < 0.02 else 0.0)
    return tone((238, 234, 224), k * (0.76 if min(f, 1 - f) < 0.012 or min(g, 1 - g) < 0.024 else 1.0))


def windows2(x, y):
    left, top = x < 0.5, y < 0.5
    x, y = x * 2 % 1, y * 2 % 1
    if left and top:                                         # Papierfenster mit Holzgitter
        if max(abs(x - 0.5), abs(y - 0.5)) > 0.45:
            return tone((120, 40, 32), 0.85 + 0.25 * rough(x, y, 8, 261))
        if min(x * 6 % 1, y * 6 % 1) < 0.13 or abs(x - 0.5) < 0.025:
            return (106, 44, 34)
        return tone((250, 230, 178), 0.9 + 0.14 * noise(x, y, 4, 4, 262))
    if top:                                                  # Rundbogenfenster mit Gitter
        d = arch(x, y, 0.3, 0.42)
        if d > 0:
            return tone((226, 210, 178) if d < 0.1 else (238, 226, 200), 0.74 if d < 0.02 or 0.09 < d < 0.1 else 0.95)
        if min(x * 8 % 1, y * 8 % 1) < 0.16 or d > -0.03:
            return (96, 70, 48)
        return tone((44, 66, 86), 0.8 + 0.5 * noise(x, y, 4, 4, 263))
    if left:                                                 # Huettenfenster mit vier Scheiben
        if max(abs(x - 0.5), abs(y - 0.5)) > 0.38 or abs(x - 0.5) < 0.03 or abs(y - 0.5) < 0.03:
            return tone((222, 210, 186), 0.72 + 0.35 * noise(x, y, 20, 6, 264))
        return tone((246, 204, 118), 0.8 + 0.3 * (x + 1 - y) * 0.7)
    d = arch(x, y, 0.4, 0.42)                                # offener Bogen, innen dunkel
    if d > 0:
        return tone((230, 218, 192), 0.72 if d < 0.02 else 0.95)
    return tone((74, 58, 46), 0.35 + 0.75 * y)


def portals(x, y):
    left, top = x < 0.5, y < 0.5
    x, y = x * 2 % 1, y * 2 % 1
    if left and top:                                         # rotes Tor mit goldenen Naegeln
        if abs(x - 0.5) > 0.44 or y < 0.06:
            return tone((96, 30, 26), 0.8 + 0.3 * rough(x, y, 8, 271))
        if abs(x - 0.5) < 0.008:
            return (50, 16, 14)
        if hypot((x * 9 % 1 - 0.5) / 9, (y * 8 % 1 - 0.5) / 8) < 0.02:
            return (236, 190, 86)
        return tone((176, 48, 38), 0.82 + 0.26 * noise(x, y, 30, 4, 272))
    if top:                                                  # Hufeisenbogen mit Mosaikrahmen
        d = hypot(x - 0.5, y - 0.4) - 0.31 if y < 0.52 else abs(x - 0.5) - 0.27
        if d > 0.0:
            return mosaic(x * 1.5 % 1, y * 1.5 % 1) if d > 0.05 or max(abs(x - 0.5), 0.5 - y) > 0.44 else tone((240, 228, 200), 0.95)
        if d > -0.02 or abs(x - 0.5) < 0.01:
            return (42, 28, 20)
        if hypot((x * 10 % 1 - 0.5) / 10, (y * 10 % 1 - 0.5) / 10) < 0.013:
            return (214, 176, 92)
        return tone((124, 82, 50), 0.76 + 0.4 * noise(x, y, 24, 4, 273))
    if left:                                                 # bemalte Jurtentuer
        if max(abs(x - 0.5) * 1.02, abs(y - 0.5)) > 0.42:
            return tone((206, 92, 44), 0.85 + 0.2 * rough(x, y, 8, 274))
        a, b = abs((x * 2) % 1 - 0.5), abs((y * 2) % 1 - 0.5)
        if a + b < 0.3:
            return (232, 186, 82) if a + b > 0.2 else (52, 112, 150)
        return tone((172, 56, 40) if max(a, b) < 0.42 else (232, 186, 82), 0.9 + 0.16 * noise(x, y, 9, 9, 275))
    if abs(x - 0.5) > 0.42 or y < 0.08:                      # Brettertuer
        return tone((222, 210, 186), 0.72 + 0.35 * noise(x, y, 20, 6, 276))
    if abs(y - 0.3) < 0.035 or abs(y - 0.78) < 0.035 or abs((x - 0.5) * 0.6 + (y - 0.54) * 0.95) < 0.03 and 0.3 < y < 0.78:
        return tone((112, 76, 46), 0.9)
    return tone(planks(x, y), 0.95)


def cell(number):
    paint, inner = globals()[NAMES[number]], CELL - 2 * PAD
    whole = number < 13 or 16 <= number < 22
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
        cells = pool.map(cell, range(GRID * ROWS), 1)
    raw = b"".join(b"\0" + b"".join(cells[r * GRID + c][j] for c in range(GRID)) for r in range(ROWS) for j in range(CELL))
    chunk = lambda kind, body: struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))
    TARGET.parent.mkdir(parents=True, exist_ok=True)
    TARGET.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, TALL, 8, 2, 0, 0, 0))
                       + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))
    print(TARGET, TARGET.stat().st_size)


if __name__ == "__main__":
    main()
