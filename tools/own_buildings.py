#!/usr/bin/env python3
"""Erzeugt die eigenständigen frühen Gebäudemodelle ohne externe Dateien."""
import argparse
from collections import defaultdict
import json
from math import cos, sin, sqrt, tau
from pathlib import Path
import struct

from own_building_designs import MATERIALS, design

ROOT = Path(__file__).resolve().parents[1]
FOLDER = ROOT / "assets" / "buildings"
EARLY_VARIANTS = {
    "house": (1, 2, 3),
    "settlement": (1, 3),
    "town_center": (1, 2, 3),
    "barracks": (1, 3),
}
PALETTES = {
    1: {"wall": "b48b59", "trim": "654732", "roof": "9d682e", "roof_edge": "c29145", "base": "796e60"},
    2: {"wall": "a9a08c", "trim": "5b4230", "roof": "806444", "roof_edge": "af8b57", "base": "665f54"},
    3: {"wall": "ceb18b", "trim": "76533e", "roof": "944c38", "roof_edge": "b76b48", "base": "948775"},
}
COMMON = {"dark": "35291f", "wood": "8c6241", "grain": "c5a374", "copper": "4b8279", "PlayerCloth": "d4d8dd"}
REGIONAL_PALETTES = {
    "mediterranean": (
        {"wall": "bfa275", "roof": "aa8260", "roof_edge": "cbab7c"},
        {"wall": "d1ba98", "roof": "b08560", "roof_edge": "d4ad80"},
        {"wall": "dec49b", "roof": "a25d42", "roof_edge": "c98862"},
    ),
    "central_asia": (
        {"wall": "c0ad89", "roof": "b19b7c", "roof_edge": "dbc5a0"},
        {"wall": "cdbd9f", "roof": "969b91", "roof_edge": "d2c19e"},
        {"wall": "d3c3a2", "roof": "7e918c", "roof_edge": "cdb98e"},
    ),
    "east_asia": (
        {"wall": "b79866", "roof": "8c6b43", "roof_edge": "b8915b"},
        {"wall": "bc9b72", "roof": "575f57", "roof_edge": "899281"},
        {"wall": "cfad80", "roof": "486258", "roof_edge": "739083"},
    ),
    "north_america": (
        {"wall": "b09063", "roof": "716043", "roof_edge": "a58759"},
        {"wall": "9e7856", "roof": "777258", "roof_edge": "a58b5e"},
        {"wall": "ad805c", "roof": "6b6654", "roof_edge": "988565"},
    ),
}
ERA_PALETTES = {
    4: {"wall": "b8ad96", "trim": "746553", "roof": "8b5341", "roof_edge": "a06c56", "base": "7d776d"},
    5: {"wall": "9e947f", "trim": "5d4b3b", "roof": "716050", "roof_edge": "9a7756", "base": "6b665f"},
    6: {"wall": "c0b49b", "trim": "685444", "roof": "795549", "roof_edge": "a37a60", "base": "736e68"},
    7: {"wall": "cbb698", "trim": "7a5e4d", "roof": "925442", "roof_edge": "b78164", "base": "8b8276"},
    8: {"wall": "b7987d", "trim": "776053", "roof": "836568", "roof_edge": "a28788", "base": "827b75"},
    9: {"wall": "9f7d6a", "trim": "5f5853", "roof": "655c54", "roof_edge": "877767", "base": "7f7a72"},
    10: {"wall": "9a9385", "trim": "66645d", "roof": "687171", "roof_edge": "838d89", "base": "797973"},
    11: {"wall": "a3a296", "trim": "65685e", "roof": "687875", "roof_edge": "8b9992", "base": "737b78"},
    12: {"wall": "b0b2aa", "trim": "616865", "roof": "617075", "roof_edge": "88999e", "base": "727b7d"},
    13: {"wall": "a3acaf", "trim": "576a72", "roof": "4e6973", "roof_edge": "7b9da7", "base": "6f8187"},
    14: {"wall": "9fadb3", "trim": "536774", "roof": "506979", "roof_edge": "84a3b2", "base": "71828b"},
    15: {"wall": "a8b7bd", "trim": "4c616d", "roof": "425c70", "roof_edge": "85a6b8", "base": "667a86"},
}
REGIONAL_ACCENTS = {
    "mediterranean": {"wall": "d1b99a", "roof": "996052", "trim": "876c54"},
    "central_asia": {"wall": "bcb196", "roof": "778e85", "trim": "646454"},
    "east_asia": {"wall": "b4a58c", "roof": "4d6e63", "trim": "71544a"},
    "north_america": {"wall": "ac9380", "roof": "6d665c", "trim": "6d594d"},
}


