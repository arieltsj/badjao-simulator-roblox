"""Shared street furniture kit (checklist #1), built on barangay_kit's helpers.

Same conventions as barangay_kit: modelled in ROBLOX-LOCAL coordinates through R(x, y, z),
front = Roblox -Z, origin at the ground unless noted; the GLB import turns it half a turn.

Palette (its own swatch atlas, M_STREET): mostly neutrals, graphite powder-coat metal, warm
light concrete and teak, with a few muted earth accents (sage, sand, terracotta, teal, dusty
blue, mustard) that sit together as one family. Nothing saturated. Pieces marked * are baked in
warm white and tinted per instance in Roblox (SurfaceAppearance.Color) from the same family.

Output (tools/blender/exports/street_kit.glb):
  Lamp_Pole              pole, arm and LED head; the arm points to -Z (StreetLamp's facing)
  ParkBench              7-stud teak slat bench on graphite frames (City.parkBench's cf)
  Monobloc*              moulded plastic chair (DecorKit.chair's cf)
  CafeTable_Top*, CafeTable_Base, Umbrella_Canopy*, Umbrella_Pole   (DecorKit.roundTable's pos)
  StreetBin              teak-clad bin with a graphite hood (a 3.6 x 3.6 trash can footprint)
  TwinBins               two bins, sage and sand lids (replaces the sari kit's bright pair)
  Bush_A, Bush_B         opaque leafy shrubs (no alpha, so no foliage flicker)
  PlanterRound9          9-stud concrete tree planter with a teak seat cap
  PlanterBox6            6 x 1.8 x 3.2 graphite steel planter (stretched along X per use)
  Bollard                graphite light bollard (the glowing band stays a Neon part)
  Poso_Pad, Poso_Pump    hand pump on a concrete pad (the poso's cf)
  WaterTank_Stand, WaterTank_Body*   rooftop tank (B.waterTank's pos)
  Pennant*               one banderitas flag, hanging from its top edge (origin), in the XY plane
  FestoonSocket          the cap above a string-light bulb (origin = bulb centre)
  Bunting10_A, Bunting10_B   10-stud pennant strings for Area A (curated colours)
  Stoplight_Pole, Stoplight_Arm (1 stud along -Z, stretched), Stoplight_Housing (origin = centre)
  Arch_Pillar            zone arch pillar with plinth and graphite cap (City.arch pillar base)
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from barangay_kit import R, face, lathe, rb, rbar, sbar  # noqa: E402  (resets the scene)
import bmesh  # noqa: E402
import bpy  # noqa: E402
import meshkit  # noqa: E402
import numpy as np  # noqa: E402
import rbx  # noqa: E402
import textures  # noqa: E402
from meshkit import Builder  # noqa: E402

RNG = np.random.default_rng(606)

# ------------------------------------------------------------------ palette

SWATCHES = [
    ("graphite", (50, 53, 57)), ("graphite_dk", (33, 35, 38)), ("steel", (150, 152, 154)), ("teak", (146, 102, 66)),
    ("teak_dk", (110, 76, 50)), ("concrete", (196, 190, 179)), ("concrete_dk", (152, 147, 139)), ("white", (238, 236, 230)),
    ("frost", (242, 238, 228)), ("sage", (120, 140, 114)), ("sand", (198, 174, 130)), ("terracotta", (176, 100, 74)),
    ("slate", (86, 106, 124)), ("leaf", (74, 100, 58)), ("soil", (70, 58, 46)), ("black", (24, 25, 27)),
    ("rubber", (38, 38, 40)), ("castiron", (54, 70, 62)), ("mustard", (198, 158, 78)), ("teal", (66, 114, 114)),
    ("cream", (230, 222, 202)), ("dustyblue", (106, 128, 150)), ("bulb", (255, 238, 208)), ("label", (222, 218, 208)),
    ("dustyrose", (184, 134, 134)),
]
# Builder's swatch UVs look keys up in meshkit.S: point it at this atlas (same 8 x 8 grid).
meshkit.S.clear()
meshkit.S.update({n: i for i, (n, _) in enumerate(SWATCHES)})


def street_palette(cell=32, seed=61):
    n = 8
    size = n * cell
    rng = np.random.default_rng(seed)
    rgba = np.ones((size, size, 4), np.float32)
    noise = 0.93 + 0.07 * textures.fbm(size, size, 16, 16, rng, octaves=2)
    for i, (_, c) in enumerate(SWATCHES):
        r, k = divmod(i, n)
        rgba[r * cell:(r + 1) * cell, k * cell:(k + 1) * cell, :3] = np.array(c, np.float32) / 255
    rgba[..., :3] *= noise[..., None]
    return np.clip(rgba, 0, 1)


def foliage(size=512, seed=62):
    """Opaque leafy tile: a dark mottled base under ~1500 overlapping small leaves."""
    rng = np.random.default_rng(seed)
    img = np.ones((size, size, 4), np.float32)
    n = textures.fbm(size, size, 8, 8, rng, octaves=3)[..., None]
    dark, mid = np.array((34, 50, 30), np.float32) / 255, np.array((60, 84, 46), np.float32) / 255
    img[..., :3] = dark * (1 - n) + mid * n
    greens = [(58, 86, 46), (72, 100, 54), (86, 114, 62), (66, 92, 50), (98, 122, 70), (80, 104, 66)]
    for _ in range(1500):
        c = np.array(greens[int(rng.integers(0, len(greens)))], np.float32) / 255
        c = c * float(rng.uniform(0.85, 1.12))
        textures._blend_ellipse(img, float(rng.uniform(0, size)), float(rng.uniform(0, size)), float(rng.uniform(9, 15)),
                                float(rng.uniform(4, 6.5)), float(rng.uniform(0, math.pi)), np.clip(c, 0, 1), vein=True, shade=0.35)
    img[..., 3] = 1.0
    return np.clip(img, 0, 1)


M_STREET = rbx.image_material("StreetProps", rbx.save_image("street_props", street_palette()), roughness=0.6)
M_FOLIAGE = rbx.image_material("StreetFoliage", rbx.save_image("street_foliage", foliage()), roughness=0.85)


# ------------------------------------------------------------------ helpers

def slab(b, pts, y0, y1, key):
    """Prism from a convex outline [(x, z), ...] between heights y0 and y1."""
    cx = sum(p[0] for p in pts) / len(pts)
    cz = sum(p[1] for p in pts) / len(pts)
    face(b, [(x, y1, z) for x, z in pts], (0, 1, 0), ("swatch", key))
    face(b, [(x, y0, z) for x, z in pts], (0, -1, 0), ("swatch", key))
    for i in range(len(pts)):
        (xa, za), (xb, zb) = pts[i], pts[(i + 1) % len(pts)]
        mx, mz = (xa + xb) / 2 - cx, (za + zb) / 2 - cz
        face(b, [(xa, y0, za), (xb, y0, zb), (xb, y1, zb), (xa, y1, za)], (mx, 0, mz), ("swatch", key))


def rrect(w, d, r, n=3, cx=0.0, cz=0.0):
    """Rounded rectangle outline (counter-clockwise seen from above)."""
    pts = []
    for qx, qz, a0 in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        ox, oz = cx + qx * (w / 2 - r), cz + qz * (d / 2 - r)
        for i in range(n + 1):
            a = math.radians(a0 + 90 * i / n)
            pts.append((ox + r * math.cos(a), oz + r * math.sin(a)))
    return pts


def ring_slats(b, radius, y, count, width, thick, key):
    """Boards laid round a circle (a seat cap)."""
    seg = 2 * math.pi * radius / count
    for i in range(count):
        a = 2 * math.pi * (i + 0.5) / count
        rb(b, (radius * math.cos(a), y, radius * math.sin(a)), (seg - 0.06, thick, width), key, rot_y=-a + math.pi / 2)


def tilted(b, c, s, angle, key):
    """Box from a Roblox centre and size (x, y, z), tipped about X (top toward +Z for angle > 0)."""
    b.box(R(*c), (s[0], s[2], s[1]), rot=(angle, 0, 0), uv=("swatch", key))


# ------------------------------------------------------------------ lamp

def lamp():
    b = Builder("Lamp_Pole", M_STREET)
    lathe(b, 0, 0, 0, [(0, 0), (0.62, 0), (0.62, 0.16), (0.52, 0.26), (0.36, 0.45), (0.31, 0.9), (0, 0.9)], segs=16, key="graphite")
    lathe(b, 0, 0, 0.9, [(0, 0), (0.3, 0), (0.19, 12.35), (0.15, 12.5), (0, 12.5)], segs=12, key="graphite")
    rb(b, (0, 2.3, -0.29), (0.24, 0.9, 0.05), "graphite_dk")
    sbar(b, (0, 13.0, 0), (0, 13.12, -2.25), 0.16, "graphite")
    sbar(b, (0, 12.2, -0.05), (0, 12.98, -1.3), 0.08, "graphite")
    # slim LED head: tapered housing, the Bulb part is the lens under it
    rb(b, (0, 13.1, -3.0), (1.1, 0.24, 2.3), "graphite")
    rb(b, (0, 13.27, -2.95), (0.86, 0.12, 1.9), "graphite")
    rb(b, (0, 13.12, -1.85), (0.5, 0.3, 0.3), "graphite_dk")
    return b.finish()


# ------------------------------------------------------------------ seating

def park_bench():
    b = Builder("ParkBench", M_STREET)
    for x in (-2.95, 2.95):
        # one-piece flat-bar frame: front leg, seat rail, rear leg and back post
        sbar(b, (x, 0.05, -0.7), (x, 1.62, -0.66), 0.16, "graphite", d=0.3)
        sbar(b, (x, 1.62, -0.82), (x, 1.62, 0.76), 0.16, "graphite", d=0.22)
        sbar(b, (x, 0.05, 0.62), (x, 1.62, 0.7), 0.16, "graphite", d=0.3)
        sbar(b, (x, 1.62, 0.7), (x, 3.55, 1.1), 0.16, "graphite", d=0.22)
        rb(b, (x, 0.04, -0.7), (0.34, 0.08, 0.5), "graphite_dk")
        rb(b, (x, 0.04, 0.62), (0.34, 0.08, 0.5), "graphite_dk")
        # armrest
        sbar(b, (x * 1.04, 2.4, -0.72), (x * 1.04, 2.4, 0.78), 0.14, "graphite", d=0.26)
        sbar(b, (x * 1.04, 1.7, -0.66), (x * 1.04, 2.4, -0.66), 0.12, "graphite")
    for i in range(5):
        z = -0.72 + i * 0.36
        rb(b, (0, 1.75, z), (7.0, 0.13, 0.29), "teak" if i % 2 == 0 else "teak_dk")
    for i in range(3):
        t = 0.2 + i * 0.32
        y, z = 1.8 + t * 1.9, 0.72 + t * 0.4
        tilted(b, (0, y, z), (7.0, 0.42, 0.11), math.radians(12), "teak" if i % 2 == 0 else "teak_dk")
    return b.finish()


def curved_band(b, y0, y1, z0, key, half=0.98, wrap=0.24, tilt=0.2, t=0.1, n=8):
    """A strip of the chair's curved back between heights y0 and y1."""
    def pt(u, y, back):
        return (half * u, y, z0 - wrap * u * u + (y - 1.72) * tilt + (t if back else 0))
    us = [-1 + 2 * i / n for i in range(n + 1)]
    for i in range(n):
        ua, ub = us[i], us[i + 1]
        face(b, [pt(ua, y0, False), pt(ub, y0, False), pt(ub, y1, False), pt(ua, y1, False)], (0, 0, -1), ("swatch", key))
        face(b, [pt(ua, y0, True), pt(ub, y0, True), pt(ub, y1, True), pt(ua, y1, True)], (0, 0, 1), ("swatch", key))
        face(b, [pt(ua, y1, False), pt(ub, y1, False), pt(ub, y1, True), pt(ua, y1, True)], (0, 1, 0), ("swatch", key))
        face(b, [pt(ua, y0, False), pt(ub, y0, False), pt(ub, y0, True), pt(ua, y0, True)], (0, -1, 0), ("swatch", key))
    for u in (-1, 1):
        face(b, [pt(u, y0, False), pt(u, y1, False), pt(u, y1, True), pt(u, y0, True)], (u, 0, 0), ("swatch", key))


