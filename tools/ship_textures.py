"""Gemeinsame von Hand definierte Materialmuster für die Vertumnus-Flotte."""
from math import hypot, sin
from pathlib import Path
import struct
import zlib

CELL = 128
GRID = 4
SIZE = CELL * GRID
RELATIVE_PATH = "textures/flotte.png"

TILES = {
    "wood": 0, "deck": 0, "rail": 1, "rope": 1, "grain": 1,
    "sail": 2, "steel": 3, "upper": 4, "runway": 5,
    "waterline": 6, "glass": 7, "trim": 4,
}


def jitter(x, y, seed):
    key = (x * 374761393 + y * 668265263 + seed * 2246822519) & 0xFFFFFFFF
    return ((key ^ (key >> 13)) * 1274126177 & 65535) / 65535.0


def grain(u, v, height, seed):
    stripe = v * height
    row, edge = int(stripe), stripe % 1
    stagger = 0.30 * (row % 3)
    board = u * 3 + stagger
    tone = 0.86 + 0.13 * jitter(int(board), row, seed)
    tone += 0.022 * sin(v * 1550 + 1.4 * sin(u * 33)) + 0.024 * sin(v * 680 + u * 9)
    if edge < 0.043 or (edge > 0.13 and board % 1 < 0.026):
        tone *= 0.59
    elif edge > 0.92:
        tone *= 1.12
    if hypot(board % 1 - 0.045, (edge - 0.16) * 0.6) < 0.029:
        tone *= 0.67
    return tone


def plate(u, v, rows, seed):
    row = int(v * rows)
    panel = u * 4 + (0.50 if row % 2 else 0.0)
    edge_x = panel % 1
    edge_y = (v * rows) % 1
    tone = 0.87 + jitter(int(panel), row, seed) * 0.11
    if min(edge_x, edge_y) < 0.022:
        tone *= 0.60
    elif max(edge_x, edge_y) > 0.962:
        tone *= 1.07
    if hypot(min(edge_x, 1 - edge_x) - 0.065, min(edge_y, 1 - edge_y) - 0.078) < 0.025:
        tone *= 0.65
    tone += 0.033 * sin(u * 49 + v * 16)
    return tone


def pixel(tile, u, v, x, y):
    if tile in (0, 1):
        gray = grain(u, v, 14 if tile == 0 else 8, tile + 1)
    elif tile == 2:
        gray = 0.91 + 0.045 * sin(u * 704) * sin(v * 682)
        for seam in (0.25, 0.50, 0.75):
            if abs(u + 0.055 * sin(v * 3.14) - seam) < 0.012:
                gray *= 0.77
        if min(u, v, 1 - u, 1 - v) < 0.036:
            gray *= 0.79
    elif tile in (3, 4):
        gray = plate(u, v, 4 if tile == 3 else 3, tile)
    elif tile == 5:
        gray = 0.87 + 0.056 * jitter(x // 3, y // 3, tile)
        if min(u, 1 - u) < 0.024 or abs(u - 0.68) < 0.010:
            gray *= 0.72
        if 0.07 < u < 0.93 and sin(v * 317 + u * 17) > 0.93:
            gray -= 0.03
    elif tile == 6:
        gray = plate(u, v, 3, tile) * (0.87 + 0.12 * sin(u * 43 + v * 2))
    elif tile == 7:
        gray = 0.77 + 0.20 * (1 - v) + 0.09 * max(0, sin(u * 12 - v * 5))
    else:
        gray = 1.0
    gray += (jitter(x, y, tile + 31) - 0.5) * 0.08
    return max(0, min(255, round(255 * gray)))


def write_atlas(folder: Path) -> None:
    target = folder / RELATIVE_PATH
    target.parent.mkdir(parents=True, exist_ok=True)
    pixels = bytearray()
    for y in range(SIZE):
        pixels.append(0)
        for x in range(SIZE):
            tile = y // CELL * GRID + x // CELL
            # Zwei Randpixel wiederholen, damit Filterung keine Nachbarkachel einblendet.
            u = min(1.0, max(0.0, (x % CELL - 2) / (CELL - 5)))
            v = min(1.0, max(0.0, (y % CELL - 2) / (CELL - 5)))
            value = pixel(tile, u, v, x, y)
            pixels.extend((value, value, value))

    def chunk(name, data):
        return struct.pack(">I", len(data)) + name + data + struct.pack(">I", zlib.crc32(name + data))

    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">2I5B", SIZE, SIZE, 8, 2, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(pixels, 9)) + chunk(b"IEND", b"")
    if not target.exists() or target.read_bytes() != png:
        target.write_bytes(png)


def mapped_uv(material, vertices):
    if material not in TILES:
        return None
    tile = TILES[material]
    minimum = tuple(min(p[axis] for p, _ in vertices) for axis in range(3))
    maximum = tuple(max(p[axis] for p, _ in vertices) for axis in range(3))
    coordinates = []
    for p, normal in vertices:
        dominant = max(range(3), key=lambda axis: abs(normal[axis]))
        axes = (2, 1) if dominant == 0 else ((2, 0) if dominant == 1 else (0, 1))
        if material == "sail":
            axes = (0, 1)
        u, v = ((p[axis] - minimum[axis]) / max(0.001, maximum[axis] - minimum[axis]) for axis in axes)
        coordinates.append(((tile % GRID * CELL + 2.5 + u * (CELL - 5)) / SIZE,
                            (tile // GRID * CELL + 2.5 + v * (CELL - 5)) / SIZE))
    return coordinates
