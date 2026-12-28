#!/usr/bin/env python3
"""Aeltere Fassung der Flotte, ersetzt durch tools/textured_ships.py. Erzeugt sie mit einheitlicher Wasserlinie und Bugrichtung −Z."""
import argparse
import json
from math import cos, sin, tau
from pathlib import Path
import struct
from zlib import crc32

from own_buildings import Model, write_glb
from ship_textures import RELATIVE_PATH, mapped_uv, write_atlas

ROOT = Path(__file__).resolve().parents[1]
KENNEY = ROOT / "quellen" / "kenney_watercraft"
KENNEY_BOATS = {
    "fishing_boat_imperial": ("boat-sail-a", 0.26),
    "fishing_boat_trawler": ("boat-fishing-small", 0.38),
}
SUBMARINES = ("u_boat", "nautilus", "trident", "hunter_submarine", "missile_submarine")
CARRIERS = ("enterprise_carrier", "supercarrier")
COLORS = {
    "wood": "a2784d", "rail": "664831", "deck": "b99668", "sail": "ddd0ab", "rope": "8b7964", "grain": "c2a277",
    "steel": "677780", "upper": "9da6a3", "glass": "496b76", "waterline": "753f34",
    "PlayerCloth": "c1c6c6", "marking": "e3dfce", "runway": "444e58", "trim": "655856",
}
GENERATOR = "Vertumnus tools/own_ships.py"


def hull(model, beam, deck, draught, *, stern=0.63, bow=0.10, material="wood", length=10.0,
         stations=None, below_water=None):
    """Stilisierter Rumpf aus unterschiedlich breiten Spanten."""
    if stations is None:
        stations = [(-0.5, bow), (-0.33, 0.72), (-0.07, 1.0), (0.25, 0.94), (0.50, stern)]
    for (a, width_a), (b, width_b) in zip(stations, stations[1:]):
        points = []
        for z, width in ((a, width_a), (b, width_b)):
            half = beam * 0.5 * width
            points.extend((x * half, y, z * length) for x, y in (
                (-0.48, -draught), (0.48, -draught), (0.91, 0),
                (1, deck), (-1, deck), (-0.91, 0),
            ))
        count = 6
        caps = [(0, 1, 2, 3, 4, 5), (11, 10, 9, 8, 7, 6)]
        upper = [(2, 3, 9, 8), (3, 4, 10, 9), (4, 5, 11, 10)]
        lower = [(0, 1, 7, 6), (1, 2, 8, 7), (5, 0, 6, 11)]
        model.solid(points, caps + upper, material)
        model.solid(points, lower, below_water or material)


def sail(model, width, bottom, height, z, *, square=True):
    points = []
    for side in (-1, 1):
        for x, y, billow in ((-0.50, 0, 0.09), (0.50, 0.13, 0.09),
                             (0.42 if square else -0.29, 1, -0.11), (-0.43, 0.94, -0.09)):
            points.append((x * width, bottom + y * height, z + billow + side * 0.045))
    model.prism(points, 4, "sail")
    model.box(0, bottom + height * 0.95, z, width * 0.93, 0.09, 0.09, "rail")
    model.box(0, 0.28, z + 0.13, 0.13, bottom + height - 0.13, 0.13, "rail")
    model.box(0.23, bottom + height + 0.10, z + 0.13, 0.54, 0.34, 0.065, "PlayerCloth")


def crate(model, x, y, z, width, depth):
    model.box(x, y, z, width, 0.49, depth, "rail")
    model.box(x, y + 0.45, z, width + 0.03, 0.07, depth + 0.04, "deck")


def raft(model, type_id):
    count = 7 if type_id == "transport_raft" else 6
    width = 4.1 if type_id == "transport_raft" else 3.35
    for i in range(count):
        x = (i - (count - 1) / 2) * width / count
        model.frustum(x, -0.22, 0, width / count * 0.97, 10 - abs(x) * 0.35,
                      0.47, width / count * 0.93, 9.8 - abs(x) * 0.35, "wood")
    for z in (-2.80, 2.64):
        model.box(0, 0.23, z, width, 0.14, 0.33, "rope")
    if type_id == "war_raft":
        for x in (-1.20, 1.20):
            model.box(x, 0.35, -0.68, 0.14, 0.51, 2.0, "rail")
        sail(model, 1.55, 1.18, 1.49, 0.03, square=False)
    else:
        crate(model, -0.42, 0.36, 1.18, 0.71, 0.82)
        model.round(0.55, 0.36, 1.14, 0.38, 0.32, 0.34, "rope", sides=8)
        model.banner(0.68, 0.35, 3.56, 0.61, 0.81)