def monobloc():
    b = Builder("Monobloc", M_STREET)
    k = "white"
    slab(b, rrect(2.0, 1.95, 0.36), 1.56, 1.72, k)
    slab(b, rrect(1.8, 1.75, 0.3), 1.44, 1.56, k)
    for sx in (-1, 1):
        for sz in (-1, 1):
            sbar(b, (sx * 0.78, 1.5, sz * 0.74), (sx * 0.98, 0.0, sz * 0.96), 0.2, k, d=0.3)
            rb(b, (sx * 0.98, 0.03, sz * 0.96), (0.3, 0.06, 0.3), k)
    curved_band(b, 2.0, 2.55, 0.88, k)
    curved_band(b, 2.7, 3.1, 0.88, k)
    curved_band(b, 3.22, 3.62, 0.88, k)
    for sx in (-1, 1):
        # side posts joining seat, back bands and armrest
        sbar(b, (sx * 0.97, 1.65, 0.68), (sx * 0.97, 3.6, 1.06), 0.14, k, d=0.26)
        sbar(b, (sx * 1.02, 2.45, 0.8), (sx * 1.04, 2.45, -0.72), 0.2, k, d=0.14)
        sbar(b, (sx * 1.0, 1.7, -0.7), (sx * 1.04, 2.45, -0.74), 0.16, k, d=0.18)
    return b.finish()