class Model:
    def __init__(self):
        self.triangles = defaultdict(list)

    def solid(self, points, faces, material):
        """Schreibt konvexe Körper mit nach außen gerichteten Flächen."""
        center = tuple(sum(p[axis] for p in points) / len(points) for axis in range(3))
        for face in faces:
            a, b, c = (points[i] for i in face[:3])
            u, v = tuple(y - x for x, y in zip(a, b)), tuple(y - x for x, y in zip(a, c))
            n = (u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0])
            outward = sum(value * (a[i] - center[i]) for i, value in enumerate(n))
            length = sqrt(sum(value * value for value in n))
            if length < 1e-8:
                raise ValueError(f"Entartete Fläche: {points}, {face}")
            sign = 1 if outward >= 0 else -1
            normal = tuple(sign * value / length for value in n)
            face = face if sign > 0 else face[::-1]
            for i in range(1, len(face) - 1):
                self.triangles[material].extend((points[j], normal) for j in (face[0], face[i], face[i + 1]))

    def box(self, x, y, z, width, height, depth, material):
        self.frustum(x, y, z, width, depth, height, width, depth, material)

    def frustum(self, x, y, z, width, depth, height, top_width, top_depth, material):
        points = [
            (x + dx * w / 2, y + lift, z + dz * d / 2)
            for lift, w, d in ((0, width, depth), (height, top_width, top_depth))
            for dx, dz in ((-1, -1), (1, -1), (1, 1), (-1, 1))
        ]
        self.prism(points, 4, material)

    def round(self, x, y, z, radius, height, top, material, sides=10, depth=1.0):
        points = [
            (x + radius * cos(i * tau / sides), y + lift, z + radius * depth * sin(i * tau / sides))
            for lift, radius in ((0, radius), (height, top))
            for i in range(sides)
        ]
        self.prism(points, sides, material)

    def prism(self, vertices, sides, material):
        faces = [tuple(range(sides)), tuple(range(sides, sides * 2))]
        for i in range(sides):
            j = (i + 1) % sides
            faces.append((i, j, j + sides, i + sides))
        self.solid(vertices, faces, material)

    def gable(self, x, y, z, width, depth, height, material):
        points = [
            (x + dx * width / 2, y + rise * height, z + dz * depth / 2)
            for dz in (-1, 1)
            for dx, rise in ((-1, 0), (1, 0), (0, 1))
        ]
        self.prism(points, 3, material)

    def banner(self, x, y, z, width, height):
        self.box(x, y, z, 0.045, height + 0.47, 0.045, "trim")
        self.box(x, y + height + 0.33, z, width + 0.10, 0.045, 0.055, "trim")
        self.frustum(x, y + 0.34, z - 0.022, width * 0.69, 0.028, height, width, 0.028, "PlayerCloth")
        self.box(x, y + height + 0.24, z - 0.025, width * 0.85, 0.035, 0.038, "grain")


def entrance(model, x, y, front, width, height):
    model.box(x, y, front - 0.02, width, height, 0.055, "dark")
    for dx in (-0.53, 0.53):
        model.box(x + width * dx, y, front - 0.045, 0.09, height + 0.07, 0.11, "trim")
    model.box(x, y + height, front - 0.035, width + 0.16, 0.10, 0.15, "trim")


