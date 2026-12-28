#!/usr/bin/env python3
"""Buerger aus Teilen von 0 A.D. (CC BY-SA 3.0, Wildfire Games) ins Spielformat umwandeln.

Koerper, Kopf und Werkzeug werden zu einem Netz verbunden, die Skelettbewegungen zu gespeicherten
Posen (Morph Targets) ausgerechnet. Aufruf im Projektordner: python3 tools/zeroad_buerger.py [citizen_e05 ...]
Nur Standardbibliothek. Quellen liegen in quellen/0ad, Ausgabe in assets/models.
"""
import base64, json, math, struct, sys, zlib
import xml.etree.ElementTree as ET
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import buerger_kleidung as kleidung

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "quellen/0ad"
OUT = ROOT / "assets/models"
HEIGHT = 1.0          # Hoehe wie die bisherigen Buerger (das Spiel vergroessert mit 1,85)
FPS = 12.0            # so viele Posen je Sekunde speichert das Spiel zwischen
GRID = 1e-5


# --- Matrizen (Liste mit 16 Werten, zeilenweise) ---
def mul(a, b):
    return [sum(a[r * 4 + k] * b[k * 4 + c] for k in range(4)) for r in range(4) for c in range(4)]


def point(m, v):
    return [m[r * 4] * v[0] + m[r * 4 + 1] * v[1] + m[r * 4 + 2] * v[2] + m[r * 4 + 3] for r in range(3)]


def direction(m, v):
    return [m[r * 4] * v[0] + m[r * 4 + 1] * v[1] + m[r * 4 + 2] * v[2] for r in range(3)]


def unit(v):
    n = math.sqrt(sum(x * x for x in v)) or 1.0
    return [x / n for x in v]


IDENT = [1.0, 0, 0, 0, 0, 1.0, 0, 0, 0, 0, 1.0, 0, 0, 0, 0, 1.0]


# --- COLLADA ---
def tag(e):
    return e.tag.split("}")[-1]


def floats(e):
    return [float(x) for x in e.text.split()]


class Dae:
    def __init__(self, path):
        self.root = ET.parse(SRC / path).getroot()
        self.ids = {e.get("id"): e for e in self.root.iter() if e.get("id")}

    def source(self, ref):
        e = self.ids[ref.lstrip("#")]
        if tag(e) == "vertices":
            e = self.ids[e.find("{*}input").get("source").lstrip("#")]
        accessor = e.find(".//{*}accessor")
        stride = int(accessor.get("stride", 1))
        array = e.find("{*}float_array")
        data = floats(array) if array is not None else e.find("{*}Name_array").text.split()
        return [data[i:i + stride] for i in range(0, len(data), stride)] if stride > 1 else data

    def triangles(self):
        """Dreiecke als Listen von (Punktnummer, Position, Normale, UV)."""
        result = []
        for prim in self.root.iter():
            if tag(prim) not in ("triangles", "polylist", "polygons"):
                continue
            inputs = {}
            width = 0
            for i in prim.findall("{*}input"):
                width = max(width, int(i.get("offset")) + 1)
                if i.get("semantic") not in inputs:
                    inputs[i.get("semantic")] = (int(i.get("offset")), self.source(i.get("source")))
            if tag(prim) == "polygons":
                polys = [[int(x) for x in p.text.split()] for p in prim.findall("{*}p")]
            else:
                flat = [int(x) for x in prim.find("{*}p").text.split()]
                count = int(prim.get("count"))
                sizes = [int(x) for x in prim.find("{*}vcount").text.split()] if tag(prim) == "polylist" else [3] * count
                polys, at = [], 0
                for size in sizes:
                    polys.append(flat[at:at + size * width])
                    at += size * width
            for poly in polys:
                corners = []
                for k in range(0, len(poly), width):
                    pick = {s: (poly[k + off], data[poly[k + off]]) for s, (off, data) in inputs.items()}
                    corners.append((pick["VERTEX"][0], pick["VERTEX"][1], pick["NORMAL"][1], pick["TEXCOORD"][1][:2]))
                for k in range(1, len(corners) - 1):
                    result.append([corners[0], corners[k], corners[k + 1]])
        return result

    def nodes(self):
        """Name -> (Elternname, Matrix)."""
        result = {}

        def walk(e, parent):
            for child in e:
                if tag(child) == "node":
                    m = child.find("{*}matrix")
                    name = child.get("name")
                    if name not in result:
                        result[name] = (parent, floats(m) if m is not None else IDENT)
                    walk(child, name)
        walk(self.root.find(".//{*}visual_scene"), None)
        return result