def oars(model, beam, count):
    for side in (-1, 1):
        for i in range(count):
            z = -2.55 + i * (5.0 / max(1, count - 1))
            half = beam * 0.47
            points = [(side * x, y, z + offset + lean) for lean in (-0.06, 0.06)
                      for x, y, offset in ((half, 0.4, 0), (half + 0.65, 0.11, 0.36),
                                          (half + 0.95, 0.055, 0.58), (half + 0.67, 0.18, 0.34))]
            model.prism(points, 4, "rope")


def galley(model, type_id, era):
    large = type_id.startswith("battleship")
    light = type_id.startswith("frigate")
    beam = 2.14 if light else (3.15 if large else 2.58)
    deck = 0.44 + (era - 3) * 0.065 + (0.17 if large else 0)
    hull(model, beam, deck, 0.32, stern=0.38 + era * 0.05)
    model.box(0, deck - 0.02, 0, beam * 0.69, 0.09, 5.96, "deck")
    oars(model, beam, era + (3 if large else 1))
    sail(model, beam * 0.87, 1.33 + deck, 2.12 if large else 1.82, -0.25, square=era <= 4 or large)
    model.frustum(0, deck, 2.70, beam * 0.66, 1.22, 0.36 if large else 0.21, beam * 0.59, 0.95, "rail")
    if large:
        for x in (-beam * 0.29, beam * 0.29):
            model.box(x, deck, 1.82, 0.18, 0.45, 1.04, "PlayerCloth")
    model.frustum(0, -0.10, -4.58, beam * 0.20, 0.76, 0.21, beam * 0.14, 0.44, "trim")


def sailing_ship(model, type_id, era, *, transport=False):
    galleon = type_id.startswith("galleon")
    heavy = type_id.startswith("battleship")
    beam = 3.55 if transport else (3.25 if heavy else 2.88 if galleon else 2.53)
    deck = 0.80 if heavy or galleon else 0.64
    hull(model, beam, deck, 0.52, stern=0.85 if heavy or transport else 0.60, bow=0.12)
    model.box(0, deck, 0.30, beam * 0.70, 0.09, 5.68, "deck")
    model.frustum(0, deck, 3.27, beam * 0.81, 1.68, 1.08 if galleon else 0.77 if heavy else 0.56, beam * 0.70, 1.28, "rail")
    for x in (-beam * 0.42, beam * 0.42):
        model.box(x, deck, -0.33, 0.12, 0.29, 5.55, "rail")
        for z in (-2.10, -1.32, -0.53, 0.28, 1.10, 1.91):
            model.box(x, deck + 0.04, z, 0.15, 0.22, 0.22, "trim" if not transport else "wood")
    masts = (-2.40, 0.05, 2.63) if heavy or galleon or era >= 9 else (-1.47, 1.31)
    for i, z in enumerate(masts):
        sail(model, beam * (0.80 + 0.12 * (i == 1)), 1.27 + deck, 1.53 + 0.38 * (i == 1) + (era - 7) * 0.16,
             z, square=era > 7 and (not galleon or i < 2))
    if heavy:
        for side in (-1, 1):
            for z in (-1.42, -0.02, 1.22):
                model.box(side * beam * 0.43, deck + 0.22, z, 0.64, 0.14, 0.13, "trim")
    if transport:
        for z in (-0.64, 0.49, 1.62):
            crate(model, 0.41, deck, z, 0.67, 0.91)
    model.box(0, deck + 0.06, -4.09, 0.14, 0.14, 1.60, "wood")


def ferry(model, type_id, era):
    if era == 2:
        raft(model, type_id)
        return
    if era in (3, 4):
        hull(model, 3.26, 0.54, 0.38, stern=0.81, bow=0.38)
        model.box(0, 0.51, 0.42, 2.25, 0.14, 6.05, "deck")
        for z in (-1.92, -0.54, 0.73, 1.93):
            crate(model, 0.59, 0.65, z, 0.90, 0.92)
        sail(model, 2.23, 1.40, 2.17 + (era - 3) * 0.40, -0.34)
    else:
        sailing_ship(model, type_id, era, transport=True)


