"""Weiches, nahtlos wiederholbares Rauschen fuer assets/shaders/terrain.gdshader (assets/terrain/rauschen.png).
Der Shader rechnete es frueher fuer jeden Bildpunkt aus; das kostete in 4K rund 20 ms je Bild. 1 Kachel = 64 Einheiten."""
import random
import struct
import zlib
from pathlib import Path

SIZE, OUT = 1024, Path(__file__).resolve().parents[1] / "assets/terrain/rauschen.png"
random.seed(2026)


def layer(cells):
    grid = [[random.random() for _ in range(cells)] for _ in range(cells)]
    spots = []
    for i in range(SIZE):
        at = i * cells / SIZE
        f = at - int(at)
        spots.append((int(at) % cells, (int(at) + 1) % cells, f * f * (3 - 2 * f)))
    for a, b, v in spots:
        low, high = grid[a], grid[b]
        line = [p + (q - p) * v for p, q in zip(low, high)]
        yield [line[c] + (line[d] - line[c]) * u for c, d, u in spots]


rows = b"".join(b"\0" + bytes(round(255 * (0.55 * a + 0.3 * b + 0.15 * c)) for a, b, c in zip(*lines))
                for lines in zip(layer(64), layer(136), layer(301)))
chunk = lambda kind, data: struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
OUT.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, 0, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(rows, 9)) + chunk(b"IEND", b""))
print(OUT, OUT.stat().st_size // 1024, "KB")