class Clip:
    def __init__(self, path):
        dae = Dae(path)
        self.nodes = dae.nodes()
        by_id = {e.get("id"): e.get("name") for e in dae.root.iter() if tag(e) == "node"}
        self.tracks = {}
        self.times = None
        for channel in dae.root.iter():
            if tag(channel) != "channel" or not channel.get("target").endswith("/transform"):
                continue
            node = channel.get("target").split("/")[0]
            if node.split("_")[0] not in ("Biped", "Armature", "Horse", "Elephantidae"):      # Armbrust: anderer Name fuer dasselbe Skelett
                continue
            sampler = dae.ids[channel.get("source").lstrip("#")]
            refs = {i.get("semantic"): i.get("source") for i in sampler.findall("{*}input")}
            self.tracks[by_id.get(node, node)] = dae.source(refs["OUTPUT"])
            self.times = self.times or dae.source(refs["INPUT"])
        self.length = self.times[-1]

    def world(self, frame):
        done = {}

        def get(name):
            if name not in done:
                parent, rest = self.nodes[name]
                local = self.tracks[name][frame] if name in self.tracks else rest
                done[name] = mul(get(parent), local) if parent else local
            return done[name]
        for name in self.nodes:
            get(name)
        return done


class Body:
    def __init__(self, path, trousers=False):
        dae = Dae(path)
        self.nodes = dae.nodes()
        self.tris = dae.triangles()
        if trousers:
            self.tris = [t for t in map(self.leg_shape, self.tris) if t]
        skin = dae.root.find(".//{*}skin")
        self.shape = floats(skin.find("{*}bind_shape_matrix"))
        joints = {i.get("semantic"): i.get("source") for i in skin.findall("{*}joints/{*}input")}
        ids = dae.source(joints["JOINT"])
        names = {e.get("sid"): e.get("name") for e in dae.root.iter() if tag(e) == "node"}
        self.joints = [names.get(x, x) for x in ids]
        self.inverse = dae.source(joints["INV_BIND_MATRIX"])
        vw = skin.find("{*}vertex_weights")
        refs = {i.get("semantic"): (int(i.get("offset")), i.get("source")) for i in vw.findall("{*}input")}
        weights = dae.source(refs["WEIGHT"][1])
        counts = [int(x) for x in vw.find("{*}vcount").text.split()]
        v = [int(x) for x in vw.find("{*}v").text.split()]
        self.weights, at = [], 0
        for n in counts:
            entry = [(v[at + 2 * k + refs["JOINT"][0]], weights[v[at + 2 * k + refs["WEIGHT"][0]]]) for k in range(n)]
            total = sum(w for _, w in entry) or 1.0
            self.weights.append([(j, w / total) for j, w in entry if w > 0.001])
            at += 2 * n

    @staticmethod
    def leg_shape(tri):
        """Kittelrock zur Hose: Mitte vorn und hinten zwischen die Beine ziehen, Innenlappen weglassen."""
        inside = all(c[1][2] < 1.53 and 845 < (1 - c[3][1]) * 1024 < 960 for c in tri)
        if inside:
            return None
        result = []
        for number, (x, y, z), normal, uv in tri:
            if (1 - uv[1]) * 1024 > 700 and z < 2.12:
                depth = min(1.0, (2.12 - z) / 0.35)
                if abs(x) < 0.1:
                    y = y * (1 - depth) + 0.04 * depth
                elif abs(x) < 0.3:
                    y = y * (1 - 0.12 * depth)
                if abs(x) >= 0.1:                  # Saum an das Hosenbein anlegen
                    close, middle = 0.13 * min(1.0, max(0.0, (1.85 - z) / 0.4)), 0.29 if x > 0 else -0.29
                    x, y = x + (middle - x) * close, y + (0.05 - y) * close
            result.append((number, [x, y, z], normal, uv))
        return result

    def complete(self, world):
        """Hilfsknochen, die eine Bewegung nicht kennt, fest an ihren Elternknochen haengen."""
        def get(name):
            if name not in world:
                parent, rest = self.nodes[name]
                world[name] = mul(get(parent), rest) if parent else rest
            return world[name]
        for name in self.joints:
            get(name)

    def skin_matrices(self, world):
        return [mul(mul(world[j], inv), self.shape) for j, inv in zip(self.joints, self.inverse)]


