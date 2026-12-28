"""Formen für die weiteren Gebäudetypen und Epochen von Vertumnus."""

MATERIALS = {
    "slate": "565b61", "glass": "708d96", "concrete": "a9a396",
    "steel": "555e64", "marking": "e1d7b8", "earth": "756244",
}


def roof(model, x, y, z, width, depth, height, region, epoch):
    """Regionaler Dachabschluss für Häuser, Hallen und kleinere Nebenbauten."""
    if epoch >= 9:
        expansion = 0.18 if region == "east_asia" else 0.10
        if region in ("mediterranean", "central_asia"):
            model.box(x, y, z, width + 0.16, 0.08, depth + 0.16, "roof")
            model.frustum(x, y + 0.08, z, width * 0.78, depth * 0.75, height * 0.38,
                          width * 0.66, depth * 0.65, "roof_edge")
        else:
            model.frustum(x, y, z, width + expansion, depth + expansion, height * 0.66,
                          width * 0.56, depth * 0.78, "roof")
            model.box(x, y, z, width + expansion, 0.07, depth + expansion, "roof_edge")
        return
    if region == "europe":
        model.gable(x, y, z, width + 0.20, depth + 0.15, height * 1.16, "roof")
        model.box(x, y - 0.025, z, width + 0.19, 0.055, depth + 0.15, "trim")
    elif region == "mediterranean":
        model.frustum(x, y, z, width + 0.14, depth + 0.13, height * 0.64,
                      width * 0.58, depth * 0.63, "roof")
        model.box(x, y, z, width + 0.16, 0.075, depth + 0.15, "roof_edge")
    elif region == "central_asia":
        model.frustum(x, y, z, width + 0.12, depth + 0.12, height * 0.32,
                      width * 0.81, depth * 0.81, "roof_edge")
        model.round(x, y + height * 0.32, z, min(width, depth) * 0.40, height * 0.72,
                    min(width, depth) * 0.12, "roof", sides=12, depth=depth / width)
    elif region == "east_asia":
        model.frustum(x, y, z, width + 0.34, depth + 0.30, height * 0.29,
                      width * 0.94, depth * 0.94, "roof_edge")
        model.frustum(x, y + height * 0.29, z, width * 0.94, depth * 0.94, height * 0.72,
                      width * 0.26, depth * 0.87, "roof")
    else:
        model.gable(x, y, z, width + 0.29, depth + 0.22, height * 0.88, "roof")
        model.box(x, y, z, width + 0.29, 0.09, depth + 0.22, "roof_edge")


def hall(model, x, z, w, d, h, era, region, *, wide_door=False):
    model.box(x, 0, z, w + 0.10, 0.11, d + 0.10, "base")
    model.box(x, 0.11, z, w, h - 0.11, d, "wall")
    front = z - d / 2
    border = "concrete" if era >= 9 else "trim"
    window = "glass" if era >= 7 else "dark"
    bands = (0.32, 0.61) if era >= 8 else (0.44,)
    for band in bands:
        model.box(x, h * band, z, w + 0.04, 0.045, d + 0.04, border)
    door = w * (0.45 if wide_door else 0.22)
    model.box(x, 0.11, front - 0.02, door, h * 0.62, 0.07, "dark")
    model.box(x, 0.13 + h * 0.62, front - 0.04, door + 0.12, 0.09, 0.11, border)
    for side in (-1, 1):
        inset = x + w * side * 0.35
        model.box(inset, h * 0.43, front - 0.015, w * 0.13, h * 0.21, 0.05, window)
        model.box(x + w * side * 0.48, 0.11, front - 0.018, 0.08, h - 0.11, 0.08, border)
        for offset in (-0.25, 0.25):
            model.box(x + side * w * 0.5, h * 0.46, z + d * offset, 0.045, h * 0.18, d * 0.12, window)
    roof_height = min(w * 0.38, h * 0.69)
    roof(model, x, h, z, w, d, roof_height, region, era)


