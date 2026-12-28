"""Selbst gemalte Kleidung und selbst gebaute Huete und Geraete fuer die Buerger ab Epoche 7.

Gehoert zu zeroad_buerger.py. Die Stoffflaechen folgen der Aufteilung des Koerpers m_pants_tunic_long
aus 0 A.D. (Bildmasse 1024 x 1024): Beine oben links, Aermel oben rechts, Rumpf darunter,
Vorderseite bei x = 512, Ruecken bei x = 0 und 1024, Guertel bei y = 750.
"""
import math

P = "player"          # Flaeche in Spielerfarbe
SKIN = (214, 158, 118)
SWATCHES = {
    "player": (200, 200, 200), "straw": (201, 168, 104), "felt": (96, 70, 48), "black": (38, 38, 42),
    "grey": (112, 112, 116), "tweed": (104, 96, 84), "tweed_dark": (74, 68, 60), "yellow": (240, 190, 30),
    "white": (236, 236, 232), "orange": (232, 104, 28), "steel": (170, 174, 180), "steel_dark": (92, 96, 102),
    "wood": (134, 94, 56), "wood_dark": (96, 66, 38), "suit": (206, 212, 220), "suit_dark": (92, 100, 114),
    "visor": (24, 40, 58), "glow": (90, 235, 255), "glow_red": (255, 96, 60), "olive": (92, 98, 62), "rubber": (54, 54, 56),
    "flint": (120, 118, 112), "flint_dark": (78, 78, 76), "bone": (222, 206, 170), "sinew": (176, 140, 92),
    # Soldaten; neue Farben nur hinten anhaengen, die Lage im Bild folgt der Reihenfolge
    "bronze": (186, 138, 66), "bronze_dark": (128, 90, 42), "leather": (112, 74, 44), "yew": (156, 104, 58), "string": (226, 216, 190),
    "khaki": (150, 128, 84), "sand": (196, 170, 122), "field_grey": (104, 110, 100), "camo_dark": (58, 66, 42), "navy": (52, 62, 86),
    "robe": (104, 80, 58), "gold": (214, 176, 80),
    # Berittene und Helden
    "crimson": (150, 34, 40), "purple": (96, 48, 110), "royal": (48, 72, 140), "laurel": (92, 128, 60),
}
GLOWING = {"glow", "glow_red"}
NAMES = list(SWATCHES)