def cafe_table():
    top = Builder("CafeTable_Top", M_STREET)
    lathe(top, 0, 0, 2.58, [(0, 0), (2.0, 0), (2.1, 0.06), (2.1, 0.18), (2.04, 0.22), (0, 0.22)], segs=24, key="white")
    base = Builder("CafeTable_Base", M_STREET)
    lathe(base, 0, 0, 0, [(0, 0), (1.0, 0), (1.0, 0.06), (0.9, 0.14), (0.3, 0.22), (0, 0.22)], segs=18, key="graphite")
    lathe(base, 0, 0, 0.2, [(0, 0), (0.15, 0), (0.15, 2.3), (0, 2.3)], segs=10, key="graphite")
    for i in range(4):
        a = math.pi / 2 * i + math.pi / 4
        sbar(base, (0, 2.45, 0), (0.75 * math.cos(a), 2.56, 0.75 * math.sin(a)), 0.08, "graphite")
    return [top.finish(), base.finish()]


def umbrella():
    can = Builder("Umbrella_Canopy", M_STREET)
    n, r, y_edge, y_top = 8, 3.5, 7.6, 8.55
    for i in range(n):
        a0, a1 = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
        p0 = (r * math.cos(a0), y_edge, r * math.sin(a0))
        p1 = (r * math.cos(a1), y_edge, r * math.sin(a1))
        # slight belly: a mid ring
        m0 = (r * 0.55 * math.cos(a0), y_top - 0.42, r * 0.55 * math.sin(a0))
        m1 = (r * 0.55 * math.cos(a1), y_top - 0.42, r * 0.55 * math.sin(a1))
        ap = (0, y_top, 0)
        for off, want in ((0.0, (0, 1, 0)), (-0.03, (0, -1, 0))):
            sh = lambda p: (p[0], p[1] + off, p[2])  # noqa: E731
            face(can, [sh(m0), sh(m1), sh(ap)], want, ("swatch", "white"))
            face(can, [sh(p0), sh(p1), sh(m1), sh(m0)], want, ("swatch", "white"))
        # valance
        mid = (a0 + a1) / 2
        out = (math.cos(mid), 0, math.sin(mid))
        for off in (0.0, -0.025):
            q0 = (p0[0] + out[0] * off, y_edge, p0[2] + out[2] * off)
            q1 = (p1[0] + out[0] * off, y_edge, p1[2] + out[2] * off)
            face(can, [q0, q1, (q1[0], y_edge - 0.32, q1[2]), (q0[0], y_edge - 0.32, q0[2])],
                 out if off == 0 else (-out[0], 0, -out[2]), ("swatch", "white"))
    pole = Builder("Umbrella_Pole", M_STREET)
    rbar(pole, (0, 2.8, 0), (0, 8.7, 0), 0.09, "graphite_dk", segs=8)
    lathe(pole, 0, 0, 8.6, [(0, 0), (0.16, 0), (0.16, 0.12), (0.06, 0.3), (0, 0.32)], segs=8, key="graphite_dk")
    for i in range(n):
        a = 2 * math.pi * i / n
        sbar(pole, (0, y_top - 0.08, 0), (r * 0.97 * math.cos(a), y_edge - 0.05, r * 0.97 * math.sin(a)), 0.05, "steel")
        sbar(pole, (0, 6.9, 0), (r * 0.45 * math.cos(a), y_top - 0.55, r * 0.45 * math.sin(a)), 0.04, "steel")
    return [can.finish(), pole.finish()]