def house(model, era, region):
    hall(model, -0.07, 0.05, 2.45, 2.20, 1.0 + era * 0.042, era, region)
    model.box(-0.15, 0, -1.19, 0.82, 0.08, 0.39, "base")
    model.box(0.75, 0.89 + era * 0.042, 0.69, 0.23, 0.56, 0.23, "trim")
    model.banner(1.40, 0, -0.78, 0.33, 0.55)


def settlement(model, era, region):
    hall(model, -0.70, 0.18, 2.45, 2.23, 1.27, era, region)
    hall(model, 1.28, 0.40, 1.11, 1.42, 0.84, era, region, wide_door=True)
    for x, z in ((1.24, -0.93), (1.76, -0.67)):
        model.box(x, 0, z, 0.41, 0.42, 0.43, "wood")
        model.box(x, 0.37, z, 0.44, 0.09, 0.45, "grain")
    model.banner(-0.06, 0, -1.25, 0.43, 0.68)


def civic(model, era, region, *, grand=False):
    model.frustum(0, 0, 0.03, 4.65, 4.11, 0.15, 4.46, 3.96, "base")
    hall(model, 0, 0.53, 3.4, 2.37, 1.62 if grand else 1.32, era, region)
    model.box(0, 0, -1.98, 1.02, 0.10, 0.28, "base")
    if grand:
        for x in (-1.88, 1.88):
            hall(model, x, -0.10, 0.68, 1.56, 1.03, era, region)
        model.round(0, 1.65, 0.58, 0.45, 0.56, 0.35, "wall", sides=12)
        model.round(0, 2.21, 0.58, 0.48, 0.41, 0.075, "copper", sides=12)
    else:
        model.box(0, 0.15, -1.25, 1.64, 0.10, 0.80, "concrete")
    for x in (-1.2, 1.2):
        model.banner(x, 0.15, -1.58, 0.53, 0.72)


def temple(model, era, region):
    model.frustum(0, 0, 0, 4.07, 3.94, 0.21, 3.81, 3.73, "base")
    hall(model, 0, 0.33, 2.61, 2.43, 1.58, era, region)
    for x in (-1.15, -0.67, 0.67, 1.15):
        model.round(x, 0.21, -1.18, 0.12, 1.12, 0.09, "wall", sides=8)
        model.box(x, 1.29, -1.18, 0.25, 0.09, 0.25, "concrete")
    roof(model, 0, 1.36, -1.07, 2.73, 0.90, 0.64, region, era)
    model.box(0, 0, -1.91, 1.21, 0.10, 0.34, "concrete")
    model.banner(1.56, 0.21, -1.51, 0.43, 0.63)


def institution(model, era, region, *, hospital=False):
    hall(model, 0, 0.47, 3.15, 1.64, 1.43, era, region)
    for x in (-1.52, 1.52):
        hall(model, x, -0.35, 0.88, 1.62, 1.17, era, region)
    model.box(0, 0, -0.63, 2.01, 0.07, 1.99, "base")
    if hospital:
        model.box(0, 0.08, -0.86, 0.94, 0.07, 0.75, "marking")
        for x in (-0.24, 0.24):
            model.box(x, 0.15, -0.86, 0.22, 0.20, 0.43, "glass")
    else:
        for x in (-0.50, 0.50):
            model.box(x, 0.07, -0.91, 0.40, 0.30, 0.36, "trim")
            model.frustum(x, 0.37, -0.91, 0.40, 0.36, 0.12, 0.31, 0.30, "grain")
    model.banner(0.91, 0.07, -1.37, 0.43, 0.61)


def farm(model, era, region):
    hall(model, 0, 0, 2.35, 2.11, 1.07, era, region, wide_door=True)
    model.box(0, 0, -1.18, 1.02, 0.12, 0.39, "earth")
    for x in (-0.92, 0.92):
        model.round(x, 0, -1.08, 0.17, 0.31, 0.17, "grain", sides=8)
    model.banner(1.25, 0, -0.62, 0.34, 0.59)


