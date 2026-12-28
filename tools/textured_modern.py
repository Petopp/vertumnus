#!/usr/bin/env python3
"""Baut alle Gebaeude ab Epoche 8 fuer die fuenf Bauregionen. Alles selbst entworfen.

Aufruf: python3 -B tools/textured_modern.py [region/name ...]     (Beispiel: east_asia/house_10)
Vier Zeitstufen: 0 = Epoche 8-9 (Manufaktur und Dampf), 1 = 10-11 (Weltkriege), 2 = 12-13 (Atom- und Digitalzeit), 3 = 14-15 (Zukunft).
Der Eingang liegt bei +Z, bei Haefen das Wasser."""
from math import cos, pi, sin, tau
from pathlib import Path
import sys

import modern_textures as board
import textured_buildings as kit

kit.NAMES = board.NAMES
kit.TILE = {"ashlar": 1.0, "brick": 1.0, "concrete": 1.5, "plaster": 1.6, "slate": 1.0, "pantile": 1.0, "metal": 1.1, "planks": 0.9, "beam": 0.7, "paving": 1.3, "cloth": 0.8,
            "glaze": 0.8, "marble": 1.2, "mosaic": 0.75, "curtain": 1.35, "panel": 1.5, "asphalt": 1.8, "field": 1.1, "grass": 1.1, "siding": 1.0}
kit.PARTS = {name: (cell, a / 2, b / 2, a / 2 + .5, b / 2 + .5) for cell, names in
             {"panes": ("sash", "strip", "shop", "lit"), "gates": ("double", "roller", "hangar", "airlock"), "tech": ("solar", "vent", "screen", "slot"), "signs": ("gold", "cross", "emblem", "arch")}.items()
             for name, (a, b) in zip(names, ((0, 0), (1, 0), (0, 1), (1, 1)))}
from textured_regions import BACK, EAST, FRONT, SIDE, WEST, walls  # noqa: E402  (braucht die Tafel von oben)

FOLDER = Path(__file__).resolve().parents[1] / "assets/buildings"
GLOW, IRON, DARK, STEEL = (0.45, 0.95, 1.0), (0.3, 0.32, 0.35), (0.16, 0.17, 0.19), (0.62, 0.66, 0.7)
RED, SAND, CLAY, OCHRE, CREAM, TURQUOISE, GREY = (0.72, 0.2, 0.14), (1.0, 0.9, 0.7), (0.9, 0.7, 0.5), (1.0, 0.82, 0.55), (1.0, 0.96, 0.86), (0.2, 0.72, 0.72), (0.46, 0.52, 0.58)
YELLOW, OLIVE, GREEN = (0.95, 0.72, 0.15), (0.42, 0.46, 0.3), (0.55, 0.8, 0.45)
CIRCLE = [(0.5 + 0.5 * cos(-i * tau / 14), 0.5 + 0.5 * sin(-i * tau / 14)) for i in range(14)]


def spread(long, step, skip=None, gap=0.5):
    n = max(1, int((long - 0.2) / step))
    offs = [(i - (n - 1) / 2) * step for i in range(n)]
    return [o for o in offs if skip is None or abs(o - skip) > gap]


class Style:
    """Bauweise einer Region in einer Zeitstufe."""
    WALLS = {"europe": (("brick", 1.0), ("plaster", (1.0, 0.9, 0.7)), ("concrete", 1.1), ("panel", 1.0)),
             "mediterranean": (("plaster", OCHRE), ("plaster", CREAM), ("plaster", 1.0), ("panel", (1.0, 0.95, 0.84))),
             "central_asia": (("plaster", CLAY), ("brick", (1.0, 0.86, 0.6)), ("concrete", (1.0, 0.9, 0.74)), ("panel", (0.95, 0.9, 0.8))),
             "east_asia": (("plaster", 1.0), ("plaster", (0.95, 0.95, 0.92)), ("concrete", (1.05, 1.05, 1.05)), ("panel", (0.94, 0.97, 1.0))),
             "north_america": (("siding", 1.0), ("brick", (0.95, 0.75, 0.62)), ("concrete", (1.1, 1.08, 1.02)), ("panel", (0.92, 0.94, 0.98)))}

    def __init__(self, region, epoch):
        self.region, self.epoch = region, epoch
        self.e = 0 if epoch < 10 else 1 if epoch < 12 else 2 if epoch < 14 else 3
        self.wall, self.tint = self.WALLS[region][self.e]
        self.trim, self.trim_tint = [("marble", 1.0), ("marble", 0.95), ("metal", 1.1), ("panel", 0.8)][self.e]
        if region == "east_asia" and self.e < 2:
            self.trim, self.trim_tint = "beam", (1.0, 0.36, 0.24)
        self.roof_cell, self.roof_tint = {"europe": ("slate", 1.0), "mediterranean": ("pantile", 1.0), "central_asia": ("glaze", TURQUOISE), "east_asia": ("glaze", GREY), "north_america": ("slate", (0.85, 0.72, 0.6))}[region]
        self.paving = ("paving", "paving", "asphalt", "panel")[self.e]
        self.window = ("sash", "sash", "strip", "lit")[self.e]

    # --- Grundbausteine ---
    def ground(self, m, w, d, cell=None):
        m.box(0, 0, 0, w, 0.07, d, cell or self.paving, 0.9 if self.e < 3 else 0.72, taper=0.03)

    def windows(self, m, x, y, z, w, h, d, floors, faces="FBEW", skip=None, step=None, gap=0.5):
        """Fenster je Geschoss, mit Bank und Sturz bei alten Haeusern."""
        at, tall = walls(x, z, w, d), h / floors
        ww, wh = ((0.3, 0.6), (0.32, 0.5), (0.62, 0.4), (0.34, 0.36))[self.e]
        step = step or (0.56, 0.58, 0.72, 0.6)[self.e]
        for f in range(floors):
            low = y + tall * (f + (0.22 if self.e < 2 else 0.32))
            for q in faces:
                for off in spread(w if q in "FB" else d, step, skip if q == "F" and f == 0 else None, gap):
                    high = min(wh, tall * 0.62)
                    m.picture(at(q, off, low, 0.012), SIDE[q], ww, high, self.window)
                    if self.e < 2:
                        m.beam(at(q, off - ww * 0.62, low - 0.025, 0.02), at(q, off + ww * 0.62, low - 0.025, 0.02), 0.05, self.trim_tint, self.trim)
                        if self.region != "east_asia":
                            m.beam(at(q, off - ww * 0.56, low + high + 0.02, 0.015), at(q, off + ww * 0.56, low + high + 0.02, 0.015), 0.045, self.trim_tint, self.trim)

    def body(self, m, x, z, w, h, d, floors=2, door=0.0, y=0.05, faces="FBEW", glass=False, cell=None, tint=None, entry="double", size=0.62):
        """Baukoerper mit Sockel, Gesimsen, Fenstern, Tuer und Schmuck der Region."""
        cell, tint = cell or self.wall, tint or self.tint
        m.box(x, y, z, w + 0.07, 0.14, d + 0.07, "ashlar" if self.e < 2 else "concrete", 0.85)
        if glass and self.e >= 2:
            m.box(x, y, z, w, h, d, "curtain", {"mediterranean": (1.0, 0.95, 0.85), "central_asia": (0.85, 1.0, 0.95)}.get(self.region, 1.0) if self.e == 2 else (0.8, 1.0, 1.1), top="concrete")
            for a in (-1, 1):
                for b in (-1, 1):
                    m.box(x + a * w / 2, y, z + b * d / 2, 0.1, h, 0.1, self.wall, self.tint)
        else:
            m.box(x, y, z, w, h, d, cell, tint)
            self.windows(m, x, y, z, w, h, d, floors, faces, door, gap=size * 0.95)
        for f in range(1, floors + 1):
            if f == floors or self.e in (0, 2) and not glass:
                m.box(x, y + h * f / floors - 0.045, z, w + 0.1, 0.07, d + 0.1, self.trim, self.trim_tint, skip=())
        self.ornament(m, x, y, z, w, h, d)
        if door is not None:
            at = walls(x, z, w, d)
            part = entry if entry != "double" else ("double", "double", "shop", "airlock")[self.e]
            tall = min(size * 1.25, h / floors * 0.9)
            m.picture(at("F", door, y, 0.03), FRONT, size, tall, part)
            m.box(x + door, y + tall, z + d / 2 + 0.13, size + 0.16, 0.05, 0.26, self.trim, self.trim_tint, skip=())
            if self.e < 2:
                for s in (-1, 1):
                    m.beam((x + door + s * (size / 2 + 0.04), y, z + d / 2 + 0.22), (x + door + s * (size / 2 + 0.04), y + tall, z + d / 2 + 0.22), 0.06, self.trim_tint, self.trim)

    def ornament(self, m, x, y, z, w, h, d):
        at = walls(x, z, w, d)
        if self.e == 3:                                      # Leuchtband
            m.box(x, y + h * 0.5, z, w + 0.03, 0.04, d + 0.03, "plaster", {"central_asia": (0.3, 1.0, 0.8), "mediterranean": (1.0, 0.85, 0.5), "east_asia": (1.0, 0.5, 0.45)}.get(self.region, GLOW))
        elif self.region == "central_asia":
            m.box(x, y + h - 0.28, z, w + 0.05, 0.2, d + 0.05, "mosaic")
        elif self.region == "europe" and self.e < 2:         # Eckquader
            for a in (-1, 1):
                for b in (-1, 1):
                    for i in range(int(h / 0.24)):
                        m.box(x + a * w / 2, y + 0.02 + i * 0.24, z + b * d / 2, 0.16 if i % 2 else 0.22, 0.17, 0.22 if i % 2 else 0.16, "marble")
        elif self.region == "east_asia" and self.e < 2:      # rotes Balkenwerk
            for q, long in (("F", w), ("B", w), ("E", d), ("W", d)):
                n = max(2, round(long / 0.85))
                for i in range(n + 1):
                    off = -long / 2 + long * i / n
                    m.beam(at(q, off, y, 0.02), at(q, off, y + h, 0.02), 0.08, self.trim_tint)
        elif self.region == "east_asia":
            for a in (-1, 1):
                m.box(x + a * w / 2, y, z + d / 2, 0.09, h, 0.09, "beam", RED)
        elif self.region == "mediterranean" and self.e == 2:
            m.box(x, y + h, z, w + 0.2, 0.06, d + 0.2, "pantile", skip=())

    def roof(self, m, x, y, z, w, d, big=False, gear=True):
        """Dach der Region; y ist die Oberkante der Waende."""
        r, e, small = self.region, self.e, min(w, d)
        if r == "east_asia" and (e < 2 or big and e < 3):
            m.swept_roof(x, y, z, w, d, small * 0.42, tint=self.roof_tint, eave=0.24, ridge=max(0.0, w - d) + 0.2 if w >= d else 0.0, lift=0.15, rows=3, cols=4)
        elif r == "central_asia" and e < 3:
            m.box(x, y, z, w + 0.06, 0.12, d + 0.06, self.wall, self.tint, top="concrete")
            count = max(1, round(w / d)) if w >= d else 1
            for i in range(count):
                a = x + (i - (count - 1) / 2) * w / count
                q = small * (0.36 if big or e < 2 else 0.24)
                m.lathe(a, y + 0.1, z, [(q * 1.02, 0), (q * 1.02, 0.1)], "mosaic", 1.0, 14, 4)
                m.dome(a, y + 0.2, z, q, q * 1.15, "glaze", TURQUOISE, 14, 4, e == 0)
                m.gold(a, y + 0.2 + q * 1.12, z, 0.04, 0.16)
        elif e == 0 or e == 1 and r in ("europe", "mediterranean") and not big or e == 1 and r == "europe":
            high = small * {"europe": 0.55, "mediterranean": 0.24, "north_america": 0.5}[r]
            if r == "north_america":
                if w >= d:
                    m.gable(x, y, z, w, d, high, "slate", 0.12, wall=self.wall, tint=self.roof_tint, wall_tint=self.tint)
                else:
                    m.hip(x, y + 0.05, z, w, d, high, "slate", 0.12, tint=self.roof_tint)
            else:
                m.hip(x, y + 0.06, z, w, d, high, self.roof_cell, 0.13, ridge=max(0.0, w - d) * 0.9 if w > d else 0.0, tint=self.roof_tint)
            if r == "europe" and e == 0 and w > 1.2:         # Gauben
                for off in spread(w, 0.8):
                    if abs(off) < w * 0.36:
                        m.box(x + off, y + 0.12, z + d / 2 - 0.12, 0.28, 0.34, 0.3, "plaster")
                        m.picture((x + off, y + 0.16, z + d / 2 + 0.035), FRONT, 0.2, 0.26, "sash")
                        m.gable(x + off, y + 0.46, z + d / 2 - 0.12, 0.28, 0.3, 0.12, "slate", 0.04, 0.03)
        elif e < 3:
            for a, b, c, f in ((0, d / 2, w + 0.1, 0.08), (0, -d / 2, w + 0.1, 0.08), (w / 2, 0, 0.08, d), (-w / 2, 0, 0.08, d)):
                m.box(x + a, y, z + b, c, 0.16, f, self.trim if e == 1 else self.wall, self.trim_tint if e == 1 else self.tint)
            m.box(x, y, z, w, 0.03, d, "asphalt", 1.2)
            if gear:
                self.gear(m, x, y + 0.03, z, w, d)
        else:                                                # Zukunft: heller Rand, Kuppel oder Segel der Region
            m.box(x, y, z, w + 0.12, 0.08, d + 0.12, "panel", 0.85, taper=0.06)
            m.box(x, y - 0.02, z, w + 0.05, 0.05, d + 0.05, "plaster", GLOW)
            q = small * 0.36
            if r in ("mediterranean", "central_asia"):
                m.dome(x, y + 0.08, z, q, q * (0.8 if r == "mediterranean" else 1.25), "panel" if r == "mediterranean" else "glaze", 1.0 if r == "mediterranean" else TURQUOISE, 14, 3, r == "central_asia")
            elif r == "east_asia":
                m.swept_roof(x, y + 0.08, z, w * 0.8, d * 0.8, small * 0.26, "panel", (0.75, 0.82, 0.9), 0.2, max(0.0, w - d) * 0.8, 0.18, 3, 4, edge=(1.0, 0.4, 0.3))
            elif r == "europe":
                m.dome(x, y + 0.08, z, q, q * 0.75, "curtain", (0.8, 1.1, 1.2), 14, 3)
            else:
                m.box(x, y + 0.08, z, w * 0.6, 0.16, d * 0.6, "panel", 0.9, taper=0.08)
                m.round(x, y + 0.24, z, 0.05, 0.7, 0.012, "metal", 6, STEEL)
                m.round(x, y + 0.6, z, 0.09, 0.03, 0.09, "plaster", 8, GLOW, skip=())

    def gear(self, m, x, y, z, w, d):
        """Dachaufbauten: Lueftung, Solarflaeche, Antenne, Wasserbehaelter."""
        if w < 0.8 or d < 0.7:
            return
        a, b = w * 0.24, d * 0.18
        m.box(x - a, y, z - b, 0.34, 0.2, 0.28, "metal", 1.0)
        m.picture((x - a, y + 0.02, z - b + 0.143), FRONT, 0.3, 0.16, "vent")
        if self.e == 1:
            if self.region == "north_america":
                for s in (-1, 1):
                    for t in (-1, 1):
                        m.beam((x + a + s * 0.12, y, z - b + t * 0.12), (x + a + s * 0.12, y + 0.3, z - b + t * 0.12), 0.03, IRON, "metal")
                m.round(x + a, y + 0.28, z - b, 0.21, 0.34, 0.21, "planks", 10)
                m.round(x + a, y + 0.62, z - b, 0.24, 0.16, 0.0, "slate", 10)
        else:
            for i in range(max(1, int(w * 0.45 / 0.36))):
                c = (x + 0.12 + i * 0.36, y + 0.04, z + b)
                if c[0] < x + w / 2 - 0.2:
                    m.picture(c, FRONT, 0.32, 0.34, "solar", up=(0, 0.45, -0.89))
        m.beam((x + a, y, z - b * 1.6), (x + a, y + 0.6, z - b * 1.6), 0.025, IRON, "metal")

    def house(self, m, x, z, w, h, d, floors=2, **more):
        self.body(m, x, z, w, h, d, floors, **more)
        self.roof(m, x, 0.05 + h, z, w, d)

    def columns(self, m, x, z, w, h, count, deep=0.4, y=0.05):
        """Vorhalle mit Saeulen vor einer Front."""
        r = 0.075
        m.box(x, y, z + deep / 2, w + 0.2, 0.1, deep + 0.2, "ashlar" if self.e < 2 else "concrete")
        for i in range(count):
            a = x + (i - (count - 1) / 2) * w / max(1, count - 1)
            if self.region == "east_asia":
                m.round(a, y + 0.1, z + deep, r, h - 0.1, r, "beam", 8, (1.0, 0.36, 0.24))
            elif self.region in ("mediterranean", "central_asia") and self.e < 2 and i < count - 1:
                m.round(a, y + 0.1, z + deep, r, h - 0.1, r * 0.9, "marble", 8)
                m.picture((a + w / (count - 1) / 2, y + 0.1, z + 0.02), FRONT, w / (count - 1) * 0.8, h * 0.82, "arch")
            else:
                m.round(a, y + 0.1, z + deep, r * 1.1, h - 0.1, r * 0.92, "marble" if self.e < 2 else self.wall, 8)
        m.box(x, y + h, z + deep / 2, w + 0.3, 0.16, deep + 0.25, self.trim, self.trim_tint, skip=())
        if self.e < 2 and self.region in ("europe", "north_america"):
            for s in (-1, 1):                                # Dreiecksgiebel
                m.face([(x - w / 2 - 0.15, y + h + 0.16, z + deep / 2 + s * (deep / 2 + 0.12)), (x + w / 2 + 0.15, y + h + 0.16, z + deep / 2 + s * (deep / 2 + 0.12)), (x, y + h + 0.16 + w * 0.2, z + deep / 2 + s * (deep / 2 + 0.12))], "marble", outward=(0, 0, s))
                m.face([(x + s * (w / 2 + 0.2), y + h + 0.15, z - 0.05), (x + s * (w / 2 + 0.2), y + h + 0.15, z + deep + 0.17), (x, y + h + 0.18 + w * 0.2, z + deep + 0.17), (x, y + h + 0.18 + w * 0.2, z - 0.05)], "slate", outward=(s * 0.4, 1, 0))

    def tree(self, m, x, z, s=1.0):
        if self.region in ("europe", "north_america"):
            m.beam((x, 0.05, z), (x, 0.05 + 0.4 * s, z), 0.08 * s)
            for a, b, r in ((0, 0.62, 0.27), (0.14, 0.78, 0.19), (-0.13, 0.8, 0.18)):
                m.lathe(x + a * s, 0.05 + (b - r * 0.8) * s, z + a * 0.4 * s, [(0.06 * s, 0), (r * s, r * 0.6 * s), (r * 0.8 * s, r * 1.3 * s), (0, r * 1.7 * s)], "grass", 0.9, 8, 2)
        elif self.region == "east_asia":
            m.beam((x, 0.05, z), (x + 0.06 * s, 0.05 + 0.45 * s, z), 0.07 * s, 0.8)
            for a, b, r in ((0.05, 0.6, 0.26), (-0.15, 0.55, 0.17), (0.2, 0.72, 0.17)):
                m.lathe(x + a * s, 0.05 + (b - r * 0.6) * s, z + b * 0.1 * s, [(0.05 * s, 0), (r * s, r * 0.5 * s), (r * 0.7 * s, r * s), (0, r * 1.2 * s)], "plaster", (0.98, 0.62, 0.7), 8, 2)
        else:
            m.round(x, 0.05, z, 0.05 * s, 0.12 * s, 0.05 * s, "beam", 6)
            m.lathe(x, 0.14 * s, z, [(0.07 * s, 0), (0.15 * s, 0.24 * s), (0.11 * s, 0.7 * s), (0, 1.15 * s)], "grass", 0.75, 8, 2)

    def lamp(self, m, x, z, h=0.75):
        m.beam((x, 0.05, z), (x, 0.05 + h, z), 0.03, IRON, "metal")
        m.gold(x, h - 0.02, z, 0.05, 0.14)

    def hall(self, m, x, z, w, h, d, arch=False, part=None, stripe=False, y=0.05, size=None):
        """Werkhalle mit grossem Tor nach vorn; arch: Rundbogendach."""
        wall, tint = (self.wall, self.tint) if self.e != 1 or self.region != "europe" else ("brick", 0.95)
        m.box(x, y, z, w, h, d, wall, tint)
        m.box(x, y, z, w + 0.06, 0.14, d + 0.06, "concrete", 0.85)
        at = walls(x, z, w, d)
        for q in "EW":
            for off in spread(d, 0.62):
                m.picture(at(q, off, y + h * 0.5, 0.012), SIDE[q], 0.5, h * 0.3, "strip")
        gate = size or min(w * 0.62, h * 1.1)
        m.picture(at("F", 0, y, 0.02), FRONT, gate, min(gate * 0.85, h * 0.92), part or ("double", "hangar", "hangar", "airlock")[self.e])
        cell, rt = (self.roof_cell, self.roof_tint) if self.e == 0 else ("metal", {"central_asia": (0.6, 0.95, 0.92), "mediterranean": (1.0, 0.78, 0.62), "east_asia": (0.75, 0.82, 0.88)}.get(self.region, 0.95)) if self.e < 3 else ("panel", 0.9)
        if arch or self.e == 3:
            ring = [(w / 2 * 1.04 * cos(i * pi / 9), w * (0.26 if not arch else 0.4) * sin(i * pi / 9)) for i in range(10)]
            for i, (a, b) in enumerate(zip(ring, ring[1:])):
                m.face([(x + a[0], y + h + a[1], z - d / 2 - 0.05), (x + a[0], y + h + a[1], z + d / 2 + 0.05), (x + b[0], y + h + b[1], z + d / 2 + 0.05), (x + b[0], y + h + b[1], z - d / 2 - 0.05)], cell, rt, outward=(a[0] + b[0], a[1] + b[1] + 0.1, 0))
                if stripe and i == 4:
                    m.face([(x + a[0], y + h + a[1] + 0.012, z - d * 0.3), (x + a[0], y + h + a[1] + 0.012, z + d * 0.3), (x + b[0], y + h + b[1] + 0.012, z + d * 0.3), (x + b[0], y + h + b[1] + 0.012, z - d * 0.3)], "cloth", player=True, outward=(0, 1, 0))
            for s in (-1, 1):
                m.face([(x + a, y + h + b, z + s * d / 2) for a, b in ring], wall, tint, outward=(0, 0, s))
        elif self.region == "east_asia" and self.e == 0:
            self.roof(m, x, y + h, z, w, d)
        elif self.e == 1 and w > 1.4:                        # Saegezahndach
            n = max(2, round(w / 0.8))
            for i in range(n):
                a, b = x - w / 2 + w * i / n, x - w / 2 + w * (i + 1) / n
                top = y + h + 0.42
                m.face([(a, y + h, z - d / 2 - 0.05), (a, y + h, z + d / 2 + 0.05), (b, top, z + d / 2 + 0.05), (b, top, z - d / 2 - 0.05)], cell, rt, outward=(-0.4, 1, 0))
                m.face([(b, y + h, z - d / 2), (b, y + h, z + d / 2), (b, top, z + d / 2), (b, top, z - d / 2)], "curtain", outward=(1, 0, 0))
                for s in (-1, 1):
                    m.face([(a, y + h, z + s * d / 2), (b, y + h, z + s * d / 2), (b, top, z + s * d / 2)], wall, tint, outward=(0, 0, s))
        else:
            if w >= d:
                m.gable(x, y + h, z, w, d, d * 0.28, cell, 0.1, wall=wall, stripe=stripe, tint=rt, wall_tint=tint)
            else:
                m.hip(x, y + h + 0.05, z, w, d, w * 0.3, cell, 0.1, tint=rt)

    def flag(self, m, x, z, tall=1.3, y=0.05, w=0.5):
        m.flag(x, y, z, tall, w, abs(w) * 0.62)

    def tower(self, m, x, z, w, h, y=0.05, clock=False):
        """Schlanker Turm im Stil der Region."""
        m.box(x, y, z, w, h, w, self.wall, self.tint)
        m.box(x, y + h * 0.7, z, w + 0.08, 0.06, w + 0.08, self.trim, self.trim_tint, skip=())
        at = walls(x, z, w, w)
        for q in "FBEW":
            m.picture(at(q, 0, y + h * 0.74, 0.015), SIDE[q], w * 0.62, w * 0.62, "emblem" if clock else self.window, CIRCLE if clock else None)
            m.picture(at(q, 0, y + h * 0.36, 0.012), SIDE[q], w * 0.4, h * 0.2, self.window)
        if self.region == "europe" and self.e < 2:
            m.hip(x, y + h + 0.06, z, w, w, w * 1.5, "slate", 0.07)
        else:
            self.roof(m, x, y + h, z, w, w, True, False)


