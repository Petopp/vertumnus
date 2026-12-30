#!/usr/bin/env python3
"""Betriebe der Warenketten fuer fuenf Bauregionen und mehrere Zeitstufen. Alles selbst entworfen.

Aufruf: python3 -B tools/betriebe_regionen.py [Namensteil ...]     (Beispiel: east_asia/bakery_10)
Zeitstufen: 0 = frueh (bis Epoche 5), 1 = Handwerk (6 bis 9), 2 = Industrie (9 bis 13), 3 = Zukunft (ab 14).
Hof, bewegliche Teile, Rauch, Glut und Arbeitsplaetze liegen in jeder Fassung an derselben Stelle, siehe
scripts/game/view/workshop_view.gd. Wer hier etwas verschiebt, muss dort nachziehen."""
from math import cos, pi, sin, tau
import sys

REGIONS = {"": "europe", "mediterranean/": "mediterranean", "central_asia/": "central_asia", "east_asia/": "east_asia", "north_america/": "north_america"}
STAGES = {"lumber_camp": (2, 6, 10, 14), "stonecutter": (2, 6, 10, 14), "sawmill": (3, 6, 10, 14), "pit": (1, 4, 6, 10, 14), "mine": (2, 6, 10, 14), "charcoal_kiln": (3, 6, 10, 14), "smelter": (5, 6, 10, 14),
          "warehouse": (2, 6, 10, 14), "armory": (5, 6, 10, 14), "brickworks": (3, 6, 10, 14), "bakery": (4, 6, 10, 14), "oil_pump": (9, 14), "refinery": (9, 14), "oil_rig": (10, 14),
          "concrete_plant": (10, 14), "electronics_plant": (12, 14), "power_plant": (11, 14), "solar_park": (14,), "charging_pad": (13,)}
DESIGNS = {"%s%s_%02d" % (folder, name, epoch): (name, epoch, region) for folder, region in REGIONS.items() for name, epochs in STAGES.items() for epoch in epochs}
# Die moderne Tafel hat andere Felder: so heissen dort die Stoffe und Bilder der alten
STOFFE = {"rubble": "ashlar", "tiles": "pantile", "thatch": "grass", "logs": "beam", "felt": "plaster"}
BILDER = {"lattice": "sash", "plank_door": "double", "door": "double", "dark": "vent", "round": "sash", "moorish": "arch", "red_door": "double"}


def load(epoch):
    """Bausteine laden; die moderne Tafel gilt fuer den ganzen Prozess, daher je Tafel ein eigener."""
    global kit, old, early, regions, kits, modern, FRONT, mul
    import textured_buildings as kit
    modern = None
    if epoch >= 8:
        import textured_modern as modern

        class Names(list):
            def index(self, name, *rest):
                return list.index(self, STOFFE.get(name, name))
        kit.NAMES = Names(kit.NAMES)
        for name, own in STOFFE.items():
            kit.TILE.setdefault(name, kit.TILE[own])
        for name, own in BILDER.items():
            kit.PARTS.setdefault(name, kit.PARTS[own])
    import textured_betriebe as old
    import textured_early as early
    import textured_kits as kits
    import textured_regions as regions
    FRONT, mul = kit.FRONT, kit.mul


GREY, DARK, STEEL, YELLOW, WHITE = (0.72, 0.72, 0.7), (0.3, 0.32, 0.35), (0.62, 0.66, 0.72), (0.95, 0.72, 0.15), (0.93, 0.95, 0.97)
BLACK, EMBER = (0.05, 0.045, 0.04), (0.12, 0.05, 0.03)
GLOW = {"europe": (0.45, 0.95, 1.0), "mediterranean": (1.0, 0.85, 0.5), "central_asia": (0.3, 1.0, 0.8), "east_asia": (1.0, 0.5, 0.45), "north_america": (0.45, 0.95, 1.0)}
# Anstrich von Stahl und Maschinen, Zierfarbe
PAINT = {"europe": (0.36, 0.46, 0.42), "mediterranean": (0.86, 0.74, 0.5), "central_asia": (0.25, 0.62, 0.62), "east_asia": (0.72, 0.24, 0.17), "north_america": (0.9, 0.62, 0.2)}
STONE = {"europe": (0.8, 0.76, 0.7), "mediterranean": (1.0, 0.86, 0.66), "central_asia": (0.95, 0.72, 0.48), "east_asia": (0.66, 0.7, 0.74), "north_america": (0.78, 0.62, 0.5)}
EARTHS = {"europe": (0.6, 0.48, 0.35), "mediterranean": (0.8, 0.66, 0.46), "central_asia": (0.82, 0.68, 0.46), "east_asia": (0.56, 0.5, 0.42), "north_america": (0.64, 0.46, 0.32)}