def granary(model, era, region):
    model.box(0, 0, 0.41, 3.18, 0.15, 1.69, "base")
    for x in (-0.98, 0.98):
        model.round(x, 0.15, 0.42, 0.72, 1.07, 0.67, "wall", sides=12)
        model.round(x, 1.21, 0.42, 0.75, 0.50, 0.14, "roof", sides=12)
        model.round(x, 1.14, 0.42, 0.74, 0.11, 0.74, "roof_edge", sides=12)
        model.box(x, 0, -0.59, 0.58, 0.42, 0.66, "wood")
    roof(model, 0, 1.0, -0.67, 1.35, 1.15, 0.43, region, era)
    for x in (-0.60, 0.60):
        model.box(x, 0, -1.14, 0.09, 1.03, 0.12, "trim")
    model.banner(1.40, 0, -0.98, 0.38, 0.66)


def training_yard(model, era, region, kind):
    hall(model, 0, 0.62, 2.93, 1.56, 1.12, era, region, wide_door=kind == "stable")
    model.box(0, 0, -0.40, 3.21, 0.055, 2.13, "earth")
    for side in (-1, 1):
        x = side * 1.62
        for z in (-1.37, -0.72, -0.04):
            model.box(x, 0, z, 0.11, 0.62, 0.11, "trim")
        for y in (0.19, 0.43):
            model.box(x, y, -0.69, 0.09, 0.08, 1.45, "wood")
    if kind == "archery_range":
        for x in (-0.91, 0, 0.91):
            model.box(x, 0, -0.06, 0.10, 0.80, 0.12, "trim")
            model.box(x, 0.39, -0.14, 0.40, 0.37, 0.11, "grain")
            model.box(x, 0.49, -0.20, 0.16, 0.16, 0.025, "roof_edge")
    elif kind == "stable":
        model.box(-0.95, 0.10, -1.0, 0.80, 0.21, 0.39, "wood")
        model.box(0.96, 0, -0.81, 0.13, 0.66, 0.13, "trim")
    else:
        for x in (-0.85, 0, 0.85):
            model.box(x, 0.04, -0.85, 0.39, 0.28, 0.31, "wood")
            model.box(x, 0.19, -1.02, 0.24, 0.11, 0.07, "steel")
    model.banner(1.11, 0, -1.32, 0.43, 0.72)


def dock(model, era, region, *, yard=False):
    # Freier Wasserzugang zwischen den Stegen, mit offenem Ende in Richtung +Z.
    w, d = (4.70, 4.17) if yard else (3.83, 3.82)
    deck = "concrete" if era >= 9 else "wood"
    model.box(0, 0.10, -d * 0.35, w, 0.17, d * 0.30, deck)
    for side in (-1, 1):
        x = side * w * 0.37
        model.box(x, 0.10, d * 0.05, w * 0.25, 0.17, d * 0.90, deck)
        for z in (-d * 0.31, 0, d * 0.34):
            model.box(x, -0.44, z, 0.22, 0.90, 0.22, "trim")
    hall(model, -w * 0.24, -d * 0.34, w * 0.36, d * 0.25, 0.87, era, region, wide_door=yard)
    for x in (0.78, 1.36) if yard else (0.83,):
        model.box(x, 0.24, -d * 0.26, 0.20, 1.39, 0.20, "steel" if era >= 9 else "trim")
        model.box(x, 1.58, -d * 0.03, 0.15, 0.18, d * 0.62, "steel" if era >= 9 else "wood")
        model.box(x, 0.82, d * 0.25, 0.045, 0.81, 0.045, "trim")
    model.banner(w * 0.32, 0.17, -d * 0.44, 0.43, 0.63)


