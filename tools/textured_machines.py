#!/usr/bin/env python3
"""Baut Belagerungswaffen, Geschuetze, Panzer, Laeufer und Flugzeuge als bewegliche Modelle. Alles selbst entworfen.

Aufruf: python3 -B tools/textured_machines.py [einheit ...]
Vorn ist -Z, der Boden liegt auf y = 0, die laengste Grundkante misst genau 10.
Bewegliche Teile sind eigene Knoten: "Turret" zielt, "orbital_..." dreht sich, Raeder, Beine und Rohre haben die Ablaeufe walk und action."""
from math import cos, hypot, pi, sin, sqrt, tau
from pathlib import Path
import json
import struct
import sys

import textured_buildings as kit
import textured_ships as ships
import vehicle_textures as board
from textured_ships import EAST, WEST, mix

kit.NAMES = board.NAMES
kit.TILE = {"strake": 1.6, "deck": 1.6, "beam": 0.8, "skin": 2.6, "steel": 3.0, "grip": 2.0, "tread": 1.3, "camo": 3.4,
            "cloth": 0.9, "ribs": 1.0, "plaster": 1.8, "canvas": 1.6}
kit.PARTS = {"road": ("wheels", 0, 0, .5, .5), "tyre": ("wheels", .5, 0, 1, .5), "sprocket": ("wheels", 0, .5, .5, 1), "fan": ("wheels", .5, .5, 1, 1),
             "holes": ("steel_parts", 0, 0, .5, .5), "door": ("steel_parts", .5, 0, 1, .5), "cells": ("steel_parts", 0, .5, .5, 1), "radar": ("steel_parts", .5, .5, 1, 1),
             "bridge": ("glass_parts", 0, 0, .5, .5), "glow": ("glass_parts", .5, 0, 1, .5), "canopy": ("glass_parts", 0, .5, .5, 1), "core": ("glass_parts", .5, .5, 1, 1),
             "grille": ("marks", 0, 0, .5, .5), "warning": ("marks", .5, 0, 1, .5), "hatch": ("marks", 0, .5, .5, 1), "crate": ("marks", .5, .5, 1, 1),
             "gold": ("plaster", .4, .4, .5, .5)}
FOLDER = Path(__file__).resolve().parents[1] / "assets/vehicles"
IRON, BLACK, BRONZE = (0.24, 0.25, 0.27), (0.13, 0.13, 0.14), (0.62, 0.4, 0.17)
GLOW, PALE, SLATE = (0.5, 1.0, 1.0), (0.82, 0.86, 0.9), (0.33, 0.38, 0.45)
CIRCLE = [(0.5 + 0.5 * cos(i * tau / 12), 0.5 + 0.5 * sin(i * tau / 12)) for i in range(12)][::-1]
AXES = {"x": (1.0, 0.0, 0.0), "y": (0.0, 1.0, 0.0), "z": (0.0, 0.0, 1.0)}


def quat(axis, angle):
    s = sin(angle / 2)
    return (AXES[axis][0] * s, AXES[axis][1] * s, AXES[axis][2] * s, cos(angle / 2))


def rotate(p, axis, angle):
    c, s = cos(angle), sin(angle)
    x, y, z = p
    return (x, y * c - z * s, y * s + z * c) if axis == "x" else (x * c + z * s, y, -x * s + z * c) if axis == "y" else (x * c - y * s, x * s + y * c, z)