# --- Zubehoer ---
def gun(m, x, y, z, angle=0.0, s=1.0, up=0.25, tint=IRON, twin=False):
    """Geschuetzrohr auf Drehkranz; Winkel 0 zeigt nach vorn."""
    m.round(x, y, z, 0.2 * s, 0.1 * s, 0.17 * s, "metal", 10, tint)
    m.round(x, y + 0.1 * s, z, 0.14 * s, 0.13 * s, 0.1 * s, "metal", 8, tint)
    c, a = cos(up), (sin(angle), cos(angle))
    for o in ((-0.06, 0.06) if twin else (0,)):
        p = (x + a[1] * o * s, y + 0.18 * s, z - a[0] * o * s)
        q = tuple(p[k] + 0.75 * s * (a[0] * c, sin(up), a[1] * c)[k] for k in range(3))
        m.beam(p, q, 0.075 * s, tint, "metal")
        m.beam(tuple(q[k] - 0.1 * s * (a[0] * c, sin(up), a[1] * c)[k] for k in range(3)), q, 0.11 * s, tint, "metal")


def dish(m, x, y, z, r, tint=1.0):
    m.beam((x, y, z), (x, y + r * 0.9, z), r * 0.18, STEEL, "metal")
    mid, n = (x, y + r * 1.15, z), kit.unit((0.3, 0.6, 0.75))
    a = kit.unit(kit.cross(n, (0, 1, 0)))
    b = kit.cross(n, a)
    ring = lambda q, back: [tuple(mid[k] + n[k] * back + q * (a[k] * cos(i * tau / 12) + b[k] * sin(i * tau / 12)) for k in range(3)) for i in range(12)]
    rows = [ring(r, 0.0), ring(r * 0.6, -r * 0.24), ring(0.02, -r * 0.36)]
    for s in (1, -1):
        for p, q in zip(rows, rows[1:]):
            for i in range(12):
                j = (i + 1) % 12
                m.face([p[i], p[j], q[j], q[i]], "plaster", tint, outward=tuple(c * s for c in n))
    m.beam(rows[2][0], tuple(mid[k] + n[k] * r * 0.45 for k in range(3)), r * 0.07, IRON, "metal")


def crane(m, x, z, h=2.0, reach=1.2, y=0.05, angle=0.0, tint=YELLOW):
    """Portalkran mit Ausleger."""
    m.place(x, 0, z, angle)
    for a in (-0.3, 0.3):
        for b in (-0.3, 0.3):
            m.beam((a, y, b), (a * 0.6, y + h * 0.55, b * 0.6), 0.06, tint, "metal")
    m.box(0, y + h * 0.55, 0, 0.5, 0.08, 0.5, "metal", tint, skip=())
    m.box(-0.05, y + h * 0.6, 0, 0.42, 0.34, 0.36, "metal", tint, skip=())
    m.picture((-0.05, y + h * 0.6 + 0.08, 0.183), FRONT, 0.34, 0.2, "strip")
    tip = (reach, y + h * 1.05, 0)
    m.beam((0.05, y + h * 0.7, 0), tip, 0.07, tint, "metal")
    m.beam((-0.1, y + h * 0.95, 0), tip, 0.03, IRON, "metal")
    m.beam((-0.1, y + h * 0.75, 0), (-0.1, y + h * 0.97, 0), 0.05, tint, "metal")
    m.beam(tip, (reach, y + h * 0.5, 0), 0.02, IRON, "metal")
    m.box(reach, y + h * 0.5 - 0.2, 0, 0.36, 0.2, 0.22, "metal", (0.7, 0.36, 0.25), skip=())
    m.place()


def truck(m, x, z, angle=0.0, tint=OLIVE, load=True, s=1.0, sign=None):
    m.place(x, 0.05, z, angle)
    m.box(0, 0.09 * s, 0, 0.92 * s, 0.07 * s, 0.32 * s, "metal", IRON, skip=())
    m.box(0.32 * s, 0.12 * s, 0, 0.24 * s, 0.28 * s, 0.34 * s, "plaster", tint)
    m.picture((0.443 * s, 0.24 * s, 0), EAST, 0.28 * s, 0.13 * s, "strip")
    if load:
        m.box(-0.14 * s, 0.14 * s, 0, 0.6 * s, 0.32 * s, 0.36 * s, "plaster", tint if sign else kit.mul(tint, 0.85))
        for side, right in ((1, FRONT), (-1, BACK)):
            if sign:
                m.picture((-0.14 * s, 0.17 * s, side * 0.183 * s), right, 0.24 * s, 0.24 * s, sign)
            else:
                m.face([(-0.36 * s, 0.24 * s, side * 0.183 * s), (0.08 * s, 0.24 * s, side * 0.183 * s), (0.08 * s, 0.36 * s, side * 0.183 * s), (-0.36 * s, 0.36 * s, side * 0.183 * s)], "cloth", player=True, outward=(0, 0, side))
    for a in (-0.3, 0.3):
        for b in (-1, 1):
            disc(m, a * s, 0.09 * s, b * 0.17 * s, 0.09 * s, b)
    m.place()


def disc(m, x, y, z, r, side):
    ring = [(x + r * cos(i * tau / 10), y + r * sin(i * tau / 10)) for i in range(10)]
    m.face([(a, b, z + side * 0.03) for a, b in ring], "plaster", DARK, outward=(0, 0, side))
    for (a, b), (c, d) in zip(ring, ring[1:] + ring[:1]):
        m.face([(a, b, z - 0.03), (c, d, z - 0.03), (c, d, z + 0.03), (a, b, z + 0.03)], "plaster", DARK, outward=((a + c) / 2 - x, (b + d) / 2 - y, 0))
    m.face([(x + (a - x) * 0.5, y + (b - y) * 0.5, z + side * 0.034) for a, b in ring], "metal", STEEL, outward=(0, 0, side))


def sandbags(m, x, z, r=0.5, a0=0.0, a1=pi, y=0.05, rows=2):
    n = max(3, int(r * abs(a1 - a0) / 0.24))
    for row in range(rows):
        for i in range(n - row % 2):
            a = a0 + (a1 - a0) * (i + 0.5 + 0.5 * (row % 2)) / n
            t = (-sin(a), cos(a))
            p = (x + r * cos(a), y + 0.05 + row * 0.1, z + r * sin(a))
            m.beam((p[0] - t[0] * 0.11, p[1], p[2] - t[1] * 0.11), (p[0] + t[0] * 0.11, p[1], p[2] + t[1] * 0.11), 0.11, SAND, "plaster")


def stack(m, x, z, h, r=0.16, y=0.05, cell="brick", band=True):
    m.round(x, y, z, r * 1.35, 0.3, r * 1.25, cell, 10)
    m.round(x, y, z, r, h, r * 0.7, cell, 10, top="asphalt")
    m.round(x, y + h - 0.08, z, r * 0.84, 0.1, r * 0.84, "metal", 10, IRON, skip=(), top="asphalt")
    if band:
        m.round(x, y + h * 0.74, z, r * 0.84, 0.14, r * 0.8, "cloth", 10, player=True)


def silo(m, x, z, r, h, y=0.05, cell="metal", tint=1.05):
    m.round(x, y, z, r, h, r, cell, 14, tint)
    m.lathe(x, y + h, z, [(r * 1.03, 0), (r * 0.8, r * 0.3), (r * 0.35, r * 0.52), (0, r * 0.56)], cell, tint, 14, 4)
    m.beam((x, y, z + r + 0.02), (x, y + h, z + r + 0.02), 0.05, IRON, "metal")


def crates(m, x, z, y=0.05):
    for a, b, c, s in ((0, 0, 0, 0.3), (0.34, 0.04, 0, 0.26), (0.05, 0.02, 0.3, 0.24)):
        m.box(x + a, y + c, z + b, s, s, s, "planks", 1.15)


def missile(m, x, y, z, h=1.0, r=0.08, tint=(0.95, 0.95, 0.93)):
    m.round(x, y, z, r, h * 0.78, r, "plaster", 8, tint)
    m.round(x, y + h * 0.78, z, r, h * 0.22, 0.0, "plaster", 8, (0.85, 0.25, 0.18))
    m.round(x, y + h * 0.4, z, r * 1.04, h * 0.1, r * 1.04, "cloth", 8, player=True)
    for i in range(4):
        a = i * pi / 2 + pi / 4
        m.beam((x + cos(a) * r, y + h * 0.02, z + sin(a) * r), (x + cos(a) * r * 2.2, y + h * 0.02, z + sin(a) * r * 2.2), 0.03, IRON, "metal", deep=0.2)


def pylon(m, x, z, h, r=0.14, y=0.05):
    """Energiesaeule der Zukunft."""
    m.round(x, y, z, r * 1.5, 0.14, r * 1.2, "panel", 8, 0.8)
    m.round(x, y + 0.14, z, r * 0.62, h - 0.3, r * 0.62, "plaster", 8, GLOW)
    for i in range(3):
        m.round(x, y + 0.14 + (h - 0.3) * (i + 0.5) / 3 - 0.06, z, r, 0.12, r, "panel", 8, 0.75, skip=())
    m.round(x, y + h - 0.18, z, r * 1.1, 0.18, r * 0.4, "panel", 8, 0.85)


