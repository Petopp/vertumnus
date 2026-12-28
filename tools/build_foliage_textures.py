"""Erzeugt kachelbare Blatt-, Nadel- und Rindentexturen, alles selbst berechnet."""

import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
TEXOUT = ROOT / "assets" / "models" / "props"


def wrap_blobs(image, draw_fn, passes):
    """Zeichnet Elemente mit Ueberlauf an den Raendern (kachelbar)."""
    width, height = image.size
    for _ in range(passes):
        draw_fn(image)
    return image


def noise_layer(size, scale, seed, blur=1.0):
    """Weichgezeichnetes Rauschen mit Wrap-Rand."""
    random.seed(seed)
    small = Image.new("L", (max(2, size // scale), max(2, size // scale)))
    pixels = small.load()
    for y in range(small.height):
        for x in range(small.width):
            pixels[x, y] = random.randint(0, 255)
    large = small.resize((size, size), Image.BICUBIC).filter(ImageFilter.GaussianBlur(blur))
    return large


def shade_pixels(layer):
    """Liefert die Rauschwerte als Indexierbares."""
    return layer.load()


def make_needle(path, base, tip, size=256, seed=1, density=420):
    """Nadeltextur: dichte, leicht gebogene Nadeln in Gruen-Verlauf."""
    random.seed(seed)
    image = Image.new("RGBA", (size, size), base + (255,))
    draw = ImageDraw.Draw(image)
    for _ in range(density):
        x = random.uniform(0, size)
        y = random.uniform(0, size)
        length = random.uniform(7.0, 17.0)
        angle = random.uniform(-1.0, 1.0) + math.pi * 0.5
        mix = random.random()
        color = tuple(int(base[i] + (tip[i] - base[i]) * mix) for i in range(3))
        for offset in ((0, 0), (size, 0), (-size, 0), (0, size), (0, -size),
                       (size, size), (-size, -size), (size, -size), (-size, size)):
            draw.line([
                (x + offset[0], y + offset[1]),
                (x + offset[0] + math.cos(angle) * length, y + offset[1] + math.sin(angle) * length),
            ], fill=color + (255,), width=2)
    # Feine Tonwertvariation
    shade = noise_layer(size, 6, seed + 7, blur=2.0)
    pixels = image.load()
    shade_pixels = shade.load()
    for y in range(size):
        for x in range(size):
            factor = 0.72 + shade_pixels[x, y] / 255.0 * 0.5
            r, g, b, a = pixels[x, y]
            pixels[x, y] = (min(255, int(r * factor)), min(255, int(g * factor)),
                            min(255, int(b * factor)), a)
    image.save(path)


def make_leaf(path, base, tip, size=256, seed=2, count=340, radius=13):
    """Blatttextur: ueberlappende Blaetter mit helleren Adern."""
    random.seed(seed)
    image = Image.new("RGBA", (size, size), base + (255,))
    draw = ImageDraw.Draw(image)
    for _ in range(count):
        x = random.uniform(0, size)
        y = random.uniform(0, size)
        angle = random.uniform(0, math.tau)
        length = radius * random.uniform(0.8, 1.6)
        width = length * random.uniform(0.42, 0.68)
        mix = random.random()
        color = tuple(int(base[i] + (tip[i] - base[i]) * mix) for i in range(3))
        for offset in ((0, 0), (size, 0), (-size, 0), (0, size), (0, -size),
                       (size, size), (-size, -size), (size, -size), (-size, size)):
            cx = x + offset[0]
            cy = y + offset[1]
            points = []
            for step in range(9):
                t = step / 8.0
                px = cx + math.cos(angle) * length * (t - 0.5)
                py = cy + math.sin(angle) * length * (t - 0.5)
                bulge = math.sin(t * math.pi) * width * 0.5
                points.append((px - math.sin(angle) * bulge, py + math.cos(angle) * bulge))
            for step in range(8, -1, -1):
                t = step / 8.0
                px = cx + math.cos(angle) * length * (t - 0.5)
                py = cy + math.sin(angle) * length * (t - 0.5)
                bulge = math.sin(t * math.pi) * width * 0.5
                points.append((px + math.sin(angle) * bulge, py - math.cos(angle) * bulge))
            draw.polygon(points, fill=color + (255,))
    shade = noise_layer(size, 5, seed + 11, blur=2.0)
    pixels = image.load()
    shade_pixels = shade.load()
    for y in range(size):
        for x in range(size):
            factor = 0.75 + shade_pixels[x, y] / 255.0 * 0.45
            r, g, b, a = pixels[x, y]
            pixels[x, y] = (min(255, int(r * factor)), min(255, int(g * factor)),
                            min(255, int(b * factor)), a)
    image.save(path)


def make_bark(path, base, tip, size=256, seed=3):
    """Rindentextur: vertikale, gewellte Streifen."""
    random.seed(seed)
    image = Image.new("RGBA", (size, size), base + (255,))
    draw = ImageDraw.Draw(image)
    columns = 26
    for index in range(columns):
        x = index * size / columns
        mix = random.random()
        color = tuple(int(base[i] + (tip[i] - base[i]) * mix) for i in range(3))
        width = random.uniform(3.0, 9.0)
        points = []
        for step in range(11):
            t = step / 10.0
            px = x + math.sin(t * 6.0 + index) * 3.0
            py = t * size
            points.append((px, py))
        for offset in ((0, 0), (size, 0), (-size, 0)):
            draw.line([(p[0] + offset[0], p[1] + offset[1]) for p in points],
                      fill=color + (255,), width=int(width))
    shade = noise_layer(size, 4, seed + 5, blur=1.5)
    pixels = image.load()
    shade_pixels = shade.load()
    for y in range(size):
        for x in range(size):
            factor = 0.66 + shade_pixels[x, y] / 255.0 * 0.6
            r, g, b, a = pixels[x, y]
            pixels[x, y] = (min(255, int(r * factor)), min(255, int(g * factor)),
                            min(255, int(b * factor)), a)
    image.save(path)


def make_frond(path, base, tip, size=256, seed=5, count=260):
    """Palmwedel-Textur: schmale, laengs gestreckte Blaetter."""
    random.seed(seed)
    image = Image.new("RGBA", (size, size), base + (255,))
    draw = ImageDraw.Draw(image)
    for _ in range(count):
        x = random.uniform(0, size)
        y = random.uniform(0, size)
        length = random.uniform(14.0, 34.0)
        width = length * random.uniform(0.13, 0.24)
        angle = random.uniform(-0.45, 0.45) + math.pi * 0.5
        mix = random.random()
        color = tuple(int(base[i] + (tip[i] - base[i]) * mix) for i in range(3))
        for offset in ((0, 0), (size, 0), (-size, 0), (0, size), (0, -size),
                       (size, size), (-size, -size), (size, -size), (-size, size)):
            cx = x + offset[0]
            cy = y + offset[1]
            points = []
            for step in range(7):
                t = step / 6.0
                px = cx + math.cos(angle) * length * (t - 0.5)
                py = cy + math.sin(angle) * length * (t - 0.5)
                bulge = math.sin(t * math.pi) * width * 0.5
                points.append((px - math.sin(angle) * bulge, py + math.cos(angle) * bulge))
            for step in range(6, -1, -1):
                t = step / 6.0
                px = cx + math.cos(angle) * length * (t - 0.5)
                py = cy + math.sin(angle) * length * (t - 0.5)
                bulge = math.sin(t * math.pi) * width * 0.5
                points.append((px + math.sin(angle) * bulge, py - math.cos(angle) * bulge))
            draw.polygon(points, fill=color + (255,))
    shade = noise_layer(size, 5, seed + 3, blur=2.0)
    pixels = image.load()
    shade_pixels = shade.load()
    for y in range(size):
        for x in range(size):
            factor = 0.78 + shade_pixels[x, y] / 255.0 * 0.42
            r, g, b, a = pixels[x, y]
            pixels[x, y] = (min(255, int(r * factor)), min(255, int(g * factor)),
                            min(255, int(b * factor)), a)
    image.save(path)


def make_rock(path, base, light, dark, size=256, seed=9, cracks=26):
    """Gesteinstextur: koernige Flaeche mit Rissen und hellen Kanten."""
    random.seed(seed)
    image = Image.new("RGBA", (size, size), base + (255,))
    draw = ImageDraw.Draw(image)
    # Koernung aus hellen und dunklen Sprenkeln
    for _ in range(2600):
        x = random.uniform(0, size)
        y = random.uniform(0, size)
        radius = random.uniform(0.7, 2.6)
        mix = random.random()
        if mix < 0.5:
            color = tuple(int(dark[i] + (base[i] - dark[i]) * mix * 2.0) for i in range(3))
        else:
            color = tuple(int(base[i] + (light[i] - base[i]) * (mix - 0.5) * 2.0) for i in range(3))
        for offset in ((0, 0), (size, 0), (-size, 0), (0, size), (0, -size)):
            draw.ellipse([x + offset[0] - radius, y + offset[1] - radius,
                          x + offset[0] + radius, y + offset[1] + radius], fill=color + (255,))
    # Risse
    for _ in range(cracks):
        x = random.uniform(0, size)
        y = random.uniform(0, size)
        length = random.uniform(18.0, 60.0)
        angle = random.uniform(0, math.tau)
        points = [(x, y)]
        for step in range(6):
            angle += random.uniform(-0.5, 0.5)
            x += math.cos(angle) * length / 6.0
            y += math.sin(angle) * length / 6.0
            points.append((x, y))
        for offset in ((0, 0), (size, 0), (-size, 0), (0, size), (0, -size)):
            draw.line([(p[0] + offset[0], p[1] + offset[1]) for p in points],
                      fill=dark + (255,), width=1)
    shade = noise_layer(size, 5, seed + 4, blur=1.4)
    pixels = image.load()
    shade_pixels = shade.load()
    for y in range(size):
        for x in range(size):
            factor = 0.80 + shade_pixels[x, y] / 255.0 * 0.36
            r, g, b, a = pixels[x, y]
            pixels[x, y] = (min(255, int(r * factor)), min(255, int(g * factor)),
                            min(255, int(b * factor)), a)
    image.save(path)


def make_ore(path, rock, metal, metal_light, size=256, seed=13, veins=34):
    """Erztextur: Gestein mit eingesprengten Metalladern."""
    make_rock(path, rock[0], rock[1], rock[2], size=size, seed=seed)
    image = Image.open(path).convert("RGBA")
    draw = ImageDraw.Draw(image)
    random.seed(seed + 50)
    for _ in range(veins):
        x = random.uniform(0, size)
        y = random.uniform(0, size)
        radius = random.uniform(2.0, 6.5)
        mix = random.random()
        color = tuple(int(metal[i] + (metal_light[i] - metal[i]) * mix) for i in range(3))
        for offset in ((0, 0), (size, 0), (-size, 0), (0, size), (0, -size)):
            draw.ellipse([x + offset[0] - radius, y + offset[1] - radius * 0.7,
                          x + offset[0] + radius, y + offset[1] + radius * 0.7],
                         fill=color + (255,))
    image.save(path)


def main():
    TEXOUT.mkdir(parents=True, exist_ok=True)
    # Nadelsorten: kuehl-gruen, warm-gruen, goldene Herbstnadel
    make_needle(TEXOUT / "needle_cool.png", (26, 62, 34), (86, 132, 56), seed=11, density=460)
    make_needle(TEXOUT / "needle_warm.png", (34, 70, 30), (110, 140, 52), seed=23, density=440)
    make_needle(TEXOUT / "needle_gold.png", (92, 74, 26), (176, 148, 52), seed=31, density=400)
    # Blattsorten: sommergruen, herbstrot, herbstgelb
    make_leaf(TEXOUT / "leaf_green.png", (32, 74, 28), (118, 158, 54), seed=41, count=380)
    make_leaf(TEXOUT / "leaf_autumn.png", (104, 44, 20), (196, 128, 40), seed=53, count=360)
    make_leaf(TEXOUT / "leaf_gold.png", (128, 96, 24), (206, 176, 62), seed=67, count=340)
    # Rinde
    make_bark(TEXOUT / "bark_dark.png", (38, 26, 18), (86, 66, 46), seed=71)
    make_bark(TEXOUT / "bark_light.png", (72, 54, 36), (128, 104, 74), seed=83)
    # Gestein und Erze
    make_rock(TEXOUT / "rock_grey.png", (118, 116, 108), (176, 174, 166), (62, 60, 56), seed=91)
    make_rock(TEXOUT / "rock_dark.png", (84, 82, 80), (138, 136, 132), (40, 39, 38), seed=97)
    make_ore(TEXOUT / "ore_gold.png", ((116, 112, 102), (168, 164, 152), (58, 56, 52)),
             (196, 150, 30), (252, 216, 96), seed=101)
    make_ore(TEXOUT / "ore_stone.png", ((124, 122, 114), (182, 180, 172), (66, 64, 60)),
             (150, 148, 142), (206, 204, 198), seed=107, veins=20)
    make_ore(TEXOUT / "ore_iron.png", ((88, 86, 88), (136, 132, 134), (44, 42, 44)),
             (96, 92, 96), (158, 150, 154), seed=113, veins=28)
    # Beeren und Fruechte
    make_leaf(TEXOUT / "berry_red.png", (118, 18, 24), (208, 62, 48), seed=113, count=90, radius=8)
    # Palmwedel: schmale, laengs gerichtete Blaetter
    make_frond(TEXOUT / "frond_green.png", (26, 66, 30), (104, 150, 52), seed=127)
    make_frond(TEXOUT / "frond_gold.png", (104, 92, 26), (188, 168, 58), seed=131)
    print("written", TEXOUT)


if __name__ == "__main__":
    main()

