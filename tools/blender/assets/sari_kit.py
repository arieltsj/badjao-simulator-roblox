"""Sari-Sari store and compound extras kit (Area A), built on barangay_kit's helpers.

Same conventions as barangay_kit: modelled in ROBLOX-LOCAL coordinates through R(x, y, z),
front = Roblox -Z, the GLB import turns it half a turn.

Output (tools/blender/exports/sari_kit.glb):
  Sari_Trim*, Sari_Roof*, Sari_RoofTrim, Sari_Gable*   (W 26, D 22, 14 high, shed) origin = shell cf
  Win_15.4x5.6_Trim*, Win_15.4x5.6_Metal               the display window (opening bottom centre)
  Door_5x8_Trim*, Door_5x8_Leaf                        door surround and aluminium jamb only (the
                                                       Bukas Pinto glass door stays a part)
  Awning_16.6          origin = top edge at the wall centre (B.awning's cf), slopes out to -Z
  WallShelf_14, Gondola_4.2   origin = floor centre (B.shelf's cf); wall shelf goods face -Z
  SariCounter14 (+ _Glass)    origin = floor centre (B.counter's cf), customers on the -Z side;
                              grille with a serving hatch and hanging snack strips
  DrinksFridge (+ _Glass), ChestFreezer (+ _Glass), WaterRack   origin = floor, front -Z
  MysteryBox* (1 stud cube), MysteryBox_Ribbon                  origin = box centre (scaled per use)
  TwinBins             origin = ground centre (a 3.6 x 3.6 trash can footprint)
  Marker14_Stone*, Marker14_Trim   origin = ground centre of the 14 x 3.6 x 1.6 marker, front -Z
  Bunting10_A, Bunting10_B         a 10-stud string along Z (ends at y = 0), sagging 1.2
  (* = tinted per instance in Roblox with SurfaceAppearance.Color)
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from barangay_kit import (  # noqa: E402  (importing it resets the scene and makes the materials)
    M_PLASTER, M_PROPS, M_ROOF, R, architrave, face, fmt, lathe, rb, rbar, sbar, shed_roof, trim, window,
)
import numpy as np  # noqa: E402
import rbx  # noqa: E402
from meshkit import Builder  # noqa: E402

RNG = np.random.default_rng(505)
GOODS = ["red", "yellow", "blue", "green", "tangerine", "white", "lightblue", "pink", "lime", "purple", "tomato",
         "cardboard", "gold", "orange", "navy"]


def pick(keys=GOODS):
    return keys[int(RNG.integers(0, len(keys)))]


# ------------------------------------------------------------------ store front

def door_frame(w, h):
    name = f"Door_{fmt(w)}x{fmt(h)}"
    tb = Builder(name + "_Trim", M_PLASTER)
    architrave(tb, w, h, False)
    lb = Builder(name + "_Leaf", M_PROPS)
    for sx in (-1, 1):
        rb(lb, (sx * (w / 2 - 0.1), h / 2, 0), (0.2, h, 0.82), "alu")
    rb(lb, (0, h - 0.1, 0), (w, 0.2, 0.82), "alu")
    rb(lb, (0, 0.03, 0), (w, 0.06, 0.9), "darksteel")  # threshold
    return [tb.finish(), lb.finish()]


def awning(w, depth=2.6, drop=1.6):
    """Striped canvas awning with a little belly, scalloped valance, side cheeks and a steel frame."""
    b = Builder(f"Awning_{fmt(w)}", M_PROPS)
    n = max(2, int(w // 1.6))
    sw = w / n
    segs = 5

    def at(t):
        return (-drop * t - 0.18 * math.sin(math.pi * t), -depth * t)
    for i in range(n):
        key = "blue" if i % 2 == 0 else "white"
        xa, xb = -w / 2 + i * sw, -w / 2 + (i + 1) * sw
        for s in range(segs):
            (ya, za), (yb, zb) = at(s / segs), at((s + 1) / segs)
            for off, want in ((0.0, (0, 1, -0.6)), (-0.05, (0, -1, 0.6))):
                face(b, [(xa, ya + off, za), (xb, ya + off, za), (xb, yb + off, zb), (xa, yb + off, zb)], want, ("swatch", key))
        # valance: straight top, a half-round scallop at the bottom, both faces
        ye, ze = at(1.0)
        pts = [(xa, ye, ze - 0.02), (xb, ye, ze - 0.02)]
        for k in range(7):
            a = math.pi * k / 6
            pts.append((xb - (xb - xa) * (1 - math.cos(a)) / 2, ye - 0.55 - 0.32 * math.sin(a), ze - 0.02))
        for dz, want in ((0.0, (0, 0, -1)), (0.05, (0, 0, 1))):
            face(b, [(p[0], p[1], p[2] + dz) for p in pts], want, ("swatch", key))
    # side cheeks (triangles) in the end stripes' colours
    ye, ze = at(1.0)
    for sx, key in ((-1, "blue"), (1, "blue" if (n - 1) % 2 == 0 else "white")):
        x = sx * w / 2
        prof = [at(s / segs) for s in range(segs + 1)]
        for dx, want in ((0.0, (sx, 0, 0)), (-sx * 0.05, (-sx, 0, 0))):
            pts = [(x + dx, y, z) for y, z in prof] + [(x + dx, ye - 0.55, ze), (x + dx, ye - 0.55, 0.0)]
            face(b, pts, want, ("swatch", key))
    # frame: front bar and two diagonal arms back to the wall
    rbar(b, (-w / 2, ye - 0.06, ze + 0.05), (w / 2, ye - 0.06, ze + 0.05), 0.07, "darksteel", segs=6)
    for sx in (-1, 1):
        rbar(b, (sx * (w / 2 - 0.15), -2.4, 0.05), (sx * (w / 2 - 0.15), ye - 0.08, ze + 0.1), 0.06, "darksteel", segs=6)
        rb(b, (sx * (w / 2 - 0.15), -2.4, 0.06), (0.35, 0.35, 0.1), "darksteel")
    return b.finish()


# ------------------------------------------------------------------ store interior

def goods_row(b, x0, x1, y, z, depth, dense=True):
    """A row of mixed goods on a shelf level at height y, centred on z: boxes, cans, bottles, packs."""
    x = x0 + 0.1
    while x < x1 - 0.35:
        r = RNG.random()
        key = pick()
        if r < 0.3:  # cans, two deep
            rad = float(RNG.uniform(0.17, 0.24))
            hgt = float(RNG.uniform(0.45, 0.75))
            for dz in (-0.25, 0.25):
                b.cyl(R(x + rad, y + hgt / 2, z + dz * depth), rad, hgt, segs=6, key=key)
            x += 2 * rad + 0.06
        elif r < 0.5:  # bottles
            rad = float(RNG.uniform(0.14, 0.2))
            hgt = float(RNG.uniform(0.8, 1.15))
            lathe(b, x + rad, z, y, [(0, 0), (rad, 0), (rad, hgt * 0.62), (rad * 0.45, hgt * 0.82), (rad * 0.4, hgt), (0, hgt)], segs=6, key=key)
            x += 2 * rad + 0.08
        elif r < 0.8:  # boxes
            wd = float(RNG.uniform(0.45, 0.9))
            hgt = float(RNG.uniform(0.6, 1.15))
            rb(b, (x + wd / 2, y + hgt / 2, z), (wd, hgt, depth * 0.85), key)
            x += wd + 0.06
        else:  # a stack of snack packs
            wd = float(RNG.uniform(0.6, 0.8))
            k = int(RNG.integers(2, 4))
            for j in range(k):
                rb(b, (x + wd / 2, y + 0.11 + j * 0.23, z), (wd, 0.2, depth * 0.8), key if j % 2 == 0 else "white")
            x += wd + 0.06
        if not dense and RNG.random() < 0.15:
            x += 0.4


def shelf(w, two_sided):
    """Steel shelving (B.shelf's footprint): uprights, 4 levels and goods. Two-sided gondolas have the
    panel in the middle; the wall shelf has its back at +z and goods facing -z."""
    name = f"Gondola_{fmt(w)}" if two_sided else f"WallShelf_{fmt(w)}"
    b = Builder(name, M_PROPS)
    depth = 2.4 if two_sided else 1.4
    zc = 0.0 if two_sided else -0.05
    zb = 0.0 if two_sided else 0.62
    top = 5.6 if two_sided else 6.4
    rb(b, (0, top / 2 + 0.2, zb), (w, top - 0.4, 0.08), "steel")
    bays = max(1, round(w / 4.5))
    for i in range(bays + 1):
        x = -w / 2 + 0.06 + i * (w - 0.12) / bays
        for zz in ((-depth / 2 + 0.06, depth / 2 - 0.06) if two_sided else (zc - depth / 2 + 0.06, zb)):
            rb(b, (x, top / 2, zz), (0.1, top, 0.1), "darksteel")
    levels = [0.25 + k * 1.45 for k in range(4)] + [top - 0.05]
    for y in levels:
        rb(b, (0, y, zc), (w, 0.08, depth), "steel")
        rb(b, (0, y - 0.05, zc - depth / 2 + 0.02), (w, 0.18, 0.04), "white")  # price strip
        if two_sided:
            rb(b, (0, y - 0.05, depth / 2 - 0.02), (w, 0.18, 0.04), "white")
    rb(b, (0, 0.12, zc), (w, 0.24, depth - 0.1), "darksteel")  # kick plate
    for y in levels[:-1]:
        if two_sided:
            goods_row(b, -w / 2, w / 2, y + 0.04, -0.6, 1.0)
            goods_row(b, -w / 2, w / 2, y + 0.04, 0.6, 1.0)
        else:
            goods_row(b, -w / 2, w / 2, y + 0.04, -0.1, 1.1)
    # odds and ends on top
    goods_row(b, -w / 2 + 0.5, w / 2 - 0.5, top, zc, 0.9, dense=False)
    return b.finish()


def sari_counter(w):
    """Wooden counter with a glass candy display on the customer side (-z), jars on top, and the
    classic iron grille above it with a serving hatch and strips of snack sachets."""
    b = Builder(f"SariCounter{w}", M_PROPS)
    g = Builder(f"SariCounter{w}_Glass", M_PROPS)
    # body: dark wood frame, light plank back, granite-free wood top
    rb(b, (0, 1.7, 0.45), (w, 3.4, 1.3), "lightwood")
    for x in [-w / 2 + i * w / 4 for i in range(5)]:
        rb(b, (x, 1.7, -0.9), (0.25, 3.4, 0.4), "darkwood")
    rb(b, (0, 0.15, -0.65), (w, 0.3, 0.9), "darkwood")
    rb(b, (0, 3.3, -0.65), (w, 0.2, 0.9), "darkwood")
    rb(b, (0, 3.5, 0), (w + 0.3, 0.2, 2.5), "wood")
    # display: two glass shelves of candy boxes and sachets behind the glass front
    for y in (0.35, 1.85):
        rb(b, (0, y, -0.55), (w - 0.3, 0.06, 0.75), "white")
        x = -w / 2 + 0.4
        while x < w / 2 - 0.6:
            wd = float(RNG.uniform(0.5, 0.9))
            hgt = float(RNG.uniform(0.4, 0.9))
            if RNG.random() < 0.35:
                lathe(b, x + 0.25, -0.55, y + 0.03, [(0, 0), (0.25, 0), (0.25, hgt), (0.18, hgt + 0.1), (0, hgt + 0.1)], segs=6, key=pick())
                x += 0.6
            else:
                rb(b, (x + wd / 2, y + 0.03 + hgt / 2, -0.55), (wd, hgt, 0.5), pick())
                x += wd + 0.08
    for i in range(4):
        xa, xb = -w / 2 + i * w / 4 + 0.13, -w / 2 + (i + 1) * w / 4 - 0.13
        g.box(R((xa + xb) / 2, 1.75, -1.05), (xb - xa, 0.04, 3.0), uv=("swatch", "glass"))
    # candy jars (garapon) at both ends of the top
    for x in (-6.65, -5.9, 5.9, 6.65):
        y0 = 3.6
        fill = pick(["red", "yellow", "pink", "lime", "orange", "purple", "lightblue"])
        b.cyl(R(x, y0 + 0.3, -0.45), 0.3, 0.55, segs=8, key=fill)
        lathe(g, x, -0.45, y0, [(0, 0), (0.36, 0), (0.38, 0.75), (0.26, 0.9), (0, 0.9)], segs=10, key="glass")
        b.cyl(R(x, y0 + 0.97, -0.45), 0.28, 0.14, segs=10, key=pick(["red", "yellow", "blue"]))
    # a credit ledger and a calculator by the hatch
    rb(b, (1.6, 3.64, 0.3), (0.9, 0.08, 1.2), "paper")
    rb(b, (1.6, 3.69, 0.3), (0.92, 0.02, 0.05), "red")
    rb(b, (-1.7, 3.64, 0.4), (0.5, 0.08, 0.75), "charcoal")
    # grille: frame, bars every half stud, a serving hatch in the middle
    zg, y0, y1 = -1.15, 3.6, 9.0
    hatch_w, hatch_top = 3.0, 6.0
    for x in (-w / 2, w / 2, -hatch_w / 2, hatch_w / 2):
        rb(b, (x, (y0 + y1) / 2, zg), (0.25, y1 - y0, 0.25), "darkwood")
    rb(b, (0, y1, zg), (w + 0.3, 0.35, 0.35), "darkwood")
    rb(b, (0, y0 + 0.1, zg), (w, 0.2, 0.3), "darkwood")
    rb(b, (0, hatch_top, zg), (hatch_w, 0.25, 0.3), "darkwood")
    n = int(w / 0.5)
    for i in range(1, n):
        x = -w / 2 + i * w / n
        if abs(x) < hatch_w / 2 + 0.1:
            sbar(b, (x, hatch_top, zg), (x, y1, zg), 0.07, "black")
        else:
            sbar(b, (x, y0 + 0.2, zg), (x, y1, zg), 0.07, "black")
    for yy in (5.0, 7.5):
        for xa, xb in ((-w / 2, -hatch_w / 2), (hatch_w / 2, w / 2)):
            sbar(b, (xa, yy, zg), (xb, yy, zg), 0.07, "black")
    rb(b, (0, y1 + 0.75, zg), (w + 0.3, 1.2, 0.12), "lightwood")  # header board (sign goes in Roblox)
    # snack strips hanging from the top rail on the customer side
    x = -w / 2 + 0.5
    while x < w / 2 - 0.4:
        if abs(x) < hatch_w / 2 + 0.3:
            x = hatch_w / 2 + 0.5
            continue
        key = pick(["red", "yellow", "orange", "blue", "green", "pink", "purple", "lime", "tangerine"])
        sbar(b, (x, y1 - 0.1, zg - 0.12), (x, y1 - 3.0, zg - 0.12), 0.03, "white")
        for j in range(5):
            yy = y1 - 0.55 - j * 0.6
            ang = float(RNG.uniform(-0.12, 0.12))
            rb(b, (x, yy, zg - 0.16), (0.5, 0.55, 0.05), key if j % 2 == 0 else "white", rot_y=ang)
        x += 0.62
    return [b.finish(), g.finish()]


def drinks_fridge():
    b = Builder("DrinksFridge", M_PROPS)
    g = Builder("DrinksFridge_Glass", M_PROPS)
    rb(b, (0, 3.3, 0.15), (3.4, 6.6, 1.9), "white")
    rb(b, (0, 0.25, -0.95), (3.4, 0.5, 0.3), "charcoal")  # grille plinth
    rb(b, (0, 6.05, -0.95), (3.4, 1.1, 0.3), "red")  # light box
    rb(b, (0, 6.05, -1.11), (2.4, 0.55, 0.03), "white")
    for sx in (-1, 1):
        rb(b, (sx * 1.6, 3.15, -0.95), (0.2, 4.7, 0.3), "white")
    for y in (0.6, 5.42):
        rb(b, (0, y, -0.95), (3.4, 0.2, 0.3), "white")
    rbar(b, (1.25, 2.4, -1.18), (1.25, 4.4, -1.18), 0.06, "chrome", segs=6)
    for k in range(4):
        y = 0.75 + k * 1.15
        rb(b, (0, y, 0.0), (3.0, 0.05, 1.5), "steel")
        for i in range(6):
            key = pick(["red", "orange", "lime", "soy", "lightblue", "yellow", "green"])
            x = -1.2 + i * 0.48
            for dz in (-0.45, 0.15):
                lathe(b, x, dz, y + 0.03, [(0, 0), (0.17, 0), (0.17, 0.55), (0.08, 0.8), (0.07, 0.95), (0, 0.95)], segs=6, key=key)
    g.box(R(0, 3.0, -1.0), (3.0, 0.04, 4.8), uv=("swatch", "glass"))
    return [b.finish(), g.finish()]


def chest_freezer():
    b = Builder("ChestFreezer", M_PROPS)
    g = Builder("ChestFreezer_Glass", M_PROPS)
    W, D, H = 5.0, 2.6, 3.0
    rb(b, (0, 0.15, 0), (W - 0.2, 0.3, D - 0.2), "charcoal")
    rb(b, (0, 1.55, 0), (W, 2.5, D), "white")
    rb(b, (0, 1.0, -D / 2 - 0.01), (W, 0.45, 0.02), "blue")
    rb(b, (0, H - 0.1, 0), (W, 0.2, D), "white")
    for k in range(3):
        rb(b, (-W / 2 + 0.6 + k * 0.7, H - 0.1, 0), (0.55, 0.06, D - 0.6), pick(["tangerine", "pink", "lightblue", "yellow"]))
    for x in (-W / 4, W / 4):
        g.box(R(x, H + 0.02, 0), (W / 2 - 0.2, D - 0.3, 0.04), uv=("swatch", "glass"))
    rb(b, (0, H + 0.04, 0), (W - 0.1, 0.08, 0.12), "chrome")
    return [b.finish(), g.finish()]


def water_rack():
    """Steel rack of 5-gallon water jugs and an LPG cylinder beside it."""
    b = Builder("WaterRack", M_PROPS)
    for x in (-1.4, 0.2):
        for z in (-0.6, 0.6):
            rb(b, (x, 1.6, z), (0.1, 3.2, 0.1), "darksteel")
    for y in (0.3, 1.75, 3.15):
        rb(b, (-0.6, y, 0), (1.7, 0.08, 1.3), "darksteel")
    jug = [(0, 0), (0.55, 0), (0.6, 0.15), (0.6, 0.95), (0.5, 1.15), (0.2, 1.3), (0.18, 1.45), (0, 1.45)]
    for y in (0.34, 1.79):
        lathe(b, -0.6, 0.0, y, jug, segs=10, key="lightblue")
    rb(b, (-0.6, 3.25, 0), (0.9, 0.12, 0.9), "blue")  # caps crate on top
    # LPG cylinder with a collar and handle ring
    lathe(b, 1.2, 0.0, 0.0, [(0, 0), (0.55, 0.0), (0.62, 0.15), (0.62, 1.6), (0.5, 1.85), (0.22, 1.95), (0, 1.95)], segs=10, key="lpg")
    lathe(b, 1.2, 0.0, 1.95, [(0, 0), (0.28, 0), (0.28, 0.45), (0.22, 0.45), (0.22, 0.05), (0, 0.05)], segs=8, key="lpg")
    b.cyl(R(1.2, 2.1, 0), 0.1, 0.3, segs=6, key="chrome")
    return b.finish()


def mystery_box():
    body = Builder("MysteryBox", M_PROPS)
    rb(body, (0, 0, 0), (1, 1, 1), "white")
    rb(body, (0, 0.47, 0), (1.04, 0.1, 1.04), "white")  # lid rim
    rib = Builder("MysteryBox_Ribbon", M_PROPS)
    rb(rib, (0, 0, 0), (1.03, 1.03, 0.2), "gold")
    rb(rib, (0, 0, 0), (0.2, 1.03, 1.03), "gold")
    for sx in (-1, 1):
        rib.blob(R(sx * 0.2, 0.62, 0), 0.2, "gold", squash=0.6, subdiv=1)
    rib.blob(R(0, 0.58, 0), 0.09, "gold", squash=1.0, subdiv=1)
    return [body.finish(), rib.finish()]


def twin_bins():
    """Two swinging bins (green and yellow) on a steel frame under a little hood, park style."""
    b = Builder("TwinBins", M_PROPS)
    for sx in (-1, 1):
        rbar(b, (sx * 1.7, 0, 0), (sx * 1.7, 4.4, 0), 0.09, "darksteel", segs=8)
        rb(b, (sx * 1.7, 0.05, 0), (0.6, 0.1, 0.6), "concrete")
    rbar(b, (-1.75, 2.9, 0), (1.75, 2.9, 0), 0.06, "darksteel", segs=6)
    rb(b, (0, 4.45, 0), (3.8, 0.12, 1.9), "green")
    rb(b, (0, 4.36, -0.93), (3.8, 0.25, 0.06), "green")
    for x, key in ((-0.83, "green"), (0.83, "yellow")):
        hb, ht = 0.62, 0.76
        y0, y1 = 0.6, 3.3
        prof_pts = [(-hb, y0, -hb), (hb, y0, -hb), (hb, y0, hb), (-hb, y0, hb)]
        top_pts = [(-ht, y1, -ht), (ht, y1, -ht), (ht, y1, ht), (-ht, y1, ht)]
        outs = [(0, 0, -1), (1, 0, 0), (0, 0, 1), (-1, 0, 0)]
        for k in range(4):
            k2 = (k + 1) % 4
            a, c = prof_pts[k], prof_pts[k2]
            d, e = top_pts[k2], top_pts[k]
            pts = [(x + p[0], p[1], p[2]) for p in (a, c, d, e)]
            face(b, pts, outs[k], ("swatch", key))
            pts_in = [(x + p[0] * 0.92, p[1] + (0.08 if p[1] < 2 else 0), p[2] * 0.92) for p in (a, c, d, e)]
            face(b, pts_in, tuple(-v for v in outs[k]), ("swatch", "charcoal"))
        face(b, [(x + p[0], p[1], p[2]) for p in prof_pts], (0, -1, 0), ("swatch", key))
        rb(b, (x, y1 + 0.05, 0), (2 * ht + 0.08, 0.1, 2 * ht + 0.08), key)  # rim
        rb(b, (x, 2.1, -0.71), (0.8, 0.9, 0.03), "white")  # label plate
        rb(b, (x, 2.9, 0), (0.25, 0.25, 1.75), "darksteel")  # pivot collar
    return b.finish()


def marker14():
    """Stone monument for a 14 x 3.6 x 1.6 marker: base step, body, raised panel frame for the sign,
    capstone, end piers with caps, and planters at both ends."""
    s = Builder("Marker14_Stone", M_PLASTER)
    t = Builder("Marker14_Trim", M_PROPS)
    uv = ("world", 6.0)
    rb(s, (0, 2.0, 0), (13.6, 3.2, 1.6), uv=uv)
    for sx in (-1, 1):
        rb(s, (sx * 7.25, 2.2, 0), (1.3, 3.6, 2.0), uv=uv)
    rb(t, (0, 0.22, 0), (17.0, 0.44, 2.8), "granite")
    rb(t, (0, 3.75, 0), (13.8, 0.3, 1.9), "granite")
    rb(t, (0, 3.95, 0), (13.4, 0.12, 1.6), "granite")
    for sx in (-1, 1):
        rb(t, (sx * 7.25, 4.1, 0), (1.6, 0.3, 2.3), "granite")
        lathe(t, sx * 7.25, 0, 4.25, [(0, 0), (0.5, 0), (0.5, 0.15), (0.3, 0.35), (0.12, 0.7), (0, 0.75)], segs=8, key="granite")
    # frame round the sign (sign: 12 x 2 at y 2.2, z -0.95)
    for y in (1.0, 3.4):
        rb(t, (0, y, -0.86), (12.8, 0.25, 0.14), "gold")
    for sx in (-1, 1):
        rb(t, (sx * 6.3, 2.2, -0.86), (0.25, 2.65, 0.14), "gold")
    # planters with snake plants and flowers
    for sx in (-1, 1):
        x = sx * 9.4
        rb(t, (x, 0.85, 0), (2.2, 0.9, 2.2), "concrete")
        rb(t, (x, 1.32, 0), (2.0, 0.06, 2.0), "soy")
        for k in range(7):
            a = 2 * math.pi * k / 7
            lx, lz = x + 0.45 * math.cos(a), 0.45 * math.sin(a)
            tip = (lx + 0.25 * math.cos(a), 2.4 + float(RNG.uniform(0, 0.8)), lz + 0.25 * math.sin(a))
            sbar(t, (lx, 1.3, lz), tip, 0.14, "leaf" if k % 2 else "darkleaf", d=0.04)
        for k in range(5):
            a = 2 * math.pi * k / 5 + 0.3
            t.blob(R(x + 0.8 * math.cos(a), 1.5, 0.8 * math.sin(a)), 0.18, "pink" if k % 2 else "red", squash=0.7, subdiv=1)
    return [s.finish(), t.finish()]


BUNTING_A = ["red", "yellow", "blue", "white", "green", "pink", "tangerine", "purple"]
BUNTING_B = ["blue", "white", "red", "yellow", "lime", "lightblue", "orange", "pink"]


def bunting(name, colors, L=10.0, sag=1.2):
    """String of pennants along Z from -L/2 to L/2 (ends at y = 0), sagging in the middle."""
    b = Builder(name, M_PROPS)

    def y_at(z):
        return -sag * (1 - (2 * z / L) ** 2)
    n = 10
    for i in range(n):
        za, zb = -L / 2 + i * L / n, -L / 2 + (i + 1) * L / n
        sbar(b, (0, y_at(za), za), (0, y_at(zb), zb), 0.05, "charcoal")
    k = 0
    z = -L / 2 + 0.55
    while z < L / 2 - 0.5:
        za, zb = z - 0.36, z + 0.36
        ya, yb = y_at(za) - 0.02, y_at(zb) - 0.02
        tip = (0.08 * (1 if k % 2 else -1), (ya + yb) / 2 - 0.95, z)
        key = colors[k % len(colors)]
        for dx, want in ((0.015, (1, 0, 0)), (-0.015, (-1, 0, 0))):  # apart, or finish() welds them into one
            face(b, [(dx, ya, za), (dx, yb, zb), (tip[0] + dx, tip[1], tip[2])], want, ("swatch", key))
        z += 0.82
        k += 1
    return b.finish()


# ------------------------------------------------------------------ build everything

kit = []
kit.append(trim("Sari_Trim", 26, 22, 1, 14))
kit += shed_roof("Sari", 26, 22, 14)
kit += window(15.4, 5.6, True)
kit += door_frame(5, 8)
kit.append(awning(16.6))
kit.append(shelf(14, False))
kit.append(shelf(4.2, True))
kit += sari_counter(14)
kit += drinks_fridge()
kit += chest_freezer()
kit.append(water_rack())
kit += mystery_box()
kit.append(twin_bins())
kit += marker14()
kit.append(bunting("Bunting10_A", BUNTING_A))
kit.append(bunting("Bunting10_B", BUNTING_B))

rbx.report(kit, "SARI KIT")

# preview: the props in a row
row = ["Awning_16.6", "WallShelf_14", "Gondola_4.2", "SariCounter14", "SariCounter14_Glass", "DrinksFridge", "DrinksFridge_Glass",
       "ChestFreezer", "WaterRack", "MysteryBox", "MysteryBox_Ribbon", "TwinBins", "Marker14_Stone", "Marker14_Trim", "Bunting10_A"]
byname = {o.name: o for o in kit}
for o in kit:
    o.hide_render = o.name not in row
pairs = {"SariCounter14_Glass": "SariCounter14", "DrinksFridge_Glass": "DrinksFridge", "MysteryBox_Ribbon": "MysteryBox", "Marker14_Trim": "Marker14_Stone"}
x = 0.0
offs = {}
for n in row:
    o = byname[n]
    if n in pairs:
        o.location.x = offs[pairs[n]]
        continue
    lo, hi = rbx.bounds([o])
    o.location.x = x - lo[0] + 1
    offs[n] = o.location.x
    x += (hi[0] - lo[0]) + 2
byname["Bunting10_A"].location.z = 9
rbx.person((x / 2, 6, 0))
rbx.render_preview(os.path.join(rbx.EXPORTS, "sari_kit_preview.png"), cam_pos=(x / 2, 70, 16), look_at=(x / 2, 0, 3), size=(2200, 800), lens=40)
for o in kit:
    o.location.x = 0
    o.location.z = 0
    o.hide_render = False

rbx.save_blend("sari_kit")
rbx.export("sari_kit", kit)