class Site:
    def __init__(self, region, epoch):
        self.r, self.epoch = region, epoch
        self.s = 0 if epoch < 6 else 1 if epoch < 9 else 2 if epoch < 14 else 3
        self.kit = kits.KITS[{v: k for k, v in REGIONS.items()}[region]]
        self.style = modern.Style(region, epoch) if modern else None
        self.glow, self.paint, self.stone = GLOW[region], PAINT[region], STONE[region]
        self.wood = {"east_asia": (1.0, 0.36, 0.24) if self.s else (0.95, 0.6, 0.42), "mediterranean": 1.1, "central_asia": (0.9, 0.7, 0.5)}.get(region, 0.95)

    # --- Hof und Kleinteile ---
    def ground(self, m, w, d, tint=None):
        if self.s < 2:
            early.yard(m, w, d, tint or EARTHS[self.r])
        else:
            m.box(0, 0, 0, w, 0.07, d, "concrete" if self.s == 2 else "panel", 0.82 if self.s == 2 else 0.72, taper=0.06)

    def tree(self, m, x, z, s=1.0):
        if self.style:
            self.style.tree(m, x, z, s * 1.3)
        elif self.s == 0:
            early.tree(m, self.r, x, z, s)
        elif self.r != "central_asia":
            self.kit.tree(m, x, z, s)

    def post(self, m, p, q, thick=0.14):
        """Pfosten oder Strebe: Holz, spaeter Stahl."""
        if self.s < 2:
            m.beam(p, q, thick, self.wood)
        else:
            m.beam(p, q, thick * 0.8, self.paint if self.s == 2 else WHITE, "metal")

    def strip(self, m, x, y, z, w, h, d):
        """Zierband der Region um einen eckigen Koerper."""
        if self.s == 3:
            m.box(x, y, z, w, h * 0.5, d, "plaster", self.glow, skip=())
        elif self.r == "central_asia":
            m.box(x, y, z, w, h, d, "mosaic", skip=())
        else:
            cell, tint = {"mediterranean": ("marble", 1.0), "east_asia": ("beam", regions.RED), "north_america": ("planks", 0.9)}.get(self.r, ("ashlar", 1.0))
            m.box(x, y, z, w, h, d, cell, tint, skip=())

    def ring(self, m, x, y, z, r, h=0.12):
        """Zierband um einen runden Koerper."""
        if self.s == 3:
            m.round(x, y, z, r, h * 0.5, r, "plaster", 16, self.glow, skip=())
        elif self.r == "central_asia":
            m.round(x, y, z, r, h, r, "mosaic", 16, skip=())
        else:
            m.round(x, y, z, r, h, r, "metal", 16, {"europe": 0.6, "mediterranean": (0.95, 0.9, 0.76)}.get(self.r, self.paint), skip=())

    # --- Bauten ---
    def hall(self, m, x, z, w, h, d, gate=False, stripe=True, y=0.05):
        """Geschlossener Bau der Region. gate: grosses Tor statt Haustuer."""
        big = w > 1.7
        if self.s == 0:
            self.early_hall(m, x, z, w, h, d, stripe and big)
        elif self.s == 1:
            self.kit.hall(m, x, z, w, h, d, roof=min(0.95, d * 0.5) if big else 0.42, door=0.0, stripe=stripe and big, y=y)
            if self.epoch == 6 and big:
                m.banner(x - w * 0.32, y + h * 0.95, z + d / 2 + 0.1, 0.24, h * 0.6)
        else:
            style = self.style
            if gate and self.s == 2:
                style.hall(m, x, z, w, h, d, stripe=stripe, y=y, size=min(w * 0.4, h * 1.1))
            else:
                style.house(m, x, z, w, h, d, max(1, round(h / 1.0)), y=y, size=0.62 if big else 0.42) if y == 0.05 else (style.body(m, x, z, w, h, d, 1, y=y, size=0.42), style.roof(m, x, y + h, z, w, d))
            if stripe and big:
                m.box(x, y + h * 0.8, z, w + 0.035, h * 0.1, d + 0.035, "cloth", player=True, skip=("top", "bottom"))

    def early_hall(self, m, x, z, w, h, d, stripe):
        r, e = self.r, max(3, self.epoch)
        if r == "europe":
            m.box(x, 0.05, z, w, h, d, "logs", 1.0)
            early.ridge_roof(m, x, 0.05 + h, z, w, d, d * 0.55, 0.22, "thatch", early.OLD, "x", 0.0, stripe=stripe)
            m.picture((x, 0.08, z + d / 2 + 0.02), FRONT, min(0.5, w * 0.4), min(0.8, h * 0.8), "plank_door", crop=(.08, .08, .92, 1))
        elif r == "mediterranean" and e == 5:
            early.roman_house(m, x, z, w, d, h, stripe=stripe, colonnade=False)
        elif r in ("mediterranean", "central_asia"):
            early.mud_house(m, x, z, w, d, h, early.MUD[r], stairs=w > 1.7, stripe=stripe)
        elif r == "east_asia" and e == 5:
            early.tang_hall(m, x, z, w * 0.94, d * 0.8, h * 0.85, stripe=False)
        elif r == "east_asia":
            m.box(x, 0.05, z, w, h, d, "plaster", (0.9, 0.8, 0.62))
            n = max(2, round(w / 0.5))
            for i in range(n + 1):
                a = x - w / 2 + w * i / n
                m.beam((a, 0.05, z + d / 2 + 0.03), (a, 0.05 + h, z + d / 2 + 0.03), 0.09, (0.8, 0.42, 0.28))
            early.curtain(m, x, 0.05, z + d / 2 + 0.02, min(0.5, w * 0.4), h * 0.75)
            early.ridge_roof(m, x, 0.05 + h, z, w, d, d * 0.55, 0.22, "thatch", early.STRAW, "x", 0.8, stripe=stripe)
        else:
            early.bark_house(m, x, z, w, d, h * 1.35, stripe)

    def cover(self, m, x, y, z, w, d, rise=None):
        """Nur das Dach, y ist die Unterkante."""
        r, rise = self.r, rise or d * 0.4
        if self.s == 0:
            if r in ("mediterranean", "central_asia"):
                m.box(x, y, z, w + 0.2, 0.12, d + 0.2, "plaster", early.MUD[r], skip=())
                for i in range(max(3, round(w / 0.45))):
                    a = x - w * 0.46 + w * 0.92 * i / (max(3, round(w / 0.45)) - 1)
                    m.beam((a, y - 0.04, z - d * 0.56), (a, y - 0.04, z + d * 0.6), 0.07)
            else:
                cell, tint = ("planks", early.BARK) if r == "north_america" else ("thatch", early.STRAW if r == "east_asia" else early.OLD)
                early.ridge_roof(m, x, y, z, w, d, rise, 0.18, cell, tint, "x", 0.5 if r == "east_asia" else 0.0, stripe=w > 2.5, thick=0.1)
        elif self.s == 1:
            if r == "east_asia":
                m.swept_roof(x, y, z, w, d, rise, "glaze", regions.GREY, 0.22, max(0.2, w - d * 0.7), 0.15, 3, 6)
            elif r == "central_asia":
                m.box(x, y, z, w + 0.24, 0.14, d + 0.24, "mosaic", skip=())
                m.box(x, y + 0.14, z, w + 0.16, 0.03, d + 0.16, "plaster", regions.SAND)
                q = min(0.4, d * 0.3)
                for a in ((-w * 0.25, w * 0.25) if w > 2 else (0,)):
                    m.dome(x + a, y + 0.16, z, q, q * 1.1, "glaze", regions.TURQUOISE, 12, 3, True)
            else:
                cell, tint, wall = {"europe": ("tiles", 0.9, "planks"), "mediterranean": ("pantile", 1.0, "plaster")}.get(r, ("slate", regions.SHINGLE, "planks"))
                m.gable(x, y, z, w, d, rise * (0.75 if r == "mediterranean" else 1.0), cell, 0.18, wall=wall, stripe=w > 2.5, tint=tint)
        elif self.s == 2:
            if r == "east_asia":
                m.swept_roof(x, y, z, w, d, rise * 0.8, "metal", (0.5, 0.56, 0.6), 0.2, max(0.2, w - d * 0.7), 0.13, 3, 5, edge=regions.RED)
            else:
                tint = {"europe": (0.5, 0.55, 0.6), "mediterranean": (0.95, 0.62, 0.44), "central_asia": (0.35, 0.72, 0.7)}.get(r, (0.82, 0.84, 0.86))
                m.gable(x, y, z, w, d, rise * 0.55, "metal", 0.16, wall="metal", stripe=w > 2.5, tint=tint)
        else:
            m.box(x, y, z, w + 0.24, 0.1, d + 0.24, "panel", 0.92, skip=())
            m.box(x, y - 0.03, z, w + 0.27, 0.05, d + 0.27, "plaster", self.glow, skip=())
            if w > 2.5:
                m.box(x, y + 0.1, z, w * 0.3, 0.02, d, "cloth", player=True)
            q = min(0.45, d * 0.36)
            if r == "east_asia":
                m.swept_roof(x, y + 0.1, z, w * 0.7, d * 0.7, rise * 0.6, "panel", (0.75, 0.82, 0.9), 0.14, max(0.1, w * 0.7 - d * 0.7), 0.14, 3, 4, edge=(1.0, 0.4, 0.3))
            elif r in ("europe", "mediterranean", "central_asia"):
                cell, tint = {"europe": ("curtain", (0.8, 1.1, 1.2)), "mediterranean": ("panel", 1.0)}.get(r, ("glaze", modern.TURQUOISE))
                m.dome(x, y + 0.1, z, q, q * (1.1 if r == "central_asia" else 0.75), cell, tint, 14, 3, r == "central_asia")
            else:
                m.box(x, y + 0.1, z, w * 0.5, 0.14, d * 0.5, "panel", 0.85, taper=0.08)

    def canopy(self, m, x, z, w, d, h, y=0.05, inner=False):
        """Offenes Dach auf Pfosten."""
        for a in (-1, 0, 1) if inner else (-1, 1):
            for b in (-1, 1):
                self.post(m, (x + a * w * 0.48, y, z + b * d * 0.46), (x + a * w * 0.48, y + h, z + b * d * 0.46))
        for b in (-1, 1):
            self.post(m, (x - w * 0.5, y + h - 0.05, z + b * d * 0.46), (x + w * 0.5, y + h - 0.05, z + b * d * 0.46), 0.12)
        self.cover(m, x, y + h, z, w, d)

    def chimney(self, m, x, z, w, top, y=0.05):
        """Schlot bis zur Hoehe top; oben immer offen und dunkel, dort tritt der Rauch aus."""
        h = top - y
        if self.s < 2:
            cell, tint = {"europe": ("rubble" if self.s == 0 else "brick", 0.85), "mediterranean": ("ashlar", (1.0, 0.86, 0.66)), "central_asia": ("plaster", regions.CLAY) if self.s == 0 else ("brick", kits.BRICK),
                          "east_asia": ("ashlar", self.stone)}.get(self.r, ("rubble", (0.85, 0.72, 0.62)))
            if self.r in ("mediterranean", "central_asia"):
                m.lathe(x, y, z, [(w * 0.6, 0), (w * 0.5, h * 0.5), (w * 0.36, h)], cell, tint, 12, 4)
                self.ring(m, x, y + h * 0.8, z, w * 0.45, 0.14)
                m.round(x, top - 0.12, z, w * 0.44, 0.12, w * 0.44, cell, 12, tint, skip=())
            else:
                m.box(x, y, z, w, h, w, cell, tint, taper=w * 0.16)
                self.strip(m, x, top - 0.16, z, w * 0.8, 0.13, w * 0.8)
        else:
            r = w * (0.36 if self.s == 2 else 0.3)
            cell, tint = ("brick", 0.95) if self.s == 2 and self.r in ("europe", "north_america") else ("concrete", 1.05) if self.s == 2 else ("metal", WHITE)
            m.lathe(x, y, z, [(r * 1.4, 0), (r * 1.3, 0.3), (r * 1.15, h * 0.5), (r, h)], cell, tint, 14, 4)
            for k in (0.72, 0.88):
                self.ring(m, x, y + h * k, z, r * 1.13, 0.13)
        m.round(x, top - 0.01, z, w * 0.24, 0.02, w * 0.24, "plaster", 12, BLACK, skip=())

    def lamp(self, m, x, z, h=0.9):
        if self.s == 3:
            m.beam((x, 0.05, z), (x, 0.05 + h, z), 0.04, WHITE, "metal")
            m.round(x, h, z, 0.08, 0.07, 0.08, "plaster", 8, self.glow, skip=())
        elif self.s == 2:
            self.style.lamp(m, x, z, h)

    def machine(self, m, x, z, w, h, d, y=0.05):
        """Antrieb oder Schaltschrank."""
        m.box(x, y, z, w, h, d, "metal" if self.s < 3 else "panel", self.paint if self.s < 3 else 0.95, skip=())
        if self.s == 3:
            m.box(x, y + h * 0.62, z, w + 0.02, 0.05, d + 0.02, "plaster", self.glow, skip=())
        else:
            for i in range(3):
                m.box(x - w * 0.25 + i * w * 0.25, y + h * 0.3, z + d / 2 + 0.01, w * 0.12, h * 0.4, 0.02, "plaster", DARK, skip=())

    def tank(self, m, x, z, r, h, stripe=False):
        old.tank(m, x, z, r, h, {"mediterranean": (0.97, 0.9, 0.76), "east_asia": (0.86, 0.88, 0.88), "north_america": (0.8, 0.78, 0.74)}.get(self.r, (0.86, 0.88, 0.9)) if self.s < 3 else WHITE, stripe)
        self.ring(m, x, 0.05 + h * 0.38, z, r + 0.02, 0.14)
        if self.r == "central_asia" and self.s == 3:
            m.dome(x, 0.05 + h, z, r * 0.7, r * 0.6, "glaze", modern.TURQUOISE, 14, 3, True)

    def goods(self, m, x, z, s=1.0):
        """Kiste: Holz, spaeter Behaelter."""
        if self.s == 3:
            m.box(x, 0.05, z, 0.5 * s, 0.42 * s, 0.42 * s, "panel", 0.95, skip=())
            m.box(x, 0.05 + 0.2 * s, z, 0.51 * s, 0.04, 0.43 * s, "plaster", self.glow, skip=())
        else:
            m.box(x, 0.05, z, 0.48 * s, 0.44 * s, 0.48 * s, "planks" if self.s < 2 else "metal", mul(old.FRESH, 0.9) if self.s < 2 else self.paint, skip=())
            for a in (-1, 1):
                m.beam((x + a * 0.24 * s, 0.05, z + 0.245 * s), (x + a * 0.24 * s, 0.05 + 0.44 * s, z + 0.245 * s), 0.06, 0.75)


