#!/usr/bin/env python3
"""Sprueche der Arbeiter in Betrieben, Bergwerk und Grube: findet in jeder langen Aufnahme die 35 Sprueche und
schreibt Anfang und Ende nach data/worker_voices.json (macOS, benutzt afconvert).

    python3 tools/arbeiterstimmen.py [Ordner mit neuen Aufnahmen <sprache>_<rolle>.mp3]

Aufnahmen: ElevenLabs, 30.12.2026, Stimmen wie bei den uebrigen Buergerspruechen. Reihenfolge der Sprueche: LINES."""
import array, json, pathlib, shutil, subprocess, sys, tempfile, wave

ROOT = pathlib.Path(__file__).resolve().parent.parent
VOICES = ROOT / "assets/unit_voices"
# Handlung (Ware oder Gebaeude, siehe world.gd _gather_voice) und Zahl der Sprueche
LINES = [("dig", 3), ("gold", 3), ("iron", 3), ("coal", 3), ("stone", 3), ("sawmill", 2), ("charcoal_kiln", 2), ("smelter", 2), ("armory", 2),
         ("brickworks", 2), ("oil_pump", 2), ("refinery", 2), ("bakery", 2), ("concrete_plant", 2), ("electronics_plant", 2)]
COUNT = sum(number for _, number in LINES)


def loudness(path):
    with tempfile.TemporaryDirectory() as folder:
        plain = folder + "/a.wav"
        subprocess.run(["afconvert", "-f", "WAVE", "-d", "LEI16@22050", "-c", "1", str(path), plain], check=True)
        with wave.open(plain) as file:
            step = file.getframerate() // 100
            data = array.array("h", file.readframes(file.getnframes()))
    return [(sum(x * x for x in data[i:i + step]) / step) ** 0.5 / 32768 for i in range(0, len(data) - step, step)]


def pieces(levels, gap, quiet):
    found, start, last = [], None, 0
    for index, level in enumerate(levels + [0.0] * 200):
        if level > quiet:
            start = index if start is None else start
            last = index
        elif start is not None and index - last > gap:
            if last - start > 12:
                found.append((start, last))
            start = None
    return found


def cut(path):
    levels = loudness(path)
    for quiet in (0.012, 0.018, 0.008, 0.025):
        for gap in range(40, 9, -1):
            found = pieces(levels, gap, quiet)
            if len(found) == COUNT:
                # Etwas Luft davor und danach, ohne in den Nachbarn zu geraten
                ends = [0] + [b for _, b in found]
                starts = [a for a, _ in found[1:]] + [len(levels)]
                return [[max(a - 6, (ends[i] + a) // 2) / 100, min(b + 14, (b + starts[i]) // 2) / 100] for i, (a, b) in enumerate(found)]
    sys.exit(f"{path}: keine {COUNT} Sprueche gefunden")


if len(sys.argv) > 1:
    for file in pathlib.Path(sys.argv[1]).glob("*_civ*.mp3"):
        language, role = file.stem.split("_")
        shutil.copyfile(file, VOICES / language / role / "work.mp3")
table = {}
for file in sorted(VOICES.glob("*/*/work.mp3")):
    spans = cut(file)
    entry = {}
    for action, number in LINES:
        entry[action], spans = spans[:number], spans[number:]
    table.setdefault(file.parts[-3], {})[file.parts[-2]] = entry
(ROOT / "data/worker_voices.json").write_text(json.dumps(table, separators=(",", ":")) + "\n")
print({k: list(v) for k, v in table.items()})
