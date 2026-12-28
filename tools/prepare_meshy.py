"""Bereitet Meshy-Modelle (GLB) fuer das Spiel auf.

Setzt die Unterkante auf den Boden (Meshy zentriert um den Ursprung, das Spiel
erwartet die Grundflaeche bei Hoehe 0) und verkleinert die Texturen auf
hoechstens 1024 Pixel. Mehrfaches Ausfuehren ist unschaedlich.
"""

import io
import json
import struct
from pathlib import Path

from PIL import Image

FOLDER = Path(__file__).resolve().parent.parent / "assets" / "meshy"
TEXTURE_SIZE = 1024


def shrink(payload):
    image = Image.open(io.BytesIO(payload))
    if max(image.size) <= TEXTURE_SIZE:
        return payload
    image.thumbnail((TEXTURE_SIZE, TEXTURE_SIZE), Image.LANCZOS)
    out = io.BytesIO()
    image.save(out, "PNG", optimize=True)
    return out.getvalue()


def prepare(path):
    data = path.read_bytes()
    length = struct.unpack_from("<I", data, 12)[0]
    gltf = json.loads(data[20:20 + length])
    binary = data[20 + length + 8:]

    low = min(gltf["accessors"][p["attributes"]["POSITION"]]["min"][1]
              for mesh in gltf["meshes"] for p in mesh["primitives"])
    for node in gltf["nodes"]:
        if "mesh" in node:
            node["translation"] = [0.0, -low, 0.0]

    # Binaerteil neu zusammensetzen, Bilder dabei verkleinern
    images = {image["bufferView"] for image in gltf.get("images", []) if "bufferView" in image}
    rebuilt = bytearray()
    for index, view in enumerate(gltf["bufferViews"]):
        start = view.get("byteOffset", 0)
        payload = binary[start:start + view["byteLength"]]
        if index in images:
            payload = shrink(payload)
        rebuilt += b"\0" * (-len(rebuilt) % 4)
        view["byteOffset"] = len(rebuilt)
        view["byteLength"] = len(payload)
        rebuilt += payload
    rebuilt += b"\0" * (-len(rebuilt) % 4)
    gltf["buffers"][0]["byteLength"] = len(rebuilt)

    chunk = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
    chunk += b" " * (-len(chunk) % 4)
    header = struct.pack("<4sII", b"glTF", 2, 28 + len(chunk) + len(rebuilt))
    path.write_bytes(header + struct.pack("<I4s", len(chunk), b"JSON") + chunk
                     + struct.pack("<I4s", len(rebuilt), b"BIN\0") + rebuilt)
    print(path.name, "%.1f MB" % (path.stat().st_size / 1e6))


if __name__ == "__main__":
    for model in sorted(FOLDER.glob("*.glb")):
        prepare(model)