# --- Bilder (PNG lesen und schreiben) ---
def read_png(path):
    raw = Path(path).read_bytes()
    at, data, palette, alpha = 8, b"", [], b""
    while at < len(raw):
        size, kind = struct.unpack(">I4s", raw[at:at + 8])
        chunk = raw[at + 8:at + 8 + size]
        if kind == b"IHDR":
            w, h, depth, color, _, _, lace = struct.unpack(">IIBBBBB", chunk)
        elif kind == b"IDAT":
            data += chunk
        elif kind == b"PLTE":
            palette = [tuple(chunk[i:i + 3]) for i in range(0, size, 3)]
        elif kind == b"tRNS":
            alpha = chunk
        at += 12 + size
    if depth != 8 or lace or color not in (2, 3, 6):
        raise ValueError("Bildart nicht unterstuetzt: %s" % path)
    n = {2: 3, 3: 1, 6: 4}[color]
    data, rows, prev, at = zlib.decompress(data), [], bytearray(w * n), 0
    for _ in range(h):
        mode, line = data[at], bytearray(data[at + 1:at + 1 + w * n])
        at += 1 + w * n
        for i in range(w * n):
            a = line[i - n] if i >= n else 0
            b = prev[i]
            c = prev[i - n] if i >= n else 0
            if mode == 1:
                add = a
            elif mode == 2:
                add = b
            elif mode == 3:
                add = (a + b) // 2
            elif mode == 4:
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                add = a if pa <= pb and pa <= pc else (b if pb <= pc else c)
            else:
                add = 0
            line[i] = (line[i] + add) & 255
        rows.append(line)
        prev = line
    if color == 3:
        table = [c + (alpha[i] if i < len(alpha) else 255,) for i, c in enumerate(palette)]
        return w, h, [[table[i] for i in r] for r in rows]
    return w, h, [[tuple(r[x * n:x * n + 3]) + ((r[x * n + 3],) if n == 4 else (255,)) for x in range(w)] for r in rows]


def write_png(path, w, h, pixels):
    raw = b"".join(b"\0" + bytes(c for p in row for c in p) for row in pixels)

    def chunk(kind, body):
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))
    Path(path).write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
                           + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