# ------------------------------------------------------------------ bins

def bin_body(b, cx, w, d, h, lid_key):
    """Graphite frame, vertical teak cladding, hood with a dark slot on the front (-Z)."""
    x0, x1, z0, z1 = cx - w / 2, cx + w / 2, -d / 2, d / 2
    rb(b, (cx, 0.12, 0), (w + 0.1, 0.24, d + 0.1), "graphite_dk")
    for x in (x0 + 0.08, x1 - 0.08):
        for z in (z0 + 0.08, z1 - 0.08):
            rb(b, (x, h / 2, z), (0.16, h, 0.16), "graphite")
    nx = max(3, int(round((w - 0.3) / 0.36)))
    for i in range(nx):
        x = x0 + 0.17 + (i + 0.5) * (w - 0.34) / nx
        for z, s in ((z0 + 0.06, -1), (z1 - 0.06, 1)):
            rb(b, (x, h / 2 + 0.1, z), ((w - 0.34) / nx - 0.06, h - 0.5, 0.08), "teak" if i % 2 == 0 else "teak_dk")
    nz = max(3, int(round((d - 0.3) / 0.36)))
    for i in range(nz):
        z = z0 + 0.17 + (i + 0.5) * (d - 0.34) / nz
        for x in (x0 + 0.06, x1 - 0.06):
            rb(b, (x, h / 2 + 0.1, z), (0.08, h - 0.5, (d - 0.34) / nz - 0.06), "teak" if i % 2 == 0 else "teak_dk")
    rb(b, (cx, h + 0.06, 0), (w + 0.14, 0.12, d + 0.14), "graphite")
    slab(b, rrect(w + 0.04, d + 0.04, 0.12, cx=cx), h + 0.12, h + 0.5, lid_key)
    rb(b, (cx, h + 0.31, z0 - 0.0), (w * 0.62, 0.2, 0.06), "black")