def fence(m, x0, z0, x1, z1, h=0.4, y=0.05):
    n = max(1, round((abs(x1 - x0) + abs(z1 - z0)) / 0.45))
    for i in range(n + 1):
        p = (x0 + (x1 - x0) * i / n, z0 + (z1 - z0) * i / n)
        m.beam((p[0], y, p[1]), (p[0], y + h, p[1]), 0.04, STEEL, "metal")
    for k in (0.35, 0.65, 0.95):
        m.beam((x0, y + h * k, z0), (x1, y + h * k, z1), 0.018, STEEL, "metal")


def spots(points, build):
    for x, z in points:
        build(x, z)


# --- Entwuerfe ---
def settlement(k, m):
    k.ground(m, 4.0, 2.75)
    k.body(m, 0.1, -0.45, 1.9, 1.25, 1.15, 2, glass=k.e == 2)
    k.roof(m, 0.1, 1.3, -0.45, 1.9, 1.15, True)
    k.house(m, -1.42, -0.55, 0.78, 0.72, 0.85, 1, size=0.4)
    k.house(m, 1.52, -0.45, 0.72, 0.72, 0.95, 1, size=0.4)
    k.flag(m, 0.95, 0.95, 1.5)
    if k.e < 2:                                              # Brunnen
        m.lathe(-0.55, 0.05, 0.82, [(0.27, 0), (0.27, 0.2), (0.2, 0.2), (0.2, 0.1)], "ashlar", 1.0, 10, 2)
        m.round(-0.55, 0.12, 0.82, 0.2, 0.02, 0.2, "plaster", 10, (0.3, 0.6, 0.85))
        m.round(-0.55, 0.1, 0.82, 0.05, 0.42, 0.03, "marble", 6)
        truck(m, 1.35, 0.72, 0.4, (0.5, 0.33, 0.2), s=0.8) if k.e else crates(m, 1.3, 0.75)
    else:
        truck(m, -0.6, 0.85, 0.1, (0.9, 0.9, 0.92), s=0.85)
        (pylon(m, 1.5, 0.8, 0.9) if k.e == 3 else dish(m, 1.5, 0.05, 0.75, 0.32))
    spots(((-1.7, 0.75), (-1.2, 1.1), (1.8, 1.1)), lambda x, z: k.tree(m, x, z, 0.95))
    spots(((0.35, 0.72), (-1.0, 0.45)), lambda x, z: k.lamp(m, x, z))


def town_center(k, m):
    k.ground(m, 4.5, 4.0)
    tall = 1.35 if k.e < 2 else 1.6
    k.body(m, 0, -0.75, 2.0, tall, 1.35, 2 if k.e < 2 else 3, glass=k.e >= 2)
    k.roof(m, 0, 0.05 + tall, -0.75, 2.0, 1.35, True)
    for s in (-1, 1):
        k.house(m, s * 1.6, -0.85, 1.0, 0.9, 1.15, 1 if k.e < 2 else 2, door=None)
        m.banner(s * 0.72, tall * 0.98, -0.05, 0.3, 0.75)
        k.tree(m, s * 1.85, 0.75, 1.05)
        k.lamp(m, s * 0.95, 0.5)
    k.tower(m, 0, -0.75 if k.region != "east_asia" else -0.9, 0.62, tall + (1.25 if k.e < 2 else 1.5), clock=True)
    m.lathe(0, 0.05, 1.05, [(0.55, 0), (0.55, 0.16), (0.45, 0.16), (0.45, 0.08)], "marble" if k.e < 3 else "panel", 1.0, 14, 4)
    m.round(0, 0.1, 1.05, 0.45, 0.03, 0.45, "plaster", 14, (0.3, 0.62, 0.88))
    m.lathe(0, 0.05, 1.05, [(0.1, 0), (0.07, 0.4), (0.24, 0.46), (0.05, 0.5), (0, 0.72)], "marble", 1.0, 8, 1)
    if k.e < 2:
        for s in (-1, 1):                                    # Marktstaende
            m.awning(s * 1.55, 0.72, 1.15, 0.8, 0.45)
            m.box(s * 1.55, 0.05, 1.35, 0.7, 0.3, 0.26, "planks", 1.1)
    else:
        truck(m, -1.5, 1.45, 0.0, (0.92, 0.9, 0.86), s=0.8)
        m.box(1.55, 0.05, 1.4, 0.75, 0.62, 0.06, "metal", IRON, skip=())
        m.picture((1.55, 0.12, 1.435), FRONT, 0.68, 0.5, "screen")
    k.flag(m, -0.8, 0.35, 1.7)
    k.flag(m, 0.8, 0.35, 1.7)


def capitol(k, m):
    k.ground(m, 4.65, 4.2)
    if k.e < 2:
        for i in range(3):
            m.box(0, 0.05 + i * 0.07, -0.55 + 0.05, 4.0 - i * 0.16, 0.07, 2.5 - i * 0.16, "ashlar", 1.05)
        base = 0.26
        k.body(m, 0, -0.65, 2.0, 1.25, 1.55, 2, y=base, door=None)
        for s in (-1, 1):
            k.body(m, s * 1.42, -0.65, 0.95, 1.0, 1.2, 2, y=base, door=None)
            k.roof(m, s * 1.42, base + 1.0, -0.65, 0.95, 1.2)
            m.banner(s * 1.42, 1.15, 0.0, 0.34, 0.8)
        m.box(0, base + 1.25, -0.65, 2.1, 0.12, 1.65, k.trim, k.trim_tint, skip=())
        k.columns(m, 0, 0.13, 1.7, 1.1, 6, 0.42, base)
        m.picture((0, base + 0.1, 0.14), FRONT, 0.5, 0.75, "double")
        top = base + 1.37
        if k.region == "east_asia":
            m.swept_roof(0, top, -0.65, 2.0, 1.5, 0.55, tint=k.roof_tint, eave=0.3, lift=0.18, open_top=0.45)
            k.windows(m, 0, top + 0.2, -0.65, 1.1, 0.5, 0.8, 1)
            m.box(0, top + 0.2, -0.65, 1.1, 0.5, 0.8, "plaster")
            m.swept_roof(0, top + 0.7, -0.65, 1.1, 0.8, 0.55, tint=(1.0, 0.72, 0.25), eave=0.3, ridge=0.4, lift=0.18)
        else:
            cell, tint = {"europe": ("slate", (0.6, 0.95, 0.85)), "mediterranean": ("pantile", 1.0), "central_asia": ("glaze", TURQUOISE), "north_america": ("marble", 1.0)}[k.region]
            m.round(0, top, -0.65, 0.66, 0.42, 0.64, "marble", 16)
            for i in range(10):
                a = i * tau / 10
                m.beam((0.7 * cos(a), top, -0.65 + 0.7 * sin(a)), (0.7 * cos(a), top + 0.42, -0.65 + 0.7 * sin(a)), 0.07, 1.0, "marble")
            m.round(0, top + 0.42, -0.65, 0.76, 0.08, 0.76, "marble", 16, skip=())
            m.dome(0, top + 0.5, -0.65, 0.66, 0.72, cell, tint, 16, 5, k.region == "central_asia")
            m.round(0, top + 1.18, -0.65, 0.1, 0.18, 0.08, "marble", 8)
            m.gold(0, top + 1.34, -0.65, 0.06, 0.24)
    else:
        k.body(m, 0, -0.7, 4.0, 0.75, 1.7, 1, door=0.0, size=0.8)
        k.roof(m, 0, 0.8, -0.7, 4.0, 1.7, gear=False) if k.e == 2 and k.region != "central_asia" else m.box(0, 0.8, -0.7, 4.0, 0.05, 1.7, "concrete")
        for s in (-1, 1):
            m.box(s * 0.82, 0.8, -0.85, 0.75, 1.85, 0.85, "curtain", 1.0 if k.e == 2 else (0.8, 1.05, 1.15), top="concrete")
            m.box(s * 0.82, 0.8, -0.85, 0.1, 1.95, 0.95, k.wall, k.tint, top="concrete")
            m.box(s * 0.82, 2.63, -0.85, 0.8, 0.06, 0.9, "marble", skip=())
        m.box(0, 2.0, -0.85, 1.0, 0.3, 0.5, "curtain", skip=())
        k.roof(m, 1.55, 0.83, -0.7, 0.8, 0.8, True, False)
        k.roof(m, -1.55, 0.83, -0.7, 0.8, 0.8, True, False)
        k.columns(m, 0, 0.15, 2.6, 0.75, 7, 0.4)
        for s in (-1, 1):
            m.banner(s * 1.55, 0.78, 0.18, 0.34, 0.6)
    for s in (-1, 1):
        k.flag(m, s * 1.3, 1.35, 1.9)
        k.tree(m, s * 1.95, 1.0, 1.1)
        k.tree(m, s * 1.95, 1.65, 0.9)
        k.lamp(m, s * 0.55, 1.5)
        m.box(s * 1.2, 0.05, 1.75, 0.9, 0.08, 0.5, "grass")
    m.round(0, 0.05, 1.3, 0.3, 0.2, 0.26, "marble", 8)
    m.round(0, 0.25, 1.3, 0.1, 0.4, 0.07, "metal", 6, (0.7, 0.5, 0.25))
    m.gold(0, 0.6, 1.3, 0.1, 0.25)


def house(k, m):
    n = k.epoch
    k.ground(m, 3.05, 2.7, "grass" if n < 12 else None)
    m.box(0.2, 0.0, 0.95, 0.5, 0.085, 0.8, "paving")
    if n == 8:                                               # Herrenhaus
        k.house(m, 0.2, -0.25, 1.75, 1.35, 1.15, 2)
        k.house(m, -0.98, -0.3, 0.62, 0.7, 0.85, 1, door=None)
    elif n == 9:                                             # Reihenhaeuser
        for i, x in enumerate((-0.82, 0.02, 0.86)):
            k.house(m, x, -0.25, 0.8, 1.35 + 0.14 * (i % 2), 1.05, 2, size=0.36)
    elif n == 10:                                            # Haus mit Garage
        k.house(m, -0.3, -0.25, 1.45, 1.2, 1.15, 2, door=0.35)
        k.body(m, 0.95, -0.15, 0.75, 0.62, 0.95, 1, entry="roller", size=0.55, faces="EB")
        m.box(0.95, 0.67, -0.15, 0.82, 0.05, 1.02, k.trim, k.trim_tint)
        truck(m, 0.98, 0.85, -pi / 2, (0.25, 0.3, 0.36), False, 0.75)
    elif n == 11:                                            # Mietshaus
        k.house(m, 0.0, -0.25, 1.7, 1.75, 1.15, 3)
        for f in (1, 2):
            for s in (-1, 1):
                m.box(s * 0.52, 0.05 + 1.75 * f / 3, 0.42, 0.56, 0.05, 0.24, "concrete", skip=())
                m.box(s * 0.52, 0.1 + 1.75 * f / 3, 0.53, 0.56, 0.17, 0.025, "metal", IRON, skip=())
        truck(m, 1.05, 0.75, -pi / 2, (0.72, 0.2, 0.16), False, 0.75)
    else:                                                    # Hochhaus
        k.body(m, 0.1, -0.2, 1.2, 2.35, 1.15, 4, glass=True)
        k.roof(m, 0.1, 2.4, -0.2, 1.2, 1.15)
        k.house(m, -0.95, -0.1, 0.8, 0.7, 1.0, 1, door=None)
        truck(m, 1.05, 0.7, -pi / 2, (0.85, 0.88, 0.92), False, 0.75)
    if k.e < 2:
        for x in {8: (0.75, -0.35), 9: (-0.42, 0.44), 10: (-0.75, 0.15), 11: (-0.5, 0.55)}[n]:   # Schornsteine
            m.box(x, 1.2, -0.42, 0.16, 1.05 if k.region in ("europe", "north_america") else 0.75, 0.16, "brick", top="asphalt")
    m.face([(0.28 - 0.3, 0.9, 0.62), (0.28 + 0.3, 0.9, 0.62), (0.28 + 0.36, 0.76, 0.9), (0.28 - 0.36, 0.76, 0.9)], "cloth", player=True, outward=(0, 1, 0.3)) if n == 8 else None
    k.flag(m, -1.3, 0.55, 1.05, w=0.42)
    spots(((-1.2, 0.95), (-0.7, 1.08)), lambda x, z: k.tree(m, x, z, 0.85))
    if n < 12:
        fence(m, -1.45, 1.27, -0.15, 1.27, 0.24) if k.e else [m.box(-0.85, 0.05, 1.27, 1.2, 0.18, 0.1, "grass", 0.8)]


def university(k, m):
    k.ground(m, 4.1, 2.95, "grass")
    m.box(0, 0, 0.8, 1.4, 0.09, 1.2, "paving")
    k.body(m, 0, -0.55, 2.3, 1.3, 1.05, 2, glass=k.e == 2, size=0.6)
    k.roof(m, 0, 1.35, -0.55, 2.3, 1.05, True)
    if k.e < 2:
        k.columns(m, 0, -0.02, 1.3, 1.1, 5, 0.34)
    k.house(m, -1.55, -0.45, 0.85, 1.0, 1.25, 2, door=None)
    m.round(1.55, 0.05, -0.45, 0.52, 1.05, 0.5, k.wall, 14, k.tint)  # Sternwarte
    m.box(1.55, 0.05, 0.06, 0.4, 0.08, 0.2, "ashlar")
    m.picture((1.55, 0.05, 0.07), FRONT, 0.36, 0.5, ("double", "double", "shop", "airlock")[k.e])
    m.dome(1.55, 1.1, -0.45, 0.54, 0.52, "metal" if k.e < 3 else "panel", (0.55, 0.85, 0.75) if k.e == 0 else 1.05, 14, 5)
    m.beam((1.55, 1.3, -0.45), (1.8, 1.95, -0.05), 0.14, IRON, "metal")
    for s in (-1, 1):
        k.tree(m, s * 1.05, 0.75, 0.95)
        k.lamp(m, s * 0.62, 1.1)
        m.banner(s * 0.92, 1.25, 0.0, 0.26, 0.7)
    m.round(0, 0.09, 0.92, 0.2, 0.2, 0.17, "marble", 8)      # Denkmal
    m.round(0, 0.29, 0.92, 0.09, 0.4, 0.06, "metal", 6, (0.55, 0.42, 0.25))
    m.gold(0, 0.66, 0.92, 0.09, 0.2)
    k.flag(m, -1.8, 0.8, 1.4)


def barracks(k, m):
    k.ground(m, 3.4, 3.0)
    k.body(m, -0.35, -0.9, 2.4, 1.05, 0.9, 2)
    k.roof(m, -0.35, 1.1, -0.9, 2.4, 0.9)
    if k.e == 0:
        k.house(m, 1.2, 0.35, 0.75, 0.75, 1.3, 1, door=None)
        for x in (-1.25, -0.5):                              # Zelte
            for s in (-1, 1):
                m.face([(x + s * 0.3, 0.05, 0.15), (x + s * 0.3, 0.05, 0.75), (x, 0.55, 0.75), (x, 0.55, 0.15)], "cloth", player=True, outward=(s, 0.4, 0))
            m.face([(x - 0.3, 0.05, 0.75), (x + 0.3, 0.05, 0.75), (x, 0.55, 0.75)], "plaster", SAND, outward=(0, 0, 1))
            m.face([(x - 0.3, 0.05, 0.15), (x + 0.3, 0.05, 0.15), (x, 0.55, 0.15)], "plaster", SAND, outward=(0, 0, -1))
        gun(m, 0.35, 0.05, 0.85, 0.3, 0.9, 0.15)
    else:
        for x, z in ((1.15, 0.4),):                          # Halbrundhalle
            k.hall(m, x, z, 0.95, 0.12, 1.5, True, "roller" if k.e < 3 else "airlock", True, size=0.4)
        truck(m, -1.05, 0.3, 0.0)
        truck(m, -1.05, 0.85, 0.0)
        sandbags(m, 0.1, 0.55, 0.42, 0.2, pi - 0.2)
        gun(m, 0.1, 0.05, 0.6, 0.0, 0.8, 0.5, OLIVE, True)
        if k.e >= 2:
            dish(m, -1.2, 1.2, -0.9, 0.26)
    m.box(-1.45, 0.05, 1.3, 0.35, 0.5, 0.3, k.wall, k.tint)  # Wache
    m.box(-1.45, 0.55, 1.3, 0.45, 0.06, 0.4, k.trim, k.trim_tint, skip=())
    fence(m, -1.2, 1.4, -0.35, 1.4)
    fence(m, 0.45, 1.4, 1.6, 1.4)
    k.flag(m, -0.2, 1.2, 1.6)
    m.banner(-1.2, 1.05, -0.43, 0.28, 0.7)
    m.banner(0.5, 1.05, -0.43, 0.28, 0.7)