class Atlas:
    """Ein Bild mit Feldern (x, y, Kantenlaenge) fuer Koerper, Kopf, Kopfbedeckung, Werkzeug, Last.

    scale 1 ergibt 512 x 512, scale 2 fuer die gemalte Kleidung 1024 x 1024.
    """
    CELLS = {"body": (0, 0, 256), "head": (256, 0, 128), "hat": (384, 0, 128), "own": (384, 0, 128),
             "tool": (0, 256, 256), "load": (256, 256, 256)}

    def __init__(self, scale=1):
        self.scale, self.size = scale, 512 * scale
        self.pixels = [[(128, 128, 128, 255)] * self.size for _ in range(self.size)]
        self.glow = {}

    def cell(self, name):
        return [v * self.scale for v in self.CELLS[name]]

    def put(self, cell, path, paint=None):
        """paint(Farbe, Zeile 0..255) -> Farbe; Alpha 0 heisst: Flaeche in Spielerfarbe, 64: Loch (Haarstraehnen)."""
        w, h, src = read_png(path)
        ox, oy, size = self.cell(cell)
        for y in range(size):
            for x in range(size):
                p = src[y * h // size][x * w // size]
                self.pixels[oy + y][ox + x] = paint(p, y * 256 // size) if paint else p[:3] + (255,)

    def draw(self, cell, painter, extent):
        """painter(x, y) -> Farbe oder (Farbe, "player" | "glow")"""
        ox, oy, size = self.cell(cell)
        for y in range(size):
            for x in range(size):
                p = painter((x + 0.5) * extent / size, (y + 0.5) * extent / size)
                color, kind = p if isinstance(p[0], tuple) else (p, None)
                self.pixels[oy + y][ox + x] = tuple(color) + (0 if kind == "player" else 255,)
                if kind == "glow":
                    self.glow[(ox + x, oy + y)] = tuple(color)

    def paint_over(self, cell, path, painter):
        """painter(Farbe der Vorlage, x, y) in 1024er Bildmassen, Ergebnis wie bei draw."""
        w, h, src = read_png(path)
        self.draw(cell, lambda x, y: painter(src[int(y) * h // 1024][int(x) * w // 1024], x, y), 1024)

    def uv(self, cell, uv):
        ox, oy, size = self.cell(cell)
        # Raender einziehen, damit beim Verkleinern nichts vom Nachbarfeld durchscheint
        edge = 1.0 / size
        # knapp ueber den Rand heisst Rand, sonst zoege sich ein Dreieck quer ueber das Bild
        u = uv[0] % 1.0 if not -0.02 <= uv[0] <= 1.02 else uv[0]
        v = uv[1] % 1.0 if not -0.02 <= uv[1] <= 1.02 else uv[1]
        u, v = min(max(u, edge), 1 - edge), min(max(1.0 - v, edge), 1 - edge)
        return ((ox + u * size) / self.size, (oy + v * size) / self.size)

    def save(self, name):
        size, write = self.size, lambda end, rows: write_png(OUT / "textures" / (name + end), self.size, self.size, rows)
        write("_diffuse.png", [[p[:3] + (255 if p[3] >= 128 else 0,) for p in row] for row in self.pixels])
        # Gegenstueck: nur die Stoffflaechen in Spielerfarbe, als helle Graustufen
        area = [p for row in self.pixels for p in row if p[3] < 32]
        mean = sum(sum(p[:3]) / 3 for p in area) / max(1, len(area))
        out = []
        for row in self.pixels:
            line = []
            for p in row:
                g = int(min(255, 205 * (sum(p[:3]) / 3) / max(mean, 1)))
                line.append((g, g, g, 255 if p[3] < 32 else 0))
            out.append(line)
        write("_player.png", out)
        if self.glow:
            write("_glow.png", [[self.glow.get((x, y), (0, 0, 0)) + (255,) for x in range(size)] for y in range(size)])

    def has_player(self, uvs):
        xs, ys = [u * self.size for u, _ in uvs], [v * self.size for _, v in uvs]
        for y in range(int(min(ys)) - 1, int(max(ys)) + 2):
            for x in range(int(min(xs)) - 1, int(max(xs)) + 2):
                if 0 <= x < self.size and 0 <= y < self.size and self.pixels[y][x][3] < 32:
                    return True
        return False


def swatches(x, y):
    name = kleidung.swatch_at(x, y)
    return (kleidung.SWATCHES[name], "player" if name == "player" else ("glow" if name in kleidung.GLOWING else None))


def tint(p, color):
    """Alpha der Vorlage sagt, wie viel einer Flaeche eingefaerbt wird (0 = ganz)."""
    k = p[3] / 255
    return tuple(int(c * (k + (1 - k) * t / 255)) for c, t in zip(p, color)) + (255,)


def linen(p, row):
    """Leinenkittel: Rock und Schulterrand in Spielerfarbe, der Rest naturfarben."""
    if p[3] < 128 and (row >= 164 or row < 80):
        return p[:3] + (0,)
    return tint(p, (236, 212, 168))


def hair(p, _row):
    return tint(p, (190, 135, 85))


def dark_hair(p, _row):
    return tint(p, (120, 92, 60))


def as_mask(p, _row):
    """Vorgabe von 0 A.D. uebernehmen: durchsichtige Stellen tragen die Spielerfarbe."""
    if p[3] < 128:
        return p[:3] + (0,)
    if max(p[:3]) - min(p[:3]) < 14 and min(p[:3]) > 90:      # weisser Stoff wird zu Wolle
        return tint(p[:3] + (0,), (214, 190, 150))
    return p[:3] + (255,)


class Figure:
    """Koerper plus angehaengte Teile. parts: (Feld, Datei, Haltepunkt, nur sichtbar in diesen Clips oder None)"""

    def __init__(self, body, atlas, parts):
        self.body, self.verts, self.tris, index = body, [], [], {}

        def add(corner, cell, part):
            uv = atlas.uv(cell, corner[3])
            key = (part, corner[0], tuple(round(x, 3) for x in corner[2]), tuple(round(x, 5) for x in uv))
            if key not in index:
                index[key] = len(self.verts)
                self.verts.append((part, corner[0], corner[1], corner[2], uv))
            return index[key]
        for tri in body.tris:
            self.tris.append([add(c, "body", None) for c in tri])
        self.parts = parts
        self.frames = []
        for number, (cell, path, _, _) in enumerate(parts):
            if isinstance(path, kleidung.Mesh):
                self.frames.append(IDENT)
                for tri in path.tris:
                    self.tris.append([add(c, cell, number) for c in tri])
                continue
            dae = Dae(path)
            parent, own = next(iter(dae.nodes().values()))
            if "Y_UP" in dae.root.find(".//{*}up_axis").text:
                own = mul([1.0, 0, 0, 0, 0, 0, -1.0, 0, 0, 1.0, 0, 0, 0, 0, 0, 1.0], own)
            if path in FIT:
                own = mul(FIT[path], own)
            self.frames.append(own)
            for tri in dae.triangles():
                self.tris.append([add(c, cell, number) for c in tri])
        self.glow = bool(atlas.glow)
        self.player = [t for t in self.tris if atlas.has_player([self.verts[i][4] for i in t])]

    def pose(self, world, clip, way=0.0):
        """Punkte und Normalen in Spielachsen: Y oben, Blick nach -Z. way: Stelle in der Bewegung, 0 bis 1."""
        self.body.complete(world)
        skin = self.body.skin_matrices(world)
        cache, points, normals = {}, [], []
        holders = []
        for own, (_, _, bone, clips) in zip(self.frames, self.parts):
            parent, rest = self.body.nodes[bone] if bone else (None, IDENT)      # None: steht fest am Boden
            visible = clips is None or clip in clips
            if visible and isinstance(clips, dict):        # {Bewegung: [(von, bis), ...]}
                visible = any(start <= way <= end for start, end in clips[clip])
            holders.append((mul(mul(world[parent] if parent else IDENT, rest), own), visible))
        for part, number, position, normal, _ in self.verts:
            if part is None:
                if number not in cache:
                    entry = self.body.weights[number]
                    cache[number] = [sum(skin[j][k] * w for j, w in entry) for k in range(16)]
                m = cache[number]
                p, n = point(m, position), direction(m, normal)
            else:
                m, visible = holders[part]
                p = point(m, position if visible else [0.0, 0.0, 0.0])
                n = direction(m, normal)
            n = unit(n)
            points.append([-p[0], p[2], p[1]])
            normals.append([-n[0], n[2], n[1]])
        return points, normals


def export(name, figure, clips, texture, factor=None, height=HEIGHT):
    """clips: Liste (Name, Datei, Laenge in Sekunden oder None, Bereich in Sekunden oder None)

    Ein Bereich wird hin und zurueck gespielt, damit die Bewegung ohne Sprung wiederkehrt.
    Statt eines Bereichs geht auch eine Funktion Zeitanteil -> Stelle, z. B. um einen Treffer zu verschieben."""
    baked = []
    for clip_name, path, length, part in clips:
        clip = Clip(path)
        warp, part = (part, None) if callable(part) else (None, part)
        start, end = part or (0.0, clip.length)
        natural = end - start
        steps = max(1, round((length or natural) * FPS))
        if clip_name == "idle":
            steps = max(1, round(natural * 6.0))
        poses = []
        for k in range(steps + 1):
            way = k / steps
            if part:
                way = 1 - abs(2 * way - 1)
            if warp:
                way = warp(way)
            t = start + natural * way
            frame = min(range(len(clip.times)), key=lambda i: abs(clip.times[i] - t))
            poses.append(figure.pose(clip.world(frame), clip_name, way))
        baked.append((clip_name, length or natural, poses))
    base = baked[0][2][0]
    if factor is None:
        # Kopfbedeckungen zaehlen nicht mit, sonst waere der Mensch darunter kleiner
        hats = {i for i, part in enumerate(figure.parts) if part[0] == "hat" or part[2] == "prop-head" and part[0] == "own"}
        ys = [p[1] for p, v in zip(base[0], figure.verts) if v[0] not in hats]
        low, high = min(ys), max(ys)
        factor = height / (high - low)
    return write_gltf(name, figure, baked, texture, factor), factor


def write_gltf(name, figure, baked, texture, factor):
    blob, views, accessors = bytearray(), [], []

    def store(values, kind, ctype=5126, bounds=False, target=None):
        flat = [x for v in values for x in v] if kind != "SCALAR" else values
        while len(blob) % 4:
            blob.append(0)
        view = {"buffer": 0, "byteOffset": len(blob)}
        data = struct.pack("<%d%s" % (len(flat), "f" if ctype == 5126 else "H"), *flat)
        view["byteLength"] = len(data)
        if target:
            view["target"] = target
        blob.extend(data)
        views.append(view)
        entry = {"bufferView": len(views) - 1, "componentType": ctype, "count": len(values), "type": kind}
        if bounds:
            rows = values if kind != "SCALAR" else [[v] for v in values]
            entry["min"] = [min(struct.unpack("<f", struct.pack("<f", r[i]))[0] for r in rows) for i in range(len(rows[0]))]
            entry["max"] = [max(struct.unpack("<f", struct.pack("<f", r[i]))[0] for r in rows) for i in range(len(rows[0]))]
        accessors.append(entry)
        return len(accessors) - 1

    rest_points, rest_normals = baked[0][2][0]
    scale = lambda p: [x * factor for x in p]
    pos = store([scale(p) for p in rest_points], "VEC3", bounds=True, target=34962)
    nor = store(rest_normals, "VEC3", target=34962)
    tex = store([v[4] for v in figure.verts], "VEC2", target=34962)
    targets, starts = [], []
    for _, _, poses in baked:
        starts.append(len(targets))
        for points, normals in poses:
            dp = [[(a - b) * factor for a, b in zip(p, q)] for p, q in zip(points, rest_points)]
            dn = [[a - b for a, b in zip(p, q)] for p, q in zip(normals, rest_normals)]
            targets.append({"POSITION": store(dp, "VEC3", bounds=True), "NORMAL": store(dn, "VEC3")})
    attributes = {"POSITION": pos, "NORMAL": nor, "TEXCOORD_0": tex}
    prims = []
    for material, tris in ((0, figure.tris), (1, figure.player)):
        if tris:
            prims.append({"attributes": attributes, "material": material, "targets": targets,
                          "indices": store([i for t in tris for i in t], "SCALAR", 5123, target=34963)})
    animations = []
    for (clip_name, length, poses), start in zip(baked, starts):
        times = [length * k / (len(poses) - 1) for k in range(len(poses))]
        weights = [1.0 if i == start + k else 0.0 for k in range(len(poses)) for i in range(len(targets))]
        animations.append({"name": clip_name, "channels": [{"sampler": 0, "target": {"node": 0, "path": "weights"}}],
                           "samplers": [{"input": store(times, "SCALAR", bounds=True), "output": store(weights, "SCALAR"),
                                         "interpolation": "LINEAR"}]})

    def material(label, image):
        return {"name": label, "alphaMode": "MASK", "alphaCutoff": 0.5, "doubleSided": True,
                "pbrMetallicRoughness": {"metallicFactor": 0.0, "roughnessFactor": 0.9, "baseColorTexture": {"index": image}}}
    images = ["diffuse", "player"] + (["glow"] if figure.glow else [])
    materials = [material("textured0", 0), material("player_color", 1)]
    if figure.glow:
        materials[0].update({"emissiveTexture": {"index": 2}, "emissiveFactor": [1.0, 1.0, 1.0]})
    doc = {
        "asset": {"version": "2.0", "generator": "tools/zeroad_buerger.py",
                  "copyright": "0 A.D., Wildfire Games, CC BY-SA 3.0, geaendert"},
        "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"name": name, "mesh": 0}],
        "meshes": [{"name": name, "primitives": prims, "weights": [0.0] * len(targets)}],
        "materials": materials,
        "images": [{"uri": "textures/%s_%s.png" % (texture, kind)} for kind in images],
        "samplers": [{"magFilter": 9729, "minFilter": 9987, "wrapS": 33071, "wrapT": 33071}],
        "textures": [{"sampler": 0, "source": i} for i in range(len(images))],
        "animations": animations, "bufferViews": views, "accessors": accessors,
        "buffers": [{"byteLength": len(blob), "uri": name + ".bin"}],
    }
    (OUT / (name + ".bin")).write_bytes(blob)
    (OUT / (name + ".gltf")).write_text(json.dumps(doc, separators=(",", ":")))
    return "%s: %d Punkte, %d+%d Dreiecke, %d Posen, %d KB" % (
        name, len(figure.verts), len(figure.tris), len(figure.player), len(targets), len(blob) // 1024)


GATHER, CITIZEN = "animation/biped/gatherer/", "animation/biped/citizen/"
PROPS = "meshes/props/"
STEP = 1.0             # Dauer eines Doppelschritts, wie bei den bisherigen Buergern
WALK = ("walk", CITIZEN + "walk_relax_m.dae", STEP, None)
# Aeltere Teile haben einen anderen Nullpunkt: Groesse und Lage von Hand angepasst
FIT = {PROPS + "helmet/celt_hood.dae": [0.8, 0, 0, 0.012, 0, 0.8, 0, -0.88, 0, 0, 0.8, 0.10, 0, 0, 0, 1.0]}
SKINS = SRC / "textures/skins"
CONVERTED = SRC / "umgewandelt"      # .dds, mit sips nach .png gewandelt
LOOKS = {
    # Epoche 3-4: kurzer Leinenkittel
    "citizen_e03": {
        "body": "m_tunic_short", "parts": [("head", PROPS + "new/head_beard_small.dae", "prop-head", None)],
        "images": {"body": (SKINS / "skeletal/hele/tunic_02_01.png", linen), "head": (CONVERTED / "hele_c.png", hair)}},
    # Epoche 5-6: Hose, langer Wollkittel, Kapuze in Spielerfarbe
    "citizen_e05": {
        "body": "m_pants_tunic_long", "parts": [("head", PROPS + "new/head_longhair.dae", "prop-head", None),
                                                ("hat", PROPS + "helmet/celt_hood.dae", "prop-head", None)],
        "images": {"body": (SKINS / "skeletal/gaul/tunic_01_05.png", as_mask), "head": (CONVERTED / "celt_a.png", dark_hair),
                   "hat": (CONVERTED / "celt_hood_1.png", as_mask)}},
}


def haired(tone):
    """Haarfarbe eines Kopfes aus 0 A.D."""
    def paint(p, _row):
        return tint(p, tone)
    return paint


def painted(coat, head, tone, hat, **more):
    """Aussehen ab Epoche 7: Koerper aus 0 A.D., Kleidung und Zubehoer selbst gemacht."""
    mesh, image = head
    spec = {"body": "m_pants_tunic_long", "trousers": True, "scale": 2, "paint": coat,
            "parts": [("head", PROPS + "new/%s.dae" % mesh, "prop-head", None), ("own", hat, "prop-head", None)],
            "images": {"head": (CONVERTED / image, haired(tone))}}
    spec.update(more)
    return spec


BEARD, MOUSTACHE = ("head_beard_small", "hele_c.png"), ("dude_head", "celt_a.png")
BACK = ((-0.36, -0.02, -0.45), (0.36, 0.48, 0.35))      # Platz auf dem Ruecken
LOOKS.update({
    # 1-2 Vorgeschichte, Steinzeit: Fellkittel, Wadenwickel, Geraete aus Stein, Geweih und Knochen
    "citizen_e02": {
        "body": "m_tunic_short", "scale": 2, "paint_over": (SKINS / "skeletal/hele/tunic_02_01.png", kleidung.paint_e02),
        "parts": [("head", PROPS + "new/head_beard_small.dae", "prop-head", None)],
        "images": {"head": (CONVERTED / "hele_c.png", haired((86, 60, 40)))},
        "axe": kleidung.stone_axe(), "pick": kleidung.antler_pick(), "hoe": kleidung.bone_hoe(),
        "mallet": kleidung.stone_hammer(), "knife": kleidung.flint_knife()},
    # 7-8 Renaissance, Imperiales Zeitalter: Hemd, Weste, Kniehose, Hut
    "citizen_e07": painted(kleidung.paint_e07, BEARD, (150, 100, 62), kleidung.hat_brim()),
    # 9-10 Industriezeitalter, Erster Weltkrieg: Hemd, Hosentraeger, Schiebermuetze
    "citizen_e09": painted(kleidung.paint_e09, MOUSTACHE, (112, 78, 48), kleidung.flat_cap(),
                           load=kleidung.crate(*BACK, "wood", "wood_dark")),
    # 11-12 Zweiter Weltkrieg, Atomzeitalter: Latzhose, gelber Helm, Motorsaege, Bohrhammer
    "citizen_e11": painted(kleidung.paint_e11, MOUSTACHE, (96, 66, 42), kleidung.hard_hat("yellow"),
                           saw=kleidung.chainsaw(), drill=kleidung.jackhammer(), load=kleidung.crate(*BACK, "olive", "steel_dark")),
    # 13 Digitales Zeitalter: Warnweste, weisser Helm mit Streifen
    "citizen_e13": painted(kleidung.paint_e13, BEARD, (110, 80, 54), kleidung.hard_hat("white", "player"),
                           saw=kleidung.chainsaw(), drill=kleidung.jackhammer("orange"), load=kleidung.crate(*BACK, "steel", "orange")),
    # 14-15 Nano- und Weltraumzeitalter: Schutzanzug mit Leuchtstreifen, Energiegeraete
    "citizen_e14": painted(kleidung.paint_e14, BEARD, (110, 80, 54), kleidung.space_helmet(),
                           saw=kleidung.energy_tool(False), drill=kleidung.energy_tool(True), load=kleidung.crate(*BACK, "suit", "glow")),
})


def woolen(p, row):
    """Kariertes Kleid: Oberteil in Spielerfarbe, Rock braun, Aermel naturfarben."""
    if p[3] < 128 and not 64 <= row < 187:
        return tint(p[:3] + (0,), (176, 122, 84))
    return as_mask(p, row)


def draped(p, _row):
    """Weisses Tuch gleichmaessig zu Leinen, Haut bleibt, freie Stellen in Spielerfarbe."""
    if p[3] < 128:
        return p[:3] + (0,)
    cloth = max(0.0, 1.0 - max(0, max(p[:3]) - min(p[:3]) - 20) / 25)
    return tuple(int(c * (1 - cloth + cloth * t / 255)) for c, t in zip(p, (226, 202, 160))) + (255,)


# Frauen: gleiche Taetigkeiten, eigener Gang; Name wie beim Mann mit angehaengtem w
FACE = CONVERTED / "celt_fem_b.png"
FEMALE = {"walk": CITIZEN + "walk_relax_f.dae", "idle": CITIZEN + "idle_relax_f.dae", "carry": GATHER + "carry_grain_f.dae", "height": 0.96}


def woman(mesh, head, tone, base=None, hat=None, **more):
    spec = dict(FEMALE, body=mesh, scale=2, images={"head": (FACE, haired(tone))},
                parts=[("head", PROPS + "new/%s.dae" % head, "prop-head", None)])
    if hat:
        spec["parts"].append(("own", hat, "prop-head", None))
    for key in ("axe", "pick", "hoe", "mallet", "knife", "saw", "drill", "load"):
        if base and key in LOOKS[base]:
            spec[key] = LOOKS[base][key]
    spec["images"].update(more.pop("images", {}))
    spec.update(more)
    return spec


LOOKS.update({
    "citizen_e02w": woman("f_tunic_short", "dudette_head_a", (110, 74, 48), "citizen_e02",
                          paint_over=(SKINS / "skeletal/spart/tunic_female_01.png", kleidung.paint_e02w)),
    "citizen_e03w": woman("f_dress", "dudette_head_b", (96, 66, 44),
                          images={"body": (SKINS / "skeletal/hele/dress_female_01.png", draped)}),
    "citizen_e05w": woman("f_dress", "dudette_head_a", (190, 120, 66),
                          images={"body": (SKINS / "skeletal/celt/dress_female_01_01.png", woolen)}),
    "citizen_e07w": woman("f_dress", "head_female_shorthair", (150, 100, 62), "citizen_e07", kleidung.headscarf("white"), paint=kleidung.paint_e07w),
    "citizen_e09w": woman("f_dress", "dudette_head_a", (112, 78, 48), "citizen_e09", kleidung.boater(), paint=kleidung.paint_e09w),
    "citizen_e11w": woman("f_tunic_short", "head_female_shorthair", (120, 80, 50), "citizen_e11", kleidung.headscarf("player"), paint=kleidung.paint_e11),
    "citizen_e13w": woman("f_tunic_short", "head_female_shorthair", (170, 120, 74), "citizen_e13", kleidung.hard_hat("white", "player"), paint=kleidung.paint_e13),
    "citizen_e14w": woman("f_tunic_short", "head_female_shorthair", (110, 80, 54), "citizen_e14", kleidung.space_helmet(), paint=kleidung.paint_e14),
})


def tool(mesh, hand, clips=None):
    if isinstance(mesh, kleidung.Mesh):
        return ("own", mesh, "prop-weapon_" + hand, clips)
    return ("tool", PROPS + mesh, "prop-weapon_" + hand, clips)


def build(look):
    spec = LOOKS[look]
    body = Body("meshes/skeletal/new/%s.dae" % spec["body"], spec.get("trousers", False))
    atlas = Atlas(spec.get("scale", 1))
    for cell, (path, paint) in spec["images"].items():
        atlas.put(cell, path, paint)
    if "paint" in spec:
        atlas.draw("body", spec["paint"], 1024)
    elif "paint_over" in spec:
        atlas.paint_over("body", *spec["paint_over"])
    if "paint" in spec or "paint_over" in spec:
        atlas.draw("own", swatches, 1.0)
    atlas.put("tool", CONVERTED / "prop_weap.png")
    atlas.put("load", CONVERTED / "basket_iber_1.png")
    atlas.save(look)
    figure = lambda part: Figure(body, atlas, spec["parts"] + [part])
    walk = ("walk", spec.get("walk", WALK[1]), STEP, None)
    line, factor = export(look, figure(tool(spec.get("knife", "weapons/dagger_01.dae"), "R", ["action"])), [
        walk, ("action", GATHER + "slaughter.dae", None, None),
        ("idle", spec.get("idle", CITIZEN + "idle_relax_m_a.dae"), None, None),
        ("die", "animation/biped/infantry/death_a.dae", None, None)], look, None, spec.get("height", HEIGHT))
    print(line)
    # Saege und Bohrgeraet werden wie die Feldhacke gehalten, eine Hand hinten, eine vorn
    hold = GATHER + "farming.dae"
    chop = (tool(spec["saw"], "R"), hold, 1.4, (1.95, 2.6)) if "saw" in spec \
        else (tool(spec.get("axe", "tool_axe.dae"), "L"), GATHER + "gather_wood.dae", 1.9, None)
    mine = (tool(spec["drill"], "R"), hold, 0.34, (1.33, 1.5)) if "drill" in spec \
        else (tool(spec.get("pick", "tool_pick.dae"), "R"), GATHER + "gather_mine.dae", 2.0, None)
    for task, (part, action, length, window) in (
            ("chop", chop), ("mine", mine),
            ("farm", (tool(spec.get("hoe", "tool_hoe.dae"), "R"), hold, None, None)),
            ("build", (tool(spec.get("mallet", "prop_mallet.dae"), "R"), CITIZEN + "build.dae", None, None))):
        print(export("%s_%s" % (look, task), figure(part), [walk, ("action", action, length, window)], look, factor)[0])
    # Eine Trage-Figur fuer alle Rohstoffe, daher Korb oder Kiste auf dem Ruecken
    load = ("own", spec["load"], "prop-back", None) if "load" in spec \
        else ("load", PROPS + "special/luggage_female_back.dae", "prop-back", None)
    print(export(look + "_carry", figure(load), [("walk", spec.get("carry", GATHER + "carry_grain_m.dae"), STEP, None)], look, factor)[0])


if __name__ == "__main__":
    for name in sys.argv[1:] or LOOKS:
        build(name)