def modern_surface(model, type_id, era):
    transport = type_id.startswith("transport")
    heavy = type_id in {"dreadnought", "bismarck", "heavy_transport_ship", "capital_ship"}
    cruiser = type_id in {"good_hope", "gunboat_cruiser", "dardo_cruiser"}
    digital = era >= 13
    beam = 3.26 if heavy or transport else (2.60 if cruiser else 2.15)
    beam *= {"gunboat_cruiser": 0.85, "air_defense_cruiser": 0.93, "capital_ship": 1.09}.get(type_id, 1.0)
    hull(model, beam, 0.67, 0.49, stern=0.73 if transport else 0.61, material="steel")
    model.box(0, 0.65, 0.08, beam * 0.69, 0.09, 6.70, "runway")
    bridge_z = 2.22 if transport else {"heavy_transport_ship": 0.85, "air_defense_cruiser": -0.53}.get(type_id, 0.21)
    model.frustum(0, 0.72, bridge_z, beam * 0.61, 1.77, 0.84, beam * 0.44, 1.24, "upper")
    model.box(0, 1.47, bridge_z - 0.23, beam * 0.55, 0.21, 0.93, "glass")
    model.box(0, 1.66, bridge_z - 0.20, beam * 0.58, 0.08, 1.01, "upper")
    stack_count = 1 if digital or transport or type_id == "gunboat_cruiser" else (3 if type_id in ("good_hope", "dreadnought") else 2)
    for i in range(stack_count):
        z = bridge_z + 0.73 + i * 0.66
        model.frustum(0, 0.78, z, 0.45, 0.55, 1.14, 0.32, 0.43, "steel")
        model.box(0, 1.88, z, 0.36, 0.11, 0.45, "runway")
    model.banner(0.29, 1.66, bridge_z + 0.10, 0.52, 0.77)
    if transport:
        for z in (-2.42, -1.19, 0):
            for x in (-0.52, 0.52):
                crate(model, x, 0.75, z, 0.83, 0.96)
    else:
        for z in (-3.15, -1.92, 3.04) if heavy else (-2.74, 3.01):
            model.frustum(0, 0.73, z, beam * 0.45, 0.78, 0.40, beam * 0.34, 0.58, "upper")
            for x in (-0.21, 0.21) if heavy else (0,):
                model.box(x, 0.95, z - 0.46, 0.11, 0.11, 0.84, "steel")
        if digital:
            for x in (-beam * 0.26, beam * 0.26):
                model.frustum(x, 0.72, 0.9, 0.38, 2.23, 0.30, 0.18, 1.62, "glass")


def submarine(model, type_id):
    size = SUBMARINES.index(type_id)
    radius = 0.61 + size * 0.055
    stations = [(-5.0, 0.09), (-4.2, 0.80), (-2.95, 1.0), (2.83, 0.91), (4.39, 0.46), (5.0, 0.13)]
    for (z1, r1), (z2, r2) in zip(stations, stations[1:]):
        points = [(radius * r * cos(i * tau / 12), -0.36 + radius * r * 0.80 * sin(i * tau / 12), z)
                  for z, r in ((z1, r1), (z2, r2)) for i in range(12)]
        model.prism(points, 12, "runway")
    z = -1.33 + size * 0.38
    model.frustum(0, -0.09, z, 0.72, 1.87 if size < 2 else 1.31, 0.75 + size * 0.015, 0.47, 0.93, "steel")
    for index in range(2 if size < 2 else 3):
        model.box(-0.15 + index * 0.15, 0.59, z + index * 0.21, 0.057, 0.25, 0.062, "upper")
    model.box(0, 0.38, z - 0.62, 0.44, 0.13, 0.05, "PlayerCloth")
    for x in (-0.75, 0.75):
        model.frustum(x * 0.65, -0.44, 3.63, 0.68, 0.67, 0.12, 0.46, 0.56, "steel")


