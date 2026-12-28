#!/usr/bin/env python3
"""Reiter, Kriegselefanten und Streitwagen aus Teilen von 0 A.D. (CC BY-SA 3.0, Wildfire Games).

Setzt mehrere Figuren (Tier, Decke, Maehne, Wagen, Reiter) zu einem Modell zusammen. Aufruf im Projektordner:
python3 tools/zeroad_reiter.py [horseman ...]   Ausgabe: assets/models/soldier_<Einheit>.gltf
"""
import math, sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import buerger_kleidung as kleidung
import zeroad_buerger as basis
import zeroad_soldaten as fuss
from buerger_kleidung import P, SKIN, cloth, noise
from zeroad_buerger import CONVERTED, IDENT, PROPS, SKINS, mul
from zeroad_soldaten import HAND, HEAD, SHIELD, LEFT, HIT, PERIOD, SKELETAL

HORSE, RIDER, BEAST = "animation/quadraped/horse_", "animation/biped/rider/cavalry/", "animation/quadraped/elephant_asian_"
MAHOUT, TOWER, WAGON, FOOT = ("animation/biped/" + x for x in ("rider/elephantry/driver/", "rider/elephantry/archer/r1_", "chariot/", "infantry/"))
LENGTH = {"walk": (0.62, 8), "action": (PERIOD, 15), "idle": (2.0, 8), "die": (1.9, 16)}      # Sekunden, Posen


class Atlas(fuss.Atlas):
    """Oben der Reiter wie bei den Fusssoldaten, unten Tier und Zubehoer."""
    CELLS = dict(fuss.Atlas.CELLS, animal=(0, 256, 256), blanket=(256, 256, 128), armor=(384, 256, 128),
                 wagon=(256, 384, 128), hair=(384, 384, 64), strap=(448, 384, 64), extra=(384, 448, 64))


class View:
    """Atlas, bei dem der Koerper einer Figur in einem anderen Feld liegt."""

    def __init__(self, atlas, cell):
        self.atlas, self.name, self.glow = atlas, cell, atlas.glow

    def uv(self, cell, uv):
        return self.atlas.uv(self.name if cell == "body" else cell, uv)

    def has_player(self, uvs):
        return self.atlas.has_player(uvs)


# --- Farben ---
def holes(p, _row):
    """Durchsichtige Stellen (Haare, Riemen) ausstanzen."""
    return p[:3] + (255 if p[3] >= 90 else 64,)


def solid(p, _row):
    return p[:3] + (255,)


def owned(p, _row):
    """Durchsichtige Stellen der Vorlage tragen die Spielerfarbe."""
    return p[:3] + (0 if p[3] < 128 else 255,)


def planks(x, y):
    """Turm auf dem Elefanten: Holz mit Maserung, dazu Lederriemen."""
    k = 0.82 + noise(x * 0.25, y * 2, 9) * 0.36
    color = (112, 74, 44) if y % 128 < 12 else (146, 104, 62)
    return tuple(min(255, int(c * k)) for c in color)


# --- Zusammensetzen ---
class Member:
    """Figur mit Bewegungen. on: (Nummer der tragenden Figur, Haltepunkt); clips: {Bewegung: (Datei, Stelle des Treffers)}"""

    def __init__(self, figure, clips, on=None, wheels=False, lift=0.0):
        self.figure, self.on, self.wheels, self.lift = figure, on, wheels, lift
        self.clips = {k: (basis.Clip(path), strike) for k, (path, strike) in clips.items()} if clips else {}

    def world(self, clip, way, carry):
        if self.clips:
            data, strike = self.clips[clip]
            if callable(strike):
                way = strike(way)
            elif clip == "action" and strike:
                way = way / HIT * strike if way < HIT else strike + (way - HIT) / (1 - HIT) * (1 - strike)
            world = data.world(min(len(data.times) - 1, round(way * (len(data.times) - 1))))
        else:
            world = {}
            self.figure.body.complete(world)
            if self.wheels and clip == "walk":          # Raeder drehen sich um die Achse x
                c, s = math.cos(2 * math.pi * way), math.sin(2 * math.pi * way)
                for name in world:
                    if name.startswith("Ch_Wheel"):
                        world[name] = mul(world[name], [1.0, 0, 0, 0, 0, c, -s, 0, 0, s, c, 0, 0, 0, 0, 1.0])
        self.figure.body.complete(world)
        for name in self.figure.body.nodes:
            if name not in world:
                parent, rest = self.figure.body.nodes[name]
                world[name] = mul(world[parent], rest) if parent else rest
        return {k: mul(carry, m) for k, m in world.items()} if carry else world


