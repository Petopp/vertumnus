#!/usr/bin/env python3
"""Zeichnet die gemeinsame Texturtafel der Fahrzeuge, Geschuetze, Laeufer und Flugzeuge. Alles selbst berechnet.

Aufruf: python3 -B tools/vehicle_textures.py"""
from math import atan2, floor, hypot, pi, sin
from pathlib import Path

import fleet_textures as sheet
from building_textures import chance, mix, noise, rough, tone
from fleet_textures import beam, cloth, deck, glass_parts, grip, plaster, ribs, split, steel, steel_parts, strake

NAMES = ["strake", "deck", "beam", "skin", "steel", "grip", "tread", "camo",
         "cloth", "ribs", "plaster", "wheels", "steel_parts", "glass_parts", "marks", "canvas"]


def skin(x, y):
    """Flugzeughaut: Blechstoesse mit Nietreihen."""
    a, b = x * 3 % 1, y * 3 % 1
    k = 0.94 + 0.07 * (rough(x, y, 5, 501) - 0.5) + 0.04 * (chance(floor(x * 3), floor(y * 3), 502) - 0.5)
    if min(a, b) < 0.022:
        k *= 0.8
    elif (min(abs(a - 0.07), abs(b - 0.07)) < 0.012) and (x * 60 + y * 60) % 1 < 0.45:
        k *= 0.88
    return tone((240, 242, 244), k)


def tread(x, y):
    """Kettenglieder, laufen in y-Richtung."""
    f = y * 6 % 1
    k = 0.42 if f < 0.16 else 1.0 if f < 0.55 else 0.72
    if abs(x - 0.5) < 0.09:
        k *= 0.7
    if min(x, 1 - x) < 0.06:
        k *= 0.6
    return tone((120, 116, 110), k * (0.85 + 0.3 * rough(x, y, 9, 511)))


def camo(x, y):
    """Fleckenmuster in Graustufen, wird im Modell eingefaerbt."""
    a, b = rough(x, y, 3, 521), rough(x, y, 4, 522)
    k = 0.62 if a > 0.56 else 1.12 if b > 0.58 else 0.9
    return tone((226, 226, 222), k * (0.96 + 0.07 * noise(x, y, 60, 60, 523)))


def canvas(x, y):
    k = 0.86 + 0.1 * sin(x * 4 * pi * 2) + 0.1 * (rough(x, y, 5, 531) - 0.5) + 0.04 * noise(x, y, 90, 90, 532)
    return tone((214, 202, 172), k)


def wheels(x, y):
    left, top, x, y = split(x, y)
    r, a = hypot(x - 0.5, y - 0.5) * 2, atan2(y - 0.5, x - 0.5) / (2 * pi) % 1
    if left and top:                                         # Laufrolle
        if r > 0.8:
            return tone((46, 46, 48), 0.9 + 0.2 * noise(x, y, 40, 40, 541))
        k = 0.55 if 0.66 < r or r < 0.1 else 0.7 if 0.36 < r < 0.42 else 1.0
        if 0.5 < r < 0.62 and a * 8 % 1 < 0.42:
            k = 0.35
        return tone((190, 190, 184), k)
    if top:                                                  # Gummireifen
        if r > 0.6:
            return tone((44, 44, 46), 0.8 if a * 24 % 1 < 0.3 and r > 0.88 else 1.05)
        return tone((200, 200, 192), 0.5 if r < 0.16 or r > 0.54 else 0.6 if 0.3 < r < 0.4 and a * 6 % 1 < 0.35 else 1.0)
    if left:                                                 # Kettenrad
        if r > 0.86 and a * 14 % 1 < 0.5:
            return (38, 38, 40)
        return tone((178, 178, 172), 0.4 if 0.5 < r < 0.74 and a * 7 % 1 < 0.45 else 0.55 if r < 0.14 else 0.9)
    if r > 0.93:                                             # Triebwerksoeffnung
        return (168, 172, 176)
    return (150, 156, 160) if r < 0.2 else tone((84, 92, 100), 0.45 + 0.75 * (a * 18 % 1))


def marks(x, y):
    left, top, x, y = split(x, y)
    if left and top:                                         # Lueftungsgitter
        if max(abs(x - 0.5), abs(y - 0.5)) > 0.45:
            return (198, 198, 194)
        return tone((150, 152, 150), 0.32 if y * 8 % 1 < 0.5 else 1.1)
    if top:                                                  # Warnstreifen
        return (232, 186, 52) if (x * 4 + y * 4) % 1 < 0.5 else (40, 40, 42)
    if left:                                                 # Luke
        d = hypot(x - 0.5, y - 0.5)
        return (214, 214, 210) if d > 0.45 else (96, 98, 98) if d > 0.4 or abs(y - 0.5) < 0.04 and abs(x - 0.5) < 0.16 else (188, 188, 184)
    d = max(abs(x - 0.5), abs(y - 0.5))                      # Holzkiste
    if d > 0.4 or abs(abs(x - 0.5) - abs(y - 0.5)) < 0.05:
        return tone((156, 112, 68), 0.85 + 0.25 * rough(x, y, 9, 422))
    return tone((190, 146, 94), (0.6 if y * 5 % 1 < 0.08 else 0.9) + 0.15 * noise(x, y, 5, 40, 423))


# Der Zeichner in fleet_textures sucht die Felder nach Namen; hier bekommt er diese Tafel.
sheet.NAMES = NAMES
sheet.TARGET = Path(__file__).resolve().parents[1] / "assets/vehicles/textures/fahrzeuge.png"
for name in ("skin", "tread", "camo", "canvas", "wheels", "marks"):
    setattr(sheet, name, globals()[name])

if __name__ == "__main__":
    from multiprocessing import set_start_method
    set_start_method("fork")
    sheet.main()