def carrier(model, type_id):
    future = type_id == "supercarrier"
    beam = 2.77 if future else 2.55
    hull(model, beam, 0.75, 0.55, material="steel", below_water="waterline", stations=[
        (-0.50, 0.08), (-0.43, 0.44), (-0.30, 0.84), (-0.09, 1.0),
        (0.30, 0.96), (0.44, 0.76), (0.50, 0.61),
    ])
    # Flugdeck mit zulaufendem Bug und abgeschrägtem Heck. Mittelachse auf der bestehenden Deckhöhe.
    if future:
        outline = [(0, -5.0), (1.21, -4.18), (1.62, -2.91), (1.62, 3.28), (1.19, 4.88),
                   (-1.10, 4.88), (-1.62, 3.38), (-1.62, -1.05), (-1.37, -3.92)]
    else:
        outline = [(0, -5.0), (0.90, -4.57), (1.38, -3.65), (1.53, -2.15), (1.53, 3.72),
                   (1.23, 4.80), (-1.23, 4.80), (-1.53, 3.72), (-1.53, -2.15), (-1.38, -3.65), (-0.90, -4.57)]
    points = [(x, y, z) for y in (0.755, 0.888) for x, z in outline]
    model.prism(points, len(outline), "runway")
    model.box(0, 0.888, -0.02, 0.054, 0.012, 8.65, "marking")
    for z in (-4.10, -3.28, 3.36, 4.16):
        for x in (-0.39, 0.39):
            model.box(x, 0.889, z, 0.48, 0.011, 0.075, "marking")
    starboard = 1.23 if not future else 1.36
    model.frustum(starboard, 0.88, 1.37, 0.46, 1.42, 0.64, 0.36, 0.96, "upper")
    model.box(starboard, 1.48, 1.18, 0.42, 0.17, 0.82, "glass")
    model.round(starboard, 1.60, 1.30, 0.13, 0.49, 0.067, "steel", sides=8)
    model.banner(starboard - 0.08, 1.60, 1.33, 0.36, 0.58)
    if future:
        for x in (-beam * 0.42, beam * 0.42):
            model.box(x, 0.68, 0.08, 0.18, 0.077, 3.82, "glass")
    else:
        for x in (-1.17, 1.17):
            model.box(x, 0.65, 1.84, 0.15, 0.09, 2.84, "rail")


def fishing_boat(model, era):
    beam = 2.67 if era < 10 else 3.25
    hull(model, beam, 0.50, 0.35, stern=0.70, material="wood" if era < 10 else "steel")
    if era < 10:
        sail(model, 2.09, 1.18, 2.02, -0.74, square=False)
    else:
        model.frustum(0, 0.49, -0.68, 1.73, 2.11, 0.89, 1.34, 1.87, "upper")
        model.box(0, 1.21, -1.68, 1.56, 0.17, 0.36, "glass")
        model.box(0.81, 0.56, 0.56, 0.14, 1.29, 0.16, "steel")
        model.box(0, 1.79, 0.56, 1.70, 0.14, 0.16, "steel")
        model.banner(0.45, 1.32, -0.22, 0.41, 0.59)
    for x in (-0.54, 0.54):
        model.round(x, 0.50, 2.23, 0.40, 0.44, 0.34, "rope", sides=8)


def build(model, name, era):
    if name in SUBMARINES:
        submarine(model, name)
    elif name in CARRIERS:
        carrier(model, name)
    elif era == 2:
        raft(model, name)
    elif name.startswith("fishing"):
        fishing_boat(model, era)
    elif name.startswith("transport") and era <= 9:
        ferry(model, name, era)
    elif era <= 6:
        galley(model, name, era)
    elif era <= 9 and name != "gunboat_cruiser":
        sailing_ship(model, name, era)
    else:
        modern_surface(model, name, era)