def european_hut(model, x, z, w, d, h, era):
    """Eingang liegt jeweils auf der Seite −Z."""
    model.box(x, 0, z, w + 0.12, 0.11, d + 0.18, "base")
    if era == 1:
        model.round(x, 0.10, z, w * 0.48, h - 0.10, w * 0.42, "wall", depth=d / w)
        model.round(x, h - 0.08, z, w * 0.57, 0.11, w * 0.54, "roof_edge", depth=d / w)
        model.round(x, h + 0.02, z, w * 0.54, w * 0.30, w * 0.13, "roof", depth=d / w)
        model.round(x, h + w * 0.30, z, w * 0.15, w * 0.10, w * 0.035, "roof_edge", depth=d / w)
        model.box(x, 0.11, z - d * 0.43, w * 0.36, h * 0.78, d * 0.10, "wall")
        entrance(model, x, 0.11, z - d * 0.48, w * 0.20, h * 0.63)
    elif era == 2:
        model.box(x, 0.10, z, w, h - 0.10, d, "wall")
        model.box(x, h * 0.41, z, w + 0.035, 0.07, d + 0.035, "base")
        model.gable(x, h, z, w + 0.21, d + 0.21, w * 0.37, "roof")
        model.box(x, h - 0.035, z, w + 0.19, 0.085, d + 0.19, "roof_edge")
        model.box(x, h + w * 0.34, z, 0.10, 0.085, d + 0.24, "trim")
        entrance(model, x, 0.11, z - d / 2, w * 0.26, h * 0.68)
        for dx in (-0.34, 0.34):
            model.box(x + dx * w, h * 0.54, z - d / 2 - 0.015, w * 0.10, h * 0.13, 0.038, "dark")
    else:
        model.frustum(x, 0.10, z, w, d, h - 0.10, w * 0.94, d * 0.94, "wall")
        model.box(x, h * 0.31, z, w + 0.025, 0.08, d + 0.025, "base")
        model.box(x, h - 0.025, z, w + 0.10, 0.10, d + 0.10, "trim")
        model.frustum(x, h + 0.06, z, w + 0.22, d + 0.22, w * 0.21, w * 0.64, d * 0.63, "roof")
        model.box(x, h + w * 0.20, z, w * 0.68, 0.085, d * 0.67, "roof_edge")
        entrance(model, x, 0.11, z - d / 2, w * 0.25, h * 0.67)
        for dx in (-0.36, 0.36):
            model.box(x + dx * w, h * 0.59, z - d * 0.50, w * 0.09, h * 0.15, 0.085, "dark")


def mediterranean_hut(model, x, z, w, d, h, era):
    model.frustum(x, 0, z, w + 0.10, d + 0.12, 0.15, w, d, "base")
    model.frustum(x, 0.13, z, w, d, h - 0.13, w * 0.94, d * 0.94, "wall")
    if era < 3:
        model.box(x, h, z, w * 1.04, 0.11, d * 1.06, "roof")
        model.box(x, h + 0.11, z + d * 0.44, w * 1.04, 0.14, 0.10, "wall")
        for side in (-1, 1):
            model.box(x + side * w * 0.48, h + 0.11, z, 0.11, 0.14, d, "wall")
    else:
        model.frustum(x, h, z, w * 1.11, d * 1.12, w * 0.19, w * 0.40, d * 0.72, "roof")
        model.box(x, h + w * 0.19, z, w * 0.43, 0.075, d * 0.74, "roof_edge")
    entrance(model, x, 0.14, z - d / 2, w * 0.23, h * 0.63)
    porch = z - d * 0.55
    model.box(x, 0, porch, w * 0.74, 0.13, 0.43, "base")
    for side in (-1, 1):
        model.frustum(x + side * w * 0.30, 0.13, porch - 0.12, 0.16, 0.16, h * 0.76, 0.13, 0.13, "wall")
    model.box(x, 0.13 + h * 0.76, porch - 0.08, w * 0.76, 0.10, 0.46, "roof_edge")


def steppe_hut(model, x, z, w, d, h, era):
    depth = d / w
    sides = 12
    model.round(x, 0, z, w * 0.47, 0.10, w * 0.47, "base", sides, depth)
    model.round(x, 0.10, z, w * 0.46, h * 0.68, w * 0.46, "wall", sides, depth)
    rim = 0.10 + h * 0.68
    for y in (0.25, rim - 0.09):
        model.round(x, y, z, w * 0.47, 0.065, w * 0.47, "trim", sides, depth)
    model.round(x, rim, z, w * 0.47, w * 0.24, w * 0.15, "roof", sides, depth)
    model.round(x, rim + w * 0.24, z, w * 0.16, 0.08 + era * 0.02, w * 0.12, "roof_edge", sides, depth)
    model.box(x, 0.10, z - d * 0.43, w * 0.30, h * 0.65, 0.27, "wall")
    entrance(model, x, 0.10, z - d * 0.43 - 0.14, w * 0.19, h * 0.53)