class Group:
    def __init__(self, members):
        self.members, self.verts, self.tris, self.player, self.glow = members, [], [], [], members[0].figure.glow
        for m in members:
            start = len(self.verts)
            self.verts += m.figure.verts
            self.tris += [[i + start for i in t] for t in m.figure.tris]
            self.player += [[i + start for i in t] for t in m.figure.player]

    def pose(self, clip, way):
        points, normals, worlds = [], [], []
        for m in self.members:
            carry = None
            if m.on:
                carry = worlds[m.on[0]][m.on[1]]
                sizes = [math.sqrt(sum(carry[r + c] ** 2 for r in (0, 4, 8))) for c in range(3)]
                carry = [v / sizes[i % 4] if i < 12 and i % 4 < 3 else v for i, v in enumerate(carry)]     # Reiter nicht mit dem Tier vergroessern
                carry = mul(carry, [1.0, 0, 0, 0, 0, 1.0, 0, 0, 0, 0, 1.0, m.lift, 0, 0, 0, 1.0])
            worlds.append(m.world(clip, way, carry))
            p, n = m.figure.pose(dict(worlds[-1]), clip, way)
            points += p
            normals += n
        return points, normals


# --- Bausteine ---
def horse(atlas, start, on=None, extras=("blanket_short:blanket",), still=False):
    """Pferd mit Maehne, Schweif, Zaumzeug und Zubehoer (Form:Feld)."""
    clips = {"walk": (HORSE + "gallop.dae", None), "action": (HORSE + ("idle_01" if still else "attack_01") + ".dae", None if still else 0.5),
             "idle": (HORSE + "idle_01.dae", None), "die": (HORSE + "death_01.dae", None)}
    result = [Member(basis.Figure(basis.Body("meshes/skeletal/horse.dae"), View(atlas, "animal"), []), clips, on)]
    for entry in ("hair_mane_01:hair", "hair_tail_01:hair", "rein_01:strap") + tuple(extras):
        mesh, cell = entry.split(":")
        result.append(Member(basis.Figure(basis.Body(PROPS + "horse/%s.dae" % mesh), View(atlas, cell), []), clips, on))
    return result


def rider(atlas, spec, clips, on, parts=None, lift=0.0):
    body = basis.Body("meshes/skeletal/new/%s.dae" % spec["body"], spec.get("trousers", False))
    return Member(basis.Figure(body, atlas, spec["parts"] if parts is None else parts), clips, on, lift=lift)


def riding(kind, attack, strike, ready="", death="death_01"):
    """Bewegungen des Reiters: ready ist '' oder '_shield'."""
    return {"walk": (RIDER + "generic/gallop%s_ready.dae" % ready, None), "action": (RIDER + kind + "/" + attack + ".dae", strike),
            "idle": (RIDER + "generic/idle%s_ready_01.dae" % ready, None), "die": (RIDER + "generic/%s.dae" % death, None)}


def elephant(atlas, still):
    clips = {"walk": (BEAST + "walk.dae", None), "action": (BEAST + ("idle_01" if still else "attack_melee_01") + ".dae", None if still else 0.5),
             "idle": (BEAST + "idle_01.dae", None), "die": (BEAST + "death.dae", None)}
    parts = [("blanket", PROPS + "elephant/cushion_01.dae", "prop-turret", None), ("wagon", PROPS + "elephant/howdah_01.dae", "prop-turret", None)]
    return [Member(basis.Figure(basis.Body("meshes/skeletal/elephant_asian_male.dae"), View(atlas, "animal"), parts), clips)]