def tower(k, m):
    """Wehrturm; im Spiel dient er in Epoche 8 und 10 auch als Torpfosten."""
    w = 1.7
    if k.e == 3:
        m.box(0, 0, 0, 2.0, 0.3, 2.0, "panel", 0.75, taper=0.12)
        m.box(0, 0.3, 0, 1.25, 2.5, 1.25, "panel", taper=0.2)
        m.box(0, 0.3, 0, 0.72, 2.7, 0.72, "plaster", GLOW)
        for s in (-1, 1):
            for t in (-1, 1):
                m.beam((s * 0.8, 0.2, t * 0.8), (s * 0.5, 3.0, t * 0.5), 0.16, 0.8, "panel")
        m.round(0, 2.9, 0, 0.95, 0.5, 0.8, "panel", 12, 1.0, skip=())
        m.round(0, 3.05, 0, 0.93, 0.1, 0.9, "plaster", 12, GLOW, skip=())
        k.roof(m, 0, 3.4, 0, 0.9, 0.9, True, False)
        gun(m, 0.0, 3.4, 0.45, 0.0, 0.72, 0.35, (0.7, 0.75, 0.82), True)
    else:
        cell, tint = ("ashlar", {"mediterranean": SAND, "central_asia": CLAY}.get(k.region, 1.0)) if k.e == 0 else ("concrete", k.tint if k.region == "central_asia" else 1.0)
        m.box(0, 0, 0, 2.0, 0.35, 2.0, "ashlar" if k.e == 0 else "concrete", 0.85, taper=0.1)
        m.box(0, 0.35, 0, w, 2.75, w, cell, tint, taper=0.08)
        m.box(0, 2.9, 0, 2.0, 0.16, 2.0, cell, kit.mul(tint, 1.05), skip=())
        for q in "FBEW":
            m.picture(walls(0, 0, w, w)(q, 0, 2.0, 0.0), SIDE[q], 0.62, 0.42, "slot")
            for off in (-0.5, 0.5):
                m.picture(walls(0, 0, w, w)(q, off, 1.05, 0.02), SIDE[q], 0.32, 0.36, k.window if k.e == 0 else "slot")
        if k.e == 0:
            m.battlements(0, 3.06, 0, 2.0, 2.0, cell, 0.26, 0.24, 0.16, tint=tint)
            m.box(0, 3.06, 0, 1.0, 0.55, 1.0, k.wall, k.tint)
            k.roof(m, 0, 3.6, 0, 1.0, 1.0, True, False)
        else:
            for a, b, c, d in ((0, 0.94, 2.0, 0.12), (0, -0.94, 2.0, 0.12), (0.94, 0, 0.12, 2.0), (-0.94, 0, 0.12, 2.0)):
                m.box(a, 3.06, b, c, 0.3, d, cell, tint)
            m.box(-0.35, 3.06, -0.35, 0.9, 0.62, 0.9, cell, tint)
            m.picture((-0.35, 3.3, 0.105), FRONT, 0.8, 0.26, "strip")
            m.picture((0.105, 3.3, -0.35), EAST, 0.8, 0.26, "strip")
            k.roof(m, -0.35, 3.68, -0.35, 0.9, 0.9, True, False)
            gun(m, 0.4, 3.06, 0.4, pi / 4, 0.8, 0.75, OLIVE, True)
    for q, right in ((1, FRONT), (-1, BACK)):
        m.banner(0, 1.85 if k.e < 3 else 2.3, q * (w / 2 + 0.0 if k.e < 3 else 0.62), 0.42, 0.95, right)
    m.picture((0, 0.04, 1.01), FRONT, 0.46, 0.7, ("double", "double", "double", "airlock")[k.e], up=(0, 0.99, -0.12))
    m.flag(0.35 if k.e else 0.0, 3.0 if k.e else 4.2, -0.7 if k.e else 0.0, 1.3 if k.e else 0.7, 0.6, 0.36)
    m.parts = {name: [((p[0], p[1] * 0.96, p[2]), *rest) for p, *rest in part] for name, part in m.parts.items()}
    m.shrink = 0.59


SCALE = 2.2


def wall(k, m):
    """Mauerstueck laengs X, wird beim Schreiben laengs Z gedreht."""
    long, d, h = 1.06 * SCALE, 0.42 * SCALE, 1.12 * SCALE
    if k.e == 3:
        m.box(0, 0, 0, long, 0.35, d, "panel", 0.75, taper=0.0)
        m.box(0, 0.35, 0, long, h - 0.5, d * 0.62, "panel", k.tint)
        for y in (0.7, 1.35, 2.0):
            m.box(0, y, 0, long, 0.08, d * 0.66, "plaster", GLOW, skip=())
        m.box(0, h - 0.15, 0, long, 0.2, d * 0.9, "panel", 0.85, skip=())
        for x in (-long / 2 + 0.1, long / 2 - 0.1):
            m.box(x, 0, 0, 0.2, h + 0.35, d, "panel", 0.8)
        m.box(0, h + 0.05, 0, long, 0.1, 0.12, "plaster", GLOW)
    else:
        cell, tint = ("ashlar" if k.region != "north_america" else "brick", {"mediterranean": SAND, "central_asia": CLAY}.get(k.region, 1.0)) if k.e == 0 else ("concrete", k.tint if k.region == "central_asia" else 1.0)
        m.box(0, 0, 0, long, 0.45, d, cell, kit.mul(tint, 0.85))
        m.box(0, 0.45, 0, long, h - 0.45, d * 0.8, cell, tint)
        m.box(0, h, 0, long, 0.12, d, "marble" if k.e == 0 else "concrete", tint, skip=(), top="paving")
        for s, right in ((1, FRONT), (-1, BACK)):
            m.box(0, h + 0.12, s * (d / 2 - 0.09), long, 0.22, 0.16, cell, tint)
            for x in (-long / 2 + 0.2, long / 2 - 0.2):
                m.box(x, 0, s * d * 0.44, 0.3, h * 0.82, 0.1, cell, kit.mul(tint, 0.93))
            m.picture((-0.42 * s, h * 0.45, s * (d * 0.4 + 0.01)), right, 0.6, 0.42, "slot")
        if k.region == "east_asia":
            for s in (-1, 1):
                m.face([(-long / 2, h + 0.3, s * d * 0.6), (long / 2, h + 0.3, s * d * 0.6), (long / 2, h + 0.62, 0), (-long / 2, h + 0.62, 0)], "glaze", GREY, outward=(0, 1, s))
        elif k.e:
            for x in (-long / 4, long / 4):
                m.beam((x, h + 0.3, 0), (x, h + 0.68, 0), 0.05, IRON, "metal")
            for y in (0.42, 0.54, 0.66):
                m.beam((-long / 2, h + y, 0), (long / 2, h + y, 0), 0.025, STEEL, "metal")
        else:
            for x in (-long / 4, long / 4):
                m.box(x, h + 0.3, d / 2 - 0.09, 0.55, 0.16, 0.18, cell, tint)
                m.box(x, h + 0.3, -d / 2 + 0.09, 0.55, 0.16, 0.18, cell, tint)
    for s, right in ((1, FRONT), (-1, BACK)):
        m.banner(0.45 * s, h * 0.9, s * d * 0.42, 0.42, 1.05, right)
    m.shrink, m.quarter = 1 / SCALE, True


def gate(k, m):
    """Torturm der Zukunft, Gegenpfosten und Traeger; Masse wie beim Torturm der frueheren Epochen."""
    w, h = 0.9 * SCALE, 1.42 * SCALE
    m.box(0, 0, 0, w, 0.4, w, "panel", 0.75, taper=0.05)
    m.box(0, 0.4, 0, w * 0.8, h - 0.4, w * 0.8, "panel", k.tint, taper=0.08)
    for y in (0.8, 1.7, 2.6):
        m.box(0, y, 0, w * 0.84, 0.1, w * 0.84, "plaster", GLOW, skip=())
    m.box(0, h, 0, w * 0.96, 0.16, w * 0.96, "panel", 0.85, skip=())
    k.roof(m, 0, h + 0.16, 0, w * 0.66, w * 0.66, True, False)
    x = -1.95 * SCALE
    mid = (x - 0.4 * SCALE) / 2
    m.box(x, 0, 0, 0.17 * SCALE, 1.5 * SCALE, 0.4 * SCALE, "panel", k.tint)
    m.box(mid, 1.42 * SCALE, 0, 1.6 * SCALE, 0.17 * SCALE, 0.36 * SCALE, "panel", 0.85, skip=())
    m.box(mid, 1.46 * SCALE, 0, 1.6 * SCALE, 0.08, 0.38 * SCALE, "plaster", GLOW, skip=())
    for q, right in ((1, FRONT), (-1, BACK)):
        m.banner(0, 1.0 * SCALE, q * 0.41 * SCALE, 0.5, 1.2, right)
        m.banner(mid, 1.56 * SCALE, q * 0.19 * SCALE, 0.6, 0.42, right)
    m.shrink, m.quarter, m.centered = 1 / SCALE, True, False


def gate_leaf(k, m):
    low, high, tall, t = -1.865 * SCALE, -0.45 * SCALE, 0.84 * SCALE, 0.075 * SCALE
    mid, w = (low + high) / 2, high - low
    m.box(mid, 0, 0, w, tall, t * 0.6, "panel", 0.85, skip=())
    for q, right in ((1, FRONT), (-1, BACK)):
        m.picture((mid, 0.02, q * (t * 0.3 + 0.01)), right, w * 0.98, tall * 0.96, "airlock")
        for s in (-1, 1):
            x = mid + s * w * 0.3
            m.face([(x - 0.18, tall * 0.8, q * (t * 0.3 + 0.02)), (x + 0.18, tall * 0.8, q * (t * 0.3 + 0.02)), (x, tall * 0.6, q * (t * 0.3 + 0.02))], "cloth", player=True, outward=(0, 0, q))
    for y in (0.1, tall - 0.14):
        m.box(mid, y, 0, w, 0.08, t, "plaster", GLOW, skip=())
    m.shrink, m.quarter, m.centered = 1 / SCALE, True, False


def fortress(k, m):
    k.ground(m, 4.55, 4.05)
    h = 0.85
    cell, tint = {0: ("ashlar" if k.region != "north_america" else "brick", {"mediterranean": SAND, "central_asia": CLAY}.get(k.region, 1.0)), 1: ("concrete", 1.0), 2: ("concrete", k.tint), 3: ("panel", k.tint)}[k.e]
    for s in (-1, 1):
        m.box(s * 1.85, 0.05, 0, 0.34, h, 2.9, cell, tint, taper=0.04, top="paving")
        m.box(s * 1.2, 0.05, 1.6, 1.3, h, 0.34, cell, tint, taper=0.04, top="paving")
        for t in (-1, 1):                                    # Bastionen
            x, z = s * 1.78, t * 1.52
            m.round(x, 0.05, z, 0.62, h + 0.18, 0.5, cell, 6 if k.e < 2 else 10, tint, top="paving")
            m.round(x, 0.05 + h + 0.18, z, 0.56, 0.12, 0.56, cell, 6 if k.e < 2 else 10, kit.mul(tint, 1.06), skip=(), top="paving")
            if t > 0 or k.e < 2:
                gun(m, x, h + 0.35, z, s * 0.5 if t > 0 else pi - s * 0.5, 0.95, 0.12 if k.e == 0 else 0.35, IRON if k.e == 0 else OLIVE if k.e < 3 else (0.7, 0.75, 0.82), k.e > 0)
            else:
                (dish(m, x, h + 0.35, z, 0.34) if s > 0 else pylon(m, x, z, 0.95, 0.16, h + 0.35))
        m.box(s * 0.5, 0.05, 1.62, 0.22, h + 0.3, 0.46, cell, kit.mul(tint, 0.95))
        m.banner(s * 1.15, h, 1.79, 0.32, 0.7)
    m.box(0, 0.05, -1.6, 3.0, h, 0.34, cell, tint, taper=0.04, top="paving")
    m.box(0, 0.75, 1.62, 1.2, 0.42, 0.42, cell, tint, skip=())
    m.picture((0, 0.05, 1.68), FRONT, 0.76, 0.72, ("double", "roller", "hangar", "airlock")[k.e])
    for x in (-1.1, 1.1):
        m.picture((x, 0.4, -1.78), BACK, 0.6, 0.34, "slot")
    for s, right in ((-1, WEST), (1, EAST)):
        for z in (-0.8, 0, 0.8):
            m.picture((s * 2.0, 0.42, z), right, 0.55, 0.3, "slot")
    k.body(m, 0, -0.35, 1.7, 1.3, 1.25, 2, glass=False, size=0.5)
    k.roof(m, 0, 1.35, -0.35, 1.7, 1.25, True)
    k.tower(m, -0.62, -0.85, 0.52, 2.0) if k.e < 2 else missile(m, -1.2, 0.05, 0.55, 1.05, 0.1)
    if k.e >= 2:
        missile(m, 1.2, 0.05, 0.55, 1.05, 0.1)
    elif k.e == 1:
        sandbags(m, 1.15, 0.75, 0.35, 0, pi)
    k.flag(m, 0.95, 0.75, 1.9)


def granary(k, m):
    k.ground(m, 3.5, 2.6)
    k.hall(m, -0.75, -0.2, 1.65, 0.95, 1.3, stripe=True)
    if k.e == 0:                                             # Windmuehle
        m.round(0.95, 0.05, -0.25, 0.52, 1.35, 0.36, k.wall if k.wall != "siding" else "siding", 12, k.tint)
        m.lathe(0.95, 1.4, -0.25, [(0.42, 0), (0.36, 0.2), (0, 0.42)], k.roof_cell, k.roof_tint, 12, 4)
        m.beam((0.95, 1.5, 0.05), (0.95, 1.5, 0.3), 0.08)
        for i in range(4):
            a = i * pi / 2 + 0.35
            c, s = cos(a), sin(a)
            m.beam((0.95, 1.5, 0.28), (0.95 + c * 0.95, 1.5 + s * 0.95, 0.28), 0.045)
            q = [(0.95 + c * r - s * o, 1.5 + s * r + c * o, 0.3) for r, o in ((0.25, 0.0), (0.92, 0.0), (0.92, 0.2), (0.25, 0.2))]
            for side in (1, -1):
                m.face(q, "cloth", player=i % 2 == 0, outward=(0, 0, side))
        for x, z in ((1.4, 0.7), (1.15, 0.85), (0.3, 0.8)):
            m.round(x, 0.05, z, 0.13, 0.24, 0.08, "plaster", 7, SAND)
        crates(m, -1.2, 0.85)
    else:
        for x, z, h in ((0.55, -0.55, 1.65), (1.2, -0.55, 1.65), (0.88, 0.1, 1.4)):
            silo(m, x, z, 0.31, h, tint=1.05 if k.region != "central_asia" else (1.0, 0.9, 0.7))
        m.beam((0.1, 0.3, -0.55), (0.88, 1.95, -0.55), 0.12, YELLOW, "metal")
        m.box(0.88, 1.9, -0.55, 0.95, 0.14, 0.2, "metal", STEEL, skip=())
        truck(m, 0.4, 0.8, 0.0, (0.7, 0.25, 0.18))
        m.round(0.88, 0.75, 0.1, 0.318, 0.24, 0.318, "cloth", 14, player=True)
    k.flag(m, -1.55, 0.95, 1.3)
    k.tree(m, 1.5, 0.95, 0.8) if k.e else None