def street_bin():
    b = Builder("StreetBin", M_STREET)
    bin_body(b, 0, 2.9, 2.9, 4.0, "graphite")
    rb(b, (0, 3.2, -1.47), (1.1, 0.42, 0.04), "sage")
    return b.finish()


def twin_bins():
    b = Builder("TwinBins", M_STREET)
    for cx, key in ((-0.98, "sage"), (0.98, "sand")):
        bin_body(b, cx, 1.86, 1.8, 3.9, key)
        rb(b, (cx, 3.1, -0.92), (0.8, 0.38, 0.04), key)
    return b.finish()


# ------------------------------------------------------------------ greenery

def bush(name, lumps, seed):
    b = Builder(name, M_FOLIAGE)
    rng = np.random.default_rng(seed)
    for (x, z, r, sq) in lumps:
        m = meshkit.Matrix.Translation(R(x, r * sq * 0.82, z)) @ meshkit.Matrix.Diagonal((r, r, r * sq, 1))
        verts = bmesh.ops.create_icosphere(b.bm, subdivisions=2, radius=1.0, matrix=m)["verts"]
        c = meshkit.Vector(R(x, r * sq * 0.82, z))
        for v in verts:
            d = v.co - c
            k = 1 + float(rng.uniform(-0.09, 0.11))
            v.co = c + d * k
            if v.co.z < 0.05:
                v.co.z = 0.05
        faces = {f for v in verts for f in v.link_faces}
        b.bm.normal_update()
        b._world_uv(faces, 3.0)
    obj = b.finish()
    for poly in obj.data.polygons:  # soft, rounded leaf masses rather than facets
        poly.use_smooth = True
    return obj


def planter_round():
    b = Builder("PlanterRound9", M_STREET)
    lathe(b, 0, 0, 0, [(3.95, 1.6), (3.95, 0.0), (4.4, 0.0), (4.5, 0.1), (4.5, 1.62), (3.95, 1.62)], segs=32, key="concrete")
    lathe(b, 0, 0, 0, [(4.52, 0.0), (4.58, 0.0), (4.58, 0.12), (4.52, 0.12)], segs=32, key="concrete_dk")
    ring_slats(b, 4.22, 1.7, 28, 0.66, 0.16, "teak")
    lathe(b, 0, 0, 1.55, [(0, 0), (3.96, 0), (3.96, 0.2), (0, 0.2)], segs=24, key="soil")
    return b.finish()


def planter_box():
    b = Builder("PlanterBox6", M_STREET)
    rb(b, (0, 0.85, 0), (6.0, 1.7, 3.2), "graphite")
    for sz in (-1, 1):
        rb(b, (0, 1.76, sz * 1.5), (6.1, 0.12, 0.3), "graphite_dk")
    for sx in (-1, 1):
        rb(b, (sx * 2.9, 1.76, 0), (0.3, 0.12, 3.3), "graphite_dk")
    rb(b, (0, 0.04, 0), (5.7, 0.08, 2.9), "black")
    rb(b, (0, 1.7, 0), (5.6, 0.1, 2.8), "soil")
    return b.finish()