class Gown:
    """Reitkleid: faellt je Seite von der Huefte ueber Knie und Fuss und folgt den Beinen.

    Verhaelt sich wie ein Member und wie dessen Figur. Masse in Oberschenkellaengen: vorn, aussen, oben."""
    ROWS = [(("thigh", 0.3, -0.22, 0.42), ("thigh", 0.26, 0.14, 0.42), ("thigh", 0.0, 0.26, 0.42), ("thigh", -0.26, 0.14, 0.42), ("thigh", -0.3, -0.22, 0.42)),
            (("leg", -0.1, -0.12, 0.3), ("leg", -0.16, 0.26, 0.24), ("thigh", 0.22, 0.52, -0.05), ("thigh", -0.36, 0.42, -0.05), ("thigh", -0.5, -0.2, 0.0)),
            (("leg", 0.26, -0.05, -0.12), ("leg", 0.14, 0.36, -0.2), ("leg", -0.42, 0.5, -0.3), ("thigh", -0.4, 0.66, -0.75), ("thigh", -0.72, 0.3, -0.5)),
            (("foot", 0.42, 0.06, 0.28), ("foot", 0.26, 0.36, 0.2), ("foot", -0.3, 0.44, 0.14), ("foot", -0.85, 0.4, 0.3), ("foot", -1.15, 0.2, 0.55))]

    def __init__(self, atlas, wearer, on):
        self.wearer, self.on, self.lift, self.figure = wearer, on, 0.0, self
        self.verts, self.tris, self.glow = [], [], False
        for side in range(2):
            for i in range(4):
                for k in range(5):
                    self.verts.append((None, len(self.verts), None, None, atlas.uv("extra", (0.03 + 0.94 * k / 4, 0.97 - 0.94 * i / 3))))
            for i in range(3):
                for k in range(4):
                    a = side * 20 + i * 5 + k
                    self.tris += [[a, a + 1, a + 6], [a, a + 6, a + 5]] if side else [[a, a + 6, a + 1], [a, a + 5, a + 6]]
        self.player = [t for t in self.tris if atlas.has_player([self.verts[i][4] for i in t])]

    def world(self, clip, way, carry):
        return dict(self.wearer.world(clip, way, carry), carry=carry)

    def pose(self, world, _clip, _way):
        spot = lambda name: [world[name][3], world[name][7], world[name][11]]
        long = math.dist(spot("thigh_L"), spot("leg_L"))
        up = [world["carry"][i] for i in (2, 6, 10)]
        points, normals = [], []
        for side, other in (("_L", "_R"), ("_R", "_L")):
            out = basis.unit([a - b for a, b in zip(spot("thigh" + side), spot("thigh" + other))])
            ahead = basis.unit([a - b - c + d for a, b, c, d in zip(spot("leg_L"), spot("thigh_L"), spot("thigh_R"), spot("leg_R"))])
            level = sum(a * b for a, b in zip(ahead, out)) * 1.0
            ahead = basis.unit([a - level * o - sum(x * y for x, y in zip(ahead, up)) * u for a, o, u in zip(ahead, out, up)])
            for row in self.ROWS:
                for joint, x, y, z in row:
                    at = spot(joint + side)
                    p = [at[i] + long * (ahead[i] * x + out[i] * y + up[i] * z) for i in range(3)]
                    n = basis.unit([out[i] * (y + 0.3) + ahead[i] * x + up[i] * 0.25 for i in range(3)])
                    points.append([-p[0], p[2], p[1]])
                    normals.append([-n[0], n[2], n[1]])
        return points, normals


def mounted(atlas, spec):
    group = horse(atlas, 0, extras=spec["horse"][2])
    group.append(rider(atlas, spec, spec["riding"], (0, "prop_rider")))
    if "gown" in spec:
        group.append(Gown(atlas, group[-1], (0, "prop_rider")))
    return group


def war_elephant(atlas, spec):
    group = elephant(atlas, spec.get("still", False))
    driver = {k: (MAHOUT + v + ".dae", None) for k, v in (("walk", "walk_relax"), ("action", "attack_melee"), ("idle", "idle_ready"), ("die", "death"))}
    # Der Kaempfer steht im Turm; beim Sterben sinkt er mit den Bewegungen eines Sitzenden hinein
    crew = {k: (FOOT + v + ".dae", s) for k, v, s in spec["crew"]}
    crew["die"] = (TOWER + "death_archer.dae", None)
    group.append(rider(atlas, spec, driver, (0, "prop-rider"), spec["driver"]))
    group.append(rider(atlas, spec, crew, (0, "prop-turret"), lift=0.75))
    return group


def chariot(atlas, spec):
    wagon = Member(basis.Figure(basis.Body("meshes/structural/pers_chariot_a.dae"), View(atlas, "wagon"), []), None, None, True)
    group = [wagon]
    for place in ("prop_horse2", "prop_horse3"):
        group += horse(atlas, len(group), (0, place), spec["horse"][2], True)
    archer = {k: (FOOT + "archer/" + v + ".dae", s) for k, v, s in (("walk", "idle_ready", None), ("action", "attack_ranged", 0.48), ("idle", "idle_ready", None))}
    archer["die"] = (FOOT + "death_a.dae", None)
    driver = {"walk": (WAGON + "walk.dae", None), "action": (WAGON + "idle.dae", None), "idle": (WAGON + "idle.dae", None), "die": (FOOT + "death_a.dae", None)}
    group.append(rider(atlas, spec, archer, (0, "prop_rider1")))
    group.append(rider(atlas, spec, driver, (0, "prop_driver1"), spec["driver"]))
    return group


HORSES = SKINS / "props/horse"
own = lambda part, where, seen=None: ("own", part, where, seen)
_HELMET = fuss.cap("bronze", "player", low=0.26, high=0.72, flaps=True)


def base(unit):
    """Koerper, Gesicht und Kleidung eines vorhandenen Fusssoldaten."""
    spec = fuss.SOLDIERS[unit]
    return {k: spec[k] for k in ("body", "images", "paint", "paint_over", "trousers") if k in spec}


