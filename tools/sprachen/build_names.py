"""Baut locale/names_<sprache>.json aus den Uebersetzungstabellen."""
import json
import re
from pathlib import Path

SP = Path(__file__).resolve().parent
ROOT = SP.parent.parent


def load(name):
    return json.loads((ROOT / "data" / name).read_text(encoding="utf-8"))


units, buildings, techs, civs = load("units.json"), load("buildings.json"), load("techs.json"), load("civilizations.json")
epochs = load("epochs.json")["epochs"]
langs = ("en", "fr", "es", "de")


def tidy(name):
    return re.sub(r"\s*-\s+", " - ", name.replace("Frigate- Copper", "Frigate - Copper"))


tables = {lang: {"unit": {}, "building": {}, "tech": {}, "civ": {}, "category": {}, "epoch": [""] * len(epochs), "effect": {}, "special": {}} for lang in langs}
for key, unit in units.items():
    tables["en"]["unit"][key] = tidy(unit["name"])
    tables["fr"]["unit"][key] = tidy(unit["name"])
    tables["es"]["unit"][key] = tidy(unit["name"])
    tables["de"]["unit"][key] = unit["de"]
for line in (SP / "tr_units.txt").read_text(encoding="utf-8").split("\n"):
    if not line.strip():
        continue
    key, de, fr, es = line.split("|")
    assert key in units, key
    if de:
        tables["de"]["unit"][key] = de
    tables["fr"]["unit"][key] = fr
    tables["es"]["unit"][key] = es

source = {"tech": techs, "civ": civs, "building": buildings}
section = ""
for line in (SP / "tr_other.txt").read_text(encoding="utf-8").split("\n"):
    if not line.strip():
        continue
    if line.startswith("#"):
        section = line[1:].split()[0]
        continue
    key, de, fr, es = line.split("|")
    values = {"de": de, "fr": fr, "es": es}
    if section == "epoch":
        index = int(key)
        for lang in ("de", "fr", "es"):
            tables[lang]["epoch"][index] = values[lang]
        tables["en"]["epoch"][index] = epochs[index]["en"]
        continue
    if section in ("effect", "special"):
        for lang in ("de", "fr", "es"):
            tables[lang][section][key] = values[lang]
        continue
    if section in source:
        assert key in source[section], (section, key)
        tables["en"][section][key] = source[section][key]["name"]
    else:
        tables["en"][section][key] = key.capitalize()
    for lang in ("de", "fr", "es"):
        tables[lang][section][key] = values[lang]

for kind, data in source.items():
    for lang in langs:
        lost = [k for k in data if k not in tables[lang][kind]]
        assert not lost, (lang, kind, lost)


def number_key(text):
    return re.sub(r"\d+(?:\.\d+)?", "N", text)


for unit in units.values():
    if unit.get("special"):
        assert number_key(unit["special"]) in tables["fr"]["special"], unit["special"]
for tech in techs.values():
    if tech.get("text"):
        assert number_key(tech["text"]) in tables["fr"]["effect"], tech["text"]
for lang in langs:
    assert all(tables[lang]["epoch"]), lang
    (ROOT / "locale" / ("names_%s.json" % lang)).write_text(json.dumps(tables[lang], ensure_ascii=False, indent=1), encoding="utf-8")
    print(lang, {k: len(v) for k, v in tables[lang].items()})