def airport(model, era, region):
    # Bahn entlang Z, flach auf Deckhöhe. Hangars seitlich der Flugachse.
    model.box(0, 0, 0, 2.06, 0.041, 8.0, "slate")
    for i in range(-5, 6):
        model.box(0, 0.041, i * 0.66, 0.043, 0.005, 0.31, "marking")
    for side in (-1, 1):
        edge = side * 0.93
        model.box(edge, 0.041, 0, 0.035, 0.005, 7.72, "marking")
        for end in (-1, 1):
            model.box(side * 0.72, 0.042, end * 3.69, 0.27, 0.005, 0.066, "marking")
    model.box(0, 0, 2.13, 3.14, 0.038, 3.35, "slate")
    hall(model, 1.15, 2.88, 0.62, 1.49, 0.58, era, region, wide_door=True)
    model.box(-1.15, 0.04, 1.94, 0.49, 0.70, 0.49, "concrete")
    model.box(-1.15, 0.71, 1.94, 0.62, 0.27, 0.58, "glass")
    roof(model, -1.15, 0.98, 1.94, 0.64, 0.61, 0.27, region, era)
    model.banner(-1.18, 0.04, 2.77, 0.23, 0.43)


def industry(model, era, region, kind):
    hall(model, -0.29, 0.58, 3.4, 2.40, 1.42, era, region, wide_door=True)
    model.box(0, 0, -0.40, 4.14, 0.08, 2.67, "concrete")
    if kind in ("factory", "siege_factory"):
        stacks = (1.38, 1.78) if kind == "factory" else (1.61,)
        for x in stacks:
            model.round(x, 0.07, 0.77, 0.22, 2.13, 0.15, "steel" if era >= 9 else "roof_edge", sides=8)
            model.round(x, 2.18, 0.77, 0.21, 0.14, 0.19, "slate", sides=8)
        for x in (-1.05, 0.93):
            model.box(x, 0.08, -1.33, 0.56, 0.31, 0.50, "wood")
    else:
        for x in (-1.50, 1.50):
            model.frustum(x, 0.10, -0.65, 0.67, 0.74, 0.93, 0.44, 0.42, "steel")
            model.box(x, 0.81, -0.68, 0.47, 0.08, 0.54, "glass")
    model.banner(0.84, 0.08, -1.49, 0.44, 0.70)


def tower(model, era, region, *, gate=False):
    # Äußere Abmessungen der Mauer- und Toranschlüsse sind Spielmaße.
    width = 0.90 if gate else 1.18
    height = 1.36 if gate else (2.13 if era >= 8 else 1.68)
    model.frustum(0, 0, 0, width * 0.98, width * 0.98, height, width * 0.71, width * 0.72, "wall")
    model.box(0, 0, 0, width, 0.13, width, "base")
    for y in (height * 0.39, height * 0.75):
        model.box(0, y, 0, width * 0.87, 0.06, width * 0.86, "trim")
        model.box(0, y + 0.10, -width * 0.44, width * 0.16, height * 0.13, 0.10, "dark")
    roof(model, 0, height, 0, width * 0.78, width * 0.81, height * 0.29, region, era)
    model.box(0, height * 0.69, -width * 0.46, width * 0.29, height * 0.32, 0.034, "PlayerCloth")


def wall(model, era, region):
    height = 0.96 if era == 2 else 1.21
    model.frustum(0, 0, 0, 0.42, 1.06, height, 0.30, 1.06, "wall")
    model.box(0, 0, 0, 0.43, 0.09, 1.06, "base")
    model.box(0, height * 0.72, 0, 0.36, 0.055, 1.06, "roof_edge")
    for z in (-0.36, 0, 0.36):
        if region == "central_asia" or era == 2:
            model.frustum(0, height - 0.03, z, 0.30, 0.20, 0.19, 0.21, 0.15, "trim")
        else:
            model.box(0, height - 0.03, z, 0.34, 0.17, 0.18, "trim")
    model.box(-0.18, height * 0.44, 0, 0.075, 0.22, 0.18, "PlayerCloth")
    model.box(0.18, height * 0.44, 0, 0.075, 0.22, 0.18, "PlayerCloth")


def gate_leaf(model, era, region):
    # Gegenüber dem Turm versetzt, der alte gemeinsame Ursprung bleibt erhalten.
    height = 0.62 if era == 2 else 0.81
    for i in range(10):
        z = -1.96 + i * 0.158
        material = "wood" if era == 2 else "steel"
        model.frustum(0, 0, z, 0.064, 0.143, height, 0.062, 0.12, material)
    for y in (0.14, height * 0.70):
        model.box(0, y, -1.25, 0.083, 0.065, 1.59, "trim")
    model.box(0, 0.28, -1.25, 0.09, 0.24, 0.25, "PlayerCloth")