def kenney_boat(path, source_name, waterline):
    """Bettet Kenneys Farbtafel ein und richtet Geometrie und Wasserlinie für Godot aus."""
    source = (KENNEY / f"{source_name}.glb").read_bytes()
    length, kind = struct.unpack_from("<I4s", source, 12)
    document = json.loads(source[20:20 + length])
    size, bin_kind = struct.unpack_from("<I4s", source, 20 + length)
    if kind != b"JSON" or bin_kind != b"BIN\0" or len(document["buffers"]) != 1:
        raise ValueError(f"Unerwartetes Kenney-GLB: {source_name}")
    blob = bytearray(source[28 + length:28 + length + size])
    positions, normals = set(), set()
    vertex_positions = {}
    for mesh in document["meshes"]:
        for primitive in mesh["primitives"]:
            positions.add(primitive["attributes"]["POSITION"])
            normals.add(primitive["attributes"]["NORMAL"])
    for index in positions | normals:
        accessor = document["accessors"][index]
        view = document["bufferViews"][accessor["bufferView"]]
        start = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
        coordinates = []
        for i in range(accessor["count"]):
            address = start + i * view.get("byteStride", 12)
            x, y, z = struct.unpack_from("<3f", blob, address)
            point = (-x, y - (waterline if index in positions else 0), -z)
            coordinates.append(point)
            struct.pack_into("<3f", blob, address, *point)
        if "min" in accessor:
            accessor["min"] = list(map(min, zip(*coordinates)))
        if "max" in accessor:
            accessor["max"] = list(map(max, zip(*coordinates)))
        if index in positions:
            vertex_positions[index] = coordinates
    # Einige Quellpolygone haben keine Fläche. Godots LOD-Import braucht echte Dreiecke.
    for mesh in document["meshes"]:
        for primitive in mesh["primitives"]:
            index = document["accessors"][primitive["indices"]]
            view = document["bufferViews"][index["bufferView"]]
            start = view.get("byteOffset", 0) + index.get("byteOffset", 0)
            code = {5121: "B", 5123: "H", 5125: "I"}[index["componentType"]]
            values = struct.unpack_from(f"<{index['count']}{code}", blob, start)
            vertices = vertex_positions[primitive["attributes"]["POSITION"]]
            clean = []
            for i in range(0, len(values), 3):
                a, b, c = (vertices[j] for j in values[i:i + 3])
                u, v = tuple(y - x for x, y in zip(a, b)), tuple(y - x for x, y in zip(a, c))
                area = (u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0])
                if sum(component * component for component in area) > 1e-14:
                    clean.extend(values[i:i + 3])
            struct.pack_into(f"<{len(clean)}{code}", blob, start, *clean)
            index["count"] = len(clean)
            if "min" in index:
                index["min"] = [min(clean)]
            if "max" in index:
                index["max"] = [max(clean)]
    for node in document["nodes"]:
        if node.keys() & {"rotation", "matrix", "scale"}:
            raise ValueError(f"Nicht unterstützte Knotentransformation in {source_name}")
        if "translation" in node:
            x, y, z = node["translation"]
            node["translation"] = [-x, y, -z]
    texture = (KENNEY / "colormap.png").read_bytes()
    document["images"] = [{"bufferView": len(document["bufferViews"]), "mimeType": "image/png", "name": "Kenney colormap"}]
    document["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(texture)})
    blob.extend(texture)
    document["buffers"][0]["byteLength"] = len(blob)
    document["asset"]["generator"] = GENERATOR + " (Kenney Watercraft Kit)"
    blob.extend(bytes(-len(blob) % 4))
    metadata = json.dumps(document, separators=(",", ":")).encode()
    metadata += b" " * (-len(metadata) % 4)
    output = struct.pack("<4sII", b"glTF", 2, 28 + len(metadata) + len(blob))
    output += struct.pack("<I4s", len(metadata), b"JSON") + metadata + struct.pack("<I4s", len(blob), b"BIN\0") + blob
    if not path.exists() or path.read_bytes() != output:
        path.write_bytes(output)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True, help="Zielordner; die Schiffe des Spiels baut tools/textured_ships.py")
    args = parser.parse_args()
    if args.output.resolve() == ROOT / "assets" / "ships":
        parser.error("assets/ships gehoert tools/textured_ships.py")
    args.output.mkdir(parents=True, exist_ok=True)
    (args.output / "kenney").mkdir(exist_ok=True)
    write_atlas(args.output)
    units = json.loads((ROOT / "data" / "units.json").read_text())
    for name, definition in units.items():
        if definition.get("role") != "naval":
            continue
        if name in KENNEY_BOATS:
            kenney_boat(args.output / "kenney" / f"{name}.glb", *KENNEY_BOATS[name])
            continue
        model = Model()
        era = int(definition["epoch"])
        build(model, name, era)
        colors = COLORS.copy()
        if era >= 10:
            colors["steel"] = ("677780", "65797a", "5a6c76", "74818a")[crc32(name.encode()) % 4]
        write_glb(args.output / f"{name}.glb", model, colors, generator=GENERATOR,
                  texture_uri=RELATIVE_PATH, map_uv=mapped_uv)


if __name__ == "__main__":
    main()