def east_asian_hut(model, x, z, w, d, h, era):
    platform = 0.14 + era * 0.045
    model.box(x, 0, z, w + 0.21, platform, d + 0.22, "base")
    model.box(x, platform, z, w, h - platform, d, "wall")
    for dx in (-0.47, -0.23, 0.23, 0.47):
        model.box(x + w * dx, platform, z - d / 2, 0.082, h - platform, 0.11, "trim")
    model.frustum(x, h - 0.04, z, w * 1.25, d * 1.18, w * 0.11, w * 1.05, d * 0.99, "roof_edge")
    model.frustum(x, h - 0.04 + w * 0.11, z, w * 1.05, d * 0.99, w * 0.22, w * 0.19, d * 0.88, "roof")
    model.box(x, h - 0.04 + w * 0.33, z, w * 0.20, 0.09, d * 0.92, "trim")
    if era == 3:
        for dx in (-0.59, 0.59):
            for dz in (-0.53, 0.53):
                model.frustum(x + dx * w, h, z + dz * d, 0.16, 0.20, 0.18, 0.06, 0.08, "roof_edge")
    model.box(x, 0, z - d * 0.61, w * 0.42, platform * 0.5, 0.35, "base")
    entrance(model, x, platform, z - d / 2, w * 0.22, (h - platform) * 0.74)


def north_american_hut(model, x, z, w, d, h, era):
    platform = 0.10 + era * 0.04
    model.box(x, 0, z, w * 1.02, platform, d * 1.11, "base")
    model.box(x, platform, z, w, h - platform, d, "wall")
    for lift in (0.25, 0.50, 0.75):
        model.box(x, platform + (h - platform) * lift, z, w + 0.07, 0.073, d + 0.07, "wood")
    for dx in (-0.47, 0.47):
        model.box(x + w * dx, platform, z, 0.13, h - platform, d + 0.13, "trim")
    model.gable(x, h, z - 0.10, w * 1.22, d + 0.43, w * (0.33 if era == 1 else 0.41), "roof")
    model.box(x, h - 0.03, z - 0.10, w * 1.22, 0.075, d + 0.43, "roof_edge")
    entrance(model, x, platform, z - d / 2, w * 0.25, (h - platform) * 0.81)
    if era > 1:
        model.box(x, 0, z - d * 0.59, w * 0.53, platform * 0.6, 0.39, "wood")


HUTS = {
    "europe": european_hut,
    "mediterranean": mediterranean_hut,
    "central_asia": steppe_hut,
    "east_asia": east_asian_hut,
    "north_america": north_american_hut,
}


def storehouse(model, x, z, era):
    for dx in (-0.49, 0.49):
        model.box(x + dx, 0, z, 0.11, 0.91, 1.32, "trim")
    model.box(x, 0.31, z, 1.14, 0.08, 1.43, "wood")
    model.frustum(x, 0.88, z, 1.31, 1.53, 0.19, 1.14, 1.30, "roof")
    for dz in (-0.34, 0.34):
        model.round(x, 0.40, z + dz, 0.24, 0.33, 0.20, "grain", sides=8)
        model.round(x, 0.71, z + dz, 0.23, 0.05, 0.23, "trim", sides=8)
    if era == 3:
        model.box(x, 0, z, 1.32, 0.13, 1.57, "base")


def house(model, era, region):
    HUTS[region](model, -0.10, 0.08, 2.45, 2.24, 1.12, era)
    model.round(0.94, 0, -0.99, 0.19, 0.27, 0.17, "roof_edge", sides=8)
    model.box(-0.15, 0, -1.24, 0.84, 0.08, 0.31, "base")
    model.banner(1.38, 0, -0.88, 0.33, 0.51)


def settlement(model, era, region):
    HUTS[region](model, -0.71, 0.20, 2.45, 2.35, 1.22, era)
    storehouse(model, 1.27, 0.33, era)
    model.box(0.40, 0, -1.14, 1.46, 0.10, 0.64, "base")
    for x, z in ((1.25, -0.99), (1.76, -0.69)):
        model.box(x, 0.10, z, 0.43, 0.34, 0.45, "wood")
        model.box(x, 0.41, z, 0.46, 0.07, 0.48, "grain")
    model.banner(-0.06, 0, -1.25, 0.43, 0.68)


