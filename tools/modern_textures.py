#!/usr/bin/env python3
"""Zeichnet die Texturtafel der Gebaeude ab Epoche 8: 4 x 6 Felder, alles selbst berechnet.

Aufruf: python3 -B tools/modern_textures.py"""
from math import atan2, floor, hypot, pi, sin
from pathlib import Path

import building_textures as sheet
from building_textures import ashlar, beam, brick, chance, cloth, concrete, glaze, marble, metal, mix, mosaic, noise, pantile, paving, planks, rough, slate, tone

NAMES = ["ashlar", "brick", "concrete", "plaster", "slate", "pantile", "metal", "planks",
         "beam", "paving", "cloth", "glaze", "marble", "mosaic", "curtain", "panel",
         "asphalt", "field", "grass", "siding", "panes", "gates", "tech", "signs"]
GLASS = (74, 112, 146)


def quarter(x, y):
    return x < 0.5, y < 0.5, x * 2 % 1, y * 2 % 1


def glass(x, y, seed):
    """Fensterglas mit Spiegelung."""
    k = 0.8 + 0.5 * (1 - y) + (0.22 if 0.28 < (x + y * 0.6) % 1 < 0.42 else 0) + 0.12 * (rough(x, y, 4, seed) - 0.5)
    return tone(GLASS, k)


def plaster(x, y):
    return tone((240, 236, 228), 0.93 + 0.1 * (rough(x, y, 4, 801) - 0.4) + 0.03 * noise(x, y, 90, 90, 802))


def siding(x, y):
    f = y * 9 % 1
    k = (0.68 if f > 0.9 else 1.03 if f < 0.12 else 0.97) + 0.05 * (noise(x, y, 4, 60, 811) - 0.5)
    return tone((240, 238, 232), k * (0.82 if abs((x + chance(floor(y * 9), 812)) % 1 - 0.5) < 0.004 else 1.0))


def curtain(x, y):
    """Glasfassade: 4 x 4 Felder mit Bruestung und Rahmen."""
    i, j = floor(x * 4), floor(y * 4)
    a, b = x * 4 % 1, y * 4 % 1
    if a < 0.07 or b < 0.06:
        return tone((196, 202, 206), 0.95 + 0.06 * noise(x, y, 40, 40, 821))
    if b > 0.76:
        return tone((92, 116, 136), 0.94 + 0.08 * rough(x, y, 6, 822))
    if chance(i, j, 823) < 0.16:
        return tone((246, 214, 140), 0.92 + 0.14 * b)
    return glass(a, b, 824)


def panel(x, y):
    """Zukunftsplatten: versetzte Fugen, einzelne Leuchtlinien."""
    row = floor(y * 3)
    a, b = (x * 2 + 0.5 * (row % 2)) % 1, y * 3 % 1
    n = chance(floor(x * 2 + 0.5 * (row % 2)) % 2, row, 831)
    if min(a, 1 - a) < 0.012 or min(b, 1 - b) < 0.018:
        return (112, 124, 140)
    if n > 0.7 and 0.44 < b < 0.5 and 0.15 < a < 0.85:
        return (132, 236, 250)
    k = 0.93 + 0.07 * n + 0.04 * (rough(x, y, 5, 832) - 0.5) + (0.03 if b < 0.08 else 0)
    return tone((196, 205, 218), k)


def asphalt(x, y):
    k = 0.86 + 0.18 * rough(x, y, 5, 841) + 0.14 * (noise(x, y, 150, 150, 842) - 0.5)
    return tone((104, 105, 108), k * (0.8 if abs(rough(x, y, 3, 843) - 0.5) < 0.006 else 1.0))


def field(x, y):
    """Ackerreihen in y-Richtung."""
    f = x * 7 % 1
    leaf = noise(x, y, 42, 30, 851)
    if 0.24 < f < 0.76 and leaf > 0.3 + abs(f - 0.5) * 1.3:
        return tone((108, 150, 58), 0.72 + 0.6 * leaf)
    return tone((122, 88, 58), 0.7 + 0.35 * rough(x, y, 9, 852) + 0.12 * sin(f * 2 * pi))


