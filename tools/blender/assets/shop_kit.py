"""Commercial zone shop kit (checklist #2), modern facades for Shops.build's shop rows.

Conventions as barangay_kit: ROBLOX-LOCAL coordinates through R(x, y, z), front = Roblox -Z, the GLB
import turns it half a turn. Palette: modern.py (muted; see design-decisions memory).

Facade language: plaster walls tinted per shop, slim graphite aluminium storefronts and windows,
flat surrounds, clean parapets with a coping, graphite sign boxes with gooseneck lamps, plain fabric
awnings tinted per shop. Interiors: laminate and oak counters, steel shelving with curated
packaging colours, and one prop set per shop type.

Output (tools/blender/exports/shop_kit.glb). Origins, unless noted, are the centre of the part the
piece replaces (so the converter places it at that part's CFrame):
  Shop_{W}x{D}x{F}_Parapet*, _Trim*, _Base     origin = shell cf (ground, footprint centre)
  SF_{w}x5.6_Frame, _Surround*                 storefront; origin = opening bottom centre, wall centre plane
  Win2_{w}x{h}_Frame, _Surround*, _Grille      upper and side windows (same origin rule)
  SDoor_5x8_Frame, _Surround*                  shop door frame (the glass Door part stays)
  ShopAwning_{w}*, ShopAwning_{w}_Frame        origin = top edge centre on the wall (B.awning's cf)
  SignBox_{w}x{h}                              origin = sign board centre
  ShopCounter_{w}                              origin = floor point (B.counter's cf)
  ShopShelf_{w}, ShopGondola_{w}               origin = floor point (B.shelf's cf)
  TellerFrame_{w}, WaitBench_10, Stanchion, ClothesRack_8.2, Washer, FoldTable, PCDesk, RepairBench,
  BarberStation, BarberChair, BakeryCase (+_Glass), PaintCans, Doormat, OpenSignBox, MenuFrame_10x3.6
  JellyMedallion, RoofSignFrame_32, Jelly, Jelly_Pedestal
  ParkingBooth (+_Glass), WheelStop, SignPost, LightPole_10
  (* = tinted per instance)
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from barangay_kit import R, face, fmt, lathe, rb, rbar, sbar  # noqa: E402  (resets the scene)
import bmesh  # noqa: E402
import bpy  # noqa: E402
import meshkit  # noqa: E402
import modern  # noqa: E402
import numpy as np  # noqa: E402
import rbx  # noqa: E402
from meshkit import Builder  # noqa: E402

M = modern.use("Shop")
M_PL = modern.plaster_material("ShopPlaster")
RNG = np.random.default_rng(707)
T = 0.8


def pick(keys):
    return keys[int(RNG.integers(0, len(keys)))]


def pl_box(b, c, s, scale=8.0):
    """Plaster box with even world UVs."""
    b.box(R(*c), (s[0], s[2], s[1]), uv=("world", scale))


def slab(b, pts, y0, y1, key):
    cx = sum(p[0] for p in pts) / len(pts)
    cz = sum(p[1] for p in pts) / len(pts)
    face(b, [(x, y1, z) for x, z in pts], (0, 1, 0), ("swatch", key))
    face(b, [(x, y0, z) for x, z in pts], (0, -1, 0), ("swatch", key))
    for i in range(len(pts)):
        (xa, za), (xb, zb) = pts[i], pts[(i + 1) % len(pts)]
        face(b, [(xa, y0, za), (xb, y0, zb), (xb, y1, zb), (xa, y1, za)], ((xa + xb) / 2 - cx, 0, (za + zb) / 2 - cz), ("swatch", key))


def rrect(w, d, r, n=3, cx=0.0, cz=0.0):
    pts = []
    for qx, qz, a0 in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        ox, oz = cx + qx * (w / 2 - r), cz + qz * (d / 2 - r)
        for i in range(n + 1):
            a = math.radians(a0 + 90 * i / n)
            pts.append((ox + r * math.cos(a), oz + r * math.sin(a)))
    return pts


def ellipsoid(b, c, s, key, subdiv=2):
    """Ellipsoid at Roblox centre c with Roblox sizes s (diameters)."""
    m = meshkit.Matrix.Translation(R(*c)) @ meshkit.Matrix.Diagonal((s[0] / 2, s[2] / 2, s[1] / 2, 1))
    verts = bmesh.ops.create_icosphere(b.bm, subdivisions=subdiv, radius=1.0, matrix=m)["verts"]
    faces = {f for v in verts for f in v.link_faces}
    b.bm.normal_update()
    b._swatch_uv(faces, key)


def smooth(obj):
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


# ------------------------------------------------------------------ shells

SHELLS = [(28, 26, 1, 14), (24, 26, 1, 14), (22, 26, 1, 14), (15, 26, 1, 14), (16, 26, 1, 14), (20, 26, 1, 14),
          (13, 26, 1, 14), (22, 26, 2, 12), (26, 26, 2, 12), (49, 36, 2, 12), (18, 20, 1, 14), (22, 20, 1, 14),
          (24, 20, 1, 14), (13, 20, 1, 14), (16, 20, 1, 14), (20, 20, 1, 14)]


def shell(W, D, floors, H):
    name = f"Shop_{W}x{D}x{floors}"
    Ht = floors * H
    hw, hd = W / 2 + T / 2, D / 2 + T / 2
    par = Builder(name + "_Parapet", M_PL)
    for sz in (-1, 1):
        pl_box(par, (0, Ht + 1.3, sz * D / 2), (W + T, 1.4, T))
    for sx in (-1, 1):
        pl_box(par, (sx * W / 2, Ht + 1.3, 0), (T, 1.4, D - T))
    tr = Builder(name + "_Trim", M_PL)
    for sx in (-1, 1):
        for sz in (-1, 1):
            pl_box(tr, (sx * W / 2, (0.6 + Ht + 2.0) / 2, sz * D / 2), (1.2, Ht + 2.0 - 0.6, 1.2))
    for sz in (-1, 1):
        pl_box(tr, (0, Ht + 2.09, sz * D / 2), (W + T + 0.3, 0.18, T + 0.3))
    for sx in (-1, 1):
        pl_box(tr, (sx * W / 2, Ht + 2.09, 0), (T + 0.3, 0.18, D - T))
    for f in range(1, floors):
        y = f * H
        for sz in (-1, 1):
            pl_box(tr, (0, y, sz * hd), (2 * hw + 0.25, 0.7, 0.25))
        for sx in (-1, 1):
            pl_box(tr, (sx * hw, y, 0), (0.25, 0.7, 2 * hd))
    base = Builder(name + "_Base", M)
    # plinth on the back and sides only (the front has its storefront and door)
    rb(base, (0, 0.3, hd), (2 * hw + 0.3, 0.6, 0.3), "concrete_dk")
    for sx in (-1, 1):
        rb(base, (sx * hw, 0.3, 0), (0.3, 0.6, 2 * hd), "concrete_dk")
    # roof deck membrane and a drain box on the parapet
    rb(base, (0, Ht + 0.62, 0), (W - T, 0.04, D - T), "concrete_dk")
    rb(base, (W / 2 - 1.5, Ht + 1.0, D / 2 + 0.55), (0.5, 0.6, 0.3), "graphite")
    rbar(base, (W / 2 - 1.5, Ht + 0.7, D / 2 + 0.6), (W / 2 - 1.5, 0.5, D / 2 + 0.6), 0.12, "graphite", segs=8)
    return [par.finish(), tr.finish(), base.finish()]


# ------------------------------------------------------------------ openings

def surround(b, w, h, sill):
    for sx in (-1, 1):
        pl_box(b, (sx * (w / 2 + 0.2), h / 2 + 0.05, -0.46), (0.4, h + 0.5, 0.12), 6.0)
    pl_box(b, (0, h + 0.2, -0.46), (w + 0.8, 0.4, 0.12), 6.0)
    if sill:
        pl_box(b, (0, -0.2, -0.46), (w + 0.8, 0.4, 0.12), 6.0)


def storefront(w, h=5.6):
    name = f"SF_{fmt(w)}x{fmt(h)}"
    fr = Builder(name + "_Frame", M)
    k = "graphite"
    for sx in (-1, 1):
        rb(fr, (sx * (w / 2 - 0.09), h / 2, -0.05), (0.18, h, 0.3), k)
    rb(fr, (0, h - 0.09, -0.05), (w, 0.18, 0.3), k)
    rb(fr, (0, 0.11, -0.05), (w, 0.22, 0.3), k)
    rb(fr, (0, h - 1.1, -0.05), (w, 0.12, 0.26), k)
    n = int(w // 4)
    for i in range(1, n + 1):
        rb(fr, (-w / 2 + i * w / (n + 1), h / 2, -0.05), (0.14, h, 0.26), k)
    rb(fr, (0, -0.06, -0.6), (w + 0.6, 0.12, 0.45), "alu")
    su = Builder(name + "_Surround", M_PL)
    surround(su, w, h, False)
    return [fr.finish(), su.finish()]


def window2(w, h, grille):
    name = f"Win2_{fmt(w)}x{fmt(h)}"
    fr = Builder(name + "_Frame", M)
    k = "graphite"
    for sx in (-1, 1):
        rb(fr, (sx * (w / 2 - 0.07), h / 2, -0.05), (0.14, h, 0.24), k)
    for y in (0.07, h - 0.07):
        rb(fr, (0, y, -0.05), (w, 0.14, 0.24), k)
    yt = h * 0.68
    rb(fr, (0, yt, -0.05), (w, 0.1, 0.22), k)
    rb(fr, (0, yt / 2, -0.05), (0.1, yt, 0.22), k)
    rb(fr, (0, -0.05, -0.58), (w + 0.4, 0.1, 0.4), "alu")
    su = Builder(name + "_Surround", M_PL)
    surround(su, w, h, False)
    out = [fr.finish(), su.finish()]
    if grille:
        gr = Builder(name + "_Grille", M)
        z = -0.82
        y = 0.25
        while y < h - 0.15:
            rb(gr, (0, y, z), (w + 0.1, 0.07, 0.05), "graphite_dk")
            y += 0.42
        for x in (-w / 2, -w / 6, w / 6, w / 2):
            rb(gr, (x, h / 2, z + 0.03), (0.08, h, 0.04), "graphite_dk")
        for sx in (-1, 1):
            for y in (0.4, h - 0.4):
                rb(gr, (sx * w / 2, y, -0.62), (0.08, 0.08, 0.36), "graphite_dk")
        out.append(gr.finish())
    return out


def shop_door(w=5.0, h=8.0):
    name = f"SDoor_{fmt(w)}x{fmt(h)}"
    fr = Builder(name + "_Frame", M)
    k = "graphite"
    for sx in (-1, 1):
        rb(fr, (sx * (w / 2 - 0.08), h / 2, -0.02), (0.16, h, 0.42), k)
    rb(fr, (0, h - 0.0, -0.02), (w, 0.24, 0.42), k)
    rb(fr, (0, 0.5, -0.1), (w, 0.2, 0.9), "alu")  # threshold
    # pull handle on the door leaf's free edge
    rbar(fr, (1.7, 3.3, -0.3), (1.7, 4.7, -0.3), 0.06, "chrome", segs=8)
    for y in (3.45, 4.55):
        rbar(fr, (1.7, y, -0.3), (1.7, y, -0.15), 0.035, "chrome", segs=6)
    su = Builder(name + "_Surround", M_PL)
    surround(su, w, h, False)
    return [fr.finish(), su.finish()]


# ------------------------------------------------------------------ awning, sign box

def shop_awning(w, depth=2.6, drop=1.6):
    cv = Builder(f"ShopAwning_{fmt(w)}", M_PL)
    ye, ze = -drop, -depth
    for off, want in ((0.0, (0, 1, -0.6)), (-0.04, (0, -1, 0.6))):
        face(cv, [(-w / 2, off, 0), (w / 2, off, 0), (w / 2, ye + off, ze), (-w / 2, ye + off, ze)], want, ("world", 4.0))
    for dz, want in ((0.0, (0, 0, -1)), (0.04, (0, 0, 1))):
        face(cv, [(-w / 2, ye, ze - 0.02 + dz), (w / 2, ye, ze - 0.02 + dz), (w / 2, ye - 0.5, ze - 0.02 + dz), (-w / 2, ye - 0.5, ze - 0.02 + dz)], want, ("world", 4.0))
    for sx in (-1, 1):
        for dx, want in ((0.0, (sx, 0, 0)), (-sx * 0.04, (-sx, 0, 0))):
            x = sx * w / 2 + dx
            face(cv, [(x, 0, 0), (x, ye, ze), (x, ye - 0.5, ze), (x, -0.5, 0)], want, ("world", 4.0))
    fr = Builder(f"ShopAwning_{fmt(w)}_Frame", M)
    rbar(fr, (-w / 2, ye - 0.04, ze + 0.04), (w / 2, ye - 0.04, ze + 0.04), 0.06, "graphite", segs=6)
    rb(fr, (0, 0.02, 0.06), (w, 0.14, 0.12), "graphite")
    arms = max(2, int(round(w / 5)) + 1)
    for i in range(arms):
        x = -w / 2 + 0.15 + i * (w - 0.3) / (arms - 1)
        rbar(fr, (x, -2.2, 0.05), (x, ye - 0.06, ze + 0.08), 0.045, "graphite", segs=6)
        rb(fr, (x, -2.2, 0.06), (0.25, 0.25, 0.08), "graphite")
    return [cv.finish(), fr.finish()]


def sign_box(w, h):
    b = Builder(f"SignBox_{fmt(w)}x{fmt(h)}", M)
    k = "graphite"
    rb(b, (0, 0, 0.22), (w + 0.7, h + 0.7, 0.1), k)
    for sy in (-1, 1):
        rb(b, (0, sy * (h / 2 + 0.14), -0.02), (w + 0.56, 0.28, 0.56), k)
    for sx in (-1, 1):
        rb(b, (sx * (w / 2 + 0.14), 0, -0.02), (0.28, h, 0.56), k)
    # gooseneck lamps over the board
    n = max(2, int(round(w / 7)))
    for i in range(n):
        x = -w / 2 + (i + 0.5) * w / n
        sbar(b, (x, h / 2 + 0.28, 0.15), (x, h / 2 + 0.95, -0.25), 0.07, k)
        sbar(b, (x, h / 2 + 0.95, -0.25), (x, h / 2 + 1.0, -0.85), 0.07, k)
        rb(b, (x, h / 2 + 0.92, -0.95), (0.55, 0.2, 0.32), k)
        rb(b, (x, h / 2 + 0.81, -0.95), (0.45, 0.03, 0.24), "led")
    return b.finish()


# ------------------------------------------------------------------ counters, shelves

def shop_counter(w):
    b = Builder(f"ShopCounter_{fmt(w)}", M)
    rb(b, (0, 0.15, 0.08), (w - 0.2, 0.3, 2.0), "graphite_dk")
    rb(b, (0, 1.85, 0.0), (w, 3.1, 2.1), "laminate")
    n = max(4, int(w / 0.34))
    for i in range(n):
        x = -w / 2 + (i + 0.5) * w / n
        rb(b, (x, 1.85, -1.08), (w / n - 0.06, 3.0, 0.08), "oak" if i % 2 == 0 else "walnut")
    rb(b, (0, 3.5, 0), (w + 0.3, 0.2, 2.5), "quartz")
    # staff side: two open shelves
    for y in (1.2, 2.3):
        rb(b, (0, y, 1.0), (w - 0.4, 0.08, 0.3), "graphite_dk")
    return b.finish()


def goods_row(b, x0, x1, y, z, depth, dense=True):
    x = x0 + 0.1
    while x < x1 - 0.35:
        r = RNG.random()
        key = pick(modern.PACKAGING)
        if r < 0.3:
            rad = float(RNG.uniform(0.17, 0.24))
            hgt = float(RNG.uniform(0.45, 0.75))
            for dz in (-0.25, 0.25):
                b.cyl(R(x + rad, y + hgt / 2, z + dz * depth), rad, hgt, segs=6, key=key)
            x += 2 * rad + 0.06
        elif r < 0.5:
            rad = float(RNG.uniform(0.14, 0.2))
            hgt = float(RNG.uniform(0.8, 1.15))
            lathe(b, x + rad, z, y, [(0, 0), (rad, 0), (rad, hgt * 0.62), (rad * 0.45, hgt * 0.82), (rad * 0.4, hgt), (0, hgt)], segs=6, key=key)
            x += 2 * rad + 0.08
        elif r < 0.8:
            wd = float(RNG.uniform(0.45, 0.9))
            hgt = float(RNG.uniform(0.6, 1.15))
            rb(b, (x + wd / 2, y + hgt / 2, z), (wd, hgt, depth * 0.85), key)
            x += wd + 0.06
        else:
            wd = float(RNG.uniform(0.6, 0.8))
            for j in range(int(RNG.integers(2, 4))):
                rb(b, (x + wd / 2, y + 0.11 + j * 0.23, z), (wd, 0.2, depth * 0.8), key if j % 2 == 0 else "pk_white")
            x += wd + 0.06
        if not dense and RNG.random() < 0.15:
            x += 0.4


def shop_shelf(w, two_sided):
    """Steel shelving on B.shelf's footprint. Wall shelf: back panel at +z, goods facing -z."""
    name = f"ShopGondola_{fmt(w)}" if two_sided else f"ShopShelf_{fmt(w)}"
    b = Builder(name, M)
    depth = 2.4 if two_sided else 1.4
    zc = 0.0 if two_sided else -0.05
    zb = 0.0 if two_sided else 0.62
    top = 5.6 if two_sided else 6.4
    rb(b, (0, top / 2 + 0.2, zb), (w, top - 0.4, 0.08), "white")
    bays = max(1, round(w / 4.5))
    for i in range(bays + 1):
        x = -w / 2 + 0.06 + i * (w - 0.12) / bays
        for zz in ((-depth / 2 + 0.06, depth / 2 - 0.06) if two_sided else (zc - depth / 2 + 0.06, zb)):
            rb(b, (x, top / 2, zz), (0.1, top, 0.1), "graphite")
    levels = [0.25 + k * 1.45 for k in range(4)] + [top - 0.05]
    for y in levels:
        rb(b, (0, y, zc), (w, 0.08, depth), "white")
        rb(b, (0, y - 0.05, zc - depth / 2 + 0.02), (w, 0.18, 0.04), "graphite")
        if two_sided:
            rb(b, (0, y - 0.05, depth / 2 - 0.02), (w, 0.18, 0.04), "graphite")
    rb(b, (0, 0.12, zc), (w, 0.24, depth - 0.1), "graphite_dk")
    for y in levels[:-1]:
        if two_sided:
            goods_row(b, -w / 2, w / 2, y + 0.04, -0.6, 1.0)
            goods_row(b, -w / 2, w / 2, y + 0.04, 0.6, 1.0)
        else:
            goods_row(b, -w / 2, w / 2, y + 0.04, -0.1, 1.1)
    goods_row(b, -w / 2 + 0.5, w / 2 - 0.5, top, zc, 0.9, dense=False)
    return b.finish()