def temple(k, m):
    k.ground(m, 4.1, 4.05)
    r = k.region
    wall, tint = ("marble", 1.0) if k.e == 0 and r in ("mediterranean", "north_america") else (k.wall, k.tint)
    if r == "europe":                                        # Kirche mit zwei Tuermen
        k.body(m, 0, -0.5, 1.35, 1.35, 2.4, 1, door=None, faces="")
        k.roof(m, 0, 1.4, -0.5, 1.35, 2.4) if k.e == 3 else m.hip(0, 1.45, -0.5, 1.35, 2.4, 0.8, "slate", 0.12)
        for s in (-1, 1):
            for z in (-1.35, -0.75, -0.15, 0.4):
                m.picture((s * 0.69, 0.35, z), SIDE["E" if s > 0 else "W"], 0.34, 0.85, "arch" if k.e == 0 else "lit")
            k.tower(m, s * 0.78, 0.95, 0.62, 2.3)
        m.picture((0, 0.05, 0.72), FRONT, 0.6, 0.9, ("double", "double", "shop", "airlock")[k.e])
        m.picture((0, 1.0, 0.72), FRONT, 0.42, 0.42, "emblem", CIRCLE)
    elif r == "central_asia":                                # Kuppelbau mit Minaretten
        m.box(0, 0.05, -0.4, 2.2, 1.1, 1.9, wall, tint)
        m.box(0, 0.05, 0.62, 1.1, 1.45, 0.3, "mosaic")
        m.picture((0, 0.05, 0.78), FRONT, 0.8, 1.15, "arch" if k.e == 0 else "airlock")
        m.box(0, 0.9, -0.4, 2.25, 0.2, 1.95, "mosaic")
        m.round(0, 1.15, -0.4, 0.72, 0.3, 0.7, "mosaic", 16)
        m.dome(0, 1.45, -0.4, 0.7, 1.0, "glaze" if k.e == 0 else "panel", TURQUOISE if k.e == 0 else (0.6, 0.95, 0.95), 16, 6, True)
        m.gold(0, 2.42, -0.4, 0.06, 0.26)
        for s in (-1, 1):
            for z in (-1.35, 1.0):
                m.round(s * 1.5, 0.05, z, 0.17, 1.75, 0.12, wall, 10, tint)
                m.round(s * 1.5, 1.4, z, 0.21, 0.12, 0.21, "mosaic", 10, skip=())
                m.dome(s * 1.5, 1.8, z, 0.14, 0.24, "glaze", TURQUOISE, 10, 2, True)
    elif r == "east_asia":                                   # gestufte Pagode
        m.box(0, 0.05, -0.3, 2.6, 0.2, 2.4, "ashlar", 1.05)
        y, w = 0.25, 1.7
        for i in range(3):
            m.box(0, y, -0.3, w, 0.5, w, wall, tint)
            for a in (-1, 1):
                for b in (-1, 1):
                    m.beam((a * w / 2, y, -0.3 + b * w / 2), (a * w / 2, y + 0.5, -0.3 + b * w / 2), 0.1, (1.0, 0.36, 0.24))
            k.windows(m, 0, y, -0.3, w, 0.5, w, 1, skip=0 if i == 0 else None)
            m.swept_roof(0, y + 0.5, -0.3, w, w, 0.42 if i < 2 else 0.6, "glaze" if k.e == 0 else "panel", GREY if k.e == 0 else (0.7, 0.8, 0.92), 0.28, 0.0, 0.17, 3, 4, open_top=0.42 if i < 2 else 0.0)
            y, w = y + 0.7, w * 0.76
        m.gold(0, y + 0.35, -0.3, 0.07, 0.4)
        m.picture((0, 0.25, 0.57), FRONT, 0.5, 0.46, "double" if k.e == 0 else "airlock")
        for s in (-1, 1):                                    # Tor vor dem Hof
            m.beam((s * 0.5, 0.05, 1.5), (s * 0.5, 0.95, 1.5), 0.1, (1.0, 0.36, 0.24))
        m.beam((-0.75, 0.95, 1.5), (0.75, 0.95, 1.5), 0.12, (1.0, 0.36, 0.24))
        m.beam((-0.6, 0.76, 1.5), (0.6, 0.76, 1.5), 0.07, (1.0, 0.36, 0.24))
    else:                                                    # Saeulentempel oder weisse Kirche
        m.box(0, 0.05, -0.35, 2.3, 0.18, 2.6, "ashlar" if k.e == 0 else "panel", 1.05)
        k.body(m, 0, -0.5, 1.5, 1.15, 2.0, 1, y=0.23, door=None, cell=wall, tint=tint)
        k.columns(m, 0, 0.5, 1.4, 1.1, 5, 0.42, 0.18)
        m.picture((0, 0.28, 0.53), FRONT, 0.5, 0.8, "double" if k.e == 0 else "airlock")
        if r == "north_america":
            m.hip(0, 1.43, -0.5, 1.5, 2.0, 0.6, "slate" if k.e == 0 else "panel", 0.12)
            k.tower(m, 0, 0.12, 0.6, 2.75)
        else:
            m.round(0, 1.38, -0.5, 0.6, 0.25, 0.58, "marble" if k.e == 0 else "panel", 14)
            m.dome(0, 1.63, -0.5, 0.6, 0.6, "pantile" if k.e == 0 else "panel", 1.0, 14, 5)
            m.gold(0, 2.2, -0.5, 0.06, 0.24)
    if k.e == 3:
        for s in (-1, 1):
            pylon(m, s * 1.8, 1.7, 1.1)
    for s in (-1, 1):
        k.tree(m, s * 1.75, 0.35 if r != "central_asia" else -0.2, 1.05)
        k.tree(m, s * 1.75, -1.6, 0.95)
        k.lamp(m, s * 0.95, 1.65)
        k.flag(m, s * 1.25, 1.75, 1.35)


def hospital(k, m):
    k.ground(m, 4.05, 3.0)
    h = 1.3 if k.epoch < 11 else 1.6
    white = ("plaster", 1.0) if k.region != "central_asia" else (k.wall, k.tint)
    k.body(m, -0.1, -0.55, 1.6, h, 1.2, 2 if k.epoch < 11 else 3, cell=white[0], tint=white[1])
    k.roof(m, -0.1, 0.05 + h, -0.55, 1.6, 1.2, True)
    for s in (-1, 1):
        k.body(m, -0.1 + s * 1.38, -0.5, 1.1, 0.85, 1.0, 1 if k.epoch < 11 else 2, door=None, cell=white[0], tint=white[1])
        k.roof(m, -0.1 + s * 1.38, 0.9, -0.5, 1.1, 1.0)
    m.box(-0.1, h - 0.4, 0.07, 0.5, 0.5, 0.06, "marble", skip=())
    m.picture((-0.1, h - 0.37, 0.105), FRONT, 0.44, 0.44, "cross")
    if k.epoch == 9:
        k.tree(m, 1.6, 0.6)
        for x in (0.75, 1.2):
            m.box(x, 0.05, 0.75, 0.42, 0.14, 0.24, "plaster", 1.0)
            m.box(x - 0.15, 0.19, 0.75, 0.1, 0.05, 0.2, "plaster", (0.75, 0.85, 1.0))
    else:
        truck(m, 1.2, 0.55, 0.0, (0.97, 0.97, 0.97), sign="cross")
        if k.epoch == 11:
            m.round(1.35, 0.05, 1.05, 0.42, 0.05, 0.42, "asphalt", 16)
            m.picture((1.35, 0.106, 1.27), FRONT, 0.44, 0.44, "cross", CIRCLE, up=(0, 0, -1))
        else:
            truck(m, 1.2, 1.05, 0.0, (0.97, 0.97, 0.97), sign="cross")
    spots(((-1.65, 0.6), (-1.2, 1.05), (-1.75, 1.15)), lambda x, z: k.tree(m, x, z, 0.85))
    k.lamp(m, -0.65, 0.75)
    k.lamp(m, 0.45, 0.75)
    k.flag(m, -0.75, 1.15, 1.45)
    m.banner(0.42, h * 0.95, 0.07, 0.24, 0.6)
    m.banner(-0.62, h * 0.95, 0.07, 0.24, 0.6)


def farm(k, m):
    m.box(0, 0, 0, 4.0, 0.05, 3.7, "field", 1.0 if k.e < 3 else (0.95, 1.05, 0.9), taper=0.02)
    if k.e < 2:
        k.hall(m, -1.25, -1.2, 1.15, 0.72, 0.9, stripe=True, size=0.5)
        silo(m, -0.35, -1.35, 0.26, 1.1)
        m.beam((1.55, 0.05, -1.45), (1.55, 1.25, -1.45), 0.07, STEEL, "metal")   # Windrad
        for i in range(8):
            a = i * tau / 8
            m.face([(1.55, 1.25, -1.38), (1.55 + 0.32 * cos(a), 1.25 + 0.32 * sin(a), -1.38), (1.55 + 0.32 * cos(a + 0.4), 1.25 + 0.32 * sin(a + 0.4), -1.38)], "metal", 1.0, outward=(0, 0, 1))
        m.place(0.75, 0.0, 0.7, 0.5)                         # Traktor
        m.box(0, 0.2, 0, 0.5, 0.16, 0.2, "plaster", (0.78, 0.2, 0.14), skip=())
        m.box(-0.16, 0.34, 0, 0.2, 0.24, 0.24, "plaster", (0.78, 0.2, 0.14))
        for a, r in ((-0.18, 0.17), (0.2, 0.1)):
            for b in (-1, 1):
                disc(m, a, 0.05 + r, b * 0.15, r, b)
        m.beam((0.14, 0.34, 0), (0.14, 0.55, 0), 0.03, IRON, "metal")
        m.place()
    else:
        for x in (-1.35, -0.25):                             # Gewaechshauskuppeln
            m.dome(x, 0.05, -1.15, 0.52, 0.5, "curtain", (0.7, 1.15, 0.95), 14, 4)
            m.round(x, 0.04, -1.15, 0.56, 0.08, 0.54, "panel", 14)
        for i in range(3):                                   # senkrechte Beete
            m.box(1.35, 0.05 + i * 0.42, -1.2, 0.9, 0.08, 0.7, "panel", skip=())
            m.box(1.35, 0.13 + i * 0.42, -1.2, 0.82, 0.14, 0.62, "grass", 1.2)
        for a in (-1, 1):
            for b in (-1, 1):
                m.beam((1.35 + a * 0.42, 0.05, -1.2 + b * 0.32), (1.35 + a * 0.42, 1.35, -1.2 + b * 0.32), 0.05, 0.8, "panel")
        m.box(1.35, 1.35, -1.2, 0.95, 0.05, 0.75, "plaster", GLOW, skip=())
        m.box(0.6, 0.35, 0.7, 0.4, 0.1, 0.3, "panel", skip=())   # Ernteschweber
        for a in (-0.28, 0.28):
            m.round(0.6 + a, 0.38, 0.7, 0.13, 0.04, 0.13, "plaster", 10, GLOW, skip=())
    k.flag(m, 1.75, 1.5, 1.05, w=-0.42)
    fence(m, -1.9, 1.75, 1.9, 1.75, 0.22)


def quay(k, m, w, d):
    """Kaimauer am Ufer mit zwei Piers ins Wasser."""
    top, cell, tint = 0.27, ("ashlar", "concrete", "concrete", "panel")[k.e], 0.95
    for x, z, a, b in ((0, -d * 0.31, w, d * 0.38), (-w * 0.39, d * 0.19, w * 0.22, d * 0.62), (w * 0.39, d * 0.19, w * 0.22, d * 0.62)):
        m.box(x, -0.5, z, a, top + 0.5, b, cell, tint, top="paving" if k.e < 3 else "panel")
    for x in (-w * 0.39, w * 0.39):
        for z in (-0.1, 0.18, 0.46):
            for s in (-1, 1):
                m.round(x + s * w * 0.095, top, d * z, 0.05, 0.13, 0.07, "metal", 6, IRON)
    return top


def ship(m, x, z, s=1.0, y=-0.12, tint=STEEL, tower=True, deck="planks"):
    """Kleines Schiff laengs Z."""
    rows = [(-1.1, 0.24), (-0.7, 0.3), (0.4, 0.3), (0.9, 0.16), (1.2, 0.0)]
    for (a, w), (b, v) in zip(rows, rows[1:]):
        for q in (-1, 1):
            m.face([(x + q * w * s, y + 0.34 * s, z + a * s), (x + q * v * s, y + 0.34 * s, z + b * s), (x + q * v * 0.7 * s, y - 0.12, z + b * 0.92 * s), (x + q * w * 0.75 * s, y - 0.12, z + a * 0.95 * s)], "metal", tint, outward=(q, 0, 0.1))
            m.face([(x + q * w * 1.01 * s, y + 0.27 * s, z + a * s), (x + q * v * 1.01 * s, y + 0.27 * s, z + b * s), (x + q * v * 1.02 * s, y + 0.35 * s, z + b * s), (x + q * w * 1.02 * s, y + 0.35 * s, z + a * s)], "cloth", player=True, outward=(q, 0, 0.1))
        m.face([(x - w * s, y + 0.33 * s, z + a * s), (x + w * s, y + 0.33 * s, z + a * s), (x + v * s, y + 0.33 * s, z + b * s), (x - v * s, y + 0.33 * s, z + b * s)], deck, 1.1, outward=(0, 1, 0))
    m.face([(x - 0.24 * s, y + 0.34 * s, z - 1.1 * s), (x + 0.24 * s, y + 0.34 * s, z - 1.1 * s), (x + 0.18 * s, y - 0.12, z - 1.05 * s), (x - 0.18 * s, y - 0.12, z - 1.05 * s)], "metal", tint, outward=(0, 0, -1))
    if tower:
        m.box(x, y + 0.33 * s, z - 0.3 * s, 0.36 * s, 0.3 * s, 0.55 * s, "plaster", 1.0)
        m.picture((x, y + 0.42 * s, z - 0.02 * s), FRONT, 0.32 * s, 0.16 * s, "strip")
        m.round(x, y + 0.63 * s, z - 0.4 * s, 0.08 * s, 0.3 * s, 0.07 * s, "metal", 8, (0.75, 0.25, 0.18))


def dock(k, m, w=3.85, yard=False):
    d = 3.82 if not yard else 4.15
    top = quay(k, m, w, d)
    k.hall(m, -w * 0.2, -d * 0.32, w * 0.42, 0.85 if not yard else 1.05, d * 0.27, y=top, stripe=True)
    if yard:
        k.hall(m, w * 0.32, -d * 0.32, w * 0.24, 0.75, d * 0.25, True, y=top)
        for z in (d * 0.05, d * 0.3):                        # Helling mit Portalkran
            for s in (-1, 1):
                m.beam((s * w * 0.31, top, z), (s * w * 0.31, top + 1.35, z), 0.09, YELLOW if k.e < 3 else 0.85, "metal" if k.e < 3 else "panel")
            m.beam((-w * 0.33, top + 1.38, z), (w * 0.33, top + 1.38, z), 0.12, YELLOW if k.e < 3 else 0.85, "metal" if k.e < 3 else "panel")
        for s in (-1, 1):
            m.beam((s * w * 0.31, top + 1.4, d * 0.05), (s * w * 0.31, top + 1.4, d * 0.3), 0.08, YELLOW if k.e < 3 else 0.85, "metal" if k.e < 3 else "panel")
        ship(m, 0, d * 0.16, 1.15, -0.05, (0.62, 0.42, 0.32) if k.e < 3 else (0.75, 0.82, 0.9), deck="planks" if k.e < 2 else "metal")
        stack(m, -w * 0.45, -d * 0.45, 1.5, 0.11, top) if k.e < 3 else pylon(m, -w * 0.45, -d * 0.42, 1.3, 0.13, top)
        crane(m, w * 0.4, d * 0.2, 1.6, -0.85, top, 0.6, YELLOW if k.e < 3 else (0.85, 0.92, 1.0))
    else:
        crane(m, w * 0.36, -d * 0.12, 1.5, -0.8, top, 0.9, ((0.5, 0.36, 0.24), YELLOW, YELLOW, (0.85, 0.92, 1.0))[k.e])
        ship(m, 0, d * 0.16, 0.85, tint=((0.4, 0.3, 0.22), STEEL, STEEL, (0.8, 0.88, 0.96))[k.e], deck="planks" if k.e < 2 else "metal")
        m.round(w * 0.39, top, d * 0.42, 0.15, 0.75, 0.1, "plaster", 10)            # Leuchtturm
        m.round(w * 0.39, top + 0.3, d * 0.42, 0.138, 0.2, 0.125, "cloth", 10, player=True)
        m.round(w * 0.39, top + 0.75, d * 0.42, 0.14, 0.04, 0.14, "metal", 10, IRON, skip=())
        m.round(w * 0.39, top + 0.79, d * 0.42, 0.08, 0.13, 0.08, "plaster", 8, (1.0, 0.9, 0.5))
        m.round(w * 0.39, top + 0.92, d * 0.42, 0.13, 0.1, 0.0, "metal", 10, (0.75, 0.25, 0.18))
    crates(m, -w * 0.42, d * 0.05, top)
    crates(m, w * 0.12, -d * 0.42, top)
    m.flag(-w * 0.41, top, d * 0.44, 1.2, 0.44, 0.28)


def naval_yard(k, m):
    dock(k, m, 4.7, True)