# --- Betriebe ---
def lumber_camp(m, k):
    k.ground(m, 4.6, 4.2)
    k.hall(m, -0.75, -0.85, 1.95, 1.0, 1.35)
    old.trunks(m, 1.25, -0.85, 4, 1.5, 0.12, along="z")
    old.trunks(m, -1.2, 1.15, 2, 1.3, 0.12)
    m.round(0.35, 0.05, 1.0, 0.24, 0.32, 0.22, "logs", 10, old.LOG, top="planks")
    m.beam((0.35, 0.36, 1.0), (0.62, 0.86, 1.1), 0.045, 1.2)
    m.box(0.35, 0.36, 1.0, 0.05, 0.2, 0.16, "metal", 0.8, skip=())
    if k.s >= 2:                                             # Greifer ueber dem Stapel
        k.post(m, (2.0, 0.05, -1.7), (2.0, 2.0, -1.7), 0.18)
        k.post(m, (2.0, 1.95, -1.7), (1.25, 1.95, -0.85), 0.14)
        m.beam((1.25, 1.95, -0.85), (1.25, 1.35, -0.85), 0.04, 0.4, "metal")
        k.lamp(m, -2.0, 1.75)
    k.tree(m, 1.85, 1.5, 0.85)
    k.tree(m, 1.4, 1.75, 0.55)
    m.flag(-2.05, 0.05, 0.6, 1.7, 0.42, 0.3)


def stonecutter(m, k):
    """Steinmetz: Huette, grosser Block in Arbeit, fertige Quader und ein Hebezeug."""
    k.ground(m, 4.6, 4.2)
    k.hall(m, -0.95, -0.95, 1.6, 1.0, 1.2)
    # Das Putzfeld ist fast weiss, Stein muss deutlich dunkler sein
    raw = mul(k.stone, 0.5)
    pale = mul(k.stone, 0.6)
    m.box(0.35, 0.05, 1.0, 0.72, 0.52, 0.56, "plaster", pale, skip=())
    m.beam((0.2, 0.59, 1.05), (0.52, 0.62, 0.92), 0.05, 0.6, "metal")
    for i in range(7):
        m.round(0.35 + 0.55 * cos(i * 0.95), 0.04, 1.0 + 0.45 * sin(i * 0.95), 0.07, 0.07, 0.05, "plaster", 6, mul(raw, 0.9 + 0.08 * (i % 3)), skip=())
    # Quader, versetzt gestapelt
    for row, count in enumerate((3, 2)):
        for i in range(count):
            m.box(1.6, 0.05 + row * 0.36, -1.55 + row * 0.3 + i * 0.6, 0.62, 0.35, 0.56, "plaster", mul(pale, 0.9 + 0.06 * ((i + row) % 3)), skip=())
    # Rohe Felsbrocken warten
    early.rock(m, -1.65, 0.03, 1.1, 0.42, 0.55, raw)
    early.rock(m, -1.0, 0.03, 1.55, 0.3, 0.36, mul(raw, 0.9))
    # Dreibein mit Seil und haengendem Block, spaeter ein Stahlkran
    x, z = 0.55, -0.45
    for i in range(3):
        a = i * tau / 3 + 0.5
        k.post(m, (x + 0.62 * cos(a), 0.05, z + 0.62 * sin(a)), (x, 1.95, z), 0.1)
    m.beam((x, 1.95, z), (x, 0.95, z), 0.03, 0.5)
    m.box(x, 0.62, z, 0.42, 0.33, 0.36, "plaster", pale, skip=())
    if k.s >= 2:
        k.machine(m, 1.75, 0.75, 0.6, 0.6, 0.55)
        k.lamp(m, -2.0, 1.75)
    k.tree(m, 1.9, 1.65, 0.55)
    m.flag(-2.05, 0.05, 0.4, 1.7, 0.42, 0.3)


def sawmill(m, k):
    k.ground(m, 5.8, 4.9)
    cell, tint = [("planks", 0.95), ("planks", k.wood), ("metal", 0.9), ("panel", 0.95)][k.s]
    if k.s < 2 and k.r in ("mediterranean", "central_asia"):
        cell, tint = "plaster", early.MUD[k.r]
    m.box(-0.5, 0.05, -1.75, 3.9, 1.35, 0.1, cell, tint)
    k.canopy(m, -0.5, -0.7, 3.9, 2.2, 1.45, inner=True)
    m.box(-0.5, 0.05, -0.5, 3.0, 0.5, 0.5, "beam" if k.s < 2 else "metal", 0.9 if k.s < 2 else STEEL)
    m.box(0.75, 0.55, -0.5, 0.9, 0.06, 0.4, "planks", old.FRESH, skip=())
    if k.s < 2:
        kits.wheel(m, 1.55, 0.72, -1.2, 0.62)
    else:
        k.machine(m, 1.75, -1.2, 0.7, 0.85, 0.75)
        m.beam((1.4, 0.4, -1.0), (0.9, 0.4, -0.6), 0.1, 0.4, "metal")
    old.trunks(m, -2.0, 1.45, 3, 1.4, 0.12)
    old.boards(m, 0.1, 1.4, 6, 1.5, 0.6)
    old.boards(m, 2.05, 0.95, 4, 0.95, 0.6)
    old.boards(m, 1.75, 1.85, 3, 1.3, 0.45)
    m.lathe(0.55, 0.05, 0.35, [(0.4, 0), (0.24, 0.13), (0, 0.24)], "plaster", (0.95, 0.78, 0.48), 11, 2)
    m.flag(2.5, 0.05, -1.9, 2.0, 0.45, 0.32)


def mine(m, k):
    k.ground(m, 5.6, 5.2)
    tint = {"europe": (0.47, 0.44, 0.41), "mediterranean": (0.72, 0.62, 0.48), "central_asia": (0.7, 0.54, 0.4), "east_asia": (0.42, 0.45, 0.46), "north_america": (0.66, 0.42, 0.31)}[k.r]
    for x, z, r, h in ((-1.55, -1.45, 1.05, 1.9), (1.5, -1.5, 1.1, 2.1), (0.0, -1.9, 1.25, 2.9), (-0.75, -1.75, 0.95, 2.4), (0.85, -1.85, 0.95, 2.6), (-2.2, -0.6, 0.55, 0.9), (2.2, -0.75, 0.5, 0.8)):
        early.rock(m, x, 0.03, z, r * 0.92, h, tint)
    m.box(0, 0.05, -0.75, 1.05, 1.2, 0.5, "rubble", (0.1, 0.09, 0.08))
    if k.s == 0:
        for z in (-0.4, 0.05):
            for s in (-1, 1):
                m.beam((s * 0.62, 0.05, z), (s * 0.5, 1.35, z), 0.17, k.wood)
            m.beam((-0.78, 1.4, z), (0.78, 1.4, z), 0.19, k.wood)
        for i in range(5):
            m.beam((-0.66 + i * 0.33, 1.52, -0.75), (-0.66 + i * 0.33, 1.52, 0.2), 0.13, 0.95, "planks")
    else:                                                    # gemauertes, spaeter betoniertes Portal
        cell, shade = [None, ("ashlar", k.stone), ("concrete", 1.05), ("panel", 0.95)][k.s]
        for s in (-1, 1):
            m.box(s * 0.75, 0.05, -0.2, 0.42, 1.45, 0.6, cell, shade)
        m.box(0, 1.25, -0.2, 1.1, 0.25, 0.6, cell, shade, skip=())
        k.strip(m, 0, 1.5, -0.2, 2.0, 0.14, 0.68)
        k.cover(m, 0, 1.64, -0.2, 1.7, 0.6, 0.4)
        m.banner(0, 1.5, 0.13, 0.4, 0.34)
    old.rails(m, 0, -0.5, 2.35)
    k.hall(m, -1.8, 0.85, 1.25, 0.95, 1.05, stripe=False)
    old.lumps(m, 1.45, 0.05, 0.55, old.ORES["iron"], 14, 0.5, 0.17)
    old.lumps(m, 1.6, 0.05, 1.65, old.ORES["coal"], 12, 0.42, 0.15)
    if k.s >= 2:                                             # Luefter und Leitung in den Berg
        m.beam((1.3, 1.0, 0.0), (1.3, 1.0, -1.2), 0.3, k.paint if k.s == 2 else WHITE, "metal")
        k.lamp(m, -0.75, 2.35)
    else:
        m.barrel(0.75, 1.95, y=0.05)
    m.flag(2.45, 0.05, 2.2, 1.9, 0.42, 0.3)