# ------------------------------------------------------------------ bollard, poso, tank

def bollard():
    b = Builder("Bollard", M_STREET)
    lathe(b, 0, 0, 0, [(0, 0), (0.5, 0), (0.5, 0.08), (0.45, 0.14), (0.45, 2.25), (0, 2.25)], segs=16, key="graphite")
    for i in range(6):
        a = 2 * math.pi * i / 6
        rb(b, (0.43 * math.cos(a), 2.5, 0.43 * math.sin(a)), (0.1, 0.5, 0.1), "graphite", rot_y=-a)
    lathe(b, 0, 0, 2.75, [(0, 0), (0.47, 0), (0.47, 0.12), (0.36, 0.22), (0, 0.25)], segs=16, key="graphite")
    return b.finish()


def poso():
    pad = Builder("Poso_Pad", M_STREET)
    slab(pad, rrect(6.0, 6.0, 0.4), 0.0, 0.42, "concrete")
    slab(pad, rrect(5.8, 5.8, 0.3), 0.42, 0.5, "concrete")
    # basin: a rim round a sunken floor under the spout
    for (cx, cz, sx, sz) in ((0, -1.85, 3.4, 0.3), (0, 0.65, 3.4, 0.3), (-1.55, -0.6, 0.3, 2.2), (1.55, -0.6, 0.3, 2.2)):
        rb(pad, (cx, 0.62, cz), (sx, 0.24, sz), "concrete")
    rb(pad, (0, 0.51, -0.6), (2.8, 0.03, 2.2), "concrete_dk")
    rb(pad, (0, 0.53, -0.6), (0.5, 0.02, 0.5), "black")
    pump = Builder("Poso_Pump", M_STREET)
    k = "castiron"
    lathe(pump, 0, 1.0, 0.5, [(0, 0), (0.72, 0), (0.72, 0.18), (0.55, 0.3), (0.45, 0.5), (0.42, 3.9), (0.5, 4.0), (0.5, 4.25),
                              (0.36, 4.5), (0.12, 4.7), (0.14, 4.85), (0, 4.9)], segs=14, key=k)
    for y in (1.3, 3.2):
        lathe(pump, 0, 1.0, y, [(0, 0), (0.48, 0), (0.48, 0.12), (0, 0.12)], segs=14, key=k)
    rbar(pump, (0, 4.3, 0.75), (0, 4.0, -0.9), 0.17, k)
    rbar(pump, (0, 4.0, -0.9), (0, 3.65, -1.2), 0.14, k)
    # handle on a pivot bracket at the back
    for sx in (-0.18, 0.18):
        sbar(pump, (sx, 5.25, 1.25), (sx, 5.9, 1.4), 0.08, k)
    rbar(pump, (0, 5.9, 1.3), (0, 6.5, 3.6), 0.09, k)
    rbar(pump, (0, 6.5, 3.6), (0, 6.35, 4.1), 0.11, "graphite_dk")
    rbar(pump, (0, 5.9, 1.3), (0, 5.4, 0.7), 0.07, k)
    return [pad.finish(), pump.finish()]


def water_tank():
    st = Builder("WaterTank_Stand", M_STREET)
    for sx in (-1, 1):
        for sz in (-1, 1):
            rb(st, (sx * 1.3, 1.0, sz * 1.3), (0.24, 2.0, 0.24), "graphite")
    for y in (0.6, 1.95):
        for sz in (-1, 1):
            rb(st, (0, y, sz * 1.3), (2.84, 0.14, 0.14), "graphite")
            rb(st, (sz * 1.3, y, 0), (0.14, 0.14, 2.84), "graphite")
    body = Builder("WaterTank_Body", M_STREET)
    prof = [(0, 0), (1.6, 0), (1.8, 0.15)]
    for i in range(4):
        y = 0.4 + i * 0.9
        prof += [(1.8, y), (1.86, y + 0.12), (1.86, y + 0.3), (1.8, y + 0.42)]
    prof += [(1.8, 3.85), (1.55, 4.0), (1.1, 4.06), (1.1, 4.32), (0.9, 4.42), (0, 4.45)]
    lathe(body, 0, 0, 2.0, prof, segs=20, key="white")
    rbar(body, (1.75, 2.4, 0), (2.2, 2.4, 0), 0.12, "white")
    return [st.finish(), body.finish()]