def airport(k, m):
    """Bahn laengs Z auf gleicher Hoehe wie bisher; Bauten nur neben der Flugachse."""
    lane = 0.041
    m.box(0, 0, 0, 2.06, lane, 8.0, "asphalt", 0.9)
    m.box(0, 0, 2.13, 3.14, 0.036, 3.35, "concrete", 0.95)
    paint = lambda x, z, a, b, tint=1.0: m.face([(x - a / 2, lane + 0.006, z - b / 2), (x + a / 2, lane + 0.006, z - b / 2), (x + a / 2, lane + 0.006, z + b / 2), (x - a / 2, lane + 0.006, z + b / 2)], "plaster", tint, outward=(0, 1, 0))
    for i in range(-5, 6):
        paint(0, i * 0.66, 0.05, 0.32, 1.0 if k.e < 3 else GLOW)
    for s in (-1, 1):
        paint(s * 0.93, 0, 0.035, 7.8)
        for e in (-1, 1):
            for i in range(3):
                paint(s * (0.28 + i * 0.2), e * 3.6, 0.1, 0.45)
        for i in range(9):
            m.round(s * 1.0, lane, -3.8 + i * 0.95, 0.025, 0.05, 0.015, "plaster", 5, (1.0, 0.85, 0.35) if k.e < 3 else GLOW)
    k.hall(m, 1.27, 3.0, 0.52, 0.3, 1.25, True, "hangar", True, 0.036, 0.42)
    k.hall(m, 1.27, 1.55, 0.52, 0.3, 1.1, True, "hangar", True, 0.036, 0.42)
    k.body(m, -1.27, 2.8, 0.5, 0.42, 1.4, 1, door=None, y=0.036, glass=k.e >= 2)
    m.box(-1.27, 0.45, 2.8, 0.56, 0.04, 1.46, k.trim, k.trim_tint, skip=())
    if k.e == 3:                                             # Kontrollturm
        m.round(-1.27, 0.036, 1.6, 0.17, 0.95, 0.08, "panel", 12, 0.9)
        m.round(-1.27, 0.95, 1.6, 0.1, 0.09, 0.28, "panel", 12, 0.8, skip=())
        m.round(-1.27, 1.04, 1.6, 0.28, 0.12, 0.25, "curtain", 12, GLASS, skip=())
        m.round(-1.27, 1.03, 1.6, 0.295, 0.025, 0.295, "plaster", 12, ACCENT.get(k.region, GLOW), skip=())
        m.dome(-1.27, 1.16, 1.6, 0.26, 0.1, "panel", 0.9, 12, 3)
        for x in (-1.27, 1.27):                              # Leitsaeulen beiderseits der Bahn
            pylon(m, x, -0.2, 0.5, 0.07, 0.0)
    else:
        m.round(-1.27, 0.036, 1.6, 0.15, 0.72, 0.13, k.wall, 10, k.tint)
        m.round(-1.27, 0.75, 1.6, 0.16, 0.2, 0.24, "curtain", 10, skip=())
        m.round(-1.27, 0.95, 1.6, 0.26, 0.05, 0.24, k.trim, 10, k.trim_tint, skip=())
        m.beam((-1.27, 1.0, 1.6), (-1.27, 1.25, 1.6), 0.02, IRON, "metal")
    m.round(-1.27, 0.6, 1.6, 0.145, 0.08, 0.145, "cloth", 10, player=True)
    if k.e == 3 and k.region == "east_asia":                 # ohne Ueberstand, sonst verschiebt sich die Bahn
        m.place(-1.27, 0.0, 2.8, pi / 2)
        m.swept_roof(0, 0.49, 0, 1.3, 0.4, 0.2, "panel", (0.75, 0.82, 0.9), 0.02, 0.8, 0.08, 3, 4, edge=(1.0, 0.4, 0.3))
        m.place()
    elif k.e == 3:
        crown(k, m, -1.27, 0.49, 3.12, 0.27)
    if k.region != "east_asia" or k.e < 3:
        dish(m, -1.35, 0.5, 3.2 if k.e < 3 else 2.45, 0.11)
    m.flag(-1.42, 0.036, 0.85, 0.72, 0.3, 0.18)
    truck(m, 1.3, 0.8, pi / 2, (0.9, 0.7, 0.2), True, 0.36)


def factory(k, m):
    k.ground(m, 4.15, 3.6)
    k.hall(m, -0.5, -0.55, 2.9, 1.0, 1.9, size=0.95)
    k.body(m, 1.5, -0.2, 0.85, 1.05, 1.1, 2, size=0.42)
    k.roof(m, 1.5, 1.1, -0.2, 0.85, 1.1)
    if k.e < 3:
        stack(m, 1.35, -1.35, 2.3, 0.17, cell="brick" if k.e < 2 else "concrete")
        stack(m, 1.8, -1.35, 2.0, 0.15, cell="brick" if k.e < 2 else "concrete")
    m.place(-1.15, 0.05, 1.05, 0.25)                          # fertiger Panzer
    m.box(0, 0, 0, 0.8, 0.2, 0.46, "metal", OLIVE)
    m.box(-0.04, 0.2, 0, 0.42, 0.15, 0.32, "metal", OLIVE, taper=0.04)
    m.beam((0.1, 0.29, 0), (0.62, 0.31, 0), 0.05, IRON, "metal")
    for b in (-1, 1):
        m.box(0, -0.02, b * 0.24, 0.84, 0.17, 0.1, "plaster", DARK)
    m.place()
    truck(m, 0.4, 1.15, -0.1)
    crates(m, 1.45, 0.75)
    crane(m, 1.55, 1.3, 1.35, -0.7, tint=YELLOW)
    m.banner(-1.55, 1.0, 0.42, 0.3, 0.75)
    m.banner(0.6, 1.0, 0.42, 0.3, 0.75)
    m.box(-0.5, 1.02, 0.43, 0.5, 0.5, 0.05, "metal", IRON, skip=())
    m.picture((-0.5, 1.05, 0.46), FRONT, 0.42, 0.42, "emblem", CIRCLE)
    k.flag(m, -1.9, 1.5, 1.4)