def town_center(model, era, region):
    # Großer Versammlungsbau hinter einem freien Platz und zwei Eingangspfeilern.
    model.frustum(0, 0, 0.07, 4.65, 4.02, 0.16, 4.46, 3.84, "base")
    HUTS[region](model, 0, 0.58, 3.53, 2.44, 1.55, era)
    model.box(0, 0.14, -0.81, 2.28, 0.08, 1.17, "base")
    model.box(0, 0, -1.94, 1.05, 0.10, 0.31, "base")
    for x in (-1.23, 1.23):
        if era == 1:
            model.round(x, 0.16, -1.32, 0.19, 1.19, 0.11, "trim", sides=7)
            model.round(x, 1.34, -1.32, 0.20, 0.16, 0.065, "roof_edge", sides=7)
        else:
            model.frustum(x, 0.16, -1.34, 0.44, 0.43, 1.02, 0.34, 0.34, "wall")
            model.box(x, 1.15, -1.34, 0.49, 0.13, 0.49, "trim")
        model.banner(x, 0.16, -1.58, 0.55, 0.72)
    if era == 3 and region == "europe":
        model.round(0, 2.22, 0.59, 0.36, 0.27, 0.29, "copper", sides=8)
        model.round(0, 2.46, 0.59, 0.33, 0.30, 0.045, "copper", sides=8)


def barracks(model, era, region):
    HUTS[region](model, 0, 0.50, 2.95, 1.96, 1.16, era)
    for x in (-1.69, 1.69):
        for z in (-1.44, -0.99, -0.54, -0.09):
            model.round(x, 0, z, 0.19, 0.98 if era == 1 else 0.70, 0.11, "trim", sides=6)
        model.box(x, 0.37, -0.76, 0.21, 0.10, 1.62, "wood")
    for x in (-1.05, 1.05):
        model.box(x, 0.12, -0.83, 0.52, 0.48, 0.22, "wood")
        model.box(x, 0.31, -0.96, 0.45, 0.10, 0.09, "copper" if era == 3 else "grain")
    model.banner(0.71, 0, -1.26, 0.46, 0.89)


DESIGNS = {"house": house, "settlement": settlement, "town_center": town_center, "barracks": barracks}


def write_glb(path, model, palette, *, centered=True, generator="Vertumnus tools/own_buildings.py",
              texture_uri=None, map_uv=None):
    blob = bytearray()
    views, accessors, materials, primitives = [], [], [], []

    def store(values):
        offset = len(blob)
        dimension = len(values[0])
        for value in values:
            blob.extend(struct.pack(f"<{dimension}f", *value))
        views.append({"buffer": 0, "byteOffset": offset, "byteLength": len(blob) - offset, "target": 34962})
        accessors.append({"bufferView": len(views) - 1, "componentType": 5126, "count": len(values),
                          "type": f"VEC{dimension}", "min": list(map(min, zip(*values))), "max": list(map(max, zip(*values)))})
        return len(accessors) - 1

    def linear(channel):
        srgb = channel / 255
        return srgb / 12.92 if srgb < 0.04045 else ((srgb + 0.055) / 1.055) ** 2.4

    # Auf den Bauplatz zentrieren. Godot skaliert später die längste Grundkante.
    points = [p for vertices in model.triangles.values() for p, _ in vertices]
    center_x = (min(p[0] for p in points) + max(p[0] for p in points)) / 2 if centered else 0
    center_z = (min(p[2] for p in points) + max(p[2] for p in points)) / 2 if centered else 0
    for name, vertices in model.triangles.items():
        rgb = bytes.fromhex(palette[name])
        materials.append({"name": name, "pbrMetallicRoughness": {
            "baseColorFactor": [*(linear(value) for value in rgb), 1.0],
            "metallicFactor": 0.19 if name == "copper" else 0.0, "roughnessFactor": 0.86}})
        position = store([(p[0] - center_x, p[1], p[2] - center_z) for p, _ in vertices])
        normal = store([n for _, n in vertices])
        attributes = {"POSITION": position, "NORMAL": normal}
        uv = map_uv(name, vertices) if map_uv else None
        if uv is not None:
            attributes["TEXCOORD_0"] = store(uv)
            materials[-1]["pbrMetallicRoughness"]["baseColorTexture"] = {"index": 0}
        primitives.append({"attributes": attributes, "material": len(materials) - 1})

    document = {"asset": {"version": "2.0", "generator": generator},
                "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"mesh": 0, "name": path.stem}],
                "meshes": [{"primitives": primitives}], "materials": materials,
                "accessors": accessors, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}
    if texture_uri:
        document["images"] = [{"uri": texture_uri}]
        document["samplers"] = [{"wrapS": 33071, "wrapT": 33071}]
        document["textures"] = [{"source": 0, "sampler": 0}]
    metadata = json.dumps(document, separators=(",", ":")).encode()
    metadata += b" " * (-len(metadata) % 4)
    header = struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(metadata) + 8 + len(blob))
    output = header + struct.pack("<I4s", len(metadata), b"JSON") + metadata + struct.pack("<I4s", len(blob), b"BIN\0") + blob
    if not path.exists() or path.read_bytes() != output:
        path.write_bytes(output)