RIDERS = {
    # 3 Kupferzeit: Speer und runder Schild, Pferd nur mit Decke
    "horseman": dict(base("javelin_thrower"), kind=mounted, horse=("horse_bay_01", "hair_black", ("blanket_short:blanket",)),
                     parts=[fuss.head(), own(_HELMET, HEAD), own(fuss.spear(2.6, 1.8, metal="bronze", end="bronze_dark"), HAND),
                            own(fuss.shield(0.7, 0.7, 0.12, fuss.rayed, sides=14), SHIELD)],
                     riding=riding("spearman", "attack_melee_shield_02", 0.5, "_shield", "death_shield_01")),
    # 4 Bronzezeit
    "war_elephant": dict(base("composite_bow"), kind=war_elephant, elephant=True, size=0.85, crew=(("walk", "spearman/idle_ready_shield", None), ("action", "spearman/attack_melee_01", 0.49), ("idle", "spearman/idle_ready_shield", None)),
                         driver=[fuss.head(), own(fuss.headband(), HEAD), own(fuss.spear(1.3, 0.6), HAND)],
                         parts=[fuss.head(), fuss.helmet("pers_conical_a"), own(fuss.spear(2.6, 1.8, metal="bronze", end="bronze_dark"), HAND),
                                own(fuss.shield(0.7, 0.7, 0.12, fuss.rayed, sides=14), SHIELD)]),
    "chariot_archer": dict(base("composite_bow"), kind=chariot, horse=("horse_dark_chestnut", "hair_black", ("blanket_short:blanket",)),
                           driver=[fuss.head(), own(fuss.headband(), HEAD)],
                           parts=[fuss.head(), fuss.helmet("pers_conical_a"), own(fuss.bow(1.5, 2.6, "leather"), LEFT), own(fuss.arrow(), HAND, fuss.DRAWN)]),
}


# --- Kopfschmuck, Umhaenge und Kleidung der Berittenen und Helden ---
AT = (0, kleidung.HEAD_Y)


def crown(m=None, z=0.33, wide=1.0, color="gold"):
    """Zackenkrone, auch ueber einem Helm."""
    m = m or kleidung.Mesh()
    m.lathe([(0.222 * wide, 0.308 * wide, z), (0.235 * wide, 0.322 * wide, z + 0.1)], color, AT)
    for k in range(8):
        a = 2 * math.pi * k / 8
        x, y = 0.235 * wide * math.sin(a), AT[1] + 0.322 * wide * math.cos(a)
        fuss.tube(m, [(x, y, z + 0.08), (x * 1.06, y + (y - AT[1]) * 0.06, z + 0.23)], [0.05, 0.012], color, 4)
    return m


def laurel():
    """Lorbeerkranz."""
    m = kleidung.Mesh().lathe([(0.212, 0.298, 0.3), (0.218, 0.304, 0.34)], "laurel", AT)
    for k in range(14):
        a = 2 * math.pi * (k + 0.5) / 14
        x, y = 0.22 * math.sin(a), 0.306 * math.cos(a)
        fuss.tube(m, [(x, AT[1] + y, 0.3), (x * 1.2, AT[1] + y * 1.12, 0.42)], [0.045, 0.008], "laurel", 4)
    return m


def bicorne():
    """Zweispitz, quer getragen, mit Kokarde."""
    m, rows = kleidung.Mesh(), []
    for k in range(13):
        x = -0.66 + 0.11 * k
        t = x / 0.68
        deep = math.sqrt(1 - t * t)
        rows.append((x, 0.4 * deep, 0.26 + 0.1 * t * t, 0.4 + 0.42 * (1 - t * t)))
    for a, b in zip(rows, rows[1:]):
        for side in (-1, 1):
            m.quad([(a[0], AT[1] + side * a[1], a[2]), (b[0], AT[1] + side * b[1], b[2]), (b[0], AT[1] + side * 0.05, b[3]), (a[0], AT[1] + side * 0.05, a[3])],
                   [(0, side, 0.35)] * 4, "black")
        m.quad([(a[0], AT[1] - 0.05, a[3]), (b[0], AT[1] - 0.05, b[3]), (b[0], AT[1] + 0.05, b[3]), (a[0], AT[1] + 0.05, a[3])], [(0, 0, 1)] * 4, "gold")
    m.box((0.1, AT[1] - 0.36, 0.44), (0.22, AT[1] - 0.26, 0.58), "player")
    return m


def spiked_helmet():
    """Preussischer Helm mit Spitze."""
    m = fuss.visor(fuss.cap("black", "bronze"), 0.32)
    m.box((-0.09, -0.4, 0.38), (0.09, -0.33, 0.54), "gold")
    return fuss.tube(m, [(0, AT[1], 0.58), (0, AT[1], 0.66), (0, AT[1], 0.9)], [0.07, 0.04, 0.008], "gold", 6)