def siege_factory(k, m):
    k.ground(m, 4.15, 3.6)
    k.hall(m, -0.75, -0.6, 2.3, 0.95, 1.7, size=0.85)
    k.hall(m, 1.25, -0.6, 1.1, 0.55, 1.6, True, stripe=True, size=0.6)
    stack(m, -1.75, -1.45, 2.1, 0.16)
    if k.epoch >= 11:
        stack(m, -1.35, -1.55, 1.9, 0.14)
    for x, a in ((-1.2, 0.3), (0.0, 0.0)):                   # Geschuetze im Hof
        gun(m, x, 0.12, 1.0, a, 1.1, 0.35, OLIVE)
        for b in (-1, 1):
            m.beam((x + b * 0.12, 0.12, 0.9), (x + b * 0.34, 0.08, 0.42), 0.05, OLIVE, "metal")
    for i in range(5):                                       # Granaten
        m.round(1.05 + (i % 3) * 0.2, 0.05, 0.8 + (i // 3) * 0.2, 0.07, 0.24, 0.07, "metal", 7, (0.85, 0.65, 0.3))
        m.round(1.05 + (i % 3) * 0.2, 0.29, 0.8 + (i // 3) * 0.2, 0.07, 0.13, 0.0, "metal", 7, IRON)
    crane(m, 1.6, 1.3, 1.3, -0.7)
    m.banner(-1.6, 0.95, 0.27, 0.28, 0.7)
    m.banner(0.1, 0.95, 0.27, 0.28, 0.7)
    k.flag(m, -1.9, 1.5, 1.4)


def cyber_factory(k, m):
    k.ground(m, 4.15, 3.6)
    k.hall(m, -0.35, -0.6, 2.5, 1.1, 1.8, size=1.0)
    m.round(1.45, 0.05, -0.75, 0.5, 1.35, 0.45, "curtain" if k.e < 3 else "panel", 14, 1.0)
    m.dome(1.45, 1.4, -0.75, 0.47, 0.36, "metal" if k.e < 3 else "panel", 1.05, 14, 4)
    m.round(1.45, 0.7, -0.75, 0.5, 0.12, 0.5, "cloth", 14, player=True)
    m.box(-1.1, 0.05, 1.05, 0.95, 0.12, 0.9, "metal", 0.8)   # Laeufer in der Montage
    tint = (0.72, 0.76, 0.82)
    for s in (-1, 1):
        m.beam((-1.1 + s * 0.16, 0.17, 1.05), (-1.1 + s * 0.14, 0.62, 1.0), 0.12, tint, "metal")
        m.box(-1.1 + s * 0.17, 0.17, 1.1, 0.17, 0.07, 0.28, "metal", tint)
        m.beam((-1.1 + s * 0.33, 0.95, 1.05), (-1.1 + s * 0.36, 0.55, 1.2), 0.1, tint, "metal")
        m.beam((-1.1 + s * 0.42, 0.17, 0.7), (-1.1 + s * 0.42, 1.35, 0.7), 0.06, YELLOW, "metal")
    m.box(-1.1, 0.62, 1.03, 0.46, 0.42, 0.3, "metal", tint, taper=0.04)
    m.box(-1.1, 1.04, 1.06, 0.18, 0.15, 0.18, "metal", tint)
    m.picture((-1.1, 1.07, 1.153), FRONT, 0.15, 0.08, "lit")
    m.beam((-1.55, 1.35, 0.7), (-0.65, 1.35, 0.7), 0.07, YELLOW, "metal")
    for x in (0.35, 0.95):
        pylon(m, x, 1.05, 0.95, 0.13)
    m.box(1.65, 0.05, 0.75, 0.6, 0.55, 0.06, "metal", IRON, skip=())
    m.picture((1.65, 0.1, 0.785), FRONT, 0.54, 0.44, "screen")
    m.banner(-1.35, 1.12, 0.33, 0.28, 0.7)
    m.banner(0.65, 1.12, 0.33, 0.28, 0.7)
    dish(m, -0.4, 1.45, -0.95, 0.3)
    k.flag(m, 1.85, 1.45, 1.4, w=-0.5)


def aa_gun(k, m):
    late = k.epoch >= 13
    m.round(0, 0, 0, 1.52, 0.08, 1.46, "concrete" if not late else "panel", 16, 0.95)
    sandbags(m, 0, 0, 1.22, 0.4, tau - 0.2, 0.08, 2) if not late else [m.box(1.2 * cos(i * tau / 6), 0.08, 1.2 * sin(i * tau / 6), 0.42, 0.34, 0.42, k.wall, k.tint, taper=0.06) for i in range(6)]
    m.round(0, 0.08, 0, 0.55, 0.16, 0.5, "metal", 14, OLIVE if not late else 0.9)
    m.box(0, 0.24, 0, 0.5, 0.3, 0.46, "metal", OLIVE if not late else 1.0, taper=0.05)
    if not late:                                             # Vierlingsflak
        for x in (-0.24, 0.24):
            for y in (0.44, 0.62):
                m.beam((x, y, -0.1), (x, y + 0.62, 0.85), 0.07, IRON, "metal")
                m.beam((x, y + 0.56, 0.76), (x, y + 0.64, 0.88), 0.1, IRON, "metal")
        m.face([(-0.42, 0.3, 0.28), (0.42, 0.3, 0.28), (0.42, 0.8, 0.12), (-0.42, 0.8, 0.12)], "cloth", player=True, outward=(0, 0.3, 1))
        m.face([(-0.42, 0.3, 0.27), (0.42, 0.3, 0.27), (0.42, 0.8, 0.11), (-0.42, 0.8, 0.11)], "metal", OLIVE, outward=(0, -0.3, -1))
        crates(m, -0.95, -0.35, 0.08)
    else:                                                    # Raketenwerfer
        for s in (-1, 1):
            for i in range(2):
                p = (s * (0.36 + i * 0.22), 0.55, -0.35)
                q = (p[0], 1.05, 0.55)
                m.beam(p, q, 0.17, 1.05, "panel")
                m.beam(q, (q[0], 1.13, 0.7), 0.1, (0.85, 0.25, 0.18), "plaster")
        m.box(0, 0.54, 0, 1.3, 0.1, 0.2, "metal", STEEL, skip=())
        m.box(0, 0.54, 0, 0.3, 0.3, 0.3, "cloth", player=True)
        dish(m, 0, 0.84, 0, 0.22)
    m.flag(-0.75, 0.08, -0.85, 1.0, 0.42, 0.26)
    if k.region == "east_asia":
        m.beam((0.7, 0.08, -0.9), (0.7, 0.62, -0.9), 0.05, (1.0, 0.36, 0.24))
        m.gold(0.7, 0.58, -0.9, 0.08, 0.2)
    elif k.region == "central_asia":
        m.round(0, 0.03, 0, 1.49, 0.06, 1.48, "mosaic", 16, skip=(0, 1))
    m.box(0.9, 0.08, -0.55, 0.42, 0.3, 0.32, k.wall, k.tint)
    m.picture((0.9, 0.12, -0.385), FRONT, 0.34, 0.2, "vent")


def space_dock(k, m):
    m.round(0, 0, 0, 2.1, 0.16, 2.02, "panel", 16, 0.8)
    m.round(0, 0.16, 0.25, 1.15, 0.06, 1.12, "asphalt", 16, 1.0)
    m.round(0, 0.165, 0.25, 1.2, 0.045, 1.2, "plaster", 16, GLOW)
    m.picture((0, 0.225, 0.85), FRONT, 1.2, 1.2, "emblem", CIRCLE, up=(0, 0, -1))
    for s in (-1, 1):                                        # Startarme
        m.box(s * 1.45, 0.16, 0.2, 0.46, 1.3, 0.8, "panel", k.tint, taper=0.12)
        m.box(s * 1.45, 0.85, 0.2, 0.44, 0.08, 0.78, "plaster", GLOW, skip=())
        m.beam((s * 1.4, 1.3, 0.2), (s * 0.5, 1.75, 0.2), 0.16, 0.85, "panel")
        m.banner(s * 1.45, 1.1, 0.58, 0.26, 0.6)
    k.body(m, 0, -1.35, 2.3, 0.85, 0.95, 1, y=0.16, glass=True)
    k.roof(m, 0, 1.01, -1.35, 2.3, 0.95, True)
    m.lathe(0, 0.5, 0.25, [(0.16, 0), (0.3, 0.1), (0.36, 0.5), (0.27, 1.0), (0.1, 1.35), (0, 1.45)], "panel", 1.0, 12, 3)   # Raumschiff
    m.lathe(0, 0.95, 0.25, [(0.367, 0), (0.355, 0.14)], "cloth", 1.0, 12, 3, player=True)
    m.picture((0, 1.3, 0.56), FRONT, 0.24, 0.24, "lit", up=(0, 0.95, -0.25))
    for i in range(3):
        a = pi / 2 + i * tau / 3
        c, s = cos(a), sin(a)
        m.beam((c * 0.26, 0.75, 0.25 + s * 0.26), (c * 0.62, 0.22, 0.25 + s * 0.62), 0.08, 0.75, "panel")
    for x in (-1.75, 1.75):
        pylon(m, x, -0.95, 1.3, 0.13, 0.16)
    dish(m, -0.75, 0.16, 1.55, 0.26)
    m.flag(0.75, 0.16, 1.6, 1.1, 0.46, 0.28)


def space_turret(k, m):
    m.round(0, 0, 0, 1.52, 0.2, 1.4, "panel", 12, 0.75)
    m.round(0, 0.2, 0, 1.02, 0.5, 0.8, "panel", 12, k.tint)
    m.round(0, 0.68, 0, 0.84, 0.06, 0.84, "plaster", 12, GLOW, skip=())
    m.round(0, 0.74, 0, 0.72, 0.34, 0.62, "panel", 12, 0.95)
    k.roof(m, 0, 1.08, -0.1, 0.72, 0.72, True, False)
    for s in (-1, 1):                                        # Strahlenkanonen
        m.beam((s * 0.52, 0.95, 0.1), (s * 0.52, 1.45, 1.15), 0.24, 0.85, "panel")
        m.beam((s * 0.52, 1.4, 1.05), (s * 0.52, 1.56, 1.38), 0.13, GLOW, "plaster")
        m.box(s * 0.52, 0.76, 0.05, 0.36, 0.34, 0.46, "panel", 0.8)
        pylon(m, s * 1.05, -0.75, 0.95, 0.14, 0.15)
        m.banner(s * 0.38, 0.66, 0.95, 0.22, 0.42)
    m.face([(-0.3, 0.76, 0.69), (0.3, 0.76, 0.69), (0.28, 1.04, 0.64), (-0.28, 1.04, 0.64)], "cloth", player=True, outward=(0, 0.1, 1))
    m.flag(0, 0.2, -1.15, 1.35, 0.46, 0.28)


def laser_defense(k, m):
    """Laserabwehr: Sockel in der Bauweise der Region, Strahlkopf mit Linse, Kuehlrippen und Suchradar."""
    m.round(0, 0, 0, 1.52, 0.1, 1.46, "panel", 16, 0.8)
    m.round(0, 0.1, 0, 0.95, 0.62, 0.74, k.wall, 12, k.tint)
    m.round(0, 0.7, 0, 0.82, 0.07, 0.82, "plaster", 12, GLOW, skip=())
    m.round(0, 0.77, 0, 0.6, 0.14, 0.56, "metal", 14, 0.8)
    for s in (-1, 1):                                        # Gabel
        m.box(s * 0.5, 0.86, 0, 0.16, 0.78, 0.44, "panel", 0.9, taper=0.04)
        m.box(s * 0.59, 1.32, 0, 0.05, 0.2, 0.2, "plaster", GLOW, skip=())
    m.beam((0, 1.24, -0.55), (0, 1.62, 0.5), 0.62, 0.95, "panel")                    # Strahlkopf
    m.beam((0, 1.62, 0.5), (0, 1.72, 0.78), 0.46, STEEL, "metal")
    m.beam((0, 1.72, 0.77), (0, 1.745, 0.84), 0.34, (0.45, 1.0, 0.95), "plaster")   # Linse
    for i in range(3):                                       # Kuehlrippen
        z = -0.5 + i * 0.2
        m.box(0, 1.5 + i * 0.073, z, 0.72, 0.16, 0.06, "metal", STEEL, skip=())
    m.box(0, 1.7, 0.12, 0.34, 0.12, 0.42, "cloth", player=True, skip=())
    for i in range(4):                                       # Kondensatoren
        a = tau / 8 + i * tau / 4
        x, z = 1.14 * cos(a), 1.14 * sin(a)
        m.round(x, 0.1, z, 0.19, 0.5, 0.19, "metal", 10, 0.9)
        m.round(x, 0.34, z, 0.2, 0.07, 0.2, "plaster", 10, GLOW)
        m.beam((x * 0.88, 0.5, z * 0.88), (x * 0.62, 0.5, z * 0.62), 0.07, IRON, "metal")
    dish(m, 1.1, 0.1, -0.15, 0.24)
    m.banner(0, 0.68, 0.88, 0.3, 0.46)
    m.flag(-1.15, 0.1, -0.3, 1.3, 0.44, 0.28)
    if k.region == "east_asia":
        m.round(0, 0.62, 0, 1.0, 0.08, 0.86, "plaster", 12, (0.78, 0.2, 0.14))
    elif k.region == "central_asia":
        m.round(0, 0.03, 0, 1.49, 0.08, 1.48, "mosaic", 16, skip=(0, 1))
    elif k.region == "mediterranean":
        m.round(0, 0.62, 0, 0.98, 0.08, 0.86, "plaster", 12, (0.8, 0.5, 0.32))
    elif k.region == "north_america":
        m.round(0, 0.62, 0, 0.98, 0.08, 0.86, "plaster", 12, (0.3, 0.42, 0.6))


def drone_station(k, m):
    """Drohnenstation: Halle mit Startdeck, Leitstand, Ladesaeulen und Antennenmast."""
    k.ground(m, 4.3, 4.1)
    k.hall(m, -0.75, -0.95, 2.3, 0.95, 1.7, size=1.1)
    k.body(m, 1.3, -1.05, 1.25, 1.75, 1.3, 3, 0.0, glass=True, size=0.5)          # Leitstand
    m.box(1.3, 1.8, -1.05, 1.5, 0.42, 1.55, "curtain", 1.0, taper=-0.06)
    k.roof(m, 1.3, 2.22, -1.05, 1.5, 1.55, True, False)
    deck, line = ("concrete", 1.05) if k.e < 3 else ("panel", 0.95), YELLOW if k.e < 3 else GLOW
    m.box(0, 0.05, 1.05, 3.9, 0.2, 1.7, deck[0], deck[1], taper=0.03)
    for x in (-1.34, 0.0, 1.34):                             # Start- und Ladeplaetze
        m.round(x, 0.25, 1.05, 0.62, 0.02, 0.62, "plaster", 20, line)
        m.round(x, 0.255, 1.05, 0.55, 0.02, 0.55, "asphalt" if k.e < 3 else "metal", 18, 1.1)
        m.box(x, 0.25, 0.32, 0.2, 0.42, 0.12, "metal", STEEL, taper=0.02)          # Ladesaeule
        m.picture((x, 0.38, 0.386), FRONT, 0.13, 0.16, "screen")
        m.box(x, 0.67, 0.32, 0.22, 0.05, 0.14, "plaster", (0.35, 1.0, 0.5), skip=())
    for x in (-1.9, 1.9):
        for z in (0.3, 1.8):
            m.round(x, 0.25, z, 0.05, 0.1, 0.04, "plaster", 6, (1.0, 0.45, 0.3))
    m.beam((-1.95, 0.05, -1.75), (-1.95, 2.75, -1.75), 0.07, IRON, "metal")        # Funkmast
    for y, w in ((1.5, 0.5), (2.0, 0.4), (2.45, 0.28)):
        m.beam((-1.95 - w / 2, y, -1.75), (-1.95 + w / 2, y, -1.75), 0.04, STEEL, "metal")
        m.beam((-1.95, y, -1.75 - w / 2), (-1.95, y, -1.75 + w / 2), 0.04, STEEL, "metal")
    m.gold(-1.95, 2.72, -1.75, 0.05, 0.12)
    dish(m, 0.35, 0.05, -1.65, 0.34)
    m.banner(-1.55, 0.9, -0.06, 0.26, 0.6)
    m.banner(0.05, 0.9, -0.06, 0.26, 0.6)
    k.flag(m, 2.0, -0.15, 1.5, w=-0.45)


# --- Epoche 14: eigene Entwuerfe, wo die Stufe 12 sonst bis zum Schluss stehen bliebe ---
ACCENT = {"central_asia": (0.3, 1.0, 0.8), "mediterranean": (1.0, 0.85, 0.5), "east_asia": (1.0, 0.5, 0.45)}
GUNMETAL, GLASS = (0.7, 0.75, 0.82), (0.8, 1.0, 1.1)


def tier(k, m, x, y, z, r, h, floors=1, door=False, glass=False):
    """Rundes Geschoss (Ostasien und Nordamerika: eckig) mit Fensterband und Leuchtring; gibt die Oberkante zurueck."""
    glow = ACCENT.get(k.region, GLOW)
    if k.region in ("east_asia", "north_america"):
        w = r * 1.8
        k.body(m, x, z, w, h, w, floors, 0.0 if door else None, y, glass=glass, size=0.55)
        m.box(x, y + h, z, w + 0.2, 0.09, w + 0.2, "panel", 0.8, skip=())
        return y + h + 0.09
    m.round(x, y, z, r * 1.05, 0.14, r * 1.05, "concrete", 18, 0.85)
    m.round(x, y, z, r, h, r, "curtain" if glass else k.wall, 18, GLASS if glass else k.tint)
    n = max(6, int(tau * r / 0.5))
    for f in range(floors):
        low = y + h * (f + 0.3) / floors
        for i in range(0 if glass else n):
            a = tau * i / n
            if not (door and f == 0 and (a < 0.45 or a > tau - 0.45)):
                m.picture((x + sin(a) * (r + 0.02), low, z + cos(a) * (r + 0.02)), (cos(a), 0, -sin(a)), 0.32, min(0.36, h / floors * 0.5), "lit")
        m.round(x, y + h * (f + 1) / floors - 0.07, z, r * 1.035, 0.045, r * 1.035, "plaster", 18, glow, skip=())
    if door:
        m.box(x, y, z + r, 0.76, 0.72, 0.24, "panel", 0.8)
        m.picture((x, y, z + r + 0.13), FRONT, 0.58, 0.64, "airlock")
    m.round(x, y + h, z, r * 1.1, 0.09, r * 1.06, "panel", 18, 0.8, skip=())
    return y + h + 0.09


def crown(k, m, x, y, z, r):
    """Oberer Abschluss nach Region."""
    if k.region == "east_asia":
        m.swept_roof(x, y, z, r * 1.8, r * 1.8, r * 0.75, "panel", (0.75, 0.82, 0.9), 0.24, 0.0, 0.2, 3, 4, edge=(1.0, 0.4, 0.3))
        m.gold(x, y + r * 0.72, z, 0.05, 0.3)
    elif k.region == "north_america":
        m.box(x, y, z, r * 1.1, 0.2, r * 1.1, "panel", 0.85, taper=0.1)
        m.round(x, y + 0.2, z, 0.06, r * 0.9 + 0.35, 0.015, "metal", 6, STEEL)
        m.round(x, y + r * 0.6 + 0.2, z, 0.13, 0.03, 0.13, "plaster", 10, GLOW, skip=())
    elif k.region == "central_asia":
        m.round(x, y, z, r * 0.84, 0.12, r * 0.84, "mosaic", 16)
        m.dome(x, y + 0.12, z, r * 0.82, r * 1.15, "glaze", TURQUOISE, 16, 5, True)
        m.gold(x, y + 0.1 + r * 1.13, z, 0.05, 0.22)
    else:
        glass = k.region == "europe"
        m.dome(x, y, z, r * 0.86, r * 0.72, "curtain" if glass else "panel", (0.8, 1.1, 1.2) if glass else 1.0, 16, 5)
        m.round(x, y + r * 0.7, z, r * 0.12, 0.12, r * 0.05, "plaster", 8, ACCENT.get(k.region, GLOW))


def garden(k, m, x, z, r=0.36):
    """Baum unter einer Glaskuppel."""
    m.round(x, 0.05, z, r * 1.1, 0.12, r * 1.04, "panel", 12, 0.8)
    m.round(x, 0.17, z, r, 0.02, r, "grass", 12, 1.0)
    k.tree(m, x, z, r * 1.9)
    for i in range(4):                                       # nur die Rippen, damit der Baum zu sehen ist
        a, last = i * pi / 4, None
        for j in range(9):
            b = pi * j / 8
            p = (x + cos(a) * cos(b) * r, 0.17 + sin(b) * r * 1.55, z + sin(a) * cos(b) * r)
            if last:
                m.beam(last, p, 0.022, GLOW, "plaster")
            last = p


def railgun(m, x, y, z, s=1.0, angle=0.0, up=0.22, tint=GUNMETAL):
    """Magnetgeschuetz: zwei Schienen mit leuchtenden Spulen."""
    m.round(x, y, z, 0.24 * s, 0.12 * s, 0.2 * s, "metal", 10, tint)
    m.place(x, y, z, angle)
    m.box(0, 0.12 * s, 0, 0.3 * s, 0.24 * s, 0.4 * s, "panel", 0.85, taper=0.03)
    at = lambda t, o=0.0: (o * s, (0.24 + t * sin(up)) * s, t * cos(up) * s)
    for o in (-0.06, 0.06):
        m.beam(at(0.0, o), at(1.15, o), 0.055 * s, tint, "metal", deep=0.1 * s)
    for t in (0.35, 0.6, 0.85):
        m.beam(at(t), at(t + 0.07), 0.2 * s, GLOW, "plaster")
    m.place()


def walker(m, x, z, s=1.0, angle=0.0):
    """Zweibeiniger Kampflaeufer."""
    m.place(x, 0.05, z, angle)
    for a in (-1, 1):
        m.box(a * 0.15 * s, 0, 0.05 * s, 0.15 * s, 0.07 * s, 0.28 * s, "metal", DARK)
        m.beam((a * 0.15 * s, 0.05 * s, 0), (a * 0.17 * s, 0.32 * s, 0.09 * s), 0.09 * s, GUNMETAL, "metal")
        m.beam((a * 0.17 * s, 0.32 * s, 0.09 * s), (a * 0.13 * s, 0.6 * s, -0.02 * s), 0.11 * s, GUNMETAL, "metal")
        m.beam((a * 0.33 * s, 0.78 * s, -0.05 * s), (a * 0.33 * s, 0.72 * s, 0.45 * s), 0.1 * s, IRON, "metal")
    m.box(0, 0.58 * s, 0, 0.46 * s, 0.38 * s, 0.4 * s, "panel", 0.85, taper=0.05)
    m.picture((0, 0.72 * s, 0.19 * s), FRONT, 0.28 * s, 0.13 * s, "lit")
    m.box(0, 0.96 * s, -0.02 * s, 0.26 * s, 0.03 * s, 0.24 * s, "cloth", player=True)
    m.place()


def capsule(k, m, x, z, r, long, y=0.05, stripe=True):
    """Liegende Wohn- oder Laborkapsel laengs Z, Schleuse vorn."""
    ring = [(r * cos(i * pi / 8), r * 0.5 + r * sin(i * pi / 8)) for i in range(9)]
    ring = [(r, 0.0), *ring, (-r, 0.0)]
    for i, (a, b) in enumerate(zip(ring, ring[1:])):
        for lo, hi, cell, tint, own in ((-0.5, 0.18, k.wall, k.tint, False), (0.18, 0.3, "cloth", 1.0, stripe), (0.3, 0.5, k.wall, k.tint, False)):
            m.face([(x + a[0], y + a[1], z + lo * long), (x + a[0], y + a[1], z + hi * long), (x + b[0], y + b[1], z + hi * long), (x + b[0], y + b[1], z + lo * long)],
                   cell if own or cell != "cloth" else k.wall, tint, player=own, outward=(a[0] + b[0], a[1] + b[1] - r * 0.5, 0))
    for s in (-1, 1):
        m.face([(x + a, y + b, z + s * long / 2) for a, b in ring], "panel", 0.85, outward=(0, 0, s))
    m.picture((x, y, z + long / 2 + 0.012), FRONT, r * 1.1, r * 1.15, "airlock")
    for s, right in ((-1, WEST), (1, EAST)):
        for off in (-0.3, 0.0):
            m.picture((x + s * (r + 0.012), y + r * 0.12, z + off * long), right, 0.26, r * 0.36, "lit")


def settlement_14(k, m):
    k.ground(m, 4.0, 2.75)
    top = tier(k, m, 0.0, 0.05, -0.35, 0.82, 0.85, 1, True)
    crown(k, m, 0.0, top, -0.35, 0.82)
    for s in (-1, 1):
        capsule(k, m, s * 1.4, -0.35, 0.38, 1.35)
        m.beam((s * 0.75, 0.3, -0.35), (s * 1.1, 0.3, -0.35), 0.26, 0.85, "panel")
    garden(k, m, -1.35, 0.85, 0.34)
    pylon(m, 1.6, 0.95, 0.95)
    dish(m, 1.05, 0.05, 0.85, 0.24)
    k.flag(m, 0.7, 1.05, 1.5)
    spots(((-0.55, 1.0), (0.45, 0.85)), lambda x, z: k.lamp(m, x, z))


def town_center_14(k, m):
    k.ground(m, 4.5, 4.0)
    y = 0.05
    for r, h, floors in ((1.2, 0.95, 1), (0.88, 0.95, 2), (0.56, 0.85, 1)):
        y = tier(k, m, 0, y, -0.65, r, h, floors, r > 1, r == 0.88)
    crown(k, m, 0, y, -0.65, 0.56)
    for s in (-1, 1):
        capsule(k, m, s * 1.72, -0.7, 0.42, 1.7)
        m.beam((s * 1.1, 0.32, -0.65), (s * 1.4, 0.32, -0.65), 0.28, 0.85, "panel")
        pylon(m, s * 1.95, 0.75, 1.25)
        garden(k, m, s * 1.5, 1.35, 0.36)
        m.banner(s * 0.62, 1.0, 0.5 if k.region in ("east_asia", "north_america") else 0.46, 0.28, 0.66)
        k.flag(m, s * 0.75, 0.95, 1.7)
    m.lathe(0, 0.05, 1.3, [(0.5, 0), (0.5, 0.14), (0.42, 0.14), (0.42, 0.08)], "panel", 1.0, 16, 4)
    m.round(0, 0.1, 1.3, 0.42, 0.03, 0.42, "plaster", 16, (0.3, 0.62, 0.88))
    m.round(0, 0.12, 1.3, 0.05, 0.62, 0.02, "plaster", 6, GLOW)


def capitol_14(k, m):
    k.ground(m, 4.65, 4.2)
    for i in range(3):
        m.box(0, 0.05 + i * 0.08, -0.45, 4.2 - i * 0.2, 0.08, 2.75 - i * 0.2, "panel", 0.8 + i * 0.06)
    y = tier(k, m, 0, 0.29, -0.6, 1.08, 1.05, 2, True)
    m.round(0, y, -0.6, 0.98, 0.4, 0.94, "curtain", 18, GLASS)
    for i in range(12):
        a = i * tau / 12
        m.beam((sin(a) * 1.0, y, -0.6 + cos(a) * 1.0), (sin(a) * 0.97, y + 0.42, -0.6 + cos(a) * 0.97), 0.08, 0.9, "panel")
    m.round(0, y + 0.4, -0.6, 1.06, 0.08, 1.02, "panel", 18, 0.8, skip=())
    if k.region == "north_america":
        m.dome(0, y + 0.48, -0.6, 0.9, 0.85, "panel", 1.0, 18, 5)
        crown(k, m, 0, y + 1.28, -0.6, 0.3)
    else:
        crown(k, m, 0, y + 0.48, -0.6, 1.02)
    for s in (-1, 1):                                        # zwei Tuerme mit Glasseite
        x = s * 1.62
        for low, h, w in ((0.21, 1.3, 0.78), (1.51, 1.0, 0.62), (2.51, 0.55, 0.44)):
            m.box(x, low, -0.75, w, h, w * 1.2, "curtain", GLASS, top="panel")
            for a in (-1, 1):
                for b in (-1, 1):
                    m.box(x + a * w / 2, low, -0.75 + b * w * 0.6, 0.1, h + 0.05, 0.1, "panel", k.tint)
            m.box(x, low + h - 0.02, -0.75, w + 0.14, 0.07, w * 1.2 + 0.14, "plaster", ACCENT.get(k.region, GLOW), skip=())
        m.round(x, 3.1, -0.75, 0.05, 0.6, 0.01, "metal", 6, STEEL)
        m.banner(x, 1.45, -0.23, 0.36, 0.95)
        m.box(s * 1.15, 0.05, 1.45, 1.15, 0.1, 0.9, "grass")
        k.tree(m, s * 1.45, 1.45, 1.0)
        k.tree(m, s * 0.85, 1.6, 0.8)
        k.flag(m, s * 0.5, 1.2, 1.9)
        pylon(m, s * 2.05, 1.1, 1.15, 0.13)
    m.round(0, 0.05, 1.55, 0.26, 0.2, 0.22, "panel", 10, 0.8)
    m.gold(0, 0.25, 1.55, 0.13, 0.42)


def house_14(k, m):
    """Versetzt gestapelte Wohnmodule mit Dachgaerten."""
    k.ground(m, 3.05, 2.7)
    m.box(-0.05, 0.05, -0.3, 0.6, 2.45, 0.6, "panel", 0.75)
    for i, (x, z, w, d) in enumerate(((0.0, -0.2, 1.75, 1.2), (-0.22, -0.34, 1.35, 1.05), (0.2, -0.22, 1.3, 1.1), (-0.08, -0.32, 1.0, 0.9))):
        y = 0.05 + i * 0.6
        k.body(m, x, z, w, 0.54, d, 1, 0.35 if i == 0 else None, y, glass=i == 2, size=0.42)
        m.box(x, y + 0.54, z, w + 0.12, 0.06, d + 0.12, "panel", 0.8, skip=())
        if i < 3:                                            # Gruen auf der freien Terrasse
            side = (1, -1, 1)[i]
            m.box(x + side * (w / 2 - 0.12), y + 0.6, z + d / 2 - 0.2, 0.2, 0.1, 0.34, "grass", 0.95)
    crown(k, m, -0.08, 2.45, -0.32, 0.44)
    k.flag(m, -1.3, 0.55, 1.05, w=0.42)
    garden(k, m, -0.95, 0.88, 0.27)
    m.box(1.08, 0.05, 0.78, 0.5, 0.03, 0.8, "plaster", GLOW)     # Schwebewagen auf der Ladeflaeche
    m.box(1.08, 0.17, 0.78, 0.34, 0.12, 0.66, "panel", 1.0, taper=0.03)
    m.box(1.08, 0.29, 0.74, 0.26, 0.12, 0.36, "curtain", GLASS, taper=0.05)
    m.banner(0.62, 0.52, 0.41, 0.2, 0.36)


def university_14(k, m):
    k.ground(m, 4.1, 2.95, "grass")
    m.box(0, 0, 0.8, 1.4, 0.09, 1.2, "panel", 0.75)
    y = tier(k, m, 0, 0.05, -0.5, 0.95, 0.9, 2, True)        # Bibliothek
    m.round(0, y, -0.5, 0.86, 0.3, 0.82, "curtain", 18, GLASS)
    crown(k, m, 0, y + 0.3, -0.5, 0.9)
    capsule(k, m, -1.5, -0.45, 0.42, 1.6)
    m.beam((-0.85, 0.32, -0.45), (-1.15, 0.32, -0.45), 0.26, 0.85, "panel")
    m.round(1.52, 0.05, -0.45, 0.46, 1.25, 0.4, k.wall, 14, k.tint)                 # Sternwarte
    m.round(1.52, 1.18, -0.45, 0.45, 0.05, 0.45, "plaster", 14, ACCENT.get(k.region, GLOW), skip=())
    m.dome(1.52, 1.28, -0.45, 0.47, 0.46, "panel", 1.0, 14, 5)
    m.beam((1.52, 1.45, -0.45), (1.8, 2.1, -0.02), 0.17, GUNMETAL, "metal")
    m.beam((1.74, 1.96, -0.11), (1.8, 2.1, -0.02), 0.21, GLOW, "plaster")
    m.round(0, 0.09, 0.95, 0.24, 0.22, 0.18, "panel", 10, 0.8)                      # Denkmal: Atom
    m.round(0, 0.68, 0.95, 0.05, 0.12, 0.05, "plaster", 8, (1.0, 0.8, 0.35), skip=())
    for t in range(3):
        a, last = t * pi / 3, None
        for j in range(17):
            b = tau * j / 16
            u, v = cos(b) * 0.36, sin(b) * 0.13
            p = (u * cos(a) - v * sin(a), 0.74 + u * sin(a) + v * cos(a), 0.95)
            if last:
                m.beam(last, p, 0.025, GLOW, "plaster")
            last = p
    for s in (-1, 1):
        k.tree(m, s * 1.05, 0.85, 0.95)
        k.lamp(m, s * 0.6, 1.2)
        m.banner(s * 0.55, 0.92, 0.36, 0.24, 0.6)
    k.flag(m, -1.8, 0.85, 1.4)


def barracks_14(k, m):
    k.ground(m, 3.4, 3.0)
    m.box(-0.3, 0.05, -0.85, 2.55, 0.75, 1.05, k.wall, k.tint, taper=0.12)          # flacher Panzerbau
    m.box(-0.3, 0.8, -0.85, 2.4, 0.09, 0.95, "panel", 0.75, skip=())
    m.box(-0.75, 0.89, -0.9, 1.15, 0.55, 0.72, k.wall, k.tint, taper=0.08)
    k.roof(m, -0.75, 1.44, -0.9, 1.0, 0.6)
    m.box(-0.3, 0.42, -0.85, 2.48, 0.05, 1.0, "plaster", ACCENT.get(k.region, GLOW))
    m.picture((-0.3, 0.05, -0.31), FRONT, 0.62, 0.6, "airlock", up=(0, 0.99, -0.12))
    for x in (-1.15, 0.6):
        m.banner(x, 0.78, -0.33, 0.28, 0.6)
    dish(m, 0.55, 0.89, -0.95, 0.24)
    capsule(k, m, 1.2, 0.0, 0.36, 1.6)
    for x in (-1.15, -0.5):                                  # Kampflaeufer auf dem Appellplatz
        m.round(x, 0.05, 0.45, 0.3, 0.02, 0.3, "plaster", 14, GLOW)
        walker(m, x, 0.45, 0.82)
    railgun(m, 0.3, 0.05, 0.55, 0.62, 0.25)
    for a, b in ((-1.5, -0.55), (0.5, 1.5)):                 # Energiezaun
        for x in (a, b):
            m.round(x, 0.05, 1.35, 0.07, 0.5, 0.05, "panel", 8, 0.75)
        for y in (0.2, 0.32, 0.44):
            m.beam((a, y, 1.35), (b, y, 1.35), 0.025, GLOW, "plaster")
    k.flag(m, -0.2, 1.2, 1.6)


def fortress_14(k, m):
    k.ground(m, 4.55, 4.05)
    h, glow = 0.85, ACCENT.get(k.region, GLOW)
    for x, z, w, d in ((-1.8, 0, 0.36, 2.6), (1.8, 0, 0.36, 2.6), (0, -1.55, 3.0, 0.36), (-1.1, 1.55, 1.1, 0.36), (1.1, 1.55, 1.1, 0.36)):
        m.box(x, 0.05, z, w, h, d, "panel", k.tint, taper=0.05)
        m.box(x, h - 0.12, z, w + 0.02, 0.06, d + 0.02, "plaster", glow, skip=())
        m.box(x, h + 0.03, z, w + 0.06, 0.08, d + 0.06, "panel", 0.78, skip=())
    for s in (-1, 1):
        for t in (-1, 1):                                    # Ecktuerme
            x, z = s * 1.78, t * 1.52
            m.round(x, 0.05, z, 0.58, 1.1, 0.44, "panel", 10, 0.9)
            m.round(x, 1.02, z, 0.47, 0.06, 0.47, "plaster", 10, glow, skip=())
            m.round(x, 1.15, z, 0.54, 0.12, 0.5, "panel", 10, 0.78, skip=())
            railgun(m, x, 1.27, z, 0.72, s * 0.5 if t > 0 else pi - s * 0.5, 0.2)
        m.box(s * 0.52, 0.05, 1.58, 0.24, 1.2, 0.48, "panel", 0.85)
        m.banner(s * 1.1, 0.82, 1.76, 0.32, 0.66)
        missile(m, s * 1.2, 0.05, 0.75, 0.95, 0.09)
    m.box(0, 0.85, 1.58, 1.2, 0.42, 0.42, "panel", 0.9, skip=())
    m.box(0, 0.05, 1.58, 0.82, 0.8, 0.14, "panel", 0.8)
    m.picture((0, 0.05, 1.66), FRONT, 0.78, 0.76, "airlock")
    y = 0.05                                                 # Zitadelle mit Schildgenerator
    for r, high, floors in ((0.92, 1.0, 1), (0.66, 0.85, 1)):
        y = tier(k, m, 0, y, -0.35, r, high, floors, r > 0.9)
    if k.region in ("central_asia", "east_asia"):
        crown(k, m, 0, y, -0.35, 0.5)
    else:
        m.round(0, y, -0.35, 0.34, 0.2, 0.26, "panel", 10, 0.8)
        m.lathe(0, y + 0.42, -0.35, [(0, 0), (0.2, 0.08), (0.28, 0.27), (0.2, 0.46), (0, 0.54)], "plaster", GLOW, 12, 2)
        for i in range(3):
            a = i * tau / 3 + 0.5
            m.beam((cos(a) * 0.42, y, -0.35 + sin(a) * 0.42), (cos(a) * 0.36, y + 0.95, -0.35 + sin(a) * 0.36), 0.07, 0.85, "panel")
    k.flag(m, 0.8, 0.95, 1.9)


def hospital_14(k, m):
    k.ground(m, 4.05, 3.0)
    white = ("plaster", 1.0)
    k.wall, k.tint, usual = white[0], white[1], (k.wall, k.tint)
    y = tier(k, m, -0.1, 0.05, -0.5, 0.82, 1.8, 4, True)
    for s in (-1, 1):
        capsule(k, m, -0.1 + s * 1.35, -0.5, 0.45, 1.7)
        m.beam((-0.1 + s * 0.75, 0.32, -0.5), (-0.1 + s * 1.0, 0.32, -0.5), 0.28, 0.9, "panel")
    m.box(-0.1, 0.82, 0.32, 0.56, 0.56, 0.12, "marble", skip=())
    m.picture((-0.1, 0.87, 0.385), FRONT, 0.46, 0.46, "cross")
    if k.region == "central_asia":
        crown(k, m, -0.1, y, -0.5, 0.6)
    elif k.region == "east_asia":
        crown(k, m, -0.1, y, -0.5, 0.72)
    else:                                                    # Landeplatz auf dem Dach
        m.round(-0.1, y, -0.5, 0.4, 0.1, 0.7, "panel", 16, 0.85)
        m.round(-0.1, y + 0.1, -0.5, 0.74, 0.06, 0.74, "asphalt", 18, 1.1, skip=())
        m.round(-0.1, y + 0.11, -0.5, 0.77, 0.03, 0.77, "plaster", 18, GLOW, skip=())
        m.picture((-0.1, y + 0.166, -0.18), FRONT, 0.64, 0.64, "cross", CIRCLE, up=(0, 0, -1))
    k.wall, k.tint = usual
    m.box(1.2, 0.05, 0.85, 0.95, 0.03, 0.6, "plaster", GLOW)     # Schwebender Rettungswagen
    m.box(1.2, 0.17, 0.85, 0.8, 0.26, 0.38, "plaster", 1.0, taper=0.03)
    m.box(1.5, 0.22, 0.85, 0.24, 0.17, 0.36, "curtain", GLASS)
    m.picture((1.1, 0.19, 1.045), FRONT, 0.22, 0.22, "cross")
    garden(k, m, -1.5, 0.95, 0.36)
    k.tree(m, -0.9, 1.15, 0.8)
    k.lamp(m, 0.45, 1.0)
    k.flag(m, -0.6, 1.0, 1.45)
    m.banner(0.42, 1.2, 0.24 if k.region not in ("east_asia", "north_america") else 0.26, 0.22, 0.5)


def siege_factory_14(k, m):
    k.ground(m, 4.15, 3.6)
    k.hall(m, -0.75, -0.65, 2.3, 0.85, 1.65, size=0.85)
    crown(k, m, 1.22, tier(k, m, 1.22, 0.05, -0.65, 0.62, 1.0, 2, True), -0.65, 0.58)
    for x in (-1.75, 0.25):                                  # Spulen statt Schornsteinen
        m.round(x, 0.05, -1.55, 0.2, 1.75, 0.16, "panel", 10, 0.8)
        for y in (0.6, 1.0, 1.4):
            m.round(x, y, -1.55, 0.26, 0.09, 0.26, "plaster", 10, GLOW, skip=())
        m.lathe(x, 1.8, -1.55, [(0.1, 0), (0.22, 0.1), (0.1, 0.24), (0, 0.27)], "metal", STEEL, 10, 2)
    m.box(-0.55, 0.05, 1.0, 1.5, 0.05, 1.0, "metal", 0.8)        # Magnetgeschuetz auf Ketten
    for s in (-1, 1):
        m.box(-0.55 + s * 0.3, 0.1, 0.9, 0.18, 0.2, 0.95, "plaster", DARK, taper=0.02)
    m.box(-0.55, 0.2, 0.85, 0.5, 0.14, 0.8, "metal", GUNMETAL)
    railgun(m, -0.55, 0.34, 0.65, 0.95, 0.0, 0.3)
    m.box(1.15, 0.05, 0.75, 0.8, 0.14, 0.5, "panel", 0.8)        # Energiezellen
    for i in range(3):
        m.round(0.9 + i * 0.25, 0.19, 0.75, 0.08, 0.3, 0.08, "plaster", 8, GLOW)
        m.round(0.9 + i * 0.25, 0.47, 0.75, 0.1, 0.06, 0.1, "panel", 8, 0.75, skip=())
    crane(m, 1.6, 1.35, 1.3, -0.7, tint=GUNMETAL)
    m.banner(-1.6, 0.86, 0.2, 0.28, 0.66)
    m.banner(0.1, 0.86, 0.2, 0.28, 0.66)
    k.flag(m, -1.9, 1.5, 1.4)


def factory_14(k, m):
    k.ground(m, 4.15, 3.6)
    k.hall(m, -0.5, -0.65, 2.8, 0.95, 1.75, size=1.0)
    y = tier(k, m, 1.5, 0.05, -0.35, 0.48, 1.35, 3, False)       # Leitstand
    crown(k, m, 1.5, y, -0.35, 0.46)
    for x in (1.15, 1.72):                                   # Fusionsbehaelter
        m.round(x, 0.05, -1.35, 0.25, 0.85, 0.25, "panel", 12, 0.85)
        m.round(x, 0.4, -1.35, 0.265, 0.14, 0.265, "plaster", 12, GLOW, skip=())
        m.dome(x, 0.9, -1.35, 0.25, 0.2, "metal", 1.05, 12, 3)
    m.round(-1.0, 0.05, 1.05, 0.62, 0.05, 0.62, "plaster", 18, GLOW)                 # Schwebepanzer
    m.round(-1.0, 0.06, 1.05, 0.55, 0.05, 0.55, "asphalt", 18, 1.1)
    m.place(-1.0, 0.22, 1.05, 0.3)
    m.box(0, 0, 0, 0.95, 0.09, 0.56, "metal", IRON, skip=())
    m.box(0, 0.09, 0, 0.86, 0.08, 0.48, "plaster", GUNMETAL, taper=0.02)
    m.box(-0.05, 0.17, 0, 0.42, 0.14, 0.32, "plaster", 0.95, taper=0.03)
    m.beam((0.1, 0.25, 0), (0.66, 0.27, 0), 0.06, IRON, "metal")
    m.beam((0.56, 0.267, 0), (0.67, 0.27, 0), 0.09, GLOW, "plaster")
    m.box(-0.05, 0.31, 0, 0.2, 0.02, 0.16, "cloth", player=True)
    m.place()
    for x, a in ((0.15, -1), (0.75, 1)):                     # Montagearme
        m.round(x, 0.05, 0.95, 0.14, 0.14, 0.12, "metal", 10, IRON)
        m.beam((x, 0.15, 0.95), (x - a * 0.12, 0.7, 0.95), 0.1, YELLOW, "metal")
        m.beam((x - a * 0.12, 0.7, 0.95), (x + a * 0.2, 0.92, 1.15), 0.08, YELLOW, "metal")
        m.beam((x + a * 0.2, 0.92, 1.15), (x + a * 0.24, 0.62, 1.2), 0.05, STEEL, "metal")
    crates(m, 1.45, 1.1)
    m.banner(-1.6, 0.96, 0.25, 0.3, 0.7)
    m.banner(0.6, 0.96, 0.25, 0.3, 0.7)
    k.flag(m, -1.9, 1.5, 1.4)


LIST = {"settlement": (8, 10, 12, 14), "town_center": (8, 12, 14), "capitol": (8, 10, 12, 14), "house": (8, 9, 10, 11, 12, 14), "university": (8, 11, 14), "dock": (8, 10, 14), "barracks": (8, 10, 12, 14), "tower": (8, 10, 14),
        "wall": (8, 10, 14), "gate": (14,), "gate_leaf": (14,), "fortress": (8, 10, 12, 14), "granary": (8, 11), "temple": (9, 14), "hospital": (9, 10, 11, 14), "farm": (10, 14), "naval_yard": (10, 14), "airport": (10, 12, 14),
        "factory": (10, 12, 14), "siege_factory": (10, 11, 14), "cyber_factory": (11, 14), "drone_station": (12, 14), "laser_defense": (14,), "aa_gun": (11, 13), "space_dock": (15,), "space_turret": (15,)}
REGIONS = {"": "europe", "mediterranean/": "mediterranean", "central_asia/": "central_asia", "east_asia/": "east_asia", "north_america/": "north_america"}
DESIGNS = {"%s%s_%02d" % (folder, name, epoch): (name, epoch, region) for folder, region in REGIONS.items() for name, epochs in LIST.items() for epoch in epochs}


def build(wanted):
    name, epoch, region = DESIGNS[wanted]
    model = kit.Model()
    design = globals().get("%s_%02d" % (name, epoch)) or globals()[name]
    design(Style(region, epoch), model)
    folder, _, stem = wanted.rpartition("/")
    kit.write(FOLDER / folder / ("bld_%s.glb" % stem), model, ("../" if folder else "") + "textures/moderne.png")


if __name__ == "__main__":
    from multiprocessing import get_context
    with get_context("fork").Pool(5) as pool:
        list(pool.imap(build, sys.argv[1:] or DESIGNS))