# ------------------------------------------------------------------ flags and lights

def pennant():
    b = Builder("Pennant", M_STREET)
    for dz, want in ((0.012, (0, 0, 1)), (-0.012, (0, 0, -1))):
        face(b, [(-0.42, 0, dz), (0.42, 0, dz), (0.42, -0.1, dz), (0.0, -0.95, dz), (-0.42, -0.1, dz)], want, ("swatch", "white"))
    return b.finish()


def festoon_socket():
    b = Builder("FestoonSocket", M_STREET)
    lathe(b, 0, 0, 0.12, [(0, 0), (0.12, 0), (0.13, 0.08), (0.1, 0.26), (0.05, 0.36), (0, 0.36)], segs=8, key="black")
    return b.finish()


def bunting(name, colors, L=10.0, sag=1.2):
    """Pennant string along Z from -L/2 to L/2 (ends at y = 0), sagging in the middle."""
    b = Builder(name, M_STREET)

    def y_at(z):
        return -sag * (1 - (2 * z / L) ** 2)
    for i in range(10):
        za, zb = -L / 2 + i * L / 10, -L / 2 + (i + 1) * L / 10
        sbar(b, (0, y_at(za), za), (0, y_at(zb), zb), 0.05, "graphite_dk")
    k, z = 0, -L / 2 + 0.55
    while z < L / 2 - 0.5:
        za, zb = z - 0.32, z + 0.32
        ya, yb = y_at(za) - 0.02, y_at(zb) - 0.02
        tip = ((ya + yb) / 2 - 0.85, z)
        key = colors[k % len(colors)]
        for dx, want in ((0.015, (1, 0, 0)), (-0.015, (-1, 0, 0))):
            face(b, [(dx, ya, za), (dx, yb, zb), (dx, tip[0], tip[1])], want, ("swatch", key))
        z += 0.82
        k += 1
    return b.finish()


# ------------------------------------------------------------------ stoplight and arch

def stoplight():
    pole = Builder("Stoplight_Pole", M_STREET)
    lathe(pole, 0, 0, 0, [(0, 0), (0.8, 0), (0.8, 0.2), (0.6, 0.32), (0.45, 0.6), (0.45, 18.0), (0.5, 18.05), (0.5, 18.25),
                          (0, 18.3)], segs=14, key="graphite")
    rb(pole, (0, 4.0, -0.45), (0.5, 1.6, 0.12), "graphite_dk")
    arm = Builder("Stoplight_Arm", M_STREET)
    rbar(arm, (0, 0, 0), (0, 0, -1), 0.25, "graphite", segs=10)
    hs = Builder("Stoplight_Housing", M_STREET)
    slab(hs, rrect(1.6, 1.2, 0.18), -2.0, 2.0, "graphite")
    slab(hs, rrect(1.66, 1.26, 0.2), 1.95, 2.08, "graphite_dk")
    rb(hs, (0, 0, 0.66), (2.1, 4.5, 0.08), "graphite_dk")
    for sx in (-1, 1):
        rb(hs, (sx * 1.02, 0, 0.66), (0.06, 4.5, 0.1), "white")
    rbar(hs, (0, 2.0, 0), (0, 2.42, 0), 0.12, "graphite")
    return [pole.finish(), arm.finish(), hs.finish()]


def arch_pillar():
    b = Builder("Arch_Pillar", M_STREET)
    rb(b, (0, 0.6, 0), (3.0, 1.2, 3.0), "concrete_dk")
    rb(b, (0, 1.26, 0), (2.7, 0.12, 2.7), "concrete")
    rb(b, (0, 7.6, 0), (2.4, 12.6, 2.4), "concrete")
    for sx in (-1, 1):  # shadow grooves up each face
        rb(b, (sx * 0.5, 7.6, -1.21), (0.08, 11.6, 0.04), "concrete_dk")
        rb(b, (sx * 0.5, 7.6, 1.21), (0.08, 11.6, 0.04), "concrete_dk")
        rb(b, (-1.21, 7.6, sx * 0.5), (0.04, 11.6, 0.08), "concrete_dk")
        rb(b, (1.21, 7.6, sx * 0.5), (0.04, 11.6, 0.08), "concrete_dk")
    rb(b, (0, 14.1, 0), (2.7, 0.2, 2.7), "graphite")
    rb(b, (0, 14.45, 0), (3.0, 0.5, 3.0), "graphite")
    rb(b, (0, 14.76, 0), (2.8, 0.12, 2.8), "graphite_dk")
    return b.finish()