class Machine(ships.Ship):
    """Modell aus mehreren Knoten. Alle Punkte werden in Fahrzeugkoordinaten angegeben, auch fuer drehbare Teile."""
    def __init__(self):
        super().__init__()
        self.nodes = {"hull": {"at": (0.0, 0.0, 0.0), "parent": None, "tilt": None, "parts": self.parts}}
        self.clips = {"walk": {}, "action": {}}
        self.length = {"walk": 1.0, "action": 1.0}
        self.floating = False

    def shade(self, p, tint, floor_y=0.0):
        k = 0.84 if self.floating else 0.72 + 0.28 * min(1.0, max(0.0, p[1] / 0.9))
        return tuple(min(1.0, k * c) for c in (tint if isinstance(tint, tuple) else (tint,) * 3))

    def node(self, name, at=(0.0, 0.0, 0.0), parent="hull", tilt=None):
        """Neuen beweglichen Teil beginnen; tilt: (Achse, Winkel) kippt die Drehachse (lokal Y)."""
        self.nodes[name] = {"at": at, "parent": parent, "tilt": tilt, "parts": {"Bauwerk": [], "PlayerCloth": []}}
        self.use(name)

    def use(self, name="hull"):
        self.parts = self.nodes[name]["parts"]

    def turn_keys(self, clip, name, axis, keys):
        self.clips[clip][name, "rotation"] = [(t, quat(axis, a)) for t, a in keys]

    def move_keys(self, clip, name, keys):
        self.clips[clip][name, "translation"] = keys

    def roll(self, name, seconds=1.0):
        self.turn_keys("walk", name, "x", [(seconds * i / 4, -tau * i / 4) for i in range(5)])
        self.length["walk"] = seconds

    def recoil(self, name, back=0.6, rise=0.0):
        self.move_keys("action", name, [(0.0, (0, 0, 0)), (0.06, (0, -rise * back, back)), (0.5, (0, 0, 0)), (1.0, (0, 0, 0))])

    # --- Bauteile ---
    def hub(self, x, y, z, r, part, side, tint=1.0):
        self.picture((x, y - r, z), EAST if side > 0 else WEST, 2 * r, 2 * r, part, CIRCLE, tint=tint)

    def tyre(self, x, y, z, r, w, part="tyre", tint=1.0, sides=14):
        """Rad mit gezeichneter Nabe."""
        self.pipe([(x - w / 2, y, z), (x + w / 2, y, z)], r, "plaster", BLACK, sides)
        for s in (-1, 1):
            self.hub(x + s * (w / 2 + 0.012), y, z, r, part, s, tint)

    def spoked(self, x, y, z, r, tint=1.0, spokes=8, rim=0.09, iron=True):
        """Speichenrad aus Holz mit Eisenreif."""
        ring = [(x, y + (r - rim) * cos(i * tau / 14), z + (r - rim) * sin(i * tau / 14)) for i in range(15)]
        self.pipe(ring, rim, "beam", tint, 5)
        if iron:
            for a, b in zip(ring, ring[1:]):
                g = (r + 0.02) / (r - rim)
                out = [(p[0], y + (p[1] - y) * g, z + (p[2] - z) * g) for p in (a, b)]
                self.face([(x - rim, out[0][1], out[0][2]), (x + rim, out[0][1], out[0][2]), (x + rim, out[1][1], out[1][2]), (x - rim, out[1][1], out[1][2])], "plaster", IRON, outward=kit.sub(out[0], (x, y, z)))
        for i in range(spokes):
            a = (i + 0.5) * tau / spokes
            self.pipe([(x, y, z), (x, y + r * 0.9 * cos(a), z + r * 0.9 * sin(a))], [0.055, 0.04], "beam", tint, 4)
        self.pipe([(x - 0.2, y, z), (x + 0.2, y, z)], [0.15, 0.13], "beam", tint * 0.8 if not isinstance(tint, tuple) else tint, 8)

    def solid_wheel(self, x, y, z, r, w=0.2):
        """Scheibenrad aus Bohlen."""
        self.pipe([(x - w / 2, y, z), (x + w / 2, y, z)], r, "beam", 1.05, 14)
        for s in (-1, 1):
            self.pipe([(x + s * w * 0.4, y, z), (x + s * w * 0.95, y, z)], r * 0.24, "beam", 0.75, 8)
            for dz in (-0.45, 0.45):
                self.pipe([(x + s * w * 0.56, y - r * 0.75, z + dz * r), (x + s * w * 0.56, y + r * 0.75, z + dz * r)], 0.05, "beam", 0.7, 4)

    def track(self, side, x, width, loop, wheels, tint=(0.7, 0.7, 0.68)):
        """Kette: loop sind (z, y) im Umlauf, wheels (z, y, Radius, Bild)."""
        a, b = x - width / 2, x + width / 2
        run = 0.0
        mz, my = sum(p[0] for p in loop) / len(loop), sum(p[1] for p in loop) / len(loop)
        for (z0, y0), (z1, y1) in zip(loop, loop[1:] + loop[:1]):
            long = hypot(z1 - z0, y1 - y0) / kit.TILE["tread"]
            self.mapped([(a, y0, z0), (b, y0, z0), (b, y1, z1), (a, y1, z1)], [(0, run), (1, run), (1, run + long), (0, run + long)], "tread", 1.0,
                        (0, (y0 + y1) / 2 - my, (z0 + z1) / 2 - mz))
            run += long
        for s in (-1, 1):
            self.face([(x + s * (width / 2 - 0.06), my + (y - my) * 0.96, mz + (z - mz) * 0.98) for z, y in loop], "plaster", (0.17, 0.17, 0.17), outward=(s, 0, 0))
        for z, y, r, part in wheels:
            self.pipe([(x + side * (width / 2 - 0.08), y, z), (x + side * (width / 2 + 0.02), y, z)], r, "plaster", BLACK, 12)
            self.hub(x + side * (width / 2 + 0.032), y, z, r, part, side, tint)

    def slab(self, low, high, cell, tint=1.0, y0=0.0, y1=1.0, skip=(0,), top=None, player=False):
        """Koerper zwischen zwei gleich langen Grundrissen (x, z)."""
        self.prism([(x, y0, z) for x, z in low] + [(x, y1, z) for x, z in high], len(low), cell, tint, skip, top, player=player)

    def oval(self, rings, cell="skin", tint=1.0, sides=14, player=(), ends=True):
        """Rumpf aus Ringen laengs Z: (z, y, halbe Breite, halbe Hoehe). player: Nummern der Abschnitte in Spielerfarbe."""
        at = lambda r, i: (r[2] * sin(i * tau / sides), r[1] + r[3] * cos(i * tau / sides), r[0])
        run = 0.0
        for k, (a, b) in enumerate(zip(rings, rings[1:])):
            long = hypot(b[0] - a[0], max(b[2], b[3]) - max(a[2], a[3])) / kit.TILE[cell]
            for i in range(sides):
                g = (i + 0.5) * tau / sides
                lean = (max(a[2], a[3]) - max(b[2], b[3])) / max(0.01, b[0] - a[0])
                self.mapped([at(a, i), at(a, i + 1), at(b, i + 1), at(b, i)], [(i / sides * 2, run), ((i + 1) / sides * 2, run), ((i + 1) / sides * 2, run + long), (i / sides * 2, run + long)],
                            "cloth" if k in player else cell, tint, (sin(g), cos(g), lean), k in player)
            run += long
        if ends:
            for r, way in ((rings[0], -1), (rings[-1], 1)):
                if r[2] > 0.05:
                    self.face([at(r, i) for i in range(sides)], cell, tint, outward=(0, 0, way))

    def glass(self, z0, z1, y, w, h, tint=1.0, bars=2, frame=(0.5, 0.52, 0.54)):
        """Kabinenhaube: vorn flach ansteigend, hinten auslaufend."""
        steps = [(z0, 0.02, 0.35), (z0 + (z1 - z0) * 0.28, 0.85, 0.95), (z0 + (z1 - z0) * 0.55, 1.0, 1.0), (z1, 0.12, 0.5)]
        arc = 6
        at = lambda s, i: (w * s[2] * cos(pi * i / arc), y + h * s[1] * sin(pi * i / arc), s[0])
        cell, u0, v0, u1, v1 = kit.PARTS["canopy"]
        for a, b in zip(steps, steps[1:]):
            for i in range(arc):
                pts = [at(a, i), at(a, i + 1), at(b, i + 1), at(b, i)]
                n = kit.cross(kit.sub(pts[2], pts[0]), kit.sub(pts[3], pts[1]))
                g = (i + 0.5) * pi / arc
                if kit.dot(n, (cos(g), sin(g), 0)) < 0:
                    pts, n = pts[::-1], tuple(-c for c in n)
                uvs = [self.uv(kit.NAMES.index(cell), u0 + (u1 - u0) * (0.1 + 0.8 * (p[2] - z0) / (z1 - z0)), v0 + (v1 - v0) * (0.92 - 0.84 * min(1.0, max(0.0, (p[1] - y) / h)))) for p in pts]
                self._emit("Bauwerk", pts, kit.unit(n), uvs, [(tint,) * 3] * 4)
        for s in steps[1:1 + bars]:
            self.pipe([at((s[0], s[1] * 1.02, s[2] * 1.02), i) for i in range(arc + 1)], 0.025, "plaster", frame, 4)

    def wing(self, root, tip, thick=0.14, cell="skin", tint=1.0, both=True, band=None, tipped=True, end=0.04):
        """Tragflaeche; root und tip: (x, y, z vorn, z hinten). band: (von, bis) Anteil der Spannweite in Spielerfarbe."""
        cuts = [0.0, *(band or ()), 1.0]
        for s in (-1, 1) if both else (1,):
            for a, b in zip(cuts, cuts[1:]):
                mine = bool(band) and (a, b) == tuple(band)
                pts = []
                for lift in (-1, 1):
                    for t, back in ((a, 0), (b, 0), (b, 1), (a, 1)):
                        x, y, z0, z1 = (root[k] + (tip[k] - root[k]) * t for k in range(4))
                        h = (thick + (end - thick) * t) / 2
                        pts.append((s * x, y + lift * (h if not back else h * 0.3), z0 if not back else z1))
                # Vorderkante gerundet durch eine zusaetzliche Kante
                self.solid(pts, [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6)], "cloth" if mine else cell, tint, (), None, player=mine)

    def fin(self, x, root, tip, thick=0.12, cell="skin", tint=1.0, band=None, lean=0.0):
        """Leitwerk; root und tip: (y, z vorn, z hinten); lean: Neigung nach aussen."""
        cuts = [0.0, *(band or ()), 1.0]
        for a, b in zip(cuts, cuts[1:]):
            mine = bool(band) and (a, b) == tuple(band)
            pts = []
            for side in (-1, 1):
                for t, back in ((a, 0), (b, 0), (b, 1), (a, 1)):
                    y, z0, z1 = (root[k] + (tip[k] - root[k]) * t for k in range(3))
                    pts.append((x + lean * (y - root[0]) + side * thick / 2 * (0.5 if back else 1.0), y, z1 if back else z0))
            self.solid(pts, [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6)], "cloth" if mine else cell, tint, (), None, player=mine)

    def propeller(self, name, x, y, z, r, blades=3, rpm=375, tint=(0.2, 0.2, 0.21), spinner=0.16, way="ccw", hub=(0.7, 0.7, 0.7)):
        self.node("orbital_%s_%d_%s" % (way, rpm, name), (x, y, z), tilt=("x", pi / 2))
        for i in range(blades):
            a = i * tau / blades
            c, s = cos(a), sin(a)
            w = r * 0.085
            for f in (-1, 1):
                self.face([(x + c * r * 0.08 - s * w * 0.6, y + s * r * 0.08 + c * w * 0.6, z + 0.03), (x + c * r * 0.6 - s * w, y + s * r * 0.6 + c * w, z + 0.03), (x + c * r - s * w * 0.4, y + s * r + c * w * 0.4, z),
                           (x + c * r + s * w * 0.4, y + s * r - c * w * 0.4, z), (x + c * r * 0.6 + s * w, y + s * r * 0.6 - c * w, z - 0.04), (x + c * r * 0.08 + s * w * 0.6, y + s * r * 0.08 - c * w * 0.6, z - 0.03)],
                          "plaster", tint, outward=(0, 0, f))
        if spinner:
            self.pipe([(x, y, z - spinner * 1.9), (x, y, z - spinner * 0.9), (x, y, z + 0.1)], [0.02, spinner * 0.8, spinner], "plaster", hub, 8)
        self.use()

    def rotor(self, name, x, y, z, r, blades=4, rpm=400, way="ccw", tint=(0.2, 0.21, 0.22), width=0.2, side=False):
        """Hubschrauberrotor; side: Heckrotor an der Seite."""
        self.node("orbital_%s_%d_%s" % (way, rpm, name), (x, y, z), tilt=("z", pi / 2) if side else None)
        spot = (lambda a, q, h: (x + h, y + a, z + q)) if side else (lambda a, q, h: (x + a, y + h, z + q))
        for i in range(blades):
            c, s = cos(i * tau / blades), sin(i * tau / blades)
            corner = lambda u, v, h: spot(c * u - s * v, s * u + c * v, h)
            for f in (-1, 1):
                self.face([corner(0.1, -width / 2, 0.0), corner(r, -width / 2, -0.03 * r * 0.4), corner(r, width / 2, -0.03 * r * 0.4), corner(0.1, width / 2, 0.02)], "plaster", tint, outward=(f, 0, 0) if side else (0, f, 0))
        self.pipe([spot(0, 0, -0.12), spot(0, 0, 0.14)], r * 0.05 + 0.03, "plaster", (0.45, 0.46, 0.47), 8)
        self.use()


