"""Simbahan ng Maligaya (checklist #3): the Plaza parish church, outside and in, to dress
City.parishChurch in place.

ROBLOX-LOCAL coordinates through plaza.R; origin = the builder's cf (ground, middle of the facade
line), front = -Z (out of the doors), the nave runs back to +Z. The GLB import turns it half a turn.

Spanish-colonial limestone church in the muted palette: dressed ashlar walls, light limestone
mouldings, aged clay barrel-tile roof, terracotta domes with stone ribs, muted stained glass, warm
wood and soft gilt inside.

Output (tools/blender/exports/plaza_church.glb), all with origin = church cf:
  Church_Stone     walls with true round-arched openings, gables, baroque pediment, towers, buttresses, steps
  Church_Trim      cornices, plinths, pilasters, archivolts, niches, sills, copings, urns, cross, rose frame,
                   belfry balustrades, the clock, the sign cartouche
  Church_Roof      clay barrel-tile slopes (own texture)
  Church_Domes     roof underside and verges, ridge, drums, domes, lanterns, crosses, bells and yokes
  Church_Glass     stained glass (own texture): nave windows, rose window, tower slits
  Church_Interior  pews, beams, doors, fonts, sanctuary step, altar, retablo, crucifix, tabernacle, ambo,
                   chandeliers, candlesticks
  Church_Statues   saints (facade niches and sanctuary), the corpus, altar flowers (smooth)
  Church_Flames    candle flames (Neon in Roblox)
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import rbx  # noqa: E402

rbx.reset()
import bpy  # noqa: E402
import plaza  # noqa: E402
from mathutils import Vector  # noqa: E402
from meshkit import Builder  # noqa: E402
from plaza import (CORNICE, PLINTH, STRING, Frame, R, arch_band, arch_fill, arch_wall, band, capsule, ellipsoid,  # noqa: E402
                   face, finish, lathe, prism2, rb, rbar, rbox, run_profile, sbar, sweep_rect)

M = plaza.use("Church")
M_STONE = plaza.stone_material("ChurchStone")
M_TILE = plaza.tile_material("ChurchTile")
M_GLASS = plaza.glass_material("ChurchGlass")

Wn, L, H, t = 30, 54, 22, 1.6
OUT = Wn / 2 + t  # 16.6
SW = ("world", 8.0)
LT = ("swatch", "limestone_lt")
WINDOW_Z = (14, 22, 30, 38, 46)
TOWER_X = 21.6
TOWER_Z = 4.0
HR = OUT + 1
RISE = 9.0
TAN = RISE / HR
RIDGE = H + 0.9 + RISE

FACADE = Frame((0, 0, -t / 2), (1, 0, 0), (0, 0, -1))
BACK = Frame((0, 0, L + t / 2), (1, 0, 0), (0, 0, 1))


def side(s):
    return Frame((s * (Wn / 2 + t / 2), 0, L / 2), (0, 0, 1), (s, 0, 0))


def gable_top(x):
    return RIDGE - 0.68 - abs(x) * TAN


# pediment outline (facade a, v)
def pediment_outline():
    pts = [(-10, H), (10, H), (10, H + 8.2)]
    for k in range(1, 9):
        th = math.pi / 2 * k / 8
        pts.append((10 - 5 * math.sin(th), H + 12.4 - 4.2 * math.cos(th)))
    r = (25 + 1.4 ** 2) / (2 * 1.4)
    cy = H + 13.8 - r
    a0 = math.atan2(H + 12.4 - cy, 5)
    for k in range(1, 12):
        a = a0 + (math.pi - 2 * a0) * k / 12
        pts.append((r * math.cos(a), cy + r * math.sin(a)))
    pts.append((-5, H + 12.4))
    for k in range(1, 9):
        th = math.pi / 2 * (8 - k) / 8
        pts.append((-10 + 5 * math.sin(th), H + 12.4 - 4.2 * math.cos(th)))
    return pts


# ------------------------------------------------------------------ stone

def stone():
    b = Builder("Church_Stone", M_STONE)
    arch_wall(b, FACADE, -OUT, OUT, 0, H, t, [{"x": 0, "w": 8, "y": 0, "h": 16}], SW, seg=16)
    for s in (-1, 1):
        arch_wall(b, side(s), -L / 2, L / 2, 0, H, t, [{"x": z - L / 2, "w": 3.6, "y": 6, "h": 11} for z in WINDOW_Z], SW, ends=False)
    arch_wall(b, BACK, -OUT, OUT, 0, H, t, [], SW)
    # gables (front one mostly behind the pediment) and the pediment itself
    for fr in (FACADE, BACK):
        g = [(-OUT, H), (OUT, H), (OUT, gable_top(OUT)), (0, gable_top(0)), (-OUT, gable_top(OUT))]
        prism2(b, fr, g, -t / 2, t / 2, SW)
    prism2(b, FACADE, pediment_outline(), -t / 2, t / 2 + 0.01, SW)
    # towers: shafts and belfries
    for s in (-1, 1):
        cx = s * TOWER_X
        b.box(R(cx, (H + 0.9) / 2, TOWER_Z), (10, 10, H + 0.9), uv=SW)
        v0, v1 = H + 0.9, H + 11.4
        op = [{"x": 0, "w": 6, "y": v0, "h": 10}]
        arch_wall(b, Frame((cx, 0, TOWER_Z - 4), (1, 0, 0), (0, 0, -1)), -5, 5, v0, v1, 2, op, SW, top=False)
        arch_wall(b, Frame((cx, 0, TOWER_Z + 4), (1, 0, 0), (0, 0, 1)), -5, 5, v0, v1, 2, op, SW, top=False)
        for sx in (-1, 1):
            fr = Frame((cx + sx * 4, 0, TOWER_Z), (0, 0, 1), (sx, 0, 0))
            arch_side_spandrel(b, fr, v0, v1)
        b.box(R(cx, H + 11.9, TOWER_Z), (10.4, 10.4, 1.0), uv=SW)
    # buttresses
    prof = [(0, 0), (2.3, 0), (2.3, 1.0), (2.05, 1.25), (2.05, 9.0), (1.45, 10.0), (1.45, 14.6), (0, 16.6)]
    for s in (-1, 1):
        for z in (10, 18, 26, 34, 42, 50):
            fr = Frame((s * OUT, 0, z), (s, 0, 0), (0, 0, 1))
            prism2(b, fr, prof, -1.0, 1.0, SW)
    # front steps (two treads)
    b.box(R(0, 0.2, -t - 1.6), (14, 3.2, 0.4), uv=SW)
    b.box(R(0, 0.1, -t - 3.6), (15, 1.0, 0.2), uv=SW)
    return finish(b)


def arch_side_spandrel(b, fr, v0, v1):
    """Belfry side faces: only the arch head between the corner piers (piers come from the front
    and back belfry walls), no jambs, so nothing doubles up."""
    r = 3.0
    s = v0 + 10 - r
    seg = 12
    arc = [(r * math.cos(math.pi * (1 - k / seg)), s + r * math.sin(math.pi * (1 - k / seg))) for k in range(seg + 1)]
    for k in range(seg):
        (xa, ya), (xb, yb) = arc[k], arc[k + 1]
        for w, want in ((1.0, fr.n), (-1.0, -fr.n)):
            face(b, [fr.p(xa, ya, w), fr.p(xb, yb, w), fr.p(xb, v1, w), fr.p(xa, v1, w)], tuple(want), SW)
        want = fr.u * (-(xa + xb) / 2) + Vector((0, 1, 0)) * (s - (ya + yb) / 2)
        face(b, [fr.p(xa, ya, 1), fr.p(xb, yb, 1), fr.p(xb, yb, -1), fr.p(xa, ya, -1)], tuple(want), SW)


# ------------------------------------------------------------------ trim

def urn(b, x, y, z, k=1.0):
    prof = [(0, 0), (0.45, 0), (0.45, 0.15), (0.25, 0.3), (0.5, 0.7), (0.55, 1.0), (0.35, 1.3), (0.15, 1.45), (0.25, 1.6), (0, 1.95)]
    lathe(b, x, z, y, [(r * k, d * k) for r, d in prof], segs=12, key="limestone_lt")


def baluster(b, x, y, z, h=1.4):
    prof = [(0, 0), (0.2, 0), (0.2, 0.12), (0.12, 0.22), (0.22, 0.5), (0.17, 0.85), (0.1, 1.05), (0.2, 1.18), (0.2, h), (0, h)]
    lathe(b, x, z, y, prof, segs=8, key="limestone_lt")


def trim():
    b = Builder("Church_Trim", M)
    # facade: cornice, plinth either side of the door, pilasters, string course, door archivolt, niches
    run_profile(b, FACADE, -OUT - 0.5, OUT + 0.5, H, CORNICE, t / 2, LT)
    for a0, a1 in ((-OUT, -4.4), (4.4, OUT)):
        run_profile(b, FACADE, a0, a1, 0, PLINTH, t / 2, LT)
    for x in (-13, -6.2, 6.2, 13):
        rb(b, (x, (1.0 + H) / 2, -t - 0.3), (1.4, H - 1.0, 0.6), "limestone_lt")
        rb(b, (x, 0.6, -t - 0.42), (1.9, 1.2, 0.85), "limestone_lt")
        rb(b, (x, H - 0.45, -t - 0.42), (1.9, 0.9, 0.85), "limestone_lt")
        rb(b, (x, H - 1.05, -t - 0.36), (1.6, 0.3, 0.72), "limestone_lt")
    for a0, a1 in ((-OUT, -6.9), (6.9, OUT)):
        run_profile(b, FACADE, a0, a1, 12.25, STRING, t / 2, LT)
    arch_band(b, FACADE, 0, 8, 0, 16, 0.9, t / 2, 0.45, LT, seg=16)
    for s in (-1, 1):
        cx = s * 9.6
        arch_band(b, FACADE, cx, 3.0, 3.4, 7.6, 0.35, t / 2, 0.3, LT, keystone=False)
        arch_fill(b, FACADE, cx, 3.0, 3.4, 7.6, t / 2 + 0.02, ("swatch", "niche"), two_sided=False)
        sc = 3.4 + 7.6 - 1.5
        for k in range(7):
            a = math.pi * (k + 0.5) / 7
            p0 = FACADE.p(cx, sc, t / 2 + 0.06)
            p1 = FACADE.p(cx + 1.35 * math.cos(a), sc + 1.35 * math.sin(a), t / 2 + 0.06)
            sbar(b, p0, p1, 0.16, "limestone_lt", 0.12)
        run_profile(b, FACADE, cx - 1.7, cx + 1.7, 3.2, [(0, -0.9), (0.3, -0.7), (0.7, -0.35), (1.2, -0.15), (1.2, 0.2), (0, 0.2)], t / 2, LT)
    # sign cartouche around the board (board 12.6 x 2.4 at y 18.6, front at z -2.15)
    bx, by = 6.3, 1.2
    path = [(-bx, -by), (bx, -by), (bx, by), (-bx, by), (-bx, -by)]
    signs = [(-1, -1), (1, -1), (1, 1), (-1, 1), (-1, -1)]
    band(b, FACADE, [(a, 18.6 + v) for a, v in path], 0.45, t / 2, 0.65, LT, outward=lambda i: signs[i])
    prism2(b, FACADE, [(-bx, 18.6 - by), (bx, 18.6 - by), (bx, 18.6 + by), (-bx, 18.6 + by)], t / 2, t / 2 + 0.25, ("swatch", "limestone_dk"))
    for s in (-1, 1):
        lathe_disc(b, FACADE.p(s * 7.35, 18.6, t / 2 + 0.3), 0.5, 0.35)
    # pediment copings, urns and the cross
    ped = pediment_outline()
    top = ped[2:] + [ped[0]]
    for i in range(len(top) - 2):
        (xa, ya), (xb, yb) = top[i], top[i + 1]
        sbar(b, FACADE.p(xa, ya + 0.15, 0), FACADE.p(xb, yb + 0.15, 0), 0.75, "limestone_lt", t + 0.5)
    for x, y in ((-10, H + 8.2), (10, H + 8.2), (-5, H + 12.4), (5, H + 12.4)):
        urn(b, x, y + 0.3, -t / 2, 1.0 if abs(x) > 6 else 0.8)
    rb(b, (0, H + 16.3, -t / 2), (0.6, 4.6, 0.6), "limestone_lt")
    rb(b, (0, H + 17.0, -t / 2), (2.8, 0.6, 0.6), "limestone_lt")
    rb(b, (0, H + 14.05, -t / 2), (1.4, 0.5, 1.4), "limestone_lt")
    # rose window frame and tracery
    rc = (0, H + 4.3)
    b.ring(R(rc[0], rc[1], -t - 0.25), 3.8, 3.2, 0.5, segs=40, key="limestone_lt", axis="y")
    b.ring(R(rc[0], rc[1], -t - 0.08), 1.25, 1.02, 0.16, segs=24, key="limestone_lt", axis="y")
    for k in range(12):
        a = 2 * math.pi * k / 12
        sbar(b, (math.cos(a) * 1.1, rc[1] + math.sin(a) * 1.1, -t - 0.08), (math.cos(a) * 3.25, rc[1] + math.sin(a) * 3.25, -t - 0.08), 0.14, "limestone_lt", 0.14)
    # gable copings (back fully, front behind the pediment)
    for fr in (FACADE, BACK):
        for sx in (-1, 1):
            sbar(b, fr.p(sx * (OUT + 0.3), gable_top(OUT) + 0.1, 0), fr.p(0, gable_top(0) + 0.1, 0), 0.6, "limestone_lt", t + 0.4)
    # side walls: cornice, plinth, window surrounds and sills
    for s in (-1, 1):
        fr = side(s)
        run_profile(b, fr, -L / 2 + 9 - 0.2, L / 2 + t + 0.6, H, CORNICE, t / 2, LT)
        run_profile(b, fr, -L / 2 + 9.0, L / 2 + t, 0, PLINTH, t / 2, LT)
        for z in WINDOW_Z:
            a = z - L / 2
            arch_band(b, fr, a, 3.6, 6, 11, 0.45, t / 2, 0.25, LT)
            rb(b, (s * (OUT + 0.4), 5.75, z), (0.8, 0.5, 4.6), "limestone_lt")
            rb(b, (s * (Wn / 2 - 0.2), 5.8, z), (0.4, 0.4, 4.0), "limestone_lt")
    run_profile(b, BACK, -OUT - 0.6, OUT + 0.6, H, CORNICE, t / 2, LT)
    run_profile(b, BACK, -OUT, OUT, 0, PLINTH, t / 2, LT)
    # towers: plinth, cornices, belfry balustrades, slit windows, clock
    for s in (-1, 1):
        cx = s * TOWER_X
        x0, x1, z0, z1 = cx - 5, cx + 5, TOWER_Z - 5, TOWER_Z + 5
        sweep_rect(b, x0, x1, z0, z1, 0, [(0, 0), (0.4, 0), (0.4, 1.0), (0.25, 1.2), (0, 1.3)], LT)
        sweep_rect(b, x0, x1, z0, z1, H, CORNICE, LT)
        sweep_rect(b, x0 - 0.2, x1 + 0.2, z0 - 0.2, z1 + 0.2, H + 11.4, [(0, 0), (0.15, 0.1), (0.35, 0.35), (0.6, 0.45), (0.6, 0.8), (0, 0.8)], LT)
        sweep_rect(b, x0, x1, z0, z1, H + 9.0, [(0, 0), (0.2, 0.05), (0.2, 0.35), (0, 0.4)], LT)
        for k, (fx, fz, ax) in enumerate(((0, -4, "x"), (0, 4, "x"), (-4, 0, "z"), (4, 0, "z"))):
            cxx, czz = cx + fx, TOWER_Z + fz
            for d in (-2.4, -1.2, 0, 1.2, 2.4):
                px, pz = (cxx + d, czz) if ax == "x" else (cxx, czz + d)
                baluster(b, px, H + 0.9, pz, 1.25)
            if ax == "x":
                rb(b, (cxx, H + 2.3, czz), (6.0, 0.3, 0.8), "limestone_lt")
            else:
                rb(b, (cxx, H + 2.3, czz), (0.8, 0.3, 6.0), "limestone_lt")
        fr_front = Frame((cx, 0, TOWER_Z - 5), (1, 0, 0), (0, 0, -1))
        fr_out = Frame((cx + s * 5, 0, TOWER_Z), (0, 0, 1), (s, 0, 0))
        for fr in (fr_front, fr_out):
            for y in ((7.5,) if (s > 0 and fr is fr_front) else (7.5, 13.5)):
                arch_band(b, fr, 0, 1.2, y, 3, 0.25, 0, 0.18, LT, keystone=False)
                rb(b, fr.p(0, y - 0.15, 0.2), (1.9, 0.3, 0.4) if fr is fr_front else (0.4, 0.3, 1.9), "limestone_lt")
        if s > 0:
            c = (cx, H - 4, TOWER_Z - 5)
            b.ring(R(c[0], c[1], c[2] - 0.18), 2.65, 2.2, 0.36, segs=40, key="bronze", axis="y")
            b.cyl(R(c[0], c[1], c[2] - 0.06), 2.2, 0.12, segs=32, key="cream", axis="y")
            for k in range(12):
                a = 2 * math.pi * k / 12
                ln = 0.45 if k % 3 == 0 else 0.25
                sbar(b, (c[0] + math.cos(a) * (2.0 - ln), c[1] + math.sin(a) * (2.0 - ln), c[2] - 0.14),
                     (c[0] + math.cos(a) * 2.0, c[1] + math.sin(a) * 2.0, c[2] - 0.14), 0.12, "graphite", 0.05)
            sbar(b, (c[0], c[1], c[2] - 0.18), (c[0] - 0.35, c[1] + 1.55, c[2] - 0.18), 0.14, "graphite", 0.05)
            sbar(b, (c[0], c[1], c[2] - 0.2), (c[0] + 1.05, c[1] + 0.25, c[2] - 0.2), 0.16, "graphite", 0.05)
    return finish(b)


def lathe_disc(b, p, r, depth):
    """Small round boss on the facade (axis along -Z)."""
    b.cyl(R(*p), r, depth, segs=12, key="limestone_lt", axis="y")


# ------------------------------------------------------------------ roof and domes

def roof():
    b = Builder("Church_Roof", M_TILE)
    z0, z1 = -0.9, L + 1.7
    xe = HR + 0.4
    for s in (-1, 1):
        y_e = RIDGE - xe * TAN
        slope = math.hypot(xe, RIDGE - y_e)
        pts = [(0, RIDGE, z0), (0, RIDGE, z1), (s * xe, y_e, z1), (s * xe, y_e, z0)]
        uvs = [(z0 / 4, 0), (z1 / 4, 0), (z1 / 4, slope / 8), (z0 / 4, slope / 8)]
        f = face(b, pts, (s * TAN, 1, 0), ("fn", lambda p, s=s: (p[2] / 4, abs(p[0]) * math.sqrt(1 + TAN * TAN) / 8)))
    return finish(b)


def dome_profile():
    return [(4.15, 0), (4.15, 0.25), (4.05, 0.9), (3.8, 1.7), (3.35, 2.5), (2.7, 3.2), (1.9, 3.75), (1.2, 4.1), (1.0, 4.2)]


def domes():
    b = Builder("Church_Domes", M)
    # roof underside, eave fascia, verges and ridge
    z0, z1 = -0.9, L + 1.7
    xe = HR + 0.4
    nrm = Vector((0, 1, 0))
    for s in (-1, 1):
        y_e = RIDGE - xe * TAN
        dn = Vector((s * TAN, 1, 0)).normalized() * -0.6
        p = [Vector((0, RIDGE, z0)), Vector((0, RIDGE, z1)), Vector((s * xe, y_e, z1)), Vector((s * xe, y_e, z0))]
        q = [v + dn for v in p]
        face(b, [tuple(v) for v in q], tuple(-Vector((s * TAN, 1, 0))), ("swatch", "wood_dk"))
        face(b, [tuple(p[3]), tuple(p[2]), tuple(q[2]), tuple(q[3])], (s, -0.2, 0), ("swatch", "clay_dk"))
        for zz, sg in ((z0, -1), (z1, 1)):
            face(b, [(0, RIDGE, zz), (s * xe, y_e, zz), tuple(Vector((s * xe, y_e, zz)) + dn), tuple(Vector((0, RIDGE, zz)) + dn)], (0, 0, sg), ("swatch", "clay_dk"))
    rbar(b, (0, RIDGE + 0.05, z0 - 0.1), (0, RIDGE + 0.05, z1 + 0.1), 0.45, "clay_dk", segs=10)
    for s in (-1, 1):
        cx = s * TOWER_X
        base = H + 12.4
        lathe(b, cx, TOWER_Z, base, [(0, 0), (4.5, 0), (4.5, 0.3), (4.3, 0.4), (4.3, 1.5), (4.6, 1.6), (4.6, 1.8), (0, 1.8)], segs=8, key="limestone_lt")
        d0 = base + 1.8
        lathe(b, cx, TOWER_Z, d0, [(0, 0)] + dome_profile() + [(0, 4.2)], segs=24, key="clay", smooth=True)
        prof = dome_profile()
        for k in range(8):
            a = 2 * math.pi * (k + 0.5) / 8
            for i in range(len(prof) - 2):
                (r0, y0), (r1, y1) = prof[i + 1], prof[i + 2]
                p0 = (cx + math.cos(a) * (r0 + 0.06), d0 + y0, TOWER_Z + math.sin(a) * (r0 + 0.06))
                p1 = (cx + math.cos(a) * (r1 + 0.06), d0 + y1, TOWER_Z + math.sin(a) * (r1 + 0.06))
                sbar(b, p0, p1, 0.28, "limestone_lt", 0.2)
        lt = d0 + 4.2
        lathe(b, cx, TOWER_Z, lt, [(0, 0), (1.1, 0), (1.1, 0.25), (0.95, 0.35), (0.95, 1.5), (1.15, 1.6), (1.15, 1.8), (0, 1.8)], segs=8, key="limestone_lt")
        lathe(b, cx, TOWER_Z, lt + 1.8, [(0, 0), (1.0, 0), (0.95, 0.35), (0.7, 0.7), (0.3, 0.95), (0.12, 1.1), (0.22, 1.3), (0, 1.5)], segs=16, key="clay", smooth=True)
        cy = lt + 3.3
        rb(b, (cx, cy + 1.5, TOWER_Z), (0.35, 3.0, 0.35), "gilt")
        rb(b, (cx, cy + 2.0, TOWER_Z), (1.7, 0.35, 0.35), "gilt")
        # bell, yoke and headstock
        by = H + 5.4
        lathe(b, cx, TOWER_Z, by, [(0, 0.15), (1.55, 0.15), (1.6, 0), (1.62, 0.12), (1.3, 0.5), (1.12, 1.2), (1.05, 2.0), (0.88, 2.5), (0.45, 2.7), (0, 2.75)], segs=20, key="bronze", smooth=True)
        rb(b, (cx, by + 3.0, TOWER_Z), (1.2, 0.6, 1.0), "wood_dk")
        rb(b, (cx, H + 9.0, TOWER_Z), (6.0, 0.5, 0.5), "wood_dk")
        rbar(b, (cx, by + 0.2, TOWER_Z), (cx, by - 0.9, TOWER_Z), 0.12, "bronze", segs=6)
    return finish(b)


# ------------------------------------------------------------------ glass

def glass():
    b = Builder("Church_Glass", M_GLASS)
    for s in (-1, 1):
        fr = side(s)
        for z in WINDOW_Z:
            a = z - L / 2

            def uv(p, a=a):
                return ((p[2] - L / 2 - (a - 1.8)) / 3.6 * 0.5, (p[1] - 6) / 11)
            arch_fill(b, fr, a, 3.6, 6, 11, 0.0, ("fn", uv))
    rc = H + 4.3
    pts = [(3.2 * math.cos(2 * math.pi * k / 40), rc + 3.2 * math.sin(2 * math.pi * k / 40), -t - 0.03) for k in range(40)]
    face(b, pts, (0, 0, -1), ("fn", lambda p: (0.75 - p[0] / 3.2 * 0.25, 0.75 + (p[1] - rc) / 3.2 * 0.25)))
    for s in (-1, 1):
        cx = s * TOWER_X
        for fr, ax in ((Frame((cx, 0, TOWER_Z - 5), (1, 0, 0), (0, 0, -1)), 0), (Frame((cx + s * 5, 0, TOWER_Z), (0, 0, 1), (s, 0, 0)), 2)):
            for y in ((7.5,) if (s > 0 and ax == 0) else (7.5, 13.5)):
                def uv(p, y=y, fr=fr, ax=ax):
                    a = (p[0] - fr.o.x) if ax == 0 else (p[2] - fr.o.z)
                    return (0.5 + (a + 0.6) / 1.2 * 0.5, (p[1] - y) / 3 * 0.5)
                arch_fill(b, fr, 0, 1.2, y, 3, 0.03, ("fn", uv), two_sided=False)
    return finish(b)


# ------------------------------------------------------------------ interior

def pew(b, cx, z):
    rb(b, (cx, 2.0, z), (10.6, 0.3, 1.5), "pew")
    rb(b, (cx, 2.0, z + 0.8), (10.6, 0.22, 0.12), "wood_dk")
    rb(b, (cx, 3.35, z - 0.72), (10.4, 2.3, 0.22), "pew")
    rbar(b, (cx - 5.2, 4.5, z - 0.72), (cx + 5.2, 4.5, z - 0.72), 0.17, "wood_dk", segs=8)
    rb(b, (cx, 0.75, z - 1.4), (10.0, 0.28, 0.6), "wood_dk")
    end = [(0.85, 0.4), (0.85, 2.45), (0.6, 2.75), (-0.3, 2.75), (-0.55, 3.3), (-0.55, 4.45), (-0.75, 4.8), (-1.0, 4.8), (-1.0, 0.4)]
    for ex in (cx - 5.3, cx + 5.3):
        fr = Frame((0, 0, z), (0, 0, 1), (1, 0, 0))
        prism2(b, fr, end, ex - 0.16, ex + 0.16, ("swatch", "wood_dk"))


def candlestick(b, fl, x, y, z, k=1.0, holder="gilt"):
    prof = [(0, 0), (0.32, 0), (0.32, 0.1), (0.12, 0.25), (0.09, 0.8), (0.2, 0.9), (0.2, 1.0), (0, 1.0)]
    lathe(b, x, z, y, [(r * k, d * k) for r, d in prof], segs=10, key=holder)
    lathe(b, x, z, y + 1.0 * k, [(0, 0), (0.11 * k, 0), (0.11 * k, 0.7 * k), (0, 0.72 * k)], segs=8, key="wax")
    flame(fl, x, y + 1.0 * k + 0.72 * k, z, 0.9 * k)


def flame(fl, x, y, z, k=1.0):
    lathe(fl, x, z, y, [(0, 0), (0.07 * k, 0.04 * k), (0.1 * k, 0.12 * k), (0.07 * k, 0.24 * k), (0, 0.36 * k)], segs=8, key="flame", smooth=True)


def interior(fl):
    b = Builder("Church_Interior", M)
    for row in range(7):
        z = 9 + row * 4.5
        for s in (-1, 1):
            pew(b, s * 8.6, z)
    # ceiling beams with corbels
    for z in range(4, L - 1, 6):
        rb(b, (0, H - 0.8, z), (Wn, 0.8, 0.8), "wood_dk")
        for s in (-1, 1):
            fr = Frame((s * Wn / 2, 0, z), (-s, 0, 0), (0, 0, 1))
            prism2(b, fr, [(0, H - 1.2), (1.4, H - 1.2), (0.3, H - 2.6), (0, H - 2.6)], -0.35, 0.35, ("swatch", "wood_dk"))
    # doors swung open against the doorway
    for s in (-1, 1):
        x = s * 3.8
        rb(b, (x, 6.6, 2.1), (0.35, 12.4, 4.0), "wood_dk")
        for side_ in (-1, 1):
            for yc, hh in ((3.3, 4.6), (9.3, 6.0)):
                rb(b, (x + side_ * 0.2, yc, 2.1), (0.08, hh, 3.0), "wood")
            for y in (3, 6.5, 10):
                rb(b, (x + side_ * 0.24, y, 2.1), (0.06, 0.28, 3.6), "gilt")
    # holy water fonts
    for s in (-1, 1):
        lathe(b, s * 6, 3, 0.4, [(0, 0), (0.6, 0), (0.6, 0.2), (0.35, 0.35), (0.28, 1.6), (0.5, 1.9), (1.0, 2.3), (1.05, 2.6), (0.92, 2.6), (0, 2.42)], segs=16, key="marble")
        b.cyl(R(s * 6, 2.95, 3), 0.9, 0.04, segs=16, key="water", axis="z")
    # sanctuary step and nosing
    rb(b, (0, 0.55, L - 14.6), (Wn - 6, 0.3, 1.2), "marble_dk")
    rb(b, (0, 0.98, L - 14.03), (Wn, 0.1, 0.25), "marble_dk")
    # altar
    rb(b, (0, 1.15, L - 8), (8.6, 0.3, 3.4), "marble_dk")
    rb(b, (0, 2.5, L - 8), (8.0, 2.5, 3.0), "marble")
    rb(b, (0, 3.9, L - 8), (8.8, 0.3, 3.6), "marble_dk")
    rb(b, (0, 4.1, L - 8), (8.7, 0.1, 3.5), "linen")
    for sx in (-1, 1):
        rb(b, (sx * 4.37, 3.75, L - 8), (0.06, 0.8, 3.5), "linen")
    rb(b, (0, 2.6, L - 9.55), (4.4, 1.9, 0.1), "velvet")
    for (cx, cy, w, h) in ((0, 3.6, 4.6, 0.12), (0, 1.6, 4.6, 0.12), (-2.25, 2.6, 0.12, 2.1), (2.25, 2.6, 0.12, 2.1)):
        rb(b, (cx, cy, L - 9.62), (w, h, 0.08), "gilt")
    rb(b, (0, 2.6, L - 9.63), (0.18, 1.2, 0.06), "gilt")
    rb(b, (0, 2.85, L - 9.63), (0.7, 0.18, 0.06), "gilt")
    for x in (-3.2, -2.2, 2.2, 3.2):
        candlestick(b, fl, x, 4.15, L - 7.6)
    # retablo: back board, velvet arched panel, columns, entablature, crown with a sunburst, predella
    zf = L - 0.65
    RT = Frame((0, 0, zf), (1, 0, 0), (0, 0, -1))
    rb(b, (0, 11, L - 0.4), (15, 18, 0.5), "wood_dk")
    arch_fill(b, RT, 0, 9.4, 3.6, 14.4, 0.02, ("swatch", "velvet"), two_sided=False, seg=16)
    arch_band(b, RT, 0, 9.4, 3.6, 14.4, 0.5, 0.0, 0.3, ("swatch", "gilt"), seg=16)
    for x in (-6.2, 6.2):
        lathe(b, x, L - 1.2, 1.0, [(0, 0), (1.0, 0), (1.0, 1.2), (0.85, 1.4), (0.75, 1.6), (0.62, 1.8), (0.62, 16.4), (0.78, 16.6), (0.9, 17.2), (1.0, 17.4), (1.0, 18.0), (0, 18.0)], segs=16, key="gilt")
        for y in (5, 9, 13):
            b.ring(R(x, 1.0 + y, L - 1.2), 0.72, 0.6, 0.25, segs=16, key="gilt", axis="z")
    rb(b, (0, 19.45, L - 0.9), (16.4, 0.9, 1.3), "gilt")
    rb(b, (0, 20.1, L - 0.9), (17.0, 0.4, 1.5), "gilt")
    crown = [(-5, 20.3)]
    for k in range(13):
        a = math.pi * k / 12
        crown.append((-5 * math.cos(a), 20.3 + 2.6 * math.sin(a)))
    crown.append((5, 20.3))
    prism2(b, RT, crown, -0.5, 0.2, ("swatch", "gilt"))
    b.cyl(R(0, 21.6, zf - 0.3), 0.75, 0.2, segs=16, key="gilt", axis="y")
    for k in range(10):
        a = math.pi * k / 9
        sbar(b, (math.cos(a) * 0.8, 21.6 + math.sin(a) * 0.8, zf - 0.3), (math.cos(a) * 1.6, 21.6 + math.sin(a) * 1.6, zf - 0.3), 0.14, "gilt", 0.1)
    rb(b, (0, 2.25, L - 1.0), (15, 2.5, 1.0), "gilt")
    for x in (-5, 0, 5):
        rb(b, (x, 2.25, L - 1.52), (3.2, 1.5, 0.06), "velvet")
    # crucifix and plaque
    rb(b, (0, 11.5, L - 1.0), (0.9, 11, 0.5), "wood_dk")
    rb(b, (0, 14.5, L - 1.0), (6.0, 0.9, 0.5), "wood_dk")
    rb(b, (0, 16.4, L - 1.28), (1.3, 0.55, 0.06), "board")
    # tabernacle
    rb(b, (0, 2.4, L - 3), (2.4, 2.8, 1.6), "gilt")
    rb(b, (0, 2.4, L - 3.82), (1.2, 1.6, 0.06), "bronze")
    rb(b, (0, 3.9, L - 3), (2.7, 0.25, 1.9), "gilt")
    lathe(b, 0, L - 3, 4.02, [(0, 0), (0.9, 0), (0.8, 0.4), (0.5, 0.75), (0.15, 0.9), (0.2, 1.1), (0, 1.25)], segs=16, key="gilt", smooth=True)
    # ambo
    lathe(b, -10, L - 12, 1.0, [(0, 0), (1.0, 0), (1.0, 0.3), (0.75, 0.5), (0.68, 2.9), (0.95, 3.2), (0.95, 3.45), (0, 3.45)], segs=6, key="wood")
    rbox(b, ((-10, 4.7, L - 12.2), (0, math.radians(-20), 0)), (2.2, 0.22, 1.6), "wood_dk")
    # chandeliers
    for z in (13, 25, 37):
        rbar(b, (0, H - 0.4, z), (0, 16.6, z), 0.07, "gilt", segs=6)
        lathe(b, 0, z, 15.0, [(0, 0), (0.25, 0.05), (0.35, 0.3), (0.2, 0.55), (0.18, 0.9), (0.32, 1.05), (0.18, 1.25), (0.1, 1.6), (0, 1.62)], segs=12, key="gilt", smooth=True)
        b.ring(R(0, 15.75, z), 2.3, 2.12, 0.22, segs=28, key="gilt", axis="z")
        for i in range(6):
            a = math.radians(i * 60)
            ex, ez = math.cos(a) * 2.2, z + math.sin(a) * 2.2
            sbar(b, (0, 15.6, z), (ex * 0.55, 15.5, z + math.sin(a) * 1.2), 0.12, "gilt")
            sbar(b, (ex * 0.55, 15.5, z + math.sin(a) * 1.2), (ex, 15.95, ez), 0.12, "gilt")
            lathe(b, ex, ez, 15.9, [(0, 0), (0.2, 0.02), (0.22, 0.14), (0, 0.14)], segs=8, key="gilt")
            lathe(b, ex, ez, 16.04, [(0, 0), (0.09, 0), (0.09, 0.55), (0, 0.57)], segs=6, key="wax")
            flame(fl, ex, 16.61, ez, 0.8)
    return finish(b)


# ------------------------------------------------------------------ statues

def saint(b, x, y0, z, kind):
    """Painted saint on a pedestal, facing -Z (pedestal 1.2 tall at y0)."""
    rb(b, (x, y0 + 0.6, z), (1.8, 1.2, 1.8), "marble_dk")
    rb(b, (x, y0 + 1.13, z), (2.0, 0.14, 2.0), "marble")
    rb(b, (x, y0 + 0.07, z), (2.0, 0.14, 2.0), "marble")
    f = y0 + 1.2
    robe = "robe_white" if kind == "mary" else "robe_brown"
    lathe(b, x, z, f, [(0, 0), (0.82, 0), (0.8, 0.25), (0.68, 1.1), (0.58, 2.1), (0.62, 2.7), (0.6, 2.95), (0.42, 3.2), (0.2, 3.35), (0, 3.4)], segs=16, key=robe, smooth=True)
    if kind == "mary":
        lathe(b, x, z + 0.04, f + 0.9, [(0, 0), (0.88, 0), (0.84, 0.6), (0.74, 1.4), (0.7, 2.0), (0.62, 2.35), (0.42, 2.6), (0, 2.66)], segs=16, key="mantle", smooth=True)
        ellipsoid(b, (x, f + 3.82, z + 0.16), (0.86, 1.06, 0.8), "mantle")
    else:
        b.ring(R(x, f + 1.9, z), 0.66, 0.6, 0.12, segs=16, key="cream", axis="z")
        rbar(b, (x + 0.75, f, z - 0.25), (x + 0.75, f + 3.9, z - 0.25), 0.07, "wood", segs=6)
        for k in range(5):
            ellipsoid(b, (x + 0.75 + math.cos(k * 1.3) * 0.18, f + 4.0 + k * 0.08, z - 0.25 + math.sin(k * 1.3) * 0.18), (0.24, 0.3, 0.24), "flower_w", subdiv=1)
        ellipsoid(b, (x, f + 3.95, z + 0.05), (0.76, 0.5, 0.8), "hair")
    ellipsoid(b, (x, f + 3.75, z - 0.02), (0.68, 0.86, 0.74), "ivory")
    ellipsoid(b, (x, f + 2.5, z - 0.55), (0.42, 0.5, 0.32), "ivory", subdiv=1)
    b.ring(R(x, f + 3.95, z + 0.45), 0.72, 0.55, 0.06, segs=24, key="gilt", axis="y")


def statues():
    b = Builder("Church_Statues", M)
    saint(b, -9.6, 3.4, -t - 0.9, "mary")
    saint(b, 9.6, 3.4, -t - 0.9, "joseph")
    saint(b, -12.4, 1.0, L - 4, "mary")
    saint(b, 12.4, 1.0, L - 4, "joseph")
    # corpus on the crucifix (cross front at z L - 1.25)
    zc = L - 1.42
    ellipsoid(b, (0, 13.2, zc), (0.95, 1.7, 0.5), "ivory")
    ellipsoid(b, (0, 14.5, zc - 0.05), (0.55, 0.66, 0.55), "ivory")
    ellipsoid(b, (0, 14.62, zc + 0.02), (0.6, 0.5, 0.6), "hair")
    for s in (-1, 1):
        capsule(b, (s * 0.42, 13.9, zc), (s * 2.6, 14.6, zc), 0.15, 0.12, "ivory")
        capsule(b, (s * 0.2, 12.3, zc), (s * 0.06, 10.3, zc - 0.05), 0.2, 0.12, "ivory")
    ellipsoid(b, (0, 12.25, zc - 0.02), (1.05, 0.62, 0.56), "linen")
    # altar flowers
    for x in (-6, 6):
        lathe(b, x, L - 6, 1.0, [(0, 0), (0.45, 0), (0.5, 0.2), (0.3, 0.5), (0.45, 1.0), (0.55, 1.3), (0.4, 1.42), (0, 1.42)], segs=12, key="marble", smooth=True)
        for k in range(9):
            a = k * 2.4
            r = 0.15 + 0.08 * (k % 3)
            key = ("flower_w", "flower_r", "flower_y")[k % 3]
            ellipsoid(b, (x + math.cos(a) * r * 2, 2.65 + (k % 4) * 0.15, L - 6 + math.sin(a) * r * 2), (0.42, 0.36, 0.42), key, subdiv=1)
        for k in range(5):
            a = k * 1.26
            ellipsoid(b, (x + math.cos(a) * 0.55, 2.45, L - 6 + math.sin(a) * 0.55), (0.5, 0.18, 0.25), "leaf", subdiv=1)
    return finish(b)


# ------------------------------------------------------------------ build

fl = Builder("Church_Flames", M)
kit = [stone(), trim(), roof(), domes(), glass(), interior(fl), statues()]
kit.append(finish(fl))
rbx.report(kit, "PLAZA CHURCH")

# preview 1: the facade three-quarter view (Roblox -Z = Blender +Y)
rbx.person((6, 9, 0))
rbx.render_preview(os.path.join(rbx.EXPORTS, "plaza_church_front.png"), cam_pos=(52, 78, 26), look_at=(0, -18, 15), size=(1600, 1000), lens=32)
# preview 2: inside, roof and stone hidden, from above the doors toward the altar
by = {o.name: o for o in kit}
for n in ("Church_Roof", "Church_Domes"):
    by[n].hide_render = True
rbx.render_preview(os.path.join(rbx.EXPORTS, "plaza_church_inside.png"), cam_pos=(0, 4, 40), look_at=(0, -44, 4), size=(1600, 1000), lens=30)
for o in kit:
    o.hide_render = False
rbx.save_blend("plaza_church")
rbx.export("plaza_church", kit)