def hole(m, k):
    """Fruehe Grube: ein Loch mit Stufen im aufgeworfenen Wall, noch ohne Foerderturm. Unter das Gelaende geht es nicht, daher der Wall."""
    k.ground(m, 4.6, 4.6)
    earth = EARTHS[k.r]
    x, z = -0.35, -0.35
    # aussen hinauf, innen in drei Stufen hinab
    m.lathe(x, 0.04, z, [(1.85, 0), (1.72, 0.42), (1.5, 0.74), (1.38, 0.78)], "plaster", mul(earth, 0.92), 13, 5, turn=0.2)
    for (r, high), low, shade in (((1.38, 0.78), 0.52, 0.8), ((1.08, 0.52), 0.28, 0.62), ((0.78, 0.28), 0.06, 0.42)):
        m.lathe(x, 0.04, z, [(r, high), (r - 0.07, low)], "plaster", mul(earth, shade * 0.75), 13, 5, turn=0.2)
        m.lathe(x, 0.04, z, [(r - 0.07, low), (max(r - 0.3, 0.0), low)], "plaster", mul(earth, shade), 13, 5, turn=0.2)
    m.lathe(x, 0.105, z, [(0.6, 0), (0.0, 0.005)], "plaster", BLACK, 13, 5, turn=0.2)
    # Brocken auf dem Wall und in den Stufen
    for i in range(15):
        a = i * tau / 15 + 0.35 * (i % 2)
        r, size = 1.5 + 0.13 * (i % 3), 0.11 + 0.05 * ((i * 5) % 4) / 3
        m.round(x + r * cos(a), 0.72 - 0.12 * (i % 3), z + r * sin(a), size, size * 1.2, size * 0.5, "rubble", 6, mul(earth, 0.95 + 0.08 * (i % 3)), skip=())
    for i in range(6):
        a = i * 2.4
        m.round(x + 0.9 * cos(a), 0.3 + 0.24 * (i % 2), z + 0.9 * sin(a), 0.09, 0.11, 0.05, "rubble", 6, mul(earth, 0.7), skip=())
    early.ladder(m, x + 0.1, 0.12, z + 0.35, 0.95, z + 1.42)
    early.ladder(m, x - 0.75, 0.05, z + 2.1, 0.82, z + 1.5)
    # Ausleger mit Seil, der Aushub und ein Unterstand
    m.beam((x + 1.55, 0.05, z - 0.35), (x + 1.3, 1.75, z - 0.35), 0.11, k.wood)
    m.beam((x + 1.65, 1.25, z - 0.35), (x + 0.2, 1.8, z - 0.25), 0.09, k.wood)
    m.beam((x + 0.2, 1.8, z - 0.25), (x + 0.2, 0.55, z - 0.25), 0.03, 0.8)
    m.round(x + 0.2, 0.36, z - 0.25, 0.14, 0.2, 0.17, "planks", 8, 0.75, skip=())
    old.lumps(m, 1.5, 0.05, 1.2, (0.52, 0.4, 0.3), 18, 0.6, 0.2)
    old.lumps(m, 1.75, 0.05, -1.65, mul(earth, 0.8), 10, 0.4, 0.17)
    for i in range(2):
        m.round(0.35 + i * 0.42, 0.05, 1.85 - 0.12 * i, 0.16, 0.24, 0.19, "planks", 8, 0.9, skip=())
        old.lumps(m, 0.35 + i * 0.42, 0.24, 1.85 - 0.12 * i, (0.52, 0.4, 0.3), 5, 0.12, 0.07)
    m.flag(2.0, 0.05, 2.0, 1.9, 0.42, 0.3)


def pit(m, k):
    if k.epoch < 4:
        return hole(m, k)
    k.ground(m, 4.6, 4.6)
    cell, tint = [("logs", 0.95), ("ashlar", k.stone), ("concrete", 1.0), ("panel", 0.9)][k.s]
    for a, b in ((0, -1), (0, 1), (1, 0), (-1, 0)):
        m.box(a * 0.62, 0.05, b * 0.62 - 0.3, 1.4 if b else 0.16, 0.26, 0.16 if b else 1.4, cell, tint)
    m.box(0, 0.06, -0.3, 1.1, 0.06, 1.1, "plaster", BLACK)
    top = 3.1
    for a in (-1, 1):
        for b in (-1, 1):
            k.post(m, (a * 0.95, 0.05, b * 0.95 - 0.3), (a * 0.24, top, b * 0.24 - 0.3), 0.15)
            if k.s >= 2:
                k.post(m, (a * 0.72, 1.05, b * 0.72 - 0.3), (-a * 0.5, 1.95, b * 0.5 - 0.3), 0.08)
        k.post(m, (a * 0.72, 1.05, -1.02), (a * 0.72, 1.05, 0.42), 0.09)
        k.post(m, (-0.72, 1.05, a * 0.72 - 0.3), (0.72, 1.05, a * 0.72 - 0.3), 0.09)
        k.post(m, (-0.86, 0.35, a * 0.86 - 0.3), (0.5, 1.95, a * 0.5 - 0.3), 0.075)
    m.box(0, top, -0.3, 0.85, 0.09, 0.75, "planks" if k.s < 2 else "metal", 0.9, skip=())
    for a in (-1, 1):
        for b in (-1, 1):
            k.post(m, (a * 0.38, top, b * 0.3 - 0.3), (a * 0.38, top + 0.68, b * 0.3 - 0.3), 0.07)
    k.cover(m, 0, top + 0.68, -0.3, 0.8, 0.7, 0.36)
    k.hall(m, -1.6, 1.2, 1.0, 0.8, 0.9, stripe=False)
    old.lumps(m, 1.5, 0.05, 1.2, (0.52, 0.4, 0.3), 18, 0.62, 0.2)
    old.lumps(m, -1.75, 0.05, -1.4, (0.52, 0.4, 0.3), 12, 0.45, 0.17)
    if k.s < 2:
        old.trunks(m, 1.65, -1.35, 2, 1.1, 0.1, along="z")
    else:
        k.machine(m, 1.7, -1.4, 0.75, 0.75, 0.8)
        m.beam((1.45, 0.75, -1.2), (0.3, 3.2, -0.4), 0.035, 0.3, "metal")
    m.flag(2.0, 0.05, 2.0, 1.9, 0.42, 0.3)


def retort(m, k, x, z, r, top):
    """Verkohlungskessel aus Stahl, oben offen."""
    for i in range(4):
        a = i * tau / 4 + 0.6
        m.beam((x + cos(a) * r * 0.8, 0.05, z + sin(a) * r * 0.8), (x + cos(a) * r * 0.8, 0.4, z + sin(a) * r * 0.8), 0.12, DARK, "metal")
    tint = k.paint if k.s == 2 else WHITE
    m.lathe(x, 0.05, z, [(r * 0.55, 0.12), (r, 0.42), (r, top - 0.55), (r * 0.45, top - 0.15), (r * 0.28, top - 0.05)], "metal", tint, 16, 4)
    for y in (0.6, top - 0.75):
        k.ring(m, x, y, z, r * 1.03, 0.12)
    m.round(x, top - 0.01, z, r * 0.24, 0.02, r * 0.24, "plaster", 10, BLACK, skip=())
    m.box(x, 0.45, z + r * 0.98, r * 0.6, 0.45, 0.08, "metal", DARK, skip=())