def crested_cap(color, band, crest, feather=None, **more):
    """Helm mit Raupe oder Rosshaarbusch."""
    m = fuss.cap(color, band, low=0.26, high=0.66, **more)
    m.tris += fuss.crest(crest).tris
    return fuss.plume(m, (-0.23, 0.0, 0.42), feather, 0.42, 0.12, 0.05) if feather else m


def turban_cap():
    """Hohe persische Filzmuetze mit Nackentuch."""
    m = kleidung.Mesh().lathe([(0.215, 0.3, 0.26), (0.23, 0.315, 0.4), (0.19, 0.26, 0.6), (0.0, 0.0, 0.68)], "straw", AT)
    m.lathe([(0.219, 0.305, 0.27), (0.234, 0.32, 0.36)], "player", AT)
    m.quad([(-0.2, 0.22, 0.32), (0.2, 0.22, 0.32), (0.24, 0.34, -0.12), (-0.24, 0.34, -0.12)], [(0, 1, 0)] * 4, "straw")
    return m


def ruff(m=None):
    """Halskrause."""
    m = m or kleidung.Mesh()
    return m.lathe([(0.17, 0.21, -0.2), (0.4, 0.44, -0.2), (0.42, 0.46, -0.14), (0.18, 0.22, -0.08)], lambda ring, turn: "white" if int(turn * 24) % 2 else "string", AT, 24)


def cape(color, trim="gold"):
    """Umhang, faellt von den Schultern nach hinten auf den Pferderuecken."""
    m = kleidung.Mesh()
    line = [(0.36, 0.02, 0.36), (0.42, 0.16, 0.1), (0.47, 0.3, -0.35), (0.54, 0.48, -0.8), (0.6, 0.72, -1.15), (0.61, 0.76, -1.21)]
    for i, (a, b) in enumerate(zip(line, line[1:])):
        for k in range(6):
            u, v = -1 + k / 3, -1 + (k + 1) / 3
            fold = lambda t, row: row[1] - 0.13 * t * t + (0.03 * row[1] if round(t * 3) % 2 else 0)
            m.quad([(a[0] * u, fold(u, a), a[2]), (a[0] * v, fold(v, a), a[2]), (b[0] * v, fold(v, b), b[2]), (b[0] * u, fold(u, b), b[2])],
                   [(0.35 * (u + v), 0.9, 0.2)] * 4, trim if i == 4 else color)
    return m


def cuirass(coat, legs, boots, metal=(172, 176, 184), sash=False, gold=False):
    """Brustpanzer ueber dem Rock: Kuerassiere und spaete Ritter."""
    def paint(x, y):
        kind, a, b = kleidung.region(x, y)
        plate = lambda k: tuple(min(255, int(c * k)) for c in cloth(metal, x, y, 0.35))
        if kind == "leg":
            return cloth(boots, x, y, 0.5) if a > 170 else cloth(legs, x, y)
        if kind == "shoe":
            return cloth(boots, x, y, 0.5)
        if kind == "arm":
            if coat is None:
                return plate(0.55 if a % 62 < 6 else 0.95)
            return cloth((214, 178, 90), x, y, 0.6) if gold and a < 545 else (cloth((214, 214, 214), x, y), P) if a < 800 else cloth(coat, x, y, 0.5)
        if kind == "hand":
            return cloth((236, 234, 226), x, y, 0.4) if coat else plate(0.8)
        if kleidung.neck(a, b):
            return cloth(coat or (150, 154, 162), x, y, 0.4)
        if sash and 690 < b < 770:
            return cloth((214, 214, 214), x, y, 1.2), P
        if b < 736:
            edge = b < 312 or abs(a - 256) < 7 or b > 716
            return (206, 166, 80) if gold and edge else plate(0.5 if edge else 0.62 + 0.55 * (a / 512 if kind == "front" else 0.5))
        return cloth((214, 214, 214), x, y), P
    return paint