def fortress(model, era, region):
    model.box(0, 0, 0, 4.32, 0.12, 3.91, "base")
    hall(model, 0, 0.37, 2.48, 2.23, 1.27, era, region)
    for side in (-1, 1):
        x = side * 1.84
        model.box(x, 0.12, 0, 0.36, 0.78, 3.45, "wall")
        for z in (-1.62, 1.62):
            model.frustum(x, 0.12, z, 0.82, 0.77, 1.14, 0.67, 0.62, "wall")
            roof(model, x, 1.26, z, 0.67, 0.62, 0.30, region, era)
    for x in (-1.28, 1.28):
        model.box(x, 0.12, -1.65, 1.05, 0.65, 0.35, "wall")
    model.banner(0.56, 0.12, -1.30, 0.59, 0.75)


def defense(model, era, region, *, orbital=False):
    model.round(0, 0, 0, 1.52, 0.19, 1.37, "concrete", sides=12)
    model.round(0, 0.19, 0, 1.16, 0.29, 0.99, "steel", sides=10)
    lift = 1.10 if orbital else 0.48
    model.frustum(0, lift, 0, 1.47, 1.30, 0.48, 0.93, 0.99, "slate")
    model.round(0, 0.45, 0, 0.57, lift - 0.36, 0.50, "trim", sides=8)
    for x in (-0.29, 0.29):
        model.box(x, lift + 0.27, -0.65, 0.18, 0.23, 1.02, "steel")
        model.box(x, lift + 0.34, -1.15, 0.14, 0.10, 0.26, "glass" if orbital else "slate")
    roof(model, 0, lift + 0.48, 0.19, 0.85, 0.82, 0.26, region, era)
    model.box(0, lift + 0.18, 0.66, 0.52, 0.16, 0.04, "PlayerCloth")


def space_dock(model, era, region):
    model.round(0, 0, 0.19, 2.10, 0.16, 2.02, "concrete", sides=12)
    model.round(0, 0.16, -0.23, 1.20, 0.078, 1.20, "slate", sides=12)
    for x in (-1.41, 1.41):
        model.frustum(x, 0.16, 0.53, 0.57, 0.81, 1.53, 0.40, 0.57, "steel")
        model.box(x, 0.71, 0.09, 0.31, 0.46, 0.06, "glass")
    model.box(0, 1.64, 0.55, 3.19, 0.15, 0.55, "steel")
    roof(model, 0, 1.79, 0.55, 3.19, 0.65, 0.38, region, era)
    model.box(0, 1.62, 0.26, 0.95, 0.15, 0.048, "PlayerCloth")


def design(kind, model, era, region):
    if kind in ("house", "settlement", "farm", "temple", "granary", "wall", "fortress", "airport", "space_dock", "gate_leaf"):
        DIRECT[kind](model, era, region)
    elif kind in ("town_center", "capitol"):
        civic(model, era, region, grand=kind == "capitol")
    elif kind in ("university", "hospital"):
        institution(model, era, region, hospital=kind == "hospital")
    elif kind in ("barracks", "stable", "archery_range"):
        training_yard(model, era, region, kind)
    elif kind in ("dock", "naval_yard"):
        dock(model, era, region, yard=kind == "naval_yard")
    elif kind in ("factory", "siege_factory", "cyber_factory"):
        industry(model, era, region, kind)
    elif kind in ("aa_gun", "space_turret"):
        defense(model, era, region, orbital=kind == "space_turret")
    elif kind in ("tower", "gate"):
        tower(model, era, region, gate=kind == "gate")
    else:
        raise ValueError(f"Unbekannter Gebäudetyp: {kind}")


DIRECT = {
    "house": house, "settlement": settlement, "farm": farm, "temple": temple,
    "granary": granary, "wall": wall, "fortress": fortress, "airport": airport,
    "space_dock": space_dock, "gate_leaf": gate_leaf,
}