def swatch_uv(name):
    i = NAMES.index(name)
    return ((i % 8 + 0.5) / 8, 1.0 - (i // 8 + 0.5) / 8)


def swatch_at(u, v):
    i = int(v * 8) * 8 + int(u * 8)
    return NAMES[i] if i < len(NAMES) else "grey"


# --- Malen ---
def _hash(x, y):
    n = (x * 374761393 + y * 668265263) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 255) / 255.0


def noise(x, y, size):
    gx, gy = int(x // size), int(y // size)
    fx, fy = x / size - gx, y / size - gy
    a = _hash(gx, gy) * (1 - fx) + _hash(gx + 1, gy) * fx
    b = _hash(gx, gy + 1) * (1 - fx) + _hash(gx + 1, gy + 1) * fx
    return a * (1 - fy) + b * fy


def cloth(color, x, y, strong=1.0):
    folds = (noise(x, y * 0.35, 34) - 0.5) * 0.34 + (noise(x, y, 7) - 0.5) * 0.12
    k = 1.0 + folds * strong
    return tuple(min(255, max(0, int(c * k))) for c in color)


def region(x, y):
    """Koerperteil und Lage: (Name, a, b)"""
    if y < 256:
        if x < 512:
            return ("shoe", x, y) if x > 372 + 12 * math.cos(y / 256 * 2 * math.pi) else ("leg", x, y)
        return ("hand", x, y) if x > 872 else ("arm", x, y)
    side = min(x, 1024 - x)               # 0 = Ruecken, 512 = Bauch
    return ("front" if side > 250 else "back", side, y)


def neck(side, y):
    """Halsausschnitt: vorn etwas tiefer als hinten."""
    return y < 300 - abs(side - 512) * 0.5 if side > 250 else y < 268


def trousers_mark(side, y):
    """Schrittnaht: nur ganz schmal, die Beine trennt die Form selbst."""
    return y > 850 and min(abs(side - 512), side) < 5


def paint_e07(x, y):
    kind, a, b = region(x, y)
    if kind == "leg":
        if a < 150:
            return cloth((92, 74, 58), x, y)
        if a < 164:
            return cloth((60, 46, 36), x, y)
        return cloth((214, 206, 186), x, y, 0.6)          # Struempfe
    if kind == "shoe":
        return (176, 150, 80) if 408 < a < 424 and 96 < b < 160 else cloth((52, 40, 32), x, y, 0.5)
    if kind == "arm":
        return cloth((196, 184, 156), x, y) if 838 < a else cloth((232, 224, 202), x, y)
    if kind == "hand":
        return cloth(SKIN, x, y, 0.4)
    if neck(a, b):
        return cloth(SKIN, x, y, 0.3)
    if b < 800:
        if 724 < b < 756:                                  # Guertel
            return (190, 160, 84) if a > 494 else cloth((66, 46, 30), x, y, 0.5)
        if kind == "front" and a > 512 - max(0, 420 - b) * 0.42:
            return cloth((232, 224, 202), x, y)            # Hemd im Ausschnitt
        if kind == "front" and a > 503:
            return (196, 170, 96) if (b // 14) % 3 == 0 else (60, 44, 32)
        if b > 790:
            return cloth((70, 52, 38), x, y)
        return cloth((214, 214, 214), x, y), P             # Weste
    return cloth((50, 40, 32), x, y) if trousers_mark(a, b) else cloth((92, 74, 58), x, y)


def paint_e09(x, y):
    kind, a, b = region(x, y)
    if kind == "leg":
        return cloth((40, 34, 30), x, y, 0.5) if a > 270 else cloth((78, 78, 84), x, y)
    if kind == "shoe":
        return cloth((40, 34, 30), x, y, 0.5)
    if kind == "arm":
        if a > 705:
            return cloth(SKIN, x, y, 0.4)                  # Aermel hochgekrempelt
        return (cloth((170, 170, 170) if a > 680 else (212, 212, 212), x, y), P)
    if kind == "hand":
        return cloth(SKIN, x, y, 0.4)
    if neck(a, b):
        return cloth(SKIN, x, y, 0.3)
    if b < 745:
        strap = abs(a - 418) < 13 if kind == "front" else abs(a - (20 + max(0, 600 - b) * 0.28)) < 13
        if strap:
            return cloth((84, 56, 36), x, y, 0.4)          # Hosentraeger
        if kind == "front" and a > 506 and b < 480:
            return (90, 90, 90), P
        return cloth((212, 212, 212), x, y), P
    if b < 772:
        return (180, 160, 110) if a > 496 else cloth((56, 40, 28), x, y, 0.4)
    return cloth((44, 44, 48), x, y) if trousers_mark(a, b) else cloth((78, 78, 84), x, y)


DENIM = (62, 88, 128)


def paint_e11(x, y):
    kind, a, b = region(x, y)
    if kind == "leg":
        if a > 330:
            return cloth((104, 72, 44), x, y, 0.5)
        return cloth((84, 110, 150) if 50 < a < 120 and b > 150 else DENIM, x, y)
    if kind == "shoe":
        return cloth((104, 72, 44), x, y, 0.5)
    if kind == "arm":
        return cloth((214, 214, 214), x, y), P
    if kind == "hand":
        return cloth((196, 170, 120), x, y, 0.5)           # Arbeitshandschuhe
    if neck(a, b):
        return cloth(SKIN, x, y, 0.3)
    if b > 700:
        if 700 < b < 712 or trousers_mark(a, b):
            return cloth((40, 58, 88), x, y)
        return cloth(DENIM, x, y)
    if kind == "front" and b > 450 and a > 392:            # Latz mit Tasche
        edge = a < 402 or b < 460
        pocket = a > 450 and 500 < b < 590 and (a < 458 or b < 508 or b > 582)
        return cloth((40, 58, 88) if edge or pocket else DENIM, x, y)
    if abs(a - 410) < 18 or (kind == "back" and a < 60 and b > 420):
        if kind == "front" and 436 < b < 456:
            return (214, 180, 90)
        return cloth(DENIM, x, y)
    return cloth((214, 214, 214), x, y), P


def paint_e13(x, y):
    kind, a, b = region(x, y)
    silver, neon, navy = (214, 220, 224), (236, 226, 46), (44, 50, 66)
    if kind == "leg":
        if 226 < a < 250:
            return silver
        return cloth((52, 46, 42), x, y, 0.5) if a > 340 else cloth(navy, x, y)
    if kind == "shoe":
        return (150, 150, 150) if a > 480 else cloth((52, 46, 42), x, y, 0.5)
    if kind == "arm":
        if 726 < a < 746:
            return silver
        return cloth((214, 214, 214), x, y), P
    if kind == "hand":
        return cloth((84, 88, 94), x, y, 0.5)
    if neck(a, b):
        return cloth(SKIN, x, y, 0.3)
    if b < 800:
        if 560 < b < 592 or 680 < b < 712 or (abs(a - 400) < 15 and b < 680) or (kind == "back" and abs(a - 90) < 15 and b < 680):
            return silver
        if kind == "front" and a > 507:
            return (70, 70, 74)
        if b < 440:
            return cloth((214, 214, 214), x, y), P         # Schultern in Spielerfarbe
        return cloth(neon, x, y, 0.7)
    return cloth((26, 30, 42), x, y) if trousers_mark(a, b) else cloth(navy, x, y)


def paint_e14(x, y):
    kind, a, b = region(x, y)
    suit, dark, glow = (198, 205, 214), (74, 82, 98), (90, 235, 255)
    if kind == "leg":
        if abs(b - 70) < 7 and a < 330:
            return glow, "glow"
        return cloth(dark if 110 < a < 170 or a > 330 else suit, x, y, 0.4)
    if kind == "shoe":
        return cloth(dark, x, y, 0.4)
    if kind == "arm":
        if abs(b - 60) < 7 and a > 620:
            return glow, "glow"
        if a < 640:
            return cloth((214, 214, 214), x, y, 0.4), P
        return cloth(dark if a > 830 else suit, x, y, 0.4)
    if kind == "hand":
        return cloth(dark, x, y, 0.4)
    if b < 290:
        return cloth(dark, x, y, 0.3)
    if 736 < b < 764:
        return (glow, "glow") if a > 486 else cloth(dark, x, y, 0.3)
    if b < 736:
        if kind == "front":
            if a > 470 and 470 < b < 540:
                return (glow, "glow") if abs(b - 505) < 9 or a > 500 else (40, 48, 62)
            if a > 380 and b < 620:
                return cloth((214, 214, 214), x, y, 0.4), P
        if kind == "back" and a < 130 and b < 640:
            return cloth((214, 214, 214), x, y, 0.4), P
        if abs(a - 250) < 8:
            return glow, "glow"
    return cloth(dark if trousers_mark(a, b) else suit, x, y, 0.4)


FUR = (134, 92, 56)


def fur(color, x, y):
    """Zottiges Fell: kurze senkrechte Straehnen und groessere Flecken."""
    k = 0.72 + 0.34 * noise(x * 3.0, y * 0.55, 13) + 0.28 * noise(x, y, 60) + 0.12 * (noise(x * 2, y, 5) - 0.5)
    return tuple(min(255, max(0, int(c * k))) for c in color)


def paint_e02(p, x, y):
    """Steinzeit, ueber die Haut von m_tunic_short gemalt: Fellkittel mit einer freien Schulter."""
    skin = tuple(p[:3])
    if y < 256:
        if x < 512 and 250 < x < 385:                      # Fellwickel an den Waden, mit Schnur
            return cloth((150, 112, 70), x, y, 0.4) if (x + int(y * 0.25)) % 44 < 9 else fur((112, 78, 50), y, x)
        return skin
    if y > 893:
        return skin
    side = min(x, 1024 - x)
    if y < 262 + 40 * (side > 420):
        return cloth(SKIN, x, y, 0.3)
    edge = 640 - abs(x - 512) * 0.0 - (x - 300) * 0.62     # vorn von der rechten Schulter zur linken Achsel
    if x > 512:
        edge = 640 - 212 * 0.62 - (x - 512) * 0.62 if x < 720 else 380 - (x - 720) * 0.2
    if x < 300:
        edge = 320 + x * 1.06
    edge += (noise(x, 3, 16) - 0.5) * 40
    if y < edge:
        return cloth(SKIN, x, y, 0.45)
    if y < edge + 26:
        return cloth((92, 60, 36), x, y, 0.5)
    if 640 < y < 672:
        return cloth((178, 146, 98) if (x // 12 + y // 8) % 2 else (140, 108, 68), x, y, 0.5)
    hem = 800 + (noise(x, 9, 22) - 0.5) * 70
    if 672 <= y < hem:
        return fur((214, 214, 214), x, y), P               # gefaerbtes Fell in Spielerfarbe
    if y < 640 and (x < 250 or x > 800) and y < 440:
        return fur((214, 214, 214), x, y), P               # Schulterfell
    return fur(FUR, x, y)


def paint_e02w(p, x, y):
    """Steinzeit, Frau (f_tunic_short): Fellkleid bis ueber die Brust, ein Traeger, Saum erst am Bildrand."""
    if y < 256:
        if x < 512:
            if 215 < x < 335:
                return cloth((150, 112, 70), x, y, 0.4) if (x + int(y * 0.25)) % 44 < 9 else fur((112, 78, 50), y, x)
            return cloth(SKIN, x, y, 0.4)
        return cloth(SKIN, x, y, 0.4)
    side = min(x, 1024 - x)
    top = 372 + (noise(x, 3, 16) - 0.5) * 24
    strap = (x > 512 and 590 < x < 700) or (x > 850 and x < 940)
    if y < top and not (strap and y > 280):
        return cloth(SKIN, x, y, 0.35)
    if y < top:
        return fur((214, 214, 214), x, y), P
    if y < top + 22:
        return cloth((92, 60, 36), x, y, 0.5)
    if 736 < y < 768:
        return cloth((178, 146, 98) if (x // 12 + y // 8) % 2 else (140, 108, 68), x, y, 0.5)
    if 768 <= y < 905 + (noise(x, 9, 22) - 0.5) * 80:
        return fur((214, 214, 214), x, y), P
    return fur(FUR, x, y)


def region_dress(x, y):
    """Langes Kleid f_dress: Vorderseite bei x = 365, Rueckseite bei 873; unterer Rock oben links (119 vorn, 284 hinten)."""
    if y < 256:
        if x < 325:
            return ("skirt", x, y)
        return ("shoe", x, y) if x < 512 else (("hand", x, y) if x > 872 else ("arm", x, y))
    away = abs(x - 365)
    side = 512 - min(away, 1024 - away)
    return ("front" if side > 250 else "back", side, y)


def neck_dress(side, y):
    return y < 338 - abs(side - 512) * 0.5 if side > 250 else y < 290


def paint_e07w(x, y):
    kind, a, b = region_dress(x, y)
    skirt, apron = (104, 66, 52), (228, 220, 200)
    if kind == "skirt":
        if a < 160 and b < 186:
            return cloth(apron, x, y, 0.6)
        return cloth((70, 44, 36), x, y) if b > 232 else cloth(skirt, x, y)
    if kind == "shoe":
        return cloth((52, 40, 32), x, y, 0.5)
    if kind == "arm":
        return cloth((236, 228, 208), x, y) if a < 800 else cloth(SKIN, x, y, 0.4)
    if kind == "hand" or neck_dress(a, b):
        return cloth(SKIN, x, y, 0.3)
    if b < 740:
        if kind == "front" and b < 420 and a > 400:
            return cloth((236, 228, 208), x, y)            # Bluse ueber dem Mieder
        if kind == "front" and a > 496:                    # Schnuerung
            return (232, 220, 190) if (b // 16) % 2 else (70, 50, 40)
        return cloth((214, 214, 214), x, y), P
    if b < 766:
        return cloth(apron, x, y, 0.4)
    return cloth(apron, x, y, 0.6) if a > 380 else cloth(skirt, x, y)


def paint_e09w(x, y):
    kind, a, b = region_dress(x, y)
    skirt = (72, 74, 88)
    if kind == "skirt":
        return cloth((48, 50, 62), x, y) if 214 < b < 226 or b > 238 else cloth(skirt, x, y)
    if kind == "shoe":
        return cloth((40, 34, 30), x, y, 0.5)
    if kind == "arm":
        if a > 836:
            return cloth((236, 232, 222), x, y, 0.4)       # Manschette
        return cloth((212, 212, 212), x, y), P
    if kind == "hand" or b < 270:
        return cloth(SKIN, x, y, 0.3)
    if b < 312:
        return cloth((236, 232, 222), x, y, 0.4)           # Stehkragen
    if b < 745:
        if kind == "front" and a > 502:
            return (236, 232, 222) if (b // 14) % 3 == 0 else (120, 120, 120)
        return cloth((212, 212, 212), x, y), P
    if b < 774:
        return (190, 164, 96) if a > 492 else cloth((56, 40, 28), x, y, 0.4)
    return cloth(skirt, x, y)


# --- Bauen: Dreiecke als (Nummer, Punkt, Normale, UV) wie bei den Dateien aus 0 A.D. ---
class Mesh:
    def __init__(self):
        self.tris, self.number = [], 0

    def tri(self, points, normals, color):
        ab = [points[1][i] - points[0][i] for i in range(3)]
        ac = [points[2][i] - points[0][i] for i in range(3)]
        cross = [ab[1] * ac[2] - ab[2] * ac[1], ab[2] * ac[0] - ab[0] * ac[2], ab[0] * ac[1] - ab[1] * ac[0]]
        if math.sqrt(sum(c * c for c in cross)) < 1e-9:
            return
        if sum(cross[i] * (normals[0][i] + normals[1][i] + normals[2][i]) for i in range(3)) < 0:
            points, normals = [points[0], points[2], points[1]], [normals[0], normals[2], normals[1]]
        uv = swatch_uv(color)
        self.tris.append([(self.number + i, list(points[i]), list(normals[i]), uv) for i in range(3)])
        self.number += 3

    def quad(self, points, normals, color):
        self.tri([points[0], points[1], points[2]], [normals[0], normals[1], normals[2]], color)
        self.tri([points[0], points[2], points[3]], [normals[0], normals[2], normals[3]], color)

    def box(self, low, high, color):
        for axis in range(3):
            for end, value in ((-1.0, low[axis]), (1.0, high[axis])):
                b, c = (axis + 1) % 3, (axis + 2) % 3
                corners = []
                for s, t in ((low[b], low[c]), (high[b], low[c]), (high[b], high[c]), (low[b], high[c])):
                    p = [0.0] * 3
                    p[axis], p[b], p[c] = value, s, t
                    corners.append(p)
                n = [0.0] * 3
                n[axis] = end
                self.quad(corners, [n] * 4, color)
        return self

    def prism(self, outline, axis, half, color, edge=None):
        """Flache Form: Umriss in der Ebene quer zu axis, zur Kante hin duenner (mittig dicker)."""
        b, c = (axis + 1) % 3, (axis + 2) % 3
        middle = [sum(p[i] for p in outline) / len(outline) for i in (0, 1)]

        def place(p, height):
            q = [0.0] * 3
            q[axis], q[b], q[c] = height, p[0], p[1]
            return q
        for side in (-1.0, 1.0):
            n = [0.0] * 3
            n[axis] = side
            for i, p in enumerate(outline):
                q = outline[(i + 1) % len(outline)]
                self.tri([place(middle, half * side), place(p, 0.0), place(q, 0.0)], [n] * 3, edge if edge and i % 2 else color)
        return self

    def lathe(self, rings, color, center=(0.0, 0.0), sides=12, axis=2, open_front=0):
        """Drehkoerper: rings = (Radius x, Radius y, Hoehe); color: Name oder Funktion(Ring, Winkel)."""
        def place(ring, k):
            angle = 2 * math.pi * k / sides
            x, y, z = center[0] + ring[0] * math.sin(angle), center[1] - ring[1] * math.cos(angle), ring[2]
            return [x, y, z] if axis == 2 else [x, z, y]
        for i in range(len(rings) - 1):
            low, high = rings[i], rings[i + 1]
            slope = math.atan2(low[0] - high[0], high[2] - low[2]) if high[2] != low[2] or low[0] != high[0] else 0.0
            for k in range(open_front, sides - open_front):
                normals = []
                for step in (k, k + 1):
                    angle = 2 * math.pi * step / sides
                    n = [math.sin(angle) * math.cos(slope), -math.cos(angle) * math.cos(slope), math.sin(slope)]
                    normals.append(n if axis == 2 else [n[0], n[2], n[1]])
                name = color(i, (k + 0.5) / sides) if callable(color) else color
                self.quad([place(low, k), place(low, k + 1), place(high, k + 1), place(high, k)],
                          [normals[0], normals[1], normals[1], normals[0]], name)
        return self


HEAD_Y = -0.03


def dome(rx, ry, low, high, steps=4):
    return [(rx * math.cos(i / steps * math.pi / 2), ry * math.cos(i / steps * math.pi / 2),
             low + (high - low) * math.sin(i / steps * math.pi / 2)) for i in range(steps + 1)]


def hat_brim():
    m = Mesh()
    m.lathe([(0.21, 0.29, 0.31), (0.47, 0.53, 0.33), (0.47, 0.53, 0.345), (0.23, 0.31, 0.35)], "felt", (0, HEAD_Y))
    m.lathe([(0.232, 0.312, 0.35), (0.226, 0.305, 0.42)], "player", (0, HEAD_Y))
    return m.lathe([(0.222, 0.30, 0.42), (0.20, 0.26, 0.58), (0.0, 0.0, 0.60)], "felt", (0, HEAD_Y))


def flat_cap():
    m = Mesh()
    m.lathe([(0.21, 0.29, 0.34), (0.265, 0.34, 0.43), (0.24, 0.31, 0.50), (0.0, 0.0, 0.55)], "tweed", (0, HEAD_Y - 0.02))
    m.quad([(-0.17, -0.27, 0.36), (0.17, -0.27, 0.36), (0.13, -0.45, 0.31), (-0.13, -0.45, 0.31)], [(0, -0.4, 0.9)] * 4, "tweed_dark")
    return m


def headscarf(color):
    """Kopftuch: oben geschlossen, an den Seiten und hinten bis in den Nacken, Gesicht frei."""
    m = Mesh()
    m.lathe([(0.17, 0.24, -0.06), (0.225, 0.33, 0.08), (0.235, 0.37, 0.24), (0.225, 0.345, 0.38)], color, (0, 0.0), 14, open_front=3)
    return m.lathe([(0.225, 0.345, 0.38), (0.19, 0.29, 0.5), (0.1, 0.16, 0.575), (0.0, 0.0, 0.59)], color, (0, 0.0), 14)


def boater():
    """Flacher Strohhut mit Band in Spielerfarbe."""
    m = Mesh()
    m.lathe([(0.2, 0.3, 0.39), (0.37, 0.46, 0.39), (0.37, 0.46, 0.41), (0.215, 0.32, 0.415)], "straw", (0, 0.0))
    m.lathe([(0.217, 0.322, 0.415), (0.217, 0.322, 0.485)], "player", (0, 0.0))
    return m.lathe([(0.213, 0.318, 0.485), (0.21, 0.313, 0.55), (0.0, 0.0, 0.56)], "straw", (0, 0.0))


def hard_hat(color, stripe=None):
    m = Mesh()
    m.lathe([(0.225, 0.305, 0.31), (0.29, 0.38, 0.30), (0.29, 0.38, 0.32), (0.24, 0.32, 0.35)], color, (0, HEAD_Y))
    m.lathe(dome(0.24, 0.32, 0.34, 0.62), (lambda ring, turn: stripe if stripe and ring == 0 else color), (0, HEAD_Y))
    return m.box((-0.03, -0.27, 0.45), (0.03, 0.21, 0.635), stripe or color)


def space_helmet():
    m = Mesh()
    rings = [(0.17, 0.2, -0.13), (0.24, 0.29, -0.04), (0.285, 0.35, 0.10), (0.295, 0.365, 0.24), (0.26, 0.32, 0.40),
             (0.17, 0.2, 0.52), (0.0, 0.0, 0.56)]

    def color(ring, turn):
        front = min(turn, 1 - turn)
        if ring in (2, 3) and front < 0.2:
            return "visor"
        if ring == 1 and front < 0.2:
            return "glow"
        return "player" if ring >= 4 else "suit"
    return m.lathe(rings, color, (0, HEAD_Y), 14)


def shaft(low, high, thick=0.045, y=0.0):
    return Mesh().lathe([(thick, thick, low), (thick * 1.15, thick * 1.15, (low + high) / 2), (thick, thick, high)], "wood_dark", (0, y), 6)


def stone_axe():
    m = shaft(-0.31, 1.8)
    # Umriss als (z, x): quer zur y-Achse
    m.prism([(1.38, 0.5), (1.55, 0.58), (1.74, 0.48), (1.68, 0.0), (1.62, -0.22), (1.5, -0.2), (1.46, 0.0)], 1, 0.1, "flint", "flint_dark")
    return m.box((-0.07, -0.07, 1.46), (0.07, 0.07, 1.7), "sinew")


def antler_pick():
    m = shaft(-0.3, 1.72)
    m.prism([(1.52, 0.0), (1.5, 0.3), (1.32, 0.62), (1.62, 0.34), (1.7, 0.0), (1.64, -0.24), (1.52, -0.2)], 1, 0.07, "bone")
    return m.box((-0.07, -0.07, 1.5), (0.07, 0.07, 1.72), "sinew")


def bone_hoe():
    m = shaft(-1.13, 2.08, 0.045, 0.12)
    # Schulterblatt als Hacke, Umriss als (x, y) schraeg am Ende
    for side in (-1.0, 1.0):
        n = (0.0, 0.3 * side, 0.95 * side)
        tip, top = [(-0.17, -0.38, 1.86), (0.17, -0.38, 1.86)], [(0.08, 0.2, 2.06), (-0.08, 0.2, 2.06)]
        shift = 0.03 * side
        m.quad([(x, y, z + shift) for x, y, z in tip + top], [n] * 4, "bone")
    return m.box((-0.07, 0.05, 1.92), (0.07, 0.19, 2.1), "sinew")


def stone_hammer():
    m = shaft(-0.53, 0.5)
    m.lathe([(0.0, 0.0, -0.27), (0.13, 0.13, -0.2), (0.16, 0.16, 0.0), (0.13, 0.13, 0.2), (0.0, 0.0, 0.27)], "flint", (0.0, 0.0), 7, axis=1)
    for tri in m.tris[-(4 * 7 * 2 - 14):]:                 # Stein ans Ende des Stiels ruecken
        for corner in tri:
            corner[1][2] += 0.36
    return m.box((-0.06, -0.06, 0.26), (0.06, 0.06, 0.5), "sinew")


def flint_knife():
    m = Mesh().lathe([(0.035, 0.035, -0.26), (0.04, 0.04, 0.12)], "bone", sides=6)
    return m.prism([(0.1, -0.05), (0.3, -0.075), (0.62, 0.0), (0.3, 0.075), (0.1, 0.05)], 1, 0.03, "flint", "flint_dark")


def chainsaw():
    """Laengs der z-Achse: rechte Hand bei -1,1, linke bei 0,28; y zeigt nach oben."""
    m = Mesh()
    m.box((-0.16, -0.24, -0.75), (0.16, 0.12, 0.12), "orange").box((-0.12, 0.12, -0.6), (0.12, 0.2, -0.05), "rubber")
    m.box((-0.05, 0.02, -1.35), (0.05, 0.1, -0.7), "rubber").box((-0.05, -0.2, -1.35), (0.05, -0.12, -0.7), "rubber")
    m.box((-0.05, -0.2, -1.42), (0.05, 0.1, -1.33), "rubber")
    m.box((-0.2, 0.02, 0.22), (0.2, 0.1, 0.32), "rubber").box((0.16, -0.2, 0.1), (0.22, 0.1, 0.32), "rubber")
    m.box((-0.22, -0.2, 0.1), (-0.16, 0.1, 0.32), "rubber")
    return m.box((-0.025, -0.17, 0.1), (0.025, 0.05, 1.75), "steel").box((-0.035, -0.2, 0.12), (0.035, -0.16, 1.78), "steel_dark") \
        .box((-0.035, 0.04, 0.35), (0.035, 0.08, 1.78), "steel_dark").box((-0.035, -0.2, 1.74), (0.035, 0.08, 1.82), "steel_dark")


def jackhammer(color="yellow"):
    m = Mesh()
    m.box((-0.3, -0.05, -1.17), (0.3, 0.05, -1.05), "rubber").box((-0.13, -0.13, -1.05), (0.13, 0.13, 0.1), color)
    m.box((-0.16, -0.16, -0.1), (0.16, 0.16, 0.05), "steel_dark").box((-0.1, -0.1, 0.05), (0.1, 0.1, 0.9), "steel_dark")
    return m.box((-0.045, -0.045, 0.9), (0.045, 0.045, 2.2), "steel")


def energy_tool(drill):
    m = Mesh()
    m.box((-0.12, -0.12, -1.3), (0.12, 0.14, 0.15), "suit").box((-0.13, -0.05, -0.9), (0.13, 0.05, -0.1), "glow")
    m.box((-0.15, -0.15, 0.1), (0.15, 0.15, 0.45), "suit_dark").box((-0.06, 0.14, -0.7), (0.06, 0.22, -0.2), "suit_dark")
    if drill:
        m.box((-0.09, -0.09, 0.45), (0.09, 0.09, 1.1), "suit_dark").box((-0.11, -0.11, 0.7), (0.11, 0.11, 0.8), "glow")
        return m.box((-0.04, -0.04, 1.1), (0.04, 0.04, 2.2), "glow")
    m.box((-0.07, -0.07, 0.45), (0.07, 0.07, 0.8), "suit_dark")
    return m.box((-0.018, -0.018, 0.8), (0.018, 0.018, 2.1), "glow_red")


def crate(low, high, color, edge):
    """Kiste auf dem Ruecken im Raum des Tragekorbs."""
    m = Mesh().box(low, high, color)
    t = 0.025
    for axis in range(3):
        for f in (0.12, 0.82):
            a, b = [low[i] - t for i in range(3)], [high[i] + t for i in range(3)]
            size = high[axis] - low[axis]
            a[axis], b[axis] = low[axis] + size * f, low[axis] + size * (f + 0.08)
            if axis == 2:
                m.box(a, b, edge)
    return m