def royal(main, trim, breast=False):
    """Langes Kleid einer Koenigin; breast: silberner Brustharnisch darueber."""
    def paint(x, y):
        kind, a, b = kleidung.region_dress(x, y)
        if kind == "skirt":
            if b > 226 or abs(a - 119) < 10:
                return trim
            return (cloth((214, 214, 214), x, y), P) if abs(a - 119) > 62 else cloth(main, x, y)
        if kind == "shoe":
            return cloth((86, 58, 44), x, y, 0.5)
        if kind == "arm":
            return trim if a > 850 or int(b // 32) % 2 and a % 40 < 7 else (cloth((214, 214, 214), x, y), P) if a < 640 else cloth(main, x, y)
        if kind == "hand" or kleidung.neck_dress(a, b):
            return cloth(SKIN, x, y, 0.3)
        if 730 < b < 760 or kind == "front" and a > 500:
            return trim
        if b < 730:
            if breast:
                return tuple(min(255, int(c * (0.62 + 0.5 * (a / 512 if kind == "front" else 0.5)))) for c in cloth((184, 188, 196), x, y, 0.35))
            return cloth((214, 214, 214), x, y), P
        return cloth(main, x, y) if a > 330 else (cloth((214, 214, 214), x, y), P)
    return paint


def gown_cloth(main, trim):
    """Stoff des Reitkleids: Falten, vorn eine helle Bahn, Saum mit Borte; Rest in Spielerfarbe."""
    def paint(x, y):
        k = 0.8 + 0.2 * math.sin(x / 1024 * math.pi * 14)
        shade = lambda c: tuple(min(255, int(v * k)) for v in cloth(c, x, y))
        if min(y, 1024 - y) < 110 and y > 512 or 250 < x < 285:
            return trim
        return shade(main) if x < 250 else (shade((226, 226, 226)), P)
    return paint


def flintlock():
    """Steinschlosspistole."""
    m = kleidung.Mesh().prism([(0.02, 0.17), (-0.06, 0.06), (0.24, -0.2), (0.33, -0.12), (0.12, 0.17)], 0, 0.06, "wood_dark")
    m.box((-0.035, -0.62, 0.07), (0.035, 0.02, 0.14), "wood_dark")
    fuss.tube(m, [(0, 0.04, 0.17), (0, -0.78, 0.17)], [0.05, 0.036], "steel", 6)
    m.box((-0.045, -0.6, 0.06), (0.045, -0.54, 0.2), "bronze")
    m.box((-0.075, -0.16, 0.09), (-0.03, 0.04, 0.17), "steel")
    fuss.tube(m, [(-0.055, 0.0, 0.16), (-0.055, 0.05, 0.26), (-0.055, -0.03, 0.29)], [0.02, 0.02, 0.028], "steel", 4)
    return m


def smooth_face():
    """Gesicht ohne Schnurrbart: die Haarflaeche auf der Oberlippe wird Haut."""
    target = basis.CONVERTED / "celt_a_glatt.png"
    if not target.exists():
        w, h, rows = basis.read_png(basis.CONVERTED / fuss.CELT)
        rows = [[(tuple(rows[y][x][:3]) if rows[y][x][3] >= 250 else (204, 148, 104)) + (255,) if y * 64 >= 36 * h and x * 64 < 13 * w else tuple(rows[y][x]) for x in range(w)] for y in range(h)]
        basis.write_png(target, w, h, rows)
    return target.name


def mail_coat(cloak, trim=(206, 166, 80)):
    """Kettenhemd bis ueber die Schenkel, Waffenrock in Spielerfarbe, Borte."""
    def paint(x, y):
        kind, a, b = kleidung.region(x, y)
        if kind == "leg":
            return fuss.mail(x, y) if a < 200 else cloth(cloak, x, y)
        if kind == "shoe":
            return cloth((74, 50, 34), x, y, 0.5)
        if kind == "arm":
            return fuss.mail(x, y) if a < 800 else cloth((92, 62, 40), x, y, 0.5)
        if kind == "hand":
            return cloth((110, 76, 48), x, y, 0.4)
        if kleidung.neck(a, b) or b > 860:
            return fuss.mail(x, y)
        if 736 < b < 764 or b > 846 or b < 322:
            return trim
        return cloth((214, 214, 214), x, y), P
    return paint


def striped_cloth(main, trim, player=True):
    """Schabracke mit Borte ringsum."""
    def paint(x, y):
        edge = min(x, y, 1024 - x, 1024 - y)
        if 34 < edge < 74:
            return trim
        return (cloth((210, 210, 210), x, y), P) if player and edge <= 34 or player and edge > 74 and main is None else cloth(main or (210, 210, 210), x, y)
    return paint


def metal(color):
    """Panzerteile einfaerben, Loecher bleiben."""
    def paint(p, _row):
        k = sum(p[:3]) / 3 / 120
        return tuple(min(255, int(c * k)) for c in color) + (255 if p[3] >= 90 else 64,)
    return paint


def bow_ride():
    return {"walk": (RIDER + "archer/gallop_ready.dae", None), "action": (RIDER + "archer/attack_ranged_hip.dae", 0.5),
            "idle": (RIDER + "archer/idle_ready.dae", None), "die": (RIDER + "archer/death_01.dae", None)}


def lance_ride():
    """Lange Lanze in beiden Haenden."""
    return {"walk": (RIDER + "spearman/gallop_2h_ready.dae", None), "action": (RIDER + "spearman/attack_melee_2h_01.dae", 0.5),
            "idle": (RIDER + "spearman/idle_relax_2h_01.dae", None), "die": (RIDER + "spearman/death_2h_01.dae", None)}


def gun_ride():
    """Anlegen, zielen, schiessen wie bei den Fusssoldaten; das Spannen der Vorlage entfaellt."""
    shot = next(c[3] for c in fuss.crossbow_moves() if c[0] == "action")
    return dict(riding("generic", "attack_melee_01", 0.5), action=(RIDER + "crossbowman/attack_ranged_back.dae", shot))


def man(coat, hair, parts, moves, horse, mesh="head_beard_small", face=fuss.HELE, body=fuss.WOOL, **more):
    """horse: (Fell, Maehne, Zubehoer). coat: Malfunktion der Kleidung oder {body, images, ...} eines Fusssoldaten."""
    extra = {k: more.pop(k) for k in list(more) if k in ("armor", "metal", "cloth", "height", "size", "gown")}
    clothes = dict(paint=coat, trousers=True) if callable(coat) else {}
    if callable(coat) and body != fuss.WOOL:
        clothes.pop("trousers")
    spec = fuss.soldier(body, hair, parts, [], mesh, face, more.pop("images", None), **clothes, **more)
    if not callable(coat):
        spec.update({k: v for k, v in coat.items() if k != "images"})
        spec["images"] = dict(coat["images"], head=spec["images"]["head"])
    return dict(spec, kind=mounted, horse=horse, riding=moves, **extra)


SWORDS, SHIELDED = lambda: riding("generic", "attack_melee_01", 0.5), lambda: riding("generic", "attack_melee_shield_01", 0.5, "_shield", "death_shield_01")
LANCE = lambda: riding("spearman", "attack_melee_shield_02", 0.5, "_shield", "death_shield_01")
MOUSTACHE, SHAVEN = dict(mesh="dude_head", face=fuss.CELT), dict(mesh="dude_head", face=smooth_face())
SHORT, LONG, CHEST, PLATES = "blanket_short:blanket", "blanket_long:blanket", "peytral_03:armor", "armor_sele:armor"
IRON = dict(armor="peytral_iron_03.png", metal=metal((168, 172, 180)))
BRONZE = dict(armor="peytral_iron_03.png", metal=metal((196, 146, 72)))
SCALE, LINEN_ARMOR = base("composite_bow"), base("short_sword")
kite = lambda color: fuss.shield(0.56, 1.05, 0.12, color, boss="gold")


def cross(ring, turn, x, z):
    return "gold" if abs(x) < 0.09 or abs(z - 0.15) < 0.09 else "player"


def lions(ring, turn, x, z):
    return "gold" if abs((z * 3) % 1 - 0.5) < 0.17 and abs(x) < 0.32 else "player"


RIDERS.update({
    # 4 Bronzezeit
    "bronze_cavalry": man(LINEN_ARMOR, (78, 54, 38), [(crested_cap("bronze", "bronze_dark", "player", flaps=True), HEAD), (fuss.spear(3.0, 1.9, metal="bronze", end="bronze_dark"), HAND),
                          (fuss.shield(0.78, 0.78, 0.18, fuss.rayed), SHIELD)], LANCE(), ("horse_dark_chestnut", "hair_black", (SHORT, CHEST)), body="m_armor_tunic_short", **BRONZE),
    "elephant_archer": dict(base("composite_bow"), kind=war_elephant, elephant=True, still=True, size=0.85,
                            crew=(("walk", "archer/idle_ready", None), ("action", "archer/attack_ranged", 0.48), ("idle", "archer/idle_ready", None)),
                            driver=[fuss.head(), own(fuss.headband(), HEAD), own(fuss.spear(1.3, 0.6), HAND)],
                            parts=[fuss.head(), own(turban_cap(), HEAD), own(fuss.bow(1.5, 2.6, "leather"), LEFT), own(fuss.arrow(), HAND, fuss.DRAWN)]),
    # 5 Eisenzeit
    "cataphract": man(SCALE, (44, 34, 30), [fuss.helmet("pers_conical_a"), (fuss.spear(3.6, 2.4), HAND)], lance_ride(), ("horse_gray", "hair_black", (PLATES,)), body="m_armor_pants_tunic_long",
                      armor="sele_armor.png", metal=metal((186, 190, 198))),
    "persian_cavalry": man(SCALE, (40, 30, 26), [(turban_cap(), HEAD), (fuss.spear(2.8, 1.8), HAND), (fuss.shield(0.6, 0.85, 0.1, fuss.wicker, boss="bronze", sides=14), SHIELD)], LANCE(),
                           ("horse_white", "hair_white", (LONG,)), body="m_armor_pants_tunic_long", cloth=striped_cloth(None, (222, 178, 84))),
    # 6 Mittelalter
    "knight": man(fuss.paint_knight, (90, 62, 42), [(fuss.great_helm(), HEAD), (fuss.spear(3.9, 1.5, thick=0.06), HAND), (kite(cross), SHIELD)], LANCE(),
                  ("horse_black", "hair_black", (LONG, CHEST)), cloth=striped_cloth(None, (222, 190, 104)), **IRON),
    "cavalry_archer": man(fuss.paint_crossbow, (36, 28, 26), [(fuss.fur_cap(), HEAD), (fuss.bow(1.5, 2.6, "leather"), LEFT), (fuss.arrow(), HAND, fuss.DRAWN), (fuss.quiver(), fuss.BACK)], bow_ride(),
                          ("horse_bay_01", "hair_black", (SHORT,)), **MOUSTACHE),
    # 7 Renaissance
    "cuirassier": man(fuss.paint_carabineer, (92, 62, 42), [(fuss.lobster_pot(), HEAD), (fuss.sword(2.1, 0.15, guard=0.2), HAND)], SWORDS(),
                      ("horse_dark_chestnut", "hair_black", (LONG,)), cloth=striped_cloth(None, (196, 158, 104)), **MOUSTACHE),
    # 9 Industriezeitalter
    "dragoon": man(fuss.uniform((226, 200, 120), (238, 234, 224), (40, 34, 32), (238, 234, 224)), (76, 52, 36), [(crested_cap("bronze", "leather", "black", "player"), HEAD), (fuss.gun(1.35), HAND)],
                   gun_ride(), ("horse_bay_01", "hair_black", (LONG,)), cloth=striped_cloth((60, 84, 62), (232, 226, 206)), **MOUSTACHE),
    "imperial_cuirassier": man(cuirass((172, 40, 38), (238, 234, 224), (36, 32, 32), gold=True), (60, 44, 34), [(crested_cap("steel", "black", "crimson", "player"), HEAD), (fuss.sword(2.2, 0.13, guard=0.18), HAND)],
                               SWORDS(), ("horse_black", "hair_black", (LONG,)), cloth=striped_cloth((40, 48, 84), (232, 226, 206)), **MOUSTACHE),
    # Helden, 3 Kupferzeit
    # 4 Bronzezeit
    # 5 Eisenzeit
    # 6 Mittelalter
    # 7 Renaissance
    # 8 Imperiales Zeitalter
    # 9 Industriezeitalter
})


def build(unit):
    spec, name = RIDERS[unit], "soldier_" + unit
    atlas = Atlas(2)
    for cell, (path, paint) in spec["images"].items():
        atlas.put(cell, path, paint)
    if "paint" in spec:
        atlas.draw("body", spec["paint"], 1024)
    elif "paint_over" in spec:
        atlas.paint_over("body", *spec["paint_over"])
    atlas.draw("own", basis.swatches, 1.0)
    atlas.glow = {}
    if "cloth" in spec:
        atlas.draw("blanket", spec["cloth"], 1024)
    else:
        atlas.put("blanket", HORSES / "blanket_cloth.png", owned)
    if "gown" in spec:
        atlas.draw("extra", gown_cloth(*spec["gown"]), 1024)
    if spec.get("elephant"):
        atlas.put("animal", SKELETAL / "animal-elephant-asian-base.png", solid)
        atlas.draw("wagon", planks, 1024)
    else:
        coat, mane, _ = spec["horse"]
        atlas.put("animal", SKELETAL / (coat + ".png"), solid)
        atlas.put("hair", HORSES / (mane + ".png"), holes)
        atlas.put("strap", HORSES / "head_straps.png", holes)
        atlas.put("armor", HORSES / spec.get("armor", "sele_armor.png"), spec.get("metal", holes))
        if spec["kind"] is chariot:
            atlas.put("wagon", SKINS / "structural/pers_chariot_a.png", solid)
    atlas.save(name)
    group = Group(spec["kind"](atlas, spec))
    body = basis.Body("meshes/skeletal/new/%s.dae" % spec["body"], spec.get("trousers", False))
    factor = fuss.body_factor(body, atlas, spec["parts"][0]) * spec.get("size", spec.get("height", 1.0))
    baked = []
    for clip, (length, steps) in LENGTH.items():
        if clip == "walk" and spec.get("elephant"):
            length, steps = 1.3, 13
        baked.append((clip, length, [group.pose(clip, k / steps) for k in range(steps + 1)]))
    print(basis.write_gltf(name, group, baked, name, factor))


if __name__ == "__main__":
    for wanted in sys.argv[1:] or RIDERS:
        build(wanted)