def grass(x, y):
    return tone((112, 146, 70), 0.68 + 0.4 * rough(x, y, 6, 861) + 0.24 * (noise(x, y, 70, 70, 862) - 0.3))


def panes(x, y):
    left, top, x, y = quarter(x, y)
    if left and top:                                         # Sprossenfenster
        if min(x, 1 - x) < 0.09 or min(y, 1 - y) < 0.06 or abs(x - 0.5) < 0.03 or abs(y - 0.4) < 0.025:
            return (238, 236, 228)
        return glass(x, y, 871)
    if top:                                                  # Fensterband
        if min(x, 1 - x) < 0.02 or min(y, 1 - y) < 0.08 or x * 4 % 1 < 0.045:
            return (206, 210, 212)
        return (246, 216, 146) if chance(floor(x * 4), 872) < 0.2 else glass(x * 4 % 1, y, 873)
    if left:                                                 # Schaufenster mit Tuer
        if min(x, 1 - x) < 0.03 or y < 0.06 or y > 0.95 or abs(x - 0.36) < 0.02 or abs(x - 0.64) < 0.02 or abs(y - 0.24) < 0.02 or abs(x - 0.5) < 0.008:
            return (70, 74, 80)
        return tone((250, 220, 160), 0.8 + 0.3 * (1 - y)) if 0.38 < x < 0.62 else glass(x, y, 874)
    d = max(abs(x - 0.5) * 2, abs(y - 0.5) * 2, (abs(x - 0.5) + abs(y - 0.5)) * 1.45)   # Leuchtfenster der Zukunft
    return (96, 108, 124) if d > 0.92 else (240, 252, 255) if d > 0.8 else tone((92, 206, 232), 0.7 + 0.5 * (1 - y))


def gates(x, y):
    left, top, x, y = quarter(x, y)
    if left and top:                                         # Fluegeltuer mit Oberlicht
        if min(x, 1 - x) < 0.07 or y < 0.05 or abs(y - 0.24) < 0.02:
            return (232, 228, 218)
        if y < 0.24:
            return glass(x, y * 4, 881)
        a, b = x * 2 % 1, (y - 0.24) / 0.76 * 2 % 1
        rim = min(abs(a - 0.2), abs(a - 0.8), abs(b - 0.15), abs(b - 0.85)) < 0.03 and 0.17 < a < 0.83 and 0.12 < b < 0.88
        return (212, 176, 84) if abs(abs(x - 0.5) - 0.07) < 0.022 and abs(y - 0.64) < 0.03 else tone((92, 52, 36), 0.5 if abs(x - 0.5) < 0.012 else 0.75 if rim else 1.0 + 0.15 * noise(x, y, 9, 40, 882))
    if top:                                                  # Rolltor
        if min(x, 1 - x) < 0.05 or y < 0.06:
            return (88, 92, 98)
        return tone((186, 190, 192), 0.72 if y * 11 % 1 < 0.12 else 0.94 + 0.1 * (y * 11 % 1))
    if left:                                                 # Hallentor mit Warnstreifen
        if y > 0.9:
            return (236, 188, 48) if (x * 8 + y * 4) % 1 < 0.5 else (40, 40, 42)
        a = x * 4 % 1
        if y < 0.05 or a < 0.05:
            return (70, 76, 82)
        return glass(a, y * 5 % 1, 883) if 0.16 < y < 0.32 and 0.16 < a < 0.88 else tone((132, 146, 156), 0.86 if a * 5 % 1 < 0.14 else 1.0)
    d = max(abs(x - 0.5) * 2, 1 - y * 1.0 if y < 0.0 else 0)   # Schleuse
    if d > 0.88 or y < 0.07:
        return (118, 236, 250) if 0.88 < d < 0.93 or 0.045 < y < 0.07 else (112, 122, 138)
    zig = 0.5 + (0.06 if 0.35 < y < 0.65 else 0)
    return (52, 60, 72) if abs(x - zig) < 0.012 else (250, 190, 70) if abs(y - 0.5) < 0.025 and abs(x - 0.5) < 0.3 else tone((176, 186, 200), 0.9 + 0.14 * (1 - y))