def write(name, model):
    """Alle Knoten auf Laenge 10 bringen und als GLB mit den Ablaeufen walk und action speichern."""
    solid = [v[0] for key, n in model.nodes.items() if not key.startswith("orbital") for part in n["parts"].values() for v in part]
    low, high = [min(p[k] for p in solid) for k in range(3)], [max(p[k] for p in solid) for k in range(3)]
    k = 10.0 / max(high[0] - low[0], high[2] - low[2])
    shift = (0.0, 0.0 if model.floating else low[1], (low[2] + high[2]) / 2)
    blob, views, accessors, meshes, materials, nodes = bytearray(), [], [], [], [], []

    def store(rows, kind, code, target=None, bounds=False):
        while len(blob) % 4:
            blob.append(0)
        start = len(blob)
        for r in rows:
            blob.extend(struct.pack("<" + code * len(r), *r))
        views.append({"buffer": 0, "byteOffset": start, "byteLength": len(blob) - start, **({"target": target} if target else {})})
        item = {"bufferView": len(views) - 1, "componentType": {"f": 5126, "H": 5123}[code], "count": len(rows), "type": kind}
        if bounds:
            item.update(min=[min(c) for c in zip(*rows)], max=[max(c) for c in zip(*rows)])
        accessors.append(item)
        return len(accessors) - 1

    for part in ("Bauwerk", "PlayerCloth"):
        materials.append({"name": part, "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0.0, "roughnessFactor": 0.88}})
    order, total, rest = list(model.nodes), 0, {}
    for key in order:
        n = model.nodes[key]
        at = n["at"] if n["parent"] else shift
        tilt = n["tilt"]
        primitives = []
        for number, rows in enumerate(n["parts"].values()):
            if not rows:
                continue
            index, unique, places = {}, [], []
            for p, normal, uv, color in rows:
                q = tuple((p[i] - at[i]) * k for i in range(3))
                if tilt:
                    q, normal = rotate(q, tilt[0], -tilt[1]), rotate(normal, tilt[0], -tilt[1])
                v = (tuple(round(c, 4) for c in q), tuple(round(c, 3) for c in normal), tuple(round(c, 5) for c in uv), tuple(round(c, 3) for c in color))
                if v not in index:
                    index[v] = len(unique)
                    unique.append(v)
                places.append((index[v],))
            total += len(places) // 3
            primitives.append({"attributes": {"POSITION": store([v[0] for v in unique], "VEC3", "f", 34962, True), "NORMAL": store([v[1] for v in unique], "VEC3", "f", 34962),
                                              "TEXCOORD_0": store([v[2] for v in unique], "VEC2", "f", 34962), "COLOR_0": store([v[3] for v in unique], "VEC3", "f", 34962)},
                               "indices": store(places, "SCALAR", "H", 34963), "material": number})
        item = {"name": key if n["parent"] else name}
        if primitives:
            item["mesh"] = len(meshes)
            meshes.append({"primitives": primitives})
        if n["parent"]:
            base = model.nodes[n["parent"]]["at"] if model.nodes[n["parent"]]["parent"] else shift
            rest[key] = tuple((n["at"][i] - base[i]) * k for i in range(3))
            item["translation"] = [round(c, 5) for c in rest[key]]
            if tilt:
                item["rotation"] = [round(c, 6) for c in quat(*tilt)]
        nodes.append(item)
    for i, key in enumerate(order):
        kids = [j for j, other in enumerate(order) if model.nodes[other]["parent"] == key]
        if kids:
            nodes[i]["children"] = kids
    document = {"asset": {"version": "2.0", "generator": "Vertumnus tools/textured_machines.py"}, "scene": 0, "scenes": [{"nodes": [0]}], "nodes": nodes, "meshes": meshes, "materials": materials,
                "textures": [{"source": 0, "sampler": 0}], "images": [{"uri": "textures/fahrzeuge.png"}], "samplers": [{"magFilter": 9729, "minFilter": 9987}]}
    used = sorted({key for clip in model.clips.values() for key in clip})
    if used:
        document["animations"] = []
        for clip, tracks in model.clips.items():
            samplers, channels, long = [], [], model.length[clip]
            for target in used:
                calm = (0.0, 0.0, 0.0, 1.0) if target[1] == "rotation" else (0.0, 0.0, 0.0)
                keys = tracks.get(target) or [(0.0, calm), (long, calm)]
                values = [v for _, v in keys]
                if target[1] == "translation":
                    values = [tuple(rest[target[0]][i] + v[i] * k for i in range(3)) for v in values]
                samplers.append({"input": store([(t,) for t, _ in keys], "SCALAR", "f", None, True), "output": store(values, "VEC4" if target[1] == "rotation" else "VEC3", "f"), "interpolation": "LINEAR"})
                channels.append({"sampler": len(samplers) - 1, "target": {"node": order.index(target[0]), "path": target[1]}})
            document["animations"].append({"name": clip, "samplers": samplers, "channels": channels})
    while len(blob) % 4:
        blob.append(0)
    document.update(accessors=accessors, bufferViews=views, buffers=[{"byteLength": len(blob)}])
    text = json.dumps(document, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    path = FOLDER / (name + ".glb")
    path.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(blob)) + struct.pack("<I4s", len(text), b"JSON") + text + struct.pack("<I4s", len(blob), b"BIN\0") + bytes(blob))
    print(name, total, "Dreiecke", len(nodes), "Teile", path.stat().st_size // 1024, "KB")


if __name__ == "__main__":
    sys.modules["textured_machines"] = sys.modules["__main__"]
    from textured_siege import DESIGNS as SIEGE
    DESIGNS = dict(SIEGE)
    for module in ("textured_armor", "textured_walkers", "textured_aircraft", "textured_drones", "textured_animals"):
        if (Path(__file__).parent / (module + ".py")).exists():
            DESIGNS.update(__import__(module).DESIGNS)
    for wanted in sys.argv[1:] or DESIGNS:
        machine = Machine()
        machine.floating = DESIGNS[wanted].__module__ == "textured_aircraft" or wanted.endswith("_drone")
        DESIGNS[wanted](machine)
        write(wanted, machine)
