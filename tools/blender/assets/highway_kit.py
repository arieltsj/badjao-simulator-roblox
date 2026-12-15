"""Highway zone kit (checklist #4): Food Park, TODA terminal, barangay yard, and the covered
footbridge over the highway (widened to a 12-stud walkway).

ROBLOX-LOCAL coordinates through plaza.R; front = -Z; the GLB import turns it half a turn.
Palette: plaza.py (modern muted family).

Output (tools/blender/exports/highway_kit.glb). Origins are the builder's own anchor:
  PicnicTable           TownAreas.picnicTable's cf (centre at ground, long along X)
  Hugasan               the food park sink (centre at ground, users stand on -Z)
  HubPlanter            TownAreas.courtHub's h (planter centre at ground)
  LightPost13           TownAreas.post's base
  DispatchBooth         TownAreas.todaTerminal's dc (B.shell centre at ground, -Z = window)
  WaitingShed27         the TODA waiting shed's sc (ground, -Z = the queue side)
  JeepneyShed25, JeepneyShed25_Glass
                        the jeepney stop's sc (sidewalk level, -Z = the bay)
  Generator             the Generator part's centre at ground
  SignFrame_<w>x<h>     a B.sign / B.menuBoard Board's CFrame (board face -Z)
  Footbridge_Span       Town.overpass deck centre at ground (x along the bridge, -Z = north)
  Footbridge_Stair      a stair's top edge at ground (runs down along +Z)
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import rbx  # noqa: E402

rbx.reset()
import plaza  # noqa: E402
from meshkit import Builder  # noqa: E402
from plaza import Frame, arch_wall, face, finish, lathe, prism2, rb, rbar, rbox, sbar  # noqa: E402

M = plaza.use("Highway")


def fmt(v):
    return ("%.2f" % v).rstrip("0").rstrip(".")


# ------------------------------------------------------------------ food park

def picnic_table():
    b = Builder("PicnicTable", M)
    for k in range(5):
        z = -1.6 + 0.29 + k * 0.655
        rb(b, (0, 2.74, z), (10, 0.28, 0.58), "teak")
    for s in (-1, 1):
        for k in range(2):
            rb(b, (0, 1.6, s * (2.32 + k * 0.58)), (10, 0.26, 0.54), "teak")
    for x in (-3.8, 3.8):
        sbar(b, (x, 2.52, -1.45), (x, 2.52, 1.45), 0.16, "graphite")
        sbar(b, (x, 1.38, -3.1), (x, 1.38, 3.1), 0.16, "graphite")
        for s in (-1, 1):
            sbar(b, (x, 0.08, s * 2.4), (x, 2.5, s * 0.45), 0.18, "graphite")
            rb(b, (x, 0.04, s * 2.45), (0.4, 0.08, 0.5), "graphite_dk")
    sbar(b, (-3.8, 1.38, 0), (3.8, 1.38, 0), 0.14, "graphite")
    return finish(b)


def hugasan():
    b = Builder("Hugasan", M)
    rb(b, (0, 0.15, 0), (9.7, 0.3, 2.2), "graphite_dk")
    rb(b, (0, 1.75, -0.05), (10, 2.9, 2.3), "cream")
    for x in range(-4, 5):
        rb(b, (x * 1.1, 1.75, -1.21), (0.03, 2.6, 0.02), "concrete")
    # top slab around the trough
    rb(b, (0, 3.3, -1.075), (10.4, 0.3, 0.65), "white")
    rb(b, (0, 3.3, 0.925), (10.4, 0.3, 0.95), "white")
    for s in (-1, 1):
        rb(b, (s * 4.9, 3.3, -0.15), (0.6, 0.3, 1.2), "white")
    rb(b, (0, 2.82, -0.15), (9.2, 0.06, 1.2), "steel")
    for s in (-1, 1):
        rb(b, (0, 3.1, -0.15 + s * 0.58), (9.2, 0.56, 0.04), "steel")
        rb(b, (s * 4.58, 3.1, -0.15), (0.04, 0.56, 1.2), "steel")
    # tiled backsplash up to the sign, graphite cap
    rb(b, (0, 5.35, 1.65), (10.4, 3.8, 0.3), "tile_teal")
    for y in (3.95, 4.6, 5.25, 5.9, 6.55):
        rb(b, (0, y, 1.49), (10.4, 0.03, 0.02), "white")
    for x in range(-5, 6):
        rb(b, (x * 0.95, 5.35, 1.49), (0.03, 3.8, 0.02), "white")
    rb(b, (0, 7.33, 1.6), (10.6, 0.16, 0.5), "graphite")
    for x in (-3, 0, 3):
        rb(b, (x, 4.45, 1.46), (0.36, 0.36, 0.08), "steel")
        rbar(b, (x, 4.45, 1.46), (x, 4.45, 0.82), 0.07, "steel", segs=8)
        rbar(b, (x, 4.48, 0.85), (x, 4.12, 0.85), 0.06, "steel", segs=8)
        rbar(b, (x, 4.7, 1.3), (x, 4.7, 1.0), 0.05, "steel", segs=6)
        rb(b, (x, 4.7, 0.98), (0.4, 0.08, 0.1), "steel")
    return finish(b)


def hub_planter():
    b = Builder("HubPlanter", M)
    lathe(b, 0, 0, 0, [(8.0, 0), (8.0, 1.7), (8.25, 1.78), (8.25, 2.05), (7.15, 2.05), (7.15, 1.88), (0, 1.88)], segs=48, key="concrete", smooth=False)
    lathe(b, 0, 0, 0, [(8.06, 0.0), (8.06, 0.2), (0, 0.2)], segs=48, key="concrete_dk")
    lathe(b, 0, 0, 1.88, [(7.15, 0.02), (0, 0.02)], segs=48, key="wood_dk")  # outer -> centre faces up
    # teak seat ring in 16 boards
    for k in range(16):
        a0 = 2 * math.pi * k / 16 + 0.012
        a1 = 2 * math.pi * (k + 1) / 16 - 0.012
        quad = [(math.cos(a0) * 8.18, math.sin(a0) * 8.18), (math.cos(a1) * 8.18, math.sin(a1) * 8.18),
                (math.cos(a1) * 7.3, math.sin(a1) * 7.3), (math.cos(a0) * 7.3, math.sin(a0) * 7.3)]
        cx = sum(p[0] for p in quad) / 4
        cz = sum(p[1] for p in quad) / 4
        top = [(x, 2.25, z) for x, z in quad]
        bot = [(x, 2.05, z) for x, z in quad]
        face(b, top, (0, 1, 0), ("swatch", "teak"))
        for i in range(4):
            p0, p1 = quad[i], quad[(i + 1) % 4]
            out = ((p0[0] + p1[0]) / 2 - cx, 0, (p0[1] + p1[1]) / 2 - cz)
            face(b, [bot[i], bot[(i + 1) % 4], top[(i + 1) % 4], top[i]], out, ("swatch", "teak"))
    return finish(b)


def light_post():
    b = Builder("LightPost13", M)
    lathe(b, 0, 0, 0, [(0.5, 0), (0.5, 0.12), (0.26, 0.22), (0.2, 0.4), (0.17, 12.55), (0.24, 12.65), (0.24, 12.95), (0.1, 13.05), (0, 13.05)], segs=10, key="graphite", smooth=True)
    for a in (0, math.pi / 2):
        rbar(b, (math.cos(a) * -0.5, 12.72, math.sin(a) * -0.5), (math.cos(a) * 0.5, 12.72, math.sin(a) * 0.5), 0.05, "graphite", segs=6)
    return finish(b)


# ------------------------------------------------------------------ TODA terminal

def dispatch_booth():
    b = Builder("DispatchBooth", M)
    W_ = ("swatch", "white")
    rb(b, (0, 0.12, 0), (7.2, 0.24, 6.2), "concrete_dk")
    rb(b, (0, 0.41, 0), (5.2, 0.02, 4.2), "cream")
    arch_wall(b, Frame((0, 0, -2.5), (1, 0, 0), (0, 0, -1)), -3.4, 3.4, 0, 8, 0.8, [{"x": 0, "w": 4, "y": 3, "h": 3, "round": False}], W_, ends=False)
    arch_wall(b, Frame((0, 0, 2.5), (1, 0, 0), (0, 0, 1)), -3.4, 3.4, 0, 8, 0.8, [], W_, ends=False)
    arch_wall(b, Frame((-3, 0, 0), (0, 0, 1), (-1, 0, 0)), -2.1, 2.1, 0, 8, 0.8, [{"x": 0, "w": 2.6, "y": 0, "h": 7, "round": False}], W_, ends=False)
    arch_wall(b, Frame((3, 0, 0), (0, 0, 1), (1, 0, 0)), -2.1, 2.1, 0, 8, 0.8, [], W_, ends=False)
    for sx in (-1, 1):
        for sz in (-1, 1):
            rb(b, (sx * 3, 4.0, sz * 2.5), (1.5, 8.0, 1.5), "slate")
    # window: graphite frame, sill, inside counter
    for sx in (-1, 1):
        rb(b, (sx * 2.06, 4.5, -2.92), (0.14, 3.1, 0.12), "graphite")
    rb(b, (0, 6.03, -2.92), (4.26, 0.14, 0.12), "graphite")
    rb(b, (0, 2.9, -3.05), (4.8, 0.14, 0.62), "graphite")
    rb(b, (0, 3.0, -1.88), (4.0, 0.12, 0.5), "teak")
    # door frame (open doorway on the left side)
    for sz in (-1, 1):
        rb(b, (-3.43, 3.5, sz * 1.37), (0.06, 7.0, 0.16), "graphite")
    rb(b, (-3.43, 7.06, 0), (0.06, 0.14, 2.9), "graphite")
    rb(b, (-3.43, 0.3, 0), (0.06, 0.12, 2.6), "graphite")
    # ceiling slab, mono-pitch roof rising to the front, gables, fascia
    rb(b, (0, 8.3, 0), (6.8, 0.6, 5.8), "white")
    rbox(b, ((0, 10.1, 0), (0, math.radians(20.56), 0)), (9.0, 0.3, 8.54), "slate")
    for sx in (-1, 1):
        prism2(b, Frame((sx * 3, 0, 0), (0, 0, 1), (1, 0, 0)), [(-2.9, 8.6), (2.9, 8.6), (2.9, 8.85), (-2.9, 11.0)], -0.4, 0.4, W_)
    rb(b, (0, 11.42, -4.02), (9.2, 0.55, 0.22), "graphite")
    # stool and a wall clock inside
    lathe(b, 0.8, 0.6, 0.42, [(0.3, 0), (0.3, 0.05), (0.06, 0.1), (0.06, 2.05), (0.42, 2.1), (0.42, 2.25), (0, 2.25)], segs=10, key="graphite")
    b.cyl(plaza.R(0, 6.4, 2.09), 0.45, 0.06, segs=16, key="board", axis="y")
    return finish(b)


def shelter(name, W, px, pz, roof_y, roof_z, roof_d, slab, back):
    b = Builder(name, M)
    y0 = 0.0
    if slab:
        rb(b, (0, 0.3, roof_z), (W, 0.3, roof_d), "concrete")
        rb(b, (0, 0.47, roof_z - roof_d / 2 + 0.25), (W, 0.04, 0.3), "mustard")
        y0 = 0.45
    tilt = math.radians(-6)
    for x in px:
        for z in pz:
            rb(b, (x, y0, z), (0.9, 0.12, 0.9), "graphite_dk")
            ztop = roof_y - 0.3 - (z - roof_z) * math.tan(tilt)
            rb(b, (x, (y0 + ztop) / 2, z), (0.5, ztop - y0, 0.5), "graphite")
    # beams along the front and back posts
    for z in pz:
        ytop = roof_y - 0.42 - (z - roof_z) * math.tan(tilt)
        rb(b, (0, ytop, z), (W - 1.2, 0.36, 0.36), "graphite")
    # roof slab: slate top, warm teak soffit, graphite fascia
    rbox(b, ((0, roof_y + 0.1, roof_z), (0, tilt, 0)), (W, 0.22, roof_d), "slate")
    rbox(b, ((0, roof_y - 0.06, roof_z), (0, tilt, 0)), (W - 0.4, 0.1, roof_d - 0.4), "teak")
    for k in range(int(W / 0.9)):
        x = -W / 2 + 0.6 + k * 0.9
        rbox(b, ((x, roof_y - 0.13, roof_z), (0, tilt, 0)), (0.05, 0.04, roof_d - 0.5), "teak_dk")
    for s in (-1, 1):
        zz = roof_z + s * roof_d / 2
        yy = roof_y - s * (roof_d / 2) * math.tan(tilt)
        rb(b, (0, yy + 0.02, zz + s * 0.05), (W + 0.1, 0.42, 0.12), "graphite")
    if back:
        bz = back
        for x in (-11.5, -5.75, 0, 5.75, 11.5):
            rb(b, (x, 4.9, bz), (0.14, 5.2, 0.14), "graphite")
        for y in (2.4, 7.5):
            rb(b, (0, y, bz), (23.2, 0.14, 0.14), "graphite")
        g = Builder(name + "_Glass", M)
        rb(g, (0, 4.95, bz), (23, 5.0, 0.06), "mirror")
        return [finish(b), finish(g)]
    return [finish(b)]


def generator():
    b = Builder("Generator", M)
    rb(b, (0, 0.45, 0), (3.9, 0.3, 6.9), "graphite_dk")
    rb(b, (0, 2.15, 0), (3.9, 3.1, 6.9), "sage")
    rb(b, (0, 3.77, 0), (4.0, 0.14, 7.0), "sage")
    for k in range(7):
        rb(b, (1.96, 1.25 + k * 0.33, 0.4), (0.04, 0.12, 4.6), "graphite")
    for s in (-1, 1):
        for k in range(5):
            rb(b, (0, 1.4 + k * 0.36, s * 3.46), (3.0, 0.12, 0.04), "graphite")
    rb(b, (-0.9, 2.6, -3.47), (1.4, 1.1, 0.04), "graphite_dk")
    rb(b, (-0.9, 2.75, -3.5), (0.9, 0.35, 0.02), "mirror")
    rbar(b, (1.0, 3.84, 2.4), (1.0, 4.8, 2.4), 0.2, "steel", segs=10)
    lathe(b, 1.0, 2.4, 4.8, [(0.2, 0), (0.28, 0.05), (0.28, 0.25), (0, 0.25)], segs=10, key="graphite")
    for z in (-2.6, 2.6):
        b.ring(plaza.R(0, 4.0, z), 0.32, 0.22, 0.08, segs=12, key="graphite", axis="x")
    for s in (-1, 1):
        for z in (-3.0, 3.0):
            rb(b, (s * 1.2, 0.15, z), (0.5, 0.3, 0.5), "rubber")
    return finish(b)


# ------------------------------------------------------------------ sign frames

SIGNS = [(14, 1.6, 0.3), (34, 3.2, 0.3), (12, 1.6, 0.3), (6, 1, 0.3), (7, 1.6, 0.3), (6, 1.2, 0.3),
         (3.6, 1.6, 0.3), (3, 0.7, 0.3), (7, 4, 0.2)]


def sign_frame(w, h, t):
    b = Builder(f"SignFrame_{fmt(w)}x{fmt(h)}", M)
    e = 0.16
    z0, z1 = -t / 2 - 0.06, t / 2 + 0.14
    zc, d = (z0 + z1) / 2, z1 - z0
    rb(b, (0, h / 2 + e / 2, zc), (w + 2 * e, e, d), "graphite")
    rb(b, (0, -h / 2 - e / 2, zc), (w + 2 * e, e, d), "graphite")
    for s in (-1, 1):
        rb(b, (s * (w / 2 + e / 2), 0, zc), (e, h, d), "graphite")
    rb(b, (0, 0, t / 2 + 0.07), (w, h, 0.14), "graphite_dk")
    return finish(b)


# ------------------------------------------------------------------ footbridge

FB_L, FB_W, FB_Y = 98.0, 12.0, 20.0
FB_PIERS = (-27.0, 2.0, 31.0)
FB_STAIR_X = 43.0  # stair centres at +-43, stairs 11 wide
FB_POSTS = [-47.0 + i * 94.0 / 8 for i in range(9)]


def railing(b, a, c):
    """Railing from a to c (Roblox-local points at deck level)."""
    ax, az = a
    cx, cz = c
    ln = math.hypot(cx - ax, cz - az)
    n = max(1, round(ln / 2.0))
    y = FB_Y
    for i in range(n + 1):
        t = i / n
        x, z = ax + (cx - ax) * t, az + (cz - az) * t
        rb(b, (x, y + 1.8, z), (0.16, 3.6, 0.16), "graphite")
    rbar(b, (ax, y + 3.62, az), (cx, y + 3.62, cz), 0.1, "alu", segs=8)
    for yy in (y + 1.05, y + 1.85, y + 2.65):
        rbar(b, (ax, yy, az), (cx, yy, cz), 0.045, "alu", segs=6)
    mx, mz = (ax + cx) / 2, (az + cz) / 2
    along_x = abs(cx - ax) > abs(cz - az)
    rb(b, (mx, y + 0.42, mz), (ln, 0.44, 0.06) if along_x else (0.06, 0.44, ln), "graphite")


def footbridge_span():
    b = Builder("Footbridge_Span", M)
    L, W, Y = FB_L, FB_W, FB_Y
    h = L / 2
    rb(b, (0, Y - 0.75, 0), (L, 1.5, W), "concrete")
    rb(b, (0, Y + 0.015, 0), (L, 0.03, W - 0.8), "concrete_dk")
    for s in (-1, 1):
        rb(b, (0, Y + 0.2, s * 5.85), (L, 0.4, 0.3), "concrete")
        rb(b, (0, Y - 0.8, s * 6.2), (L + 0.4, 2.0, 0.4), "white")
        rb(b, (0, Y - 0.25, s * 6.415), (L + 0.4, 0.22, 0.03), "slate")
        rb(b, (0, 17.3, s * 3.6), (L - 0.4, 1.4, 1.0), "graphite")
    n = int(L / 6)
    for i in range(n + 1):
        x = -h + 0.6 + i * (L - 1.2) / n
        rb(b, (x, 17.4, 0), (0.45, 1.0, 6.2), "graphite")
    for x in FB_PIERS:
        lathe(b, x, 0, 0, [(1.35, 0), (1.35, 0.35), (1.05, 0.55), (0.98, 14.85), (1.1, 15.1), (0, 15.1)], segs=18, key="concrete", smooth=True)
        rb(b, (x, 15.85, 0), (2.4, 1.5, 11.0), "concrete")
        rb(b, (x, 15.08, 0), (2.0, 0.04, 10.0), "concrete_dk")
    # railings: north full length, south open over the stairs, both ends closed
    railing(b, (-h + 0.2, -5.8), (h - 0.2, -5.8))
    railing(b, (-FB_STAIR_X + 5.5, 5.8), (FB_STAIR_X - 5.5, 5.8))
    for s in (-1, 1):
        railing(b, (s * (h - 0.2), -5.8), (s * (h - 0.2), 5.8))
    # roof: posts, arched ribs, a barrel sheet and gutters
    def arc(t):
        return (-7.0 + 14.0 * t, 29.0 + 1.3 * math.sin(math.pi * t))
    for x in FB_POSTS:
        for s in (-1, 1):
            rbar(b, (x, Y + 0.4, s * 5.95), (x, 29.0, s * 5.95), 0.2, "graphite", segs=10)
            sbar(b, (x, 28.55, s * 5.95), (x, 29.0, s * 7.0), 0.18, "graphite")
        for k in range(8):
            za, ya = arc(k / 8)
            zb, yb = arc((k + 1) / 8)
            sbar(b, (x, ya - 0.2, za), (x, yb - 0.2, zb), 0.22, "graphite", 0.3)
    segs = 12
    for k in range(segs):
        za, ya = arc(k / segs)
        zb, yb = arc((k + 1) / segs)
        x0, x1 = -h - 1, h + 1
        face(b, [(x0, ya, za), (x1, ya, za), (x1, yb, zb), (x0, yb, zb)], (0, 1, (za + zb) / -20), ("swatch", "slate"))
        face(b, [(x0, ya - 0.08, za), (x1, ya - 0.08, za), (x1, yb - 0.08, zb), (x0, yb - 0.08, zb)], (0, -1, 0), ("swatch", "concrete"))
    for s in (-1, 1):
        rb(b, (0, 28.9, s * 7.05), (L + 2, 0.28, 0.32), "graphite")
    # hangers for the banner signs under each edge beam (signs 34 wide, centred on the middle pier)
    for s in (-1, 1):
        for dx in (-14, 0, 14):
            rbar(b, (2 + dx, 17.6, s * 6.55), (2 + dx, 18.25, s * 6.55), 0.06, "graphite", segs=6)
    return finish(b)


def footbridge_stair():
    b = Builder("Footbridge_Stair", M)
    rise, run, w = 20, 1.4, 11.0
    for i in range(1, rise + 1):
        hh = rise - i + 1
        rb(b, (0, hh / 2, (i - 0.5) * run), (w, hh, run), "concrete")
        rb(b, (0, hh + 0.012, (i - 1) * run + 0.14), (w - 0.2, 0.024, 0.22), "graphite")
    length = rise * run
    for s in (-1, 1):
        fr = Frame((s * 5.7, 0, 0), (0, 0, 1), (s, 0, 0))
        prism2(b, fr, [(0, 0), (length, 0), (length, 2.2), (0, 21.2)], -0.2, 0.2, ("swatch", "concrete"))
        sbar(b, (s * 5.7, 21.27, 0), (s * 5.7, 2.27, length), 0.52, "concrete_dk", 0.14)
        n = 7
        for k in range(n + 1):
            z = k * length / n
            ytop = 21.3 - 19.0 * (z / length)
            rbar(b, (s * 5.7, ytop, z), (s * 5.7, ytop + 1.8, z), 0.07, "graphite", segs=6)
        rbar(b, (s * 5.7, 23.1, 0), (s * 5.7, 4.1, length), 0.1, "alu", segs=8)
    rb(b, (0, 0.06, length + 1.0), (12.4, 0.12, 2.0), "concrete_dk")
    return finish(b)


kit = []
kit += [picnic_table(), hugasan(), hub_planter(), light_post(), dispatch_booth()]
kit += shelter("WaitingShed27", 27, (-12, 12), (-2.5, 3), 9.2, 0.3, 9, True, None)
kit += shelter("JeepneyShed25", 25, (-11, 11), (-2, 2.5), 9.2, 0.2, 8, False, 3.4)
kit += [generator()]
kit += [sign_frame(*s) for s in SIGNS]
kit += [footbridge_span(), footbridge_stair()]
rbx.report(kit, "HIGHWAY KIT")

by = {o.name: o for o in kit}
row = ["PicnicTable", "Hugasan", "HubPlanter", "LightPost13", "DispatchBooth", "WaitingShed27", "JeepneyShed25", "JeepneyShed25_Glass", "Generator"]
x = 0.0
for n in row:
    o = by[n]
    lo, hi = rbx.bounds([o])
    if n == "JeepneyShed25_Glass":
        o.location.x = by["JeepneyShed25"].location.x
        continue
    o.location.x = x - lo[0] + 2
    x += (hi[0] - lo[0]) + 5
for o in kit:
    if o.name not in row:
        o.hide_render = True
rbx.render_preview(os.path.join(rbx.EXPORTS, "highway_kit_row.png"), cam_pos=(x / 2, 110, 40), look_at=(x / 2, 0, 5), size=(2600, 900), lens=40)
for o in kit:
    o.location = (0, 0, 0)
    o.hide_render = o.name not in ("Footbridge_Span", "Footbridge_Stair")
st = by["Footbridge_Stair"]
st.location = (-FB_STAIR_X, -6.0, 0)  # Blender (x, -z, y)
rbx.render_preview(os.path.join(rbx.EXPORTS, "highway_kit_bridge.png"), cam_pos=(-40, -95, 45), look_at=(0, 0, 14), size=(2000, 1100), lens=35)
for o in kit:
    o.location = (0, 0, 0)
    o.hide_render = False
rbx.save_blend("highway_kit")
rbx.export("highway_kit", kit)