# ------------------------------------------------------------------ interior props (origin = key part centre)

def teller_frame(w, h=3.2):
    b = Builder(f"TellerFrame_{fmt(w)}", M)
    for sx in (-1, 1):
        rb(b, (sx * (w / 2 - 0.05), 0, 0), (0.1, h, 0.22), "alu")
    rb(b, (0, h / 2 - 0.05, 0), (w, 0.1, 0.22), "alu")
    n = max(1, int(w // 3.5))
    for i in range(1, n + 1):
        rb(b, (-w / 2 + i * w / (n + 1), 0, 0), (0.08, h, 0.2), "alu")
    for i in range(n + 1):
        x = -w / 2 + (i + 0.5) * w / (n + 1)
        rb(b, (x, -h / 2 + 0.25, 0), (1.2, 0.08, 0.5), "alu")  # pass-through tray
    return b.finish()


def wait_bench(L=10.0):
    """Beam seating; origin = the old seat part's centre (seat top +0.2, floor -1.2). Sitters face -Z."""
    b = Builder(f"WaitBench_{fmt(L)}", M)
    rb(b, (0, -0.55, 0.15), (L - 0.4, 0.2, 0.3), "graphite")
    for sx in (-1, 1):
        x = sx * (L / 2 - 0.9)
        rb(b, (x, -0.85, 0.15), (0.2, 0.7, 0.2), "graphite")
        rb(b, (x, -1.16, 0.15), (0.3, 0.08, 1.6), "graphite")
    n = max(1, int(L // 3.2))
    for k in range(n):
        x = (k - (n - 1) / 2) * 3.2
        slab(b, rrect(2.7, 1.55, 0.25, cx=x), -0.05, 0.2, "fabric_dk")
        rb(b, (x, -0.2, 0.0), (2.4, 0.3, 1.2), "graphite")
        b.box(R(x, 1.0, 0.82), (2.7, 0.18, 1.5), rot=(math.radians(10), 0, 0), uv=("swatch", "fabric_dk"))
        rb(b, (x, 0.35, 0.72), (0.2, 0.6, 0.12), "graphite")
    return b.finish()


def stanchion():
    """Queue post; origin = the old post's centre (floor -1.5)."""
    b = Builder("Stanchion", M)
    lathe(b, 0, 0, -1.5, [(0, 0), (0.42, 0), (0.42, 0.06), (0.3, 0.14), (0.08, 0.18), (0.08, 2.85), (0.12, 2.88), (0.12, 3.05),
                         (0.07, 3.12), (0, 3.14)], segs=12, key="chrome")
    rb(b, (0, 1.3, -0.13), (0.1, 0.16, 0.06), "pk_navy")
    return b.finish()


def clothes_rack(L=8.2):
    """Ukay rack along Z; origin = the rail's centre (y 5.4 above ground; floor at -5.0)."""
    b = Builder(f"ClothesRack_{fmt(L)}", M)
    rbar(b, (0, 0, -L / 2), (0, 0, L / 2), 0.07, "chrome", segs=8)
    for sz in (-1, 1):
        z = sz * L / 2
        rbar(b, (0, -5.0, z), (0, 0.05, z), 0.08, "chrome", segs=8)
        rbar(b, (-0.9, -4.95, z), (0.9, -4.95, z), 0.07, "chrome", segs=6)
        for sx in (-1, 1):
            lathe(b, sx * 0.9, z, -5.0, [(0, 0), (0.12, 0), (0.12, 0.1), (0, 0.1)], segs=6, key="rubber")
    shirts = ["sage", "terracotta", "cream", "dustyblue", "mustard", "slate", "white", "dustyrose", "teal", "sand", "fabric_dk"]
    z = -L / 2 + 0.6
    while z < L / 2 - 0.4:
        key = pick(shirts)
        sbar(b, (0, 0.0, z), (0, -0.25, z), 0.03, "chrome")
        sbar(b, (-0.85, -0.45, z), (0, -0.22, z), 0.04, "ink")
        sbar(b, (0.85, -0.45, z), (0, -0.22, z), 0.04, "ink")
        rb(b, (0, -1.55, z), (1.7, 2.1, 0.12), key)
        for sx in (-1, 1):
            b.box(R(sx * 1.0, -0.75, z), (0.55, 0.11, 0.7), rot=(0, math.radians(-sx * 35), 0), uv=("swatch", key))
        z += 0.55
    return b.finish()


def washer():
    """Front-load washer, door on -Z; origin = body centre (floor -1.5)."""
    b = Builder("Washer", M)
    slab(b, rrect(2.4, 2.4, 0.18), -1.42, 1.4, "washer")
    rb(b, (0, -1.46, 0), (2.2, 0.08, 2.2), "graphite_dk")
    rb(b, (0, 1.1, -1.21), (2.2, 0.42, 0.04), "pk_white")
    rb(b, (0.6, 1.1, -1.24), (0.5, 0.18, 0.03), "screen")
    for x in (-0.3, -0.6):
        b.cyl(R(x, 1.1, -1.25), 0.07, 0.05, segs=8, key="chrome", axis="y")
    b.ring(R(0, -0.1, -1.24), 0.78, 0.6, 0.1, segs=20, key="chrome", axis="y")
    b.cyl(R(0, -0.1, -1.22), 0.62, 0.04, segs=20, key="glass", axis="y")
    rb(b, (-0.7, 0.7, -1.22), (0.6, 0.2, 0.04), "graphite")
    return b.finish()


def fold_table():
    """Laundry folding table; origin = top centre (top 3 x 0.3 x 6; floor -1.5)."""
    b = Builder("FoldTable", M)
    rb(b, (0, 0, 0), (3.0, 0.3, 6.0), "quartz")
    for sx in (-1, 1):
        for sz in (-1, 1):
            rb(b, (sx * 1.3, -0.82, sz * 2.7), (0.18, 1.35, 0.18), "graphite")
    rb(b, (0, -1.2, 0), (2.6, 0.08, 5.4), "graphite")
    for i, key in enumerate(["pk_white", "dustyblue", "sage", "cream"]):
        rb(b, (-0.5 + (i % 2) * 1.0, 0.25 + (i // 2) * 0.18, -1.5), (0.8, 0.16, 0.9), key)
    return b.finish()


def pc_desk():
    """Internet cafe desk; origin = desk top centre (3 x 0.25 x 1.6; floor -2.2). Monitor at (0, 1, 0.4);
    its screen stays a Neon part."""
    b = Builder("PCDesk", M)
    rb(b, (0, 0, 0), (3.0, 0.2, 1.6), "oak")
    for sx in (-1, 1):
        rb(b, (sx * 1.4, -1.1, 0), (0.12, 2.0, 1.5), "graphite")
    rb(b, (0, -0.6, 0.72), (2.7, 0.9, 0.06), "graphite")
    rb(b, (0, 1.0, 0.43), (2.0, 1.4, 0.12), "ink")
    rb(b, (0, 0.25, 0.5), (0.18, 0.5, 0.1), "ink")
    rb(b, (0, 0.11, 0.45), (0.8, 0.04, 0.5), "ink")
    rb(b, (0, 0.12, -0.25), (1.4, 0.05, 0.45), "ink")
    rb(b, (0.95, 0.11, -0.25), (0.25, 0.04, 0.35), "ink")
    rb(b, (1.0, -1.35, 0.15), (0.5, 1.5, 1.1), "ink")
    rb(b, (1.0, -1.0, -0.41), (0.3, 0.05, 0.02), "led")
    return b.finish()


def repair_bench():
    """Phone repair bench; origin = top centre (6 x 0.3 x 2.4; floor -2.2)."""
    b = Builder("RepairBench", M)
    rb(b, (0, 0, 0), (6.0, 0.24, 2.4), "walnut")
    rb(b, (0, 0.13, 0.1), (5.2, 0.02, 1.6), "pk_teal")  # anti-static mat
    for sx in (-1, 1):
        rb(b, (sx * 2.2, -1.1, 0.1), (1.5, 2.0, 2.2), "graphite")
        for j in range(3):
            rb(b, (sx * 2.2, -0.5 - j * 0.6, -1.01), (1.3, 0.5, 0.03), "graphite_dk")
            rb(b, (sx * 2.2, -0.5 - j * 0.6, -1.04), (0.4, 0.06, 0.03), "chrome")
    for i in range(6):
        rb(b, (-2.5 + i, 0.21, 0), (0.5, 0.06, 0.9), "screen")
        rb(b, (-2.5 + i, 0.18, 0), (0.54, 0.04, 0.94), pick(["graphite", "white", "dustyblue", "sand"]))
    rbar(b, (2.6, 0.1, 0.9), (2.6, 1.4, 0.7), 0.05, "graphite", segs=6)
    rbar(b, (2.6, 1.4, 0.7), (2.0, 1.6, 0.2), 0.05, "graphite", segs=6)
    b.ring(R(1.8, 1.55, 0.05), 0.35, 0.25, 0.08, segs=14, key="graphite", axis="z")
    return b.finish()


def barber_station():
    """Mirror station on the wall, facing -X; origin = mirror centre (floor -4.6, mirror part 0.15 x 3.2 x 2.6)."""
    b = Builder("BarberStation", M)
    for sz in (-1, 1):
        rb(b, (0.03, 0, sz * 1.38), (0.12, 3.6, 0.16), "walnut")
    for sy in (-1, 1):
        rb(b, (0.03, sy * 1.68, 0), (0.12, 0.16, 2.92), "walnut")
    rb(b, (-0.4, -2.2, 0), (0.85, 0.12, 2.8), "quartz")
    rb(b, (-0.35, -3.4, 0), (0.75, 2.3, 2.6), "walnut")
    for j in range(2):
        rb(b, (-0.73, -2.8 - j * 1.0, 0), (0.03, 0.8, 2.4), "teak_dk")
    for i, key in enumerate(["pk_blue", "pk_white", "pk_teal", "pk_kraft"]):
        lathe(b, -0.5, -0.9 + i * 0.5, -2.14, [(0, 0), (0.12, 0), (0.12, 0.45), (0.05, 0.6), (0, 0.6)], segs=6, key=key)
    rb(b, (0.0, 2.2, 0), (0.4, 0.16, 1.4), "graphite")
    rb(b, (-0.2, 2.1, 0), (0.1, 0.05, 1.2), "led")
    return b.finish()


def barber_chair():
    """Hydraulic barber chair; origin = floor (seat top 1.75, sitter faces -Z)."""
    b = Builder("BarberChair", M)
    lathe(b, 0, 0, 0, [(0, 0), (1.0, 0), (1.0, 0.08), (0.75, 0.16), (0.2, 0.22), (0.2, 1.15), (0.3, 1.2), (0, 1.25)], segs=18, key="chrome")
    slab(b, rrect(2.0, 2.0, 0.35), 1.25, 1.62, "leather")
    rb(b, (0, 1.2, 0), (1.6, 0.1, 1.6), "chrome")
    b.box(R(0, 2.75, 1.0), (1.9, 0.35, 2.2), rot=(math.radians(10), 0, 0), uv=("swatch", "leather"))
    rb(b, (0, 4.0, 1.22), (0.9, 0.5, 0.3), "leather")
    rbar(b, (0, 3.6, 1.15), (0, 3.85, 1.2), 0.06, "chrome", segs=6)
    for sx in (-1, 1):
        rb(b, (sx * 1.1, 2.25, 0.0), (0.3, 0.22, 1.8), "leather")
        sbar(b, (sx * 1.05, 1.5, -0.6), (sx * 1.1, 2.15, -0.75), 0.1, "chrome")
    sbar(b, (0, 1.3, -1.0), (0, 0.55, -1.5), 0.14, "chrome")
    rb(b, (0, 0.5, -1.65), (1.3, 0.08, 0.6), "chrome")
    return b.finish()


def bakery_case():
    """Bread display; origin = body centre (8.7 x 3 x 2, floor -1.5). Glass box above, bread inside."""
    b = Builder("BakeryCase", M)
    rb(b, (0, -1.35, 0.05), (8.5, 0.3, 1.9), "graphite_dk")
    rb(b, (0, 0.15, 0), (8.7, 2.7, 2.0), "laminate")
    n = 24
    for i in range(n):
        x = -4.35 + (i + 0.5) * 8.7 / n
        rb(b, (x, 0.1, -1.03), (8.7 / n - 0.05, 2.5, 0.07), "oak" if i % 2 == 0 else "walnut")
    rb(b, (0, 1.55, 0), (8.9, 0.12, 2.2), "quartz")
    for sx in (-1, 1):
        rb(b, (sx * 4.33, 2.15, 0), (0.06, 1.2, 2.0), "alu")
    for sy, sz in ((2.73, -0.97), (2.73, 0.97), (1.6, -0.97)):
        rb(b, (0, sy, sz), (8.7, 0.06, 0.06), "alu")
    rb(b, (0, 1.66, 0.05), (8.3, 0.04, 1.6), "steel")
    for i in range(8):
        for j in range(3):
            x = -3.6 + i * 1.03 + (j % 2) * 0.3
            z = -0.5 + j * 0.45
            key = "bread" if (i + j) % 3 else "bread_dk"
            ellipsoid(b, (x, 1.86, z), (0.62, 0.36, 0.42), key, subdiv=1)
    gl = Builder("BakeryCase_Glass", M)
    rb(gl, (0, 2.15, -1.0), (8.6, 1.16, 0.04), "glass")
    rb(gl, (0, 2.74, 0), (8.6, 0.04, 1.96), "glass")
    for sx in (-1, 1):
        rb(gl, (sx * 4.3, 2.15, 0), (0.04, 1.16, 1.96), "glass")
    return [b.finish(), gl.finish()]


def paint_cans():
    """Six paint cans in a row along +Z (1.1 apart); origin = first can's centre (floor -0.6)."""
    b = Builder("PaintCans", M)
    keys = ["sage", "terracotta", "dustyblue", "cream", "slate", "mustard"]
    for i in range(6):
        z = i * 1.1
        lathe(b, 0, z, -0.6, [(0, 0), (0.5, 0), (0.5, 1.12), (0.47, 1.18), (0, 1.18)], segs=14, key="steel")
        lathe(b, 0, z, -0.3, [(0.505, 0), (0.505, 0.55), (0.5, 0.55), (0.5, 0)], segs=14, key=keys[i])
        rbar(b, (-0.45, 0.58, z), (0.45, 0.58, z), 0.025, "chrome", segs=4)
    return b.finish()


def doormat():
    b = Builder("Doormat", M)
    slab(b, rrect(4.0, 2.2, 0.15), -0.05, 0.05, "fabric_dk")
    slab(b, rrect(3.6, 1.8, 0.12), 0.05, 0.06, "pk_kraft")
    return b.finish()


def open_sign_box():
    """Origin = the OPEN board's centre (3.3 x 1.6); frame behind it, hung from two wires."""
    b = Builder("OpenSignBox", M)
    rb(b, (0, 0, 0.12), (3.6, 1.9, 0.08), "graphite")
    for sy in (-1, 1):
        rb(b, (0, sy * 0.88, 0), (3.6, 0.14, 0.3), "graphite")
    for sx in (-1, 1):
        rb(b, (sx * 1.73, 0, 0), (0.14, 1.9, 0.3), "graphite")
        sbar(b, (sx * 1.4, 0.95, 0), (sx * 1.4, 2.4, 0), 0.03, "steel")
    return b.finish()


def menu_frame(w=10.0, h=3.6):
    b = Builder(f"MenuFrame_{fmt(w)}x{fmt(h)}", M)
    rb(b, (0, 0, 0.14), (w + 0.5, h + 0.5, 0.08), "walnut")
    for sy in (-1, 1):
        rb(b, (0, sy * (h / 2 + 0.14), 0), (w + 0.56, 0.28, 0.36), "walnut")
    for sx in (-1, 1):
        rb(b, (sx * (w / 2 + 0.14), 0, 0), (0.28, h, 0.36), "walnut")
    rb(b, (0, h / 2 + 0.4, -0.3), (w * 0.8, 0.12, 0.25), "graphite")
    rb(b, (0, h / 2 + 0.33, -0.3), (w * 0.75, 0.03, 0.18), "led")
    return b.finish()


# ------------------------------------------------------------------ JellyBig

def jelly_medallion():
    """Facade medallion, facing -Z; origin = medallion centre."""
    b = Builder("JellyMedallion", M)
    b.cyl(R(0, 0, 0), 4.0, 0.6, segs=32, key="brandgold", axis="y")
    b.cyl(R(0, 0, -0.1), 3.3, 0.7, segs=32, key="brandred", axis="y")
    for sx in (-1.2, 1.2):
        ellipsoid(b, (sx, 0.8, -0.5), (1.6, 2.0, 0.6), "white")
        ellipsoid(b, (sx, 0.7, -0.75), (0.7, 1.0, 0.4), "ink")
    for i in range(-4, 5):
        a = math.radians(i * 15)
        ellipsoid(b, (math.sin(a) * 1.5, -1.05 - math.cos(a) * 0.45 + 0.45, -0.52), (0.3, 0.3, 0.2), "ink", subdiv=1)
    return smooth(b.finish())


def roof_sign_frame():
    """Rooftop sign structure behind JellyBig's 30 x 7.6 board; origin = the old 32 x 8.4 frame's centre
    (board 0.7 in front, roof at -4.6)."""
    b = Builder("RoofSignFrame_32", M)
    rb(b, (0, 0, -0.2), (31.0, 8.0, 0.2), "graphite")
    for sy in (-1, 1):
        rb(b, (0, sy * 4.05, -0.4), (31.2, 0.3, 0.6), "graphite")
    for sx in (-1, 1):
        rb(b, (sx * 15.45, 0, -0.4), (0.3, 8.4, 0.6), "graphite")
    for x in range(-14, 15, 4):
        rb(b, (x, -0.2, 0.5), (0.3, 8.6, 0.3), "graphite")
        sbar(b, (x, -4.4, 2.6), (x, 3.6, 0.6), 0.22, "graphite")
        rb(b, (x, -4.5, 1.6), (0.5, 0.2, 2.4), "graphite_dk")
    rb(b, (0, -4.3, -1.2), (30.0, 0.12, 1.0), "steel")  # catwalk
    for x in range(-12, 13, 6):
        sbar(b, (x, -4.25, -1.6), (x, -3.2, -2.6), 0.12, "graphite")
        rb(b, (x, -3.1, -2.75), (0.7, 0.3, 0.45), "graphite")
    return b.finish()


def jelly():
    """JellyBig's mascot at scale 1, from the top of its pedestal, facing -Z."""
    b = Builder("Jelly", M)
    for sx in (-1.1, 1.1):
        ellipsoid(b, (sx, 0.4, -0.3), (1.8, 0.9, 2.4), "brandgold")
    ellipsoid(b, (0, 3.2, 0), (5.2, 5.8, 5.0), "brandred", subdiv=3)
    lathe(b, 0, 0, 0.4, [(0, 0), (2.7, 0), (2.7, 1.6), (0, 1.6)], segs=28, key="brandred")
    ellipsoid(b, (-1.2, 4.8, -1.75), (0.9, 1.4, 0.5), "cheek")
    ellipsoid(b, (0, 2.4, -1.95), (3.0, 2.6, 1.4), "cream")
    for sx in (-0.8, 0.8):
        ellipsoid(b, (sx, 4.4, -2.2), (1.3, 1.6, 0.6), "white")
        ellipsoid(b, (sx * 1.05, 4.3, -2.48), (0.6, 0.8, 0.3), "ink")
        ellipsoid(b, (sx * 1.05 - 0.12, 4.55, -2.6), (0.2, 0.2, 0.1), "white", subdiv=1)
        ellipsoid(b, (sx * 1.9, 3.6, -1.95), (0.8, 0.5, 0.3), "cheek", subdiv=1)
    for i in range(-3, 4):
        a = math.radians(i * 18)
        ellipsoid(b, (math.sin(a) * 1.1, 3.3 - math.cos(a) * 0.45 + 0.45, -2.45 + abs(math.sin(a)) * 0.2), (0.32, 0.32, 0.3), "vinyl_red", subdiv=1)
    lathe(b, 0, 0, 5.6, [(0, 0), (1.9, 0), (1.9, 0.5), (1.6, 1.0), (0.8, 1.25), (0, 1.3)], segs=24, key="brandgold")
    b.box(R(0, 5.75, -1.9), (3.2, 1.6, 0.25), rot=(math.radians(12), 0, 0), uv=("swatch", "brandgold"))
    ellipsoid(b, (0, 6.95, 0), (0.7, 0.5, 0.7), "white", subdiv=1)
    b.cyl(R(0, 6.2, -1.88), 0.55, 0.1, segs=16, key="brandred", axis="y")
    rb(b, (0.12, 6.35, -1.95), (0.18, 0.6, 0.06), "brandgold")
    rb(b, (-0.05, 6.02, -1.95), (0.5, 0.16, 0.06), "brandgold")
    for sx, hand in ((1, (3.6, 5.6, -0.6)), (-1, (-3.2, 2.0, -0.6))):
        rbar(b, (sx * 2.4, 3.4, 0), hand, 0.45, "brandred", segs=12)
        ellipsoid(b, hand, (1.3, 1.3, 1.3), "white")
    return smooth(b.finish())


def jelly_pedestal():
    b = Builder("Jelly_Pedestal", M)
    lathe(b, 0, 0, 0, [(0, 0), (3.0, 0), (3.0, 0.12), (2.9, 0.2), (2.9, 1.4), (3.0, 1.48), (3.0, 1.6), (0, 1.6)], segs=32, key="graphite")
    lathe(b, 0, 0, 0.5, [(2.92, 0), (2.92, 0.6), (2.91, 0.6), (2.91, 0)], segs=32, key="brandgold")
    return b.finish()


# ------------------------------------------------------------------ parking and paseo

def parking_booth():
    """Attendant booth; origin = ground centre. Walls on +Z and +X, a counter window on -Z, open on -X."""
    b = Builder("ParkingBooth", M)
    slab(b, rrect(4.6, 4.6, 0.25), 0.0, 0.4, "concrete")
    for c in ((1.9, 1.9), (-1.9, 1.9), (1.9, -1.9), (-1.9, -1.9)):
        rb(b, (c[0], 2.6, c[1]), (0.24, 4.4, 0.24), "graphite")
    rb(b, (0, 2.0, 1.85), (3.6, 3.2, 0.2), "laminate")
    rb(b, (1.85, 2.0, 0), (0.2, 3.2, 3.6), "laminate")
    rb(b, (0, 1.2, -1.85), (3.6, 1.6, 0.2), "laminate")
    rb(b, (0, 2.05, -1.95), (3.9, 0.1, 0.5), "oak")
    for y in (0.5, 4.75):
        for sz in (-1, 1):
            rb(b, (0, y, sz * 1.9), (4.0, 0.2, 0.2), "graphite")
            rb(b, (sz * 1.9, y, 0), (0.2, 0.2, 4.0), "graphite")
    slab(b, rrect(5.8, 5.8, 0.15), 4.85, 5.15, "graphite")
    rb(b, (0, 4.95, -2.92), (3.0, 0.5, 0.06), "pk_white")
    gl = Builder("ParkingBooth_Glass", M)
    rb(gl, (0, 3.35, -1.88), (3.6, 2.6, 0.06), "glass")
    rb(gl, (1.88, 4.2, 0), (0.06, 0.9, 3.6), "glass")
    rb(gl, (0, 4.2, 1.88), (3.6, 0.9, 0.06), "glass")
    return [b.finish(), gl.finish()]


def wheel_stop():
    b = Builder("WheelStop", M)
    slab(b, rrect(6.0, 0.7, 0.15, n=2), -0.2, 0.12, "concrete")
    slab(b, rrect(5.9, 0.55, 0.1, n=2), 0.12, 0.2, "concrete")
    for x in (-1.8, 1.8):
        rb(b, (x, 0.1, 0), (0.8, 0.22, 0.72), "mustard")
    return b.finish()


def sign_post():
    """Pole under a 4.5 x 4.5 parking sign; origin = ground."""
    b = Builder("SignPost", M)
    lathe(b, 0, 0, 0, [(0, 0), (0.35, 0), (0.35, 0.1), (0.15, 0.2), (0.15, 6.8), (0, 6.8)], segs=10, key="graphite")
    return b.finish()


def light_pole():
    """Paseo string-light pole, 10 tall; origin = ground."""
    b = Builder("LightPole_10", M)
    lathe(b, 0, 0, 0, [(0, 0), (0.45, 0), (0.45, 0.12), (0.3, 0.3), (0.2, 0.6), (0.17, 9.7), (0.24, 9.8), (0.24, 10.05), (0, 10.1)], segs=12, key="graphite")
    for a in range(4):
        t = a * math.pi / 2
        sbar(b, (0, 9.6, 0), (0.45 * math.cos(t), 9.75, 0.45 * math.sin(t)), 0.05, "graphite")
    return b.finish()


# ------------------------------------------------------------------ build everything

kit = []
for s in SHELLS:
    kit += shell(*s)
for w in (4.4, 5.4, 7.4, 9.4, 11.4, 13.4, 15.4, 17.4, 38.4):
    kit += storefront(w)
kit += window2(4.4, 4.2, False)
kit += window2(4.4, 4.2, True)[2:]  # only the grille (frame and surround are shared)
kit += window2(4.0, 4.0, True)
kit += shop_door()
for w in (5.6, 6.6, 8.6, 10.6, 12.6, 14.6, 18.6, 39.6):
    kit += shop_awning(w)
for w, h in ((10, 2.6), (12, 2.6), (13, 2.6), (15, 2.6), (17, 2.6), (19, 2.6), (21, 2.6), (23, 2.6), (25, 2.6), (46, 2.6),
             (26, 4.4), (30, 7.6), (4.5, 4.5)):
    kit.append(sign_box(w, h))
for w in (5, 7, 8, 10, 12, 14):
    kit.append(shop_counter(w))
for w in (5, 7, 8, 10, 12, 14):
    kit.append(shop_shelf(w, False))
kit.append(shop_shelf(8.2, True))
for w in (14, 10, 8, 5):
    kit.append(teller_frame(w))
kit.append(wait_bench(10.0))
kit.append(stanchion())
kit.append(clothes_rack())
kit.append(washer())
kit.append(fold_table())
kit.append(pc_desk())
kit.append(repair_bench())
kit.append(barber_station())
kit.append(barber_chair())
kit += bakery_case()
kit.append(paint_cans())
kit.append(doormat())
kit.append(open_sign_box())
kit.append(menu_frame())
kit.append(jelly_medallion())
kit.append(roof_sign_frame())
kit.append(jelly())
kit.append(jelly_pedestal())
kit += parking_booth()
kit.append(wheel_stop())
kit.append(sign_post())
kit.append(light_pole())

rbx.report(kit, "SHOP KIT")

# ---- preview 1: a storefront assembled (Shop_22x20x1 with a 11.4 storefront, door, sign, awning)
byname = {o.name: o for o in kit}
for o in kit:
    o.hide_render = True
WALL = (206, 198, 184)
prev = []


def show(name, loc=(0, 0, 0), rotz=0.0, tint=None):
    src = byname[name]
    o = src.copy()
    o.data = src.data.copy() if tint else src.data
    if tint:
        o.data.materials.clear()
        o.data.materials.append(rbx.material("_T" + name + str(tint), tint, roughness=0.85))
    o.location = loc
    o.rotation_euler = (0, 0, rotz)
    o.hide_render = False
    bpy.context.scene.collection.objects.link(o)
    prev.append(o)
    return o


wall = rbx.material("_PrevWall", WALL, roughness=0.9)
bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 7))
wb = bpy.context.active_object
wb.scale = (22.8, 20.8, 14)
wb.data.materials.append(wall)
prev.append(wb)
front = (0, 10.0, 0)  # Roblox z = -10 (front wall centre plane) -> Blender y = +10
show("Shop_22x20x1_Parapet", tint=WALL)
show("Shop_22x20x1_Trim", tint=(62, 64, 68))
show("Shop_22x20x1_Base")
show("SF_11.4x5.6_Frame", (-3.2 + 0.0, 10.0, 2.0))
show("SF_11.4x5.6_Surround", (-3.2, 10.0, 2.0), tint=(62, 64, 68))
show("SDoor_5x8_Frame", (6.5, 10.0, 0.0))
show("SDoor_5x8_Surround", (6.5, 10.0, 0.0), tint=(62, 64, 68))
show("ShopAwning_12.6", (-3.2, 10.5, 9.6), tint=(124, 146, 116))
show("ShopAwning_12.6_Frame", (-3.2, 10.5, 9.6))
show("SignBox_19x2.6", (0, 10.75, 11.8))
rbx.person((2, 14, 0))
# Blender x is mirrored seen from +Y; positions above use Roblox x directly, so the door lands left
rbx.render_preview(os.path.join(rbx.EXPORTS, "shop_kit_facade.png"), cam_pos=(10, 52, 9), look_at=(0, 8, 7), size=(1600, 1000), lens=35)
for o in prev:
    o.hide_render = True

# ---- preview 2: props in a row
row = ["ShopCounter_12", "ShopShelf_10", "ShopGondola_8.2", "WaitBench_10", "Stanchion", "ClothesRack_8.2", "Washer", "FoldTable",
       "PCDesk", "RepairBench", "BarberStation", "BarberChair", "BakeryCase", "PaintCans", "Jelly", "ParkingBooth", "WheelStop", "JellyMedallion"]
x = 0.0
for n in row:
    o = byname[n]
    lo, hi = rbx.bounds([o])
    o.location.x = x - lo[0] + 1
    o.location.z = -lo[2]
    o.hide_render = False
    if n == "BakeryCase":
        byname["BakeryCase_Glass"].location = o.location
        byname["BakeryCase_Glass"].hide_render = False
    if n == "ParkingBooth":
        byname["ParkingBooth_Glass"].location = o.location
        byname["ParkingBooth_Glass"].hide_render = False
    x += (hi[0] - lo[0]) + 2
rbx.render_preview(os.path.join(rbx.EXPORTS, "shop_kit_props.png"), cam_pos=(x / 2, 95, 14), look_at=(x / 2, 0, 3), size=(2600, 800), lens=34)
for o in kit:
    o.location = (0, 0, 0)
    o.hide_render = False
for o in prev:
    bpy.data.objects.remove(o, do_unlink=True)

rbx.save_blend("shop_kit")
rbx.export("shop_kit", kit)