def charcoal_kiln(m, k):
    k.ground(m, 5.0, 4.6, (0.42, 0.36, 0.31))
    if k.s == 0:
        old.dome(m, -0.95, -0.75, 1.15, 1.75, mul(EARTHS[k.r], 0.62))
    elif k.s == 1:                                           # gemauerter Kuppelofen
        cell, tint = {"mediterranean": ("ashlar", regions.SAND), "central_asia": ("brick", kits.BRICK), "east_asia": ("ashlar", k.stone), "north_america": ("rubble", k.stone)}.get(k.r, ("brick", 0.9))
        m.lathe(-0.95, 0.05, -0.75, [(1.12, 0), (1.12, 0.62), (0.95, 1.15), (0.55, 1.58), (0.2, 1.75)], cell, tint, 16, 6)
        k.ring(m, -0.95, 0.6, -0.75, 1.14, 0.12)
        m.round(-0.95, 1.79, -0.75, 0.19, 0.02, 0.19, "plaster", 10, BLACK, skip=())
        m.box(-0.95, 0.05, 0.3, 0.8, 0.85, 0.22, cell, mul(tint, 0.9))
        m.box(-0.95, 0.05, 0.42, 0.5, 0.65, 0.02, "plaster", BLACK, skip=())
    else:
        retort(m, k, -0.95, -0.75, 1.0, 1.82)
    if k.s < 2:
        for i in range(18):
            a = i * tau / 18
            m.beam((1.35 + 0.62 * cos(a), 0.05, 0.15 + 0.62 * sin(a)), (1.35 + 0.2 * cos(a), 1.05, 0.15 + 0.2 * sin(a)), 0.13, old.LOG)
    else:
        retort(m, k, 1.35, 0.15, 0.62, 1.4)
        m.beam((0.05, 0.75, -0.6), (0.8, 0.75, 0.0), 0.12, 0.6, "metal")
    k.canopy(m, 1.35, -1.6, 1.7, 0.9, 1.0)
    old.trunks(m, 1.3, -1.6, 3, 1.4, 0.12)
    old.trunks(m, -1.6, 1.55, 2, 1.1, 0.11)
    old.lumps(m, 0.2, 0.05, 1.45, old.ORES["coal"], 16, 0.55, 0.16)
    m.box(1.55, 0.05, 1.6, 0.9, 0.5, 0.6, "planks" if k.s < 2 else "metal", 0.85)
    old.lumps(m, 1.55, 0.42, 1.6, old.ORES["coal"], 8, 0.3, 0.12)
    m.flag(-2.2, 0.05, 1.9, 1.8, 0.42, 0.3)


def smelter(m, k):
    k.ground(m, 6.0, 5.2, (0.5, 0.44, 0.39))
    k.hall(m, -0.75, -1.1, 3.3, 1.45, 1.9, gate=True)
    cell, tint = [("rubble", k.stone), ("ashlar", k.stone), ("brick", 0.9), ("panel", 0.9)][k.s]
    m.box(-0.6, 0.05, 0.12, 1.5, 1.35, 0.55, cell, tint, taper=0.08)
    k.strip(m, -0.6, 1.4, 0.1, 1.46, 0.12, 0.52)
    m.box(-0.6, 0.12, 0.405, 0.72, 0.62, 0.02, "plaster", EMBER, skip=())
    k.chimney(m, 1.75, -1.35, 1.0, 3.6)
    metal = (0.85, 0.88, 0.95)
    for i in range(4):
        m.box(-1.95 + i * 0.32, 0.05, 1.55, 0.2, 0.12, 0.85, "metal", metal, skip=())
        m.box(-1.95 + i * 0.32, 0.17, 1.55, 0.18, 0.1, 0.75, "metal", mul(metal, 0.88), skip=())
    old.lumps(m, 1.35, 0.05, 0.55, old.ORES["iron"], 12, 0.45, 0.16)
    old.lumps(m, 2.2, 0.05, 1.35, old.ORES["coal"], 12, 0.42, 0.15)
    if k.s < 2:
        m.box(0.45, 0.05, 1.5, 0.34, 0.34, 0.34, "beam", 0.8)
        m.box(0.45, 0.39, 1.5, 0.5, 0.16, 0.2, "metal", 0.55, skip=())
    else:                                                    # Giesspfanne im Bock
        k.machine(m, 0.45, 1.5, 0.5, 0.5, 0.4)
        k.post(m, (2.6, 0.05, -0.3), (2.6, 2.3, -0.3), 0.18)
        k.post(m, (2.6, 2.25, -0.3), (1.35, 2.25, 0.5), 0.14)
        m.beam((1.35, 2.25, 0.5), (1.35, 1.3, 0.5), 0.04, 0.4, "metal")
    m.flag(-2.65, 0.05, 2.1, 2.0, 0.45, 0.32)