# ------------------------------------------------------------------ build everything

kit = []
kit.append(lamp())
kit.append(park_bench())
kit.append(monobloc())
kit += cafe_table()
kit += umbrella()
kit.append(street_bin())
kit.append(twin_bins())
kit.append(bush("Bush_A", [(0, 0, 1.4, 0.8), (1.25, 0.35, 1.05, 0.82), (-1.15, -0.25, 1.1, 0.78), (0.25, -0.95, 0.95, 0.8), (-0.4, 0.95, 0.9, 0.8), (0.9, -0.7, 0.8, 0.85), (-0.2, 0.1, 1.0, 1.05)], 71))
kit.append(bush("Bush_B", [(0, 0, 1.15, 0.85), (0.95, -0.3, 0.85, 0.82), (-0.8, 0.45, 0.85, 0.8), (0.2, 0.85, 0.75, 0.82), (-0.45, -0.75, 0.75, 0.85)], 72))
kit.append(planter_round())
kit.append(planter_box())
kit.append(bollard())
kit += poso()
kit += water_tank()
kit.append(pennant())
kit.append(festoon_socket())
kit.append(bunting("Bunting10_A", ["terracotta", "cream", "teal", "mustard", "dustyblue", "sage"]))
kit.append(bunting("Bunting10_B", ["mustard", "dustyblue", "cream", "terracotta", "sage", "teal"]))
kit += stoplight()
kit.append(arch_pillar())

rbx.report(kit, "STREET KIT")

# preview: the props in a row, tinted pieces shown in their in-game colours
TINT = {"Monobloc": (122, 144, 114), "CafeTable_Top": (232, 228, 218), "Umbrella_Canopy": (176, 100, 74),
        "WaterTank_Body": (86, 106, 124), "Pennant": (198, 158, 78)}
for o in kit:
    if o.name in TINT:
        m = rbx.material("_Prev" + o.name, TINT[o.name], roughness=0.7)
        o.data.materials.clear()
        o.data.materials.append(m)
row = ["Lamp_Pole", "ParkBench", "Monobloc", "CafeTable_Base", "StreetBin", "TwinBins", "Bush_A", "Bush_B", "PlanterRound9",
       "PlanterBox6", "Bollard", "Poso_Pad", "WaterTank_Stand", "Pennant", "Bunting10_A", "Stoplight_Pole", "Stoplight_Housing", "Arch_Pillar"]
pairs = {"CafeTable_Top": "CafeTable_Base", "Umbrella_Canopy": "CafeTable_Base", "Umbrella_Pole": "CafeTable_Base",
         "Poso_Pump": "Poso_Pad", "WaterTank_Body": "WaterTank_Stand"}
byname = {o.name: o for o in kit}
for o in kit:
    o.hide_render = o.name not in row and o.name not in pairs
x, offs = 0.0, {}
for n in row:
    o = byname[n]
    lo, hi = rbx.bounds([o])
    o.location.x = x - lo[0] + 1
    offs[n] = o.location.x
    x += (hi[0] - lo[0]) + 2
for n, host in pairs.items():
    byname[n].location.x = offs[host]
byname["Pennant"].location.z = 4
byname["Bunting10_A"].location.z = 9
byname["Stoplight_Housing"].location.z = 14
rbx.person((offs["ParkBench"], -6, 0))
rbx.render_preview(os.path.join(rbx.EXPORTS, "street_kit_preview.png"), cam_pos=(x / 2, 120, 22), look_at=(x / 2, 0, 6), size=(2600, 900), lens=34)
rbx.render_preview(os.path.join(rbx.EXPORTS, "street_kit_close.png"), cam_pos=(offs["Monobloc"] + 2, 16, 7), look_at=(offs["Monobloc"] + 2, 0, 2.5), size=(1600, 900), lens=35)
for o in kit:
    o.location.x = 0
    o.location.z = 0
    o.hide_render = False
    if o.name in TINT:
        o.data.materials.clear()
        o.data.materials.append(M_STREET)

rbx.save_blend("street_kit")
rbx.export("street_kit", kit)