def palette_for(era, region):
    if era <= 3:
        regional = REGIONAL_PALETTES.get(region, ({}, {}, {}))
        return COMMON | PALETTES[era] | regional[era - 1]
    colors = ERA_PALETTES[era].copy()
    for key, accent in REGIONAL_ACCENTS.get(region, {}).items():
        base = bytes.fromhex(colors[key])
        regional = bytes.fromhex(accent)
        colors[key] = bytes(round(a * 0.58 + b * 0.42) for a, b in zip(base, regional)).hex()
    return COMMON | colors


# Diese Modelle bauen tools/textured_buildings.py (Epoche 4 bis 7) und tools/textured_modern.py (ab Epoche 8); hier nicht ueberschreiben.
TEXTURED = {("house", 6), ("temple", 6), ("barracks", 6), ("capitol", 6), ("settlement", 6), ("town_center", 6), ("farm", 6), ("granary", 6),
            ("university", 6), ("hospital", 6), ("siege_factory", 6), ("fortress", 6), ("stable", 6), ("archery_range", 6),
            ("tower", 6), ("wall", 6), ("gate", 6), ("gate_leaf", 6), ("dock", 6),
            ("house", 7), ("stable", 7), ("archery_range", 7), ("siege_factory", 7)}      # Epochen 1 bis 5: textured_early.py


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=FOLDER)
    args = parser.parse_args()
    variants = json.loads((ROOT / "data" / "building_models.json").read_text(encoding="utf-8"))
    # [ab Epoche, Modellstufe]: gebaut wird die Modellstufe
    variants = {kind: [era[1] if isinstance(era, list) else era for era in eras] for kind, eras in variants.items()}
    # Imperiale und moderne Tore verwenden den normalen Turm und ein in Godot zusammengesetztes Torblatt.
    variants["gate"] = [era for era in variants["gate"] if era not in (8, 10)]
    variants["gate_leaf"] = variants["gate"]
    for region in HUTS:
        folder = args.output if region == "europe" else args.output / region
        folder.mkdir(parents=True, exist_ok=True)
        for kind, eras in variants.items():
            for era in eras:
                if args.output == FOLDER and (era <= 5 or era >= 8 or (kind, era) in TEXTURED):
                    continue
                model = Model()
                if era in EARLY_VARIANTS.get(kind, ()):
                    DESIGNS[kind](model, era, region)
                else:
                    design(kind, model, era, region)
                path = folder / f"bld_{kind}_{era:02d}.glb"
                if kind not in ("dock", "wall", "gate", "gate_leaf", "tower"):   # Entwurf hat den Eingang bei -Z; im Spiel zeigt er zum Spieler (+Z)
                    model.triangles = {name: [((-p[0], p[1], -p[2]), (-n[0], n[1], -n[2])) for p, n in part] for name, part in model.triangles.items()}
                write_glb(path, model, MATERIALS | palette_for(era, region), centered=kind != "gate_leaf")


if __name__ == "__main__":
    main()