def warehouse(m, k):
    k.ground(m, 7.0, 5.8)
    k.hall(m, 0, -1.25, 4.9, 1.55, 2.4, gate=True)
    for s in (-1, 1):                                        # Laderampen mit Vordach
        k.canopy(m, s * 1.95, 0.45, 1.5, 0.8, 1.05)
        m.box(s * 1.95, 0.05, 0.4, 1.5, 0.22, 0.75, ("planks", "ashlar", "concrete", "panel")[k.s], 0.95)
        k.goods(m, s * 1.6, 0.4, 0.9)
        k.goods(m, s * 2.25, 0.45, 0.75)
    for x, z, s in ((-2.6, 1.55, 1.3), (-1.95, 1.75, 1.0), (-2.55, 2.2, 0.9), (2.75, 1.4, 1.1)):
        k.goods(m, x, z, s)
    if k.s < 2:
        for x, z in ((2.1, 1.5), (2.45, 1.9), (2.0, 2.0)):
            m.barrel(x, z, 0.2, 0.5, 0.05)
        kits.sacks(m, -1.2, 1.9)
    else:
        for i, tint in enumerate((k.paint, (0.3, 0.42, 0.6), (0.6, 0.62, 0.64))):
            m.box(1.75 + 0.05 * i, 0.05 + 0.42 * (i // 2), 1.45 + 0.55 * (i % 2), 1.1, 0.4, 0.46, "metal", tint, skip=())
        k.lamp(m, -3.1, 0.6)
    m.flag(3.1, 0.05, 2.4, 2.1, 0.45, 0.32)


def armory(m, k):
    k.ground(m, 5.6, 5.0, (0.5, 0.45, 0.4))
    k.hall(m, -0.8, -1.35, 2.9, 1.3, 1.5)
    cell, tint = [("rubble", k.stone), ("ashlar", k.stone), ("brick", 0.9), ("panel", 0.9)][k.s]
    m.box(1.6, 0.05, -1.3, 1.1, 0.75, 1.1, cell, tint)
    m.box(1.6, 0.8, -1.3, 0.8, 0.05, 0.8, "plaster", EMBER, skip=())
    for a in (-1, 1):
        for b in (-1, 1):
            m.beam((1.6 + a * 0.48, 0.8, -1.3 + b * 0.48), (1.6 + a * 0.28, 1.72, -1.3 + b * 0.28), 0.09, 0.7, "metal")
    k.chimney(m, 1.6, -1.3, 0.75, 3.15, 1.65)
    if k.s < 2:
        m.box(0.6, 0.05, 0.9, 0.34, 0.36, 0.34, "beam", 0.8)
        m.box(0.6, 0.41, 0.9, 0.55, 0.17, 0.2, "metal", 0.55, skip=())
        for x in (-2.15, -0.75):
            m.beam((x, 0.05, 1.35), (x, 1.15, 1.35), 0.09, k.wood)
        for y in (0.45, 1.05):
            m.beam((-2.25, y, 1.35), (-0.65, y, 1.35), 0.07, k.wood)
        for i in range(5):
            x = -2.0 + i * 0.27
            m.beam((x, 0.08, 1.55), (x, 1.75, 1.28), 0.045, 1.2)
            m.beam((x, 1.75, 1.28), (x, 1.98, 1.24), 0.09, 1.1, "metal")
        for i in range(3):
            m.place(1.15 + i * 0.5, 0.0, 1.75, 0)
            kits.disc(m, 0, 0.36, 0, 0.3, 0.06, "metal", 0.95 - 0.12 * i, 14)
            kits.disc(m, 0, 0.36, 0.05, 0.1, 0.06, "planks", 0.8, 10)
            m.place()
    else:                                                    # Presse, Granaten, Gewehre im Gestell
        m.box(0.6, 0.05, 0.9, 0.5, 0.36, 0.4, "metal", k.paint if k.s == 2 else WHITE, skip=())
        for a in (-1, 1):
            m.beam((0.6 + a * 0.3, 0.05, 0.75), (0.6 + a * 0.3, 1.15, 0.75), 0.09, STEEL, "metal")
        m.box(0.6, 1.1, 0.78, 0.75, 0.2, 0.3, "metal", STEEL, skip=())
        m.box(-1.45, 0.05, 1.35, 1.6, 0.12, 0.5, "metal", STEEL, skip=())
        for i in range(6):
            x = -2.05 + i * 0.24
            m.round(x, 0.17, 1.35, 0.085, 0.42, 0.085, "metal", 9, (0.75, 0.62, 0.3) if k.s == 2 else WHITE)
            m.lathe(x, 0.59, 1.35, [(0.085, 0), (0.05, 0.16), (0, 0.24)], "metal", (0.5, 0.52, 0.5) if k.s == 2 else k.glow, 9, 1)
        for x in (1.2, 1.95):
            k.goods(m, x, 1.8, 1.15)
    old.lumps(m, 2.2, 0.05, 0.1, old.ORES["coal"], 12, 0.36, 0.14)
    m.flag(-2.45, 0.05, 2.0, 1.9, 0.42, 0.3)


def brickworks(m, k):
    k.ground(m, 5.8, 5.2, (0.66, 0.5, 0.38) if k.s < 2 else None)
    cell, tint = {"europe": ("rubble", (0.85, 0.66, 0.52)), "mediterranean": ("plaster", regions.SAND), "central_asia": ("plaster", regions.CLAY), "east_asia": ("ashlar", k.stone)}.get(k.r, ("rubble", k.stone)) if k.s == 0 \
        else [None, ("brick", kits.BRICK if k.r == "central_asia" else 0.95), ("brick", 0.85), ("panel", 0.92)][k.s]
    arc = [(-0.9 - 1.25 * cos(pi * i / 7), 0.05 + 1.35 * sin(pi * i / 7)) for i in range(8)]
    for i, ((a, b), (c, d)) in enumerate(zip(arc, arc[1:])):
        m.face([(a, b, -2.1), (c, d, -2.1), (c, d, 0.0), (a, b, 0.0)], cell, tint, outward=((a + c) / 2 + 0.9, (b + d) / 2, 0))
    for z, out in ((0.0, 1), (-2.1, -1)):
        m.face([(a, b, z) for a, b in arc], cell, mul(tint, 0.85), outward=(0, 0, out))
    for z in (-1.9, -0.2):                                   # Gurte
        for (a, b), (c, d) in zip(arc, arc[1:]):
            m.beam((a, b, z), (c, d, z), 0.1, {0: k.stone, 1: 0.8}.get(k.s, k.paint) if k.s < 3 else k.glow, "plaster" if k.s == 3 else "ashlar" if k.s < 2 else "metal")
    m.box(-0.9, 0.05, 0.02, 0.95, 0.85, 0.02, "ashlar" if k.s < 3 else "panel", k.stone if k.s < 3 else 0.8, skip=())
    m.box(-0.9, 0.05, 0.03, 0.72, 0.7, 0.03, "plaster", EMBER, skip=())
    k.chimney(m, -0.9, -1.5, 0.7, 2.7, 1.2)
    m.lathe(1.55, 0.02, -1.35, [(1.05, 0.0), (0.95, 0.16), (0.8, 0.05)], "plaster", (0.62, 0.36, 0.22), 14, 3)
    m.lathe(1.55, 0.085, -1.35, [(0.82, 0.0), (0.0, 0.01)], "plaster", (0.42, 0.24, 0.15), 14, 1)
    old.lumps(m, 2.3, 0.05, -0.2, (0.62, 0.36, 0.22), 10, 0.36, 0.15)
    k.canopy(m, -1.95, 1.4, 1.5, 1.05, 1.15)                # Trockenschuppen
    for x, z, high in ((-2.35, 1.35, 4), (-1.52, 1.4, 3), (1.7, 1.5, 5)):
        for row in range(high):
            for i in range(3):
                m.box(x + (i - 1) * 0.27, 0.05 + row * 0.13, z, 0.25, 0.12, 0.75, "plaster", mul((0.78, 0.36, 0.24), 0.88 + 0.08 * ((i + row) % 3)), skip=())
    if k.s < 2:
        m.box(0.4, 0.05, 1.1, 0.95, 0.42, 0.55, "planks", 0.9)
    else:
        k.machine(m, 0.4, 1.1, 0.95, 0.42, 0.55)
    for i in range(3):
        m.box(0.12 + i * 0.28, 0.47, 1.1, 0.24, 0.1, 0.42, "plaster", (0.62, 0.36, 0.22), skip=())
    m.flag(2.5, 0.05, 2.1, 1.9, 0.42, 0.3)


def bakery(m, k):
    k.ground(m, 5.4, 4.8)
    k.hall(m, -0.95, -1.05, 2.6, 1.3, 1.75)
    cell, tint = [("rubble", (0.86, 0.76, 0.66)), ("ashlar", k.stone), ("brick", 0.9), ("panel", 0.95)][k.s]
    if k.s < 2 and k.r == "central_asia":
        cell, tint = "plaster", regions.CLAY
    elif k.s < 2 and k.r == "mediterranean":
        cell, tint = "plaster", regions.CREAM
    m.lathe(1.5, 0.05, -0.75, [(0.95, 0), (0.95, 0.45), (0.85, 0.85), (0.5, 1.2), (0, 1.32)], cell, tint, 16, 5)
    k.ring(m, 1.5, 0.48, -0.75, 0.965, 0.1)
    m.box(1.5, 0.05, 0.12, 0.95, 0.35, 0.4, cell, mul(tint, 0.94))
    m.box(1.5, 0.4, 0.19, 0.6, 0.45, 0.03, "plaster", EMBER, skip=())
    k.strip(m, 1.5, 0.86, 0.14, 0.85, 0.13, 0.2)
    k.chimney(m, 1.5, -1.25, 0.5, 2.7, 0.9)
    m.box(-0.55, 0.05, 1.45, 1.5, 0.5, 0.6, ("planks", "planks", "metal", "panel")[k.s], 0.95)
    for i in range(8):
        old.loaf(m, -1.12 + (i % 4) * 0.38, 0.55, 1.32 + (i // 4) * 0.27, 1.05)
    if k.s:
        m.awning(-0.55, 1.45, 1.1, 1.6, 0.75)
        for a in (-1, 1):
            k.post(m, (-0.55 + a * 0.78, 0.05, 1.1), (-0.55 + a * 0.78, 1.45, 1.1), 0.06)
    for x, z, y in ((-2.1, 1.0, 0.05), (-1.8, 1.05, 0.05), (-2.0, 1.3, 0.05), (-1.95, 1.12, 0.32)):
        kits.sack(m, x, z, y, 1.25)
    if k.s < 2:
        old.trunks(m, 1.85, 1.5, 3, 1.0, 0.09)
    else:
        k.goods(m, 1.6, 1.6, 1.1)
        k.goods(m, 2.2, 1.5, 0.9)
    m.flag(-2.45, 0.05, 1.95, 1.9, 0.42, 0.3)


def oil_pump(m, k):
    k.ground(m, 5.0, 5.0)
    tint = k.paint if k.s < 3 else WHITE
    m.box(0.2, 0.05, -0.4, 3.0, 0.14, 0.9, "metal", 0.6)
    for s in (-1, 1):
        for x in (-0.45, 0.45):
            m.beam((x, 0.15, -0.4 + s * 0.42), (0.0, 2.0, -0.4 + s * 0.1), 0.12, tint, "metal")
    k.machine(m, 1.35, -0.4, 0.6, 0.6, 0.62, 0.19)
    m.box(-1.25, 0.05, -0.4, 0.3, 0.5, 0.3, "metal", 0.5)
    m.beam((-1.25, 0.2, -0.4), (-1.25, 0.2, 1.3), 0.12, 0.7, "metal")
    m.beam((-1.25, 0.2, 1.3), (0.2, 0.2, 1.3), 0.12, 0.7, "metal")
    k.tank(m, 1.0, 1.35, 0.72, 1.15, True)
    k.hall(m, 1.45, -1.8, 1.15, 0.85, 0.85, stripe=False)
    for x, z in ((-1.9, -1.7), (-1.5, -1.8), (-1.75, -1.35)):
        m.round(x, 0.05, z, 0.16, 0.46, 0.16, "metal", 12, k.paint, top="metal")
    k.lamp(m, 2.1, 0.4)
    m.flag(-2.1, 0.05, 2.0, 1.9, 0.42, 0.3)


def refinery(m, k):
    k.ground(m, 7.4, 6.6)
    k.hall(m, -1.9, -1.9, 2.5, 1.35, 1.6)
    tint = (0.8, 0.84, 0.88) if k.s < 3 else WHITE
    for x, h, r in ((0.35, 3.9, 0.4), (1.35, 3.1, 0.34)):
        m.round(x, 0.05, -1.7, r, h, r, "metal", 14, tint, top="metal")
        for q in range(1, 4):
            k.ring(m, x, h * q / 4, -1.7, r + 0.08, 0.09)
        if k.r in ("central_asia", "mediterranean"):
            m.dome(x, 0.05 + h, -1.7, r * 0.98, r * (1.3 if k.r == "central_asia" else 0.7), "glaze" if k.r == "central_asia" else "metal", modern.TURQUOISE if k.r == "central_asia" else tint, 12, 2, k.r == "central_asia")
        elif k.r == "east_asia":
            m.swept_roof(x, 0.05 + h, -1.7, r * 1.6, r * 1.6, 0.4, "metal", (0.5, 0.56, 0.6), 0.16, 0.0, 0.1, 2, 3, edge=regions.RED)
    if k.r in ("europe", "north_america"):                   # Laufsteg zwischen den Tuermen
        m.box(0.85, 2.6, -1.35, 1.7, 0.06, 0.35, "metal", 0.6, skip=())
        for x in (0.05, 0.85, 1.65):
            m.beam((x, 2.66, -1.2), (x, 2.95, -1.2), 0.04, k.paint, "metal")
        m.beam((0.05, 2.95, -1.2), (1.65, 2.95, -1.2), 0.04, k.paint, "metal")
    m.beam((2.9, 0.05, -2.4), (2.9, 4.2, -2.4), 0.16, 0.6 if k.s < 3 else WHITE, "metal")
    for a in (-1, 1):
        k.post(m, (2.9 + a * 0.42, 0.05, -2.4), (2.9, 2.6, -2.4), 0.08)
    m.round(2.9, 4.2, -2.4, 0.16, 0.2, 0.2, "metal", 10, 0.5)
    k.tank(m, 2.35, 0.3, 0.95, 1.35, True)
    k.tank(m, 2.35, 2.2, 0.7, 1.0)
    pipe = k.paint if k.s < 3 else k.glow
    for y in (0.75, 1.0):
        m.beam((0.35, y, -1.25), (0.35, y, 0.3), 0.11, pipe, "metal")
        m.beam((0.35, y, 0.3), (1.6, y, 0.3), 0.11, pipe, "metal")
    m.beam((0.35, 0.05, 0.3), (0.35, 1.05, 0.3), 0.1, 0.6, "metal")
    for i in range(7):
        m.round(-2.6 + (i % 4) * 0.42, 0.05, 1.55 + (i // 4) * 0.45, 0.17, 0.48, 0.17, "metal", 12, k.paint if i % 3 else 0.7, top="metal")
    k.lamp(m, -0.6, 2.9)
    m.flag(-3.3, 0.05, 2.8, 2.0, 0.45, 0.32)


def oil_rig(m, k):
    """Wasserlinie auf y = 0."""
    leg = k.paint if k.s < 3 else WHITE
    for x in (-2.6, 2.6):
        for z in (-2.6, 2.6):
            m.round(x, -2.6, z, 0.34, 4.6, 0.34, "metal", 12, leg)
            m.round(x, -0.2, z, 0.42, 0.45, 0.42, "metal", 12, (0.75, 0.2, 0.12) if k.r != "east_asia" else (0.9, 0.88, 0.82), skip=())
            k.ring(m, x, 1.3, z, 0.37, 0.16)
    for a, b in (((-2.6, -2.6), (2.6, -2.6)), ((-2.6, 2.6), (2.6, 2.6)), ((-2.6, -2.6), (-2.6, 2.6)), ((2.6, -2.6), (2.6, 2.6))):
        m.beam((a[0], 0.1, a[1]), (b[0], 1.7, b[1]), 0.12, leg, "metal")
        m.beam((a[0], 1.7, a[1]), (b[0], 0.1, b[1]), 0.12, leg, "metal")
    m.box(0, 1.9, 0, 6.6, 0.4, 6.6, "metal" if k.s < 3 else "panel", (0.55, 0.57, 0.6) if k.s < 3 else 0.9, skip=())
    m.box(0, 2.02, 0, 6.68, 0.16, 6.68, "cloth", player=True, skip=("top", "bottom"))
    top = 2.3
    tint = {"europe": (0.85, 0.25, 0.15), "north_america": (0.95, 0.7, 0.2)}.get(k.r, k.paint) if k.s < 3 else WHITE
    for a in (-1, 1):
        for b in (-1, 1):
            m.beam((-1.0 + a * 0.95, top, -0.9 + b * 0.95), (-1.0 + a * 0.22, top + 4.4, -0.9 + b * 0.22), 0.13, tint, "metal")
        for q in range(4):
            w0, w1 = 0.95 - 0.18 * q, 0.95 - 0.18 * (q + 1)
            y0, y1 = top + 1.1 * q, top + 1.1 * (q + 1)
            m.beam((-1.0 - w0, y0, -0.9 + a * w0), (-1.0 + w1, y1, -0.9 + a * w1), 0.06, 0.9, "metal")
            m.beam((-1.0 + a * w0, y0, -0.9 - w0), (-1.0 + a * w1, y1, -0.9 + w1), 0.06, 0.9, "metal")
    m.box(-1.0, top + 4.4, -0.9, 0.7, 0.16, 0.7, "metal", 0.6 if k.s < 3 else WHITE, skip=())
    if k.s == 3:
        k.ring(m, -1.0, top + 4.56, -0.9, 0.3, 0.3)
    k.hall(m, 1.75, -1.75, 2.0, 1.1, 1.5, y=top)
    m.round(1.9, top, 1.75, 1.15, 0.12, 1.15, "metal", 18, (0.35, 0.4, 0.38), top="metal")
    m.box(1.9, top + 0.125, 1.75, 0.16, 0.01, 1.0, "plaster", (0.95, 0.9, 0.3) if k.s < 3 else k.glow, skip=())
    for z in (1.15, 2.3):
        m.round(-2.2, top, z, 0.5, 1.0, 0.5, "metal", 14, (0.85, 0.87, 0.9), top="metal")
        k.ring(m, -2.2, top + 0.6, z, 0.52, 0.14)
    m.beam((-0.6, top, 2.6), (-0.6, top + 1.7, 2.6), 0.2, leg, "metal")
    m.beam((-0.6, top + 1.7, 2.6), (0.3, top + 2.3, 3.2), 0.12, leg, "metal")
    m.flag(3.1, top, 3.1, 1.5, 0.45, 0.32)


def concrete_plant(m, k):
    k.ground(m, 7.2, 6.4)
    frame = k.paint if k.s < 3 else WHITE
    for x in (-2.7, -1.5):
        for a, b in ((-1, -1), (-1, 1), (1, -1), (1, 1)):
            m.beam((x + a * 0.36, 0.05, -2.2 + b * 0.36), (x + a * 0.36, 1.1, -2.2 + b * 0.36), 0.09, 0.6, "metal")
        m.lathe(x, 0.75, -2.2, [(0.12, 0), (0.54, 0.45), (0.54, 2.6), (0.3, 2.85), (0, 2.9)], "metal", (0.9, 0.92, 0.94), 16, 4)
        m.round(x, 2.6, -2.2, 0.555, 0.3, 0.555, "cloth", 16, 1.0, player=True)
        k.ring(m, x, 1.6, -2.2, 0.56, 0.16)
        if k.r in ("central_asia", "mediterranean"):
            m.dome(x, 3.35, -2.2, 0.5, 0.65 if k.r == "central_asia" else 0.34, "glaze" if k.r == "central_asia" else "metal", modern.TURQUOISE if k.r == "central_asia" else (0.97, 0.9, 0.76), 14, 2, k.r == "central_asia")
    for a, b in ((-1, -1), (-1, 1), (1, -1), (1, 1)):
        m.beam((0.45 + a * 0.75, 0.05, -1.5 + b * 0.7), (0.45 + a * 0.75, 1.75, -1.5 + b * 0.7), 0.14, frame, "metal")
    m.box(0.45, 1.7, -1.5, 1.75, 0.12, 1.65, "metal", 0.6, skip=())
    m.box(0.45, 2.75, -1.5, 1.5, 0.75, 1.4, "metal" if k.s < 3 else "panel", (0.8, 0.83, 0.86) if k.s < 3 else 0.95, taper=-0.1, skip=())
    k.cover(m, 0.45, 3.5, -1.5, 1.6, 1.5, 0.5)
    for a in (-1, 1):
        m.beam((0.45 + a * 0.75, 1.8, -2.15), (0.45 + a * 0.75, 2.8, -2.15), 0.1, frame, "metal")
    m.beam((3.0, 0.45, -1.5), (1.15, 3.2, -1.5), 0.3, DARK if k.s < 3 else (0.8, 0.84, 0.88), "metal")
    m.beam((2.3, 0.05, -1.5), (2.3, 1.45, -1.5), 0.1, frame, "metal")
    wall = "concrete" if k.s < 3 else "panel"
    for x, tint in ((2.55, (0.62, 0.6, 0.56)), (1.35, (0.86, 0.76, 0.55))):
        m.box(x, 0.05, 0.55, 1.15, 0.5, 0.1, wall, 1.0)
        for s in (-1, 1):
            m.box(x + s * 0.57, 0.05, 1.0, 0.08, 0.5, 0.9, wall, 1.0)
        old.lumps(m, x, 0.05, 1.0, tint, 14, 0.42, 0.15)
    for i in range(4):
        m.box(-2.1, 0.05 + i * 0.2, 1.5, 1.7, 0.15, 0.95, "concrete", 0.95 + 0.06 * (i % 2), skip=())
    for i in range(3):
        old.drum(m, -0.45, 0.38, 1.15 + i * 0.62, 0.33, 0.6, "concrete", 1.0)
        old.drum(m, -0.45, 0.38, 1.15 + i * 0.62, 0.23, 0.61, "plaster", 0.25)
    k.hall(m, -2.7, -0.55, 1.35, 0.95, 1.0, stripe=False)
    k.lamp(m, -3.2, 2.6)
    m.flag(3.2, 0.05, 2.8, 2.0, 0.45, 0.32)


def electronics_plant(m, k):
    k.ground(m, 6.8, 5.8)
    if k.s == 2:
        k.style.body(m, -0.6, -1.0, 4.6, 1.5, 2.6, 1, 1.85, glass=True, size=0.8)
        k.style.roof(m, -0.6, 1.55, -1.0, 4.6, 2.6, True)
        m.box(-0.6, 1.25, -1.0, 4.66, 0.18, 2.66, "cloth", player=True, skip=("top", "bottom"))
    else:
        k.style.body(m, -0.6, -1.0, 4.6, 1.3, 2.6, 1, 1.85, glass=True, size=0.8)
        q = modern.tier(k.style, m, -1.1, 1.35, -1.0, 1.0, 0.8)
        modern.crown(k.style, m, -1.1, q, -1.0, 1.0)
        m.box(-0.6, 1.1, -1.0, 4.66, 0.14, 2.66, "cloth", player=True, skip=("top", "bottom"))
        m.box(-0.6, 1.33, -1.0, 4.7, 0.05, 2.7, "plaster", k.glow)
        m.box(-0.6, 1.36, -1.0, 4.62, 0.05, 2.62, "panel", 0.85, skip=())
    m.beam((1.45, 1.5, -0.3), (1.45, 2.9, -0.3), 0.06, 0.7, "metal")
    m.lathe(1.45, 2.55, -0.3, [(0.05, 0), (0.32, 0.12), (0.4, 0.26)], "metal", (0.95, 0.97, 1.0), 14, 2)
    for z in (-1.6, -0.9):
        m.round(2.6, 0.05, z, 0.28, 1.3, 0.28, "metal", 14, (0.85, 0.9, 0.95), top="metal")
        k.ring(m, 2.6, 0.75, z, 0.295, 0.14)
        m.beam((2.6, 0.9, z), (1.75, 0.9, z), 0.08, (0.4, 0.75, 0.85), "metal")
    board = (0.15, 0.62, 0.3)
    for x, z in ((-2.4, 1.6), (-1.7, 1.75), (2.4, 1.4)):
        m.box(x, 0.05, z, 0.55, 0.35, 0.5, "metal", DARK if k.s < 3 else WHITE, skip=())
        for i in range(3):
            m.box(x - 0.16 + i * 0.16, 0.4, z, 0.04, 0.13, 0.4, "plaster", board, skip=())
    m.box(0.0, 0.05, 1.7, 1.5, 0.45, 0.55, "metal", (0.78, 0.82, 0.86))
    for i in range(3):
        m.box(-0.45 + i * 0.45, 0.5, 1.7, 0.32, 0.03, 0.34, "plaster", board, skip=())
        m.box(-0.45 + i * 0.45, 0.53, 1.7, 0.12, 0.03, 0.12, "plaster", DARK, skip=())
    k.tree(m, 3.0, 2.3, 0.6)
    m.flag(-3.0, 0.05, 2.45, 2.0, 0.45, 0.32)


def power_plant(m, k):
    k.ground(m, 8.0, 7.0)
    k.hall(m, -0.95, -1.35, 4.4, 1.9, 2.3, gate=True)
    for x in (2.25, 3.2):
        k.chimney(m, x, -1.9, 0.95, 4.6)
        m.beam((x, 1.1, -1.9), (1.2, 1.1, -1.4), 0.3, 0.6, "metal")
    k.tank(m, 2.65, 0.75, 0.95, 1.25)
    m.beam((2.65, 0.3, -0.2), (1.25, 0.3, -0.4), 0.12, YELLOW, "metal")
    for x in (-2.9, -1.9, -0.9):
        old.transformer(m, x, 1.45)
    for x in (-3.3, -0.4):
        k.post(m, (x, 0.05, 2.5), (x, 2.5, 2.5), 0.15)
        k.post(m, (x, 2.2, 2.05), (x, 2.2, 2.95), 0.11)
    for z in (2.1, 2.9):
        m.beam((-3.3, 2.26, z), (-0.4, 2.26, z), 0.03, 0.3, "metal")
    k.lamp(m, 1.2, 2.6)
    m.flag(3.6, 0.05, 2.9, 2.1, 0.45, 0.32)


def solar_park(m, k):
    m.box(0, 0, 0, 8.0, 0.07, 7.0, "grass" if k.r in ("europe", "north_america", "east_asia") else "plaster", 0.8 if k.r in ("europe", "north_america", "east_asia") else EARTHS[k.r], taper=0.06)
    for z in (-2.2, -0.45, 1.3):
        old.panel_row(m, -1.2, z, 4.8)
        for a in (-1, 1):
            k.strip(m, -1.2 + a * 2.5, 0.05, z, 0.14, 0.6, 0.5)
    m.lathe(2.6, 0.05, -1.4, [(0.32, 0), (0.24, 1.2), (0.13, 5.6)], "plaster", (0.95, 0.96, 0.97), 14, 6)
    m.round(2.6, 0.05, -1.4, 0.55, 0.16, 0.55, "concrete", 16)
    for y in (0.7, 1.3):
        m.round(2.6, y, -1.4, 0.3, 0.12, 0.29, "mosaic" if k.r == "central_asia" else "plaster", 16, 1.0 if k.r == "central_asia" else k.paint, skip=())
    m.box(2.6, 5.55, -1.4, 0.34, 0.36, 0.95, "plaster", (0.95, 0.96, 0.97), skip=())
    m.box(2.6, 5.62, -1.4, 0.36, 0.1, 0.8, "cloth", player=True, skip=())
    k.hall(m, 2.6, 1.5, 1.4, 0.95, 1.0, stripe=False)
    old.transformer(m, 1.75, 2.6)
    k.tree(m, -3.5, 2.9, 0.6)
    k.tree(m, 3.5, 0.2, 0.6)
    m.flag(3.55, 0.05, 2.9, 1.9, 0.42, 0.3)


def charging_pad(m, k):
    shine = k.glow
    m.box(0, 0.0, 0, 5.2, 0.16, 3.2, "concrete", 1.0, taper=0.05)
    k.strip(m, 0, 0.05, 0, 5.12, 0.07, 3.12)
    for x in (-1.25, 1.25):
        m.round(x, 0.16, 0.2, 1.0, 0.02, 1.0, "plaster", 22, shine)
        m.round(x, 0.17, 0.2, 0.9, 0.02, 0.9, "metal", 22, (0.4, 0.43, 0.47), top="metal")
        for a, b in ((0.5, 0.1), (0.1, 0.5)):
            m.box(x, 0.19, 0.2, a, 0.01, b, "plaster", shine, skip=())
        m.beam((x * 0.24, 0.9, -1.15), (x * 0.7, 0.18, -0.85), 0.05, 0.2, "metal")
    m.box(0, 0.16, -1.2, 0.6, 1.2, 0.42, k.style.wall, k.style.tint)
    m.box(0, 0.8, -0.975, 0.36, 0.34, 0.03, "plaster", (0.2, 0.75, 0.85), skip=())
    m.box(0, 0.45, -1.2, 0.63, 0.16, 0.45, "cloth", player=True, skip=("top", "bottom"))
    k.cover(m, 0, 1.36, -1.2, 0.7, 0.5, 0.36)
    for x in (-2.45, 2.45):
        for z in (-1.45, 1.45):
            m.round(x, 0.16, z, 0.07, 0.14, 0.05, "plaster", 8, shine)
    m.flag(2.3, 0.16, -1.2, 1.5, 0.4, 0.28)


def build(wanted):
    name, epoch, region = DESIGNS[wanted]
    load(epoch)
    model = kit.Model()
    model.centered = False                                   # Ursprung behalten, damit Teile und Arbeiter passen
    globals()[name](model, Site(region, epoch))
    points = [v[0] for part in model.parts.values() for v in part]
    folder, _, stem = wanted.rpartition("/")
    kit.write(kit.FOLDER / folder / ("bld_%s.glb" % stem), model, ("../" if folder else "") + "textures/" + ("moderne.png" if epoch >= 8 else "buildings.png"))
    return wanted, [round(f(p[i] for p in points), 2) for i in (0, 2) for f in (min, max)]


if __name__ == "__main__":
    from multiprocessing import get_context
    jobs = [key for key in DESIGNS if not sys.argv[1:] or any(part in key for part in sys.argv[1:])]
    sizes = {}
    for late in (False, True):                               # je Texturtafel eigene Prozesse
        some = [key for key in jobs if (DESIGNS[key][1] >= 8) == late]
        if some:
            with get_context("spawn").Pool(5) as pool:
                sizes.update(pool.map(build, some, 4))
    # Der Massstab im Spiel folgt der Grundflaeche: ragt etwas ueber den Hof, wird der ganze Betrieb kleiner
    for name in STAGES:
        spans = {key: max(b - a, d - c) for key, (a, b, c, d) in sizes.items() if DESIGNS[key][0] == name}
        if spans:
            least = min(spans.values())
            for key, span in spans.items():
                if span > least * 1.02 or max(abs(sizes[key][0] + sizes[key][1]), abs(sizes[key][2] + sizes[key][3])) > 0.45:
                    print("ZU BREIT", key, sizes[key], least)
