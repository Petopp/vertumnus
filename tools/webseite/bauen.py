#!/usr/bin/env python3
"""Baut die vier Sprachfassungen der Webseite: python3 -B tools/webseite/bauen.py
Texte in texte.py, Aufbau in vorlage.html, Ergebnis in webseite/."""
import html
import json
import re
from pathlib import Path

from texte import EPOCHEN, FARBEN, REGIONEN, ROHSTOFFE, SPRACHEN, START_EPOCHE, START_VOLK, TEXTE, VOELKER, WAREN

HIER = Path(__file__).resolve().parent
ZIEL = HIER.parents[1] / "webseite"
ADRESSE = "https://vertumnus.petop.eu/"
NAMEN = ("Deutsch", "English", "Français", "Español")

for name, werte in TEXTE.items():
    assert len(werte) == 4 and all(werte), name

vorlage = (HIER / "vorlage.html").read_text()
for i, s in enumerate(SPRACHEN):
    t = {k: v[i] for k, v in TEXTE.items()}
    wurzel = "" if i == 0 else "../"
    pfad = lambda k: "" if k == 0 else SPRACHEN[k] + "/"
    daten = {
        "wurzel": wurzel,
        "epochen": [e[i] for e in EPOCHEN],
        "regionen": {k: v[i] for k, v in REGIONEN.items()},
        "voelker": [[v[0], *v[i + 1], (FARBEN[n] + "__") if n < len(FARBEN) else v[0]] for n, v in enumerate(VOELKER)],
        "volk": START_VOLK,
        **{k: t[k] for k in ("epoche", "haus", "siedlung", "zentrum", "hauptstadt", "kaserne", "volk_satz")},
    }
    fest = {
        "lang": s, "w": wurzel, "adresse": ADRESSE + pfad(i),
        "hreflang": "\n".join(f'<link rel="alternate" hreflang="{SPRACHEN[k]}" href="{ADRESSE}{pfad(k)}">' for k in range(4))
                    + f'\n<link rel="alternate" hreflang="x-default" href="{ADRESSE}en/">',
        # "./" statt leer, damit der Verweis auch auf der Startseite gilt
        "sprachwahl": "".join(
            f'<a href="{(wurzel + pfad(k)) or "./"}" lang="{SPRACHEN[k]}" hreflang="{SPRACHEN[k]}" aria-label="{NAMEN[k]}"'
            f'{" aria-current=\"page\"" if k == i else ""}>{SPRACHEN[k].upper()}</a>' for k in range(4)),
        "daten": json.dumps(daten, ensure_ascii=False).replace("<", "\\u003c"),
        **{k: "".join(
            f'<li><img src="{wurzel}bilder/waren/{z[0]}.png" width="64" height="64" loading="lazy" alt="">{html.escape(z[i + 2][0])}</li>'
            for z in zeilen) for k, zeilen in (("rohstoffliste", WAREN[:ROHSTOFFE]), ("warenliste", WAREN[ROHSTOFFE:]))},
        "warentabelle": "\n".join(
            f'<tr><th scope="row"><img src="{wurzel}bilder/waren/{z[0]}.png" width="64" height="64" loading="lazy" alt="">{html.escape(z[i + 2][0])}</th>'
            f'<td data-titel="{html.escape(t["sp_ab"])}">{z[1]}</td><td data-titel="{html.escape(t["sp_woher"])}">{html.escape(z[i + 2][1])}</td>'
            f'<td data-titel="{html.escape(t["sp_wofuer"])}">{html.escape(z[i + 2][2])}</td></tr>' for z in WAREN),
        "farben": "".join(
            f'<li><img src="{wurzel}bilder/voelker/{datei}.webp" width="280" height="240" loading="lazy" alt="">{html.escape(v[i + 1][0])}</li>'
            for datei, v in zip(FARBEN, VOELKER)),
        "erste": EPOCHEN[0][i][0], "letzte": EPOCHEN[-1][i][0],
        "nr": str(START_EPOCHE), "epochenname": EPOCHEN[START_EPOCHE - 1][i][0], "neuheiten": EPOCHEN[START_EPOCHE - 1][i][1],
    }
    roh = {"rohstoffliste", "warenliste", "warentabelle", "farben", "hreflang", "sprachwahl", "daten"}

    def setze(m):
        k = m[1]
        wert = fest[k] if k in fest else t[k]
        return wert if k in roh else html.escape(wert)

    seite = re.sub(r"\{\{(\w+)\}\}", setze, vorlage)
    ziel = ZIEL / pfad(i) / "index.html"
    ziel.parent.mkdir(exist_ok=True)
    ziel.write_text(seite)
    print(ziel.relative_to(ZIEL.parent), len(seite))