def tech(x, y):
    left, top, x, y = quarter(x, y)
    if left and top:                                         # Solarzellen
        a, b = x * 4 % 1, y * 4 % 1
        return (196, 206, 214) if min(x, 1 - x, y, 1 - y) < 0.03 else (104, 132, 172) if a < 0.07 or b < 0.07 else tone((34, 58, 112), 0.9 + 0.5 * ((a + b) % 1) * 0.5)
    if top:                                                  # Lueftung
        return (120, 126, 130) if min(x, 1 - x, y, 1 - y) < 0.07 else tone((158, 164, 168), 0.35 + 0.7 * (y * 8 % 1))
    if left:                                                 # Anzeige
        if min(x, 1 - x, y, 1 - y) < 0.05:
            return (60, 68, 80)
        bar = 0.25 + 0.55 * chance(floor(x * 8), 891)
        return (110, 240, 250) if 1 - y < bar and 0.15 < x * 8 % 1 < 0.85 else (18, 44, 66) if y * 8 % 1 > 0.06 else (32, 84, 108)
    if min(x, 1 - x) < 0.06 or min(y, 1 - y) < 0.24:         # Schiessscharte
        return tone((150, 150, 144), 0.8 + 0.3 * rough(x, y, 6, 892))
    return (20, 20, 22) if min(y, 1 - y) > 0.34 else (92, 92, 88)


def signs(x, y):
    left, top, x, y = quarter(x, y)
    if left and top:
        return tone((232, 184, 74), 0.9 + 0.2 * rough(x, y, 5, 901))
    if top:                                                  # gruenes Kreuz
        a, b = abs(x - 0.5), abs(y - 0.5)
        return (34, 142, 84) if max(a, b) < 0.33 and min(a, b) < 0.115 else (246, 248, 246)
    if left:                                                 # Zahnrad mit Stern
        r, t = hypot(x - 0.5, y - 0.5) * 2, atan2(y - 0.5, x - 0.5) / (2 * pi) % 1
        edge = 0.78 if t * 12 % 1 < 0.5 else 0.9
        return (52, 58, 68) if r > edge else (226, 190, 92) if r > 0.6 or r < 0.2 + 0.26 * abs(1 - 2 * ((t + 0.25) * 5 % 1)) else (52, 58, 68)
    r = hypot(x - 0.5, max(0.0, 0.42 - y)) * 2               # Bogenoeffnung
    return (30, 28, 30) if r < 0.74 else (222, 210, 186) if r < 0.9 else (240, 236, 228)


for name in ("plaster", "siding", "curtain", "panel", "asphalt", "field", "grass", "panes", "gates", "tech", "signs"):
    setattr(sheet, name, globals()[name])
draw = sheet.cell


def whole(number):
    """Die letzten vier Felder sind Bildtafeln, alle anderen Kacheln."""
    paint, inner = getattr(sheet, NAMES[number]), sheet.CELL - 2 * sheet.PAD
    rows = []
    for j in range(sheet.CELL):
        row = bytearray()
        for i in range(sheet.CELL):
            x, y = (i - sheet.PAD + 0.5) / inner, (j - sheet.PAD + 0.5) / inner
            row += bytes(paint(x % 1, y % 1) if number < 20 else paint(min(0.9999, max(0, x)), min(0.9999, max(0, y))))
        rows.append(bytes(row))
    return rows


if __name__ == "__main__":
    from multiprocessing import set_start_method
    set_start_method("fork")
    sheet.NAMES, sheet.cell = NAMES, whole
    sheet.TARGET = Path(__file__).resolve().parents[1] / "assets/buildings/textures/moderne.png"
    sheet.main()
