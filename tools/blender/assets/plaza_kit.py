"""Plaza landmarks kit (checklist #3), everything in the Plaza except the church (plaza_church.py).

ROBLOX-LOCAL coordinates through plaza.R; front = -Z; the GLB import turns it half a turn.
Palette: plaza.py (modern muted family).

Output (tools/blender/exports/plaza_kit.glb). Origins are the builder's own anchor:
  Fountain_Stone, Fountain_Water    City.grandFountain's c (pool floor centre)
  Kiosko, Kiosko_Glow               City.gazebo's c (ground centre); local -Z = the entry axis
  Palaruan_Set                      City.playground's c (sand pad at ground), axis-aligned like the builder
  Bantayog_Base, Rene_Statue, Bantayog_Offerings, Bantayog_Flames
                                    City.monument's cf (ground centre, -Z = facing)
  Stage_Set                         TownPlaza.eventStage's cf (front edge centre at ground, -Z = audience)
  Court_Fixtures                    TownPlaza.court's cf (court centre at ground, -Z = north hoop)
  Restroom_Shell, Restroom_Glow     DecorRestroom's cf (front centre at ground, -Z = out of the doors)
  BambooPole_15, BambooPole_12      pole base
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import rbx  # noqa: E402

rbx.reset()
import bpy  # noqa: E402
import plaza  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
from meshkit import Builder  # noqa: E402
from plaza import (Frame, R, arch_wall, band, capsule, ellipsoid, face, finish, lathe, prism2, rb, rbar,  # noqa: E402
                   sbar, sweep_rect)

M = plaza.use("Plaza")
M_STONE = plaza.stone_material("PlazaStone")


def two_sided_lathe(b, cx, cz, y0, prof, segs, key, thick=0.03):
    lathe(b, cx, cz, y0, prof, segs=segs, key=key, smooth=True)
    inner = [(max(r - thick, 0), d) for r, d in reversed(prof)]
    lathe(b, cx, cz, y0, inner, segs=segs, key=key, smooth=True)


def disc(b, cx, y, cz, r, key, segs=24, down=False):
    pts = [(cx + r * math.cos(2 * math.pi * k / segs), y, cz + r * math.sin(2 * math.pi * k / segs)) for k in range(segs)]
    face(b, pts, (0, -1 if down else 1, 0), ("swatch", key))


# ------------------------------------------------------------------ fountain

def fountain():
    s = Builder("Fountain_Stone", M)
    lathe(s, 0, 0, 0, [(0, 0), (14.45, 0), (14.45, 0.25), (14.15, 0.38), (14.05, 1.45), (14.4, 1.6), (14.4, 2.0), (13.05, 2.0), (12.95, 1.9), (12.95, 0.5), (0, 0.5)], segs=48, key="marble")
    lathe(s, 0, 0, 0.5, [(0, 0), (1.95, 0), (1.95, 0.4), (1.5, 0.6), (1.2, 1.1), (1.6, 2.1), (1.5, 3.1), (1.1, 4.1), (1.0, 5.1), (1.4, 5.5), (1.4, 5.95), (0, 5.95)], segs=24, key="marble", smooth=True)
    lathe(s, 0, 0, 6.45, [(0, 0), (1.4, 0), (3.2, 0.1), (5.0, 0.35), (6.0, 0.6), (6.35, 0.85), (6.35, 1.05), (5.95, 1.05), (5.9, 0.85), (0, 0.85)], segs=32, key="marble", smooth=True)
    lathe(s, 0, 0, 7.3, [(0, 0), (1.15, 0), (0.85, 0.4), (0.7, 1.2), (0.95, 2.0), (0.75, 2.8), (0.95, 3.25), (0, 3.3)], segs=20, key="marble", smooth=True)
    lathe(s, 0, 0, 10.55, [(0, 0), (0.95, 0), (2.0, 0.1), (2.9, 0.3), (3.35, 0.5), (3.35, 0.7), (3.0, 0.7), (2.95, 0.55), (0, 0.55)], segs=24, key="marble", smooth=True)
    lathe(s, 0, 0, 11.1, [(0, 0), (0.55, 0), (0.4, 0.4), (0.38, 1.4), (0.55, 1.75), (0.55, 1.9), (0, 1.9)], segs=16, key="marble", smooth=True)
    lathe(s, 0, 0, 13.0, [(0, 0), (0.42, 0.05), (0.62, 0.35), (0.66, 0.7), (0.55, 1.05), (0.32, 1.35), (0.12, 1.55), (0.15, 1.7), (0, 1.85)], segs=16, key="bronze", smooth=True)
    for k in range(8):
        a = math.radians(k * 45 + 22.5)
        d = Vector((math.cos(a), 0, math.sin(a)))
        rbar(s, tuple(d * 13.0 + Vector((0, 2.25, 0))), tuple(d * 12.15 + Vector((0, 2.1, 0))), 0.16, "bronze", segs=8)
        p = d * 13.2 + Vector((0, 2.3, 0))
        ellipsoid(s, tuple(p), (0.75, 0.75, 0.75), "marble_dk", subdiv=1)
    w = Builder("Fountain_Water", M)
    disc(w, 0, 1.72, 0, 12.95, "water", 48)
    disc(w, 0, 7.42, 0, 5.92, "water", 32)
    disc(w, 0, 11.2, 0, 2.97, "water", 24)
    two_sided_lathe(w, 0, 0, 0, [(6.4, 7.45), (6.55, 7.05), (6.75, 5.6), (6.95, 3.6), (7.1, 1.75)], 32, "water")
    two_sided_lathe(w, 0, 0, 0, [(3.4, 11.22), (3.5, 10.8), (3.6, 9.4), (3.7, 7.45)], 24, "water")
    return [finish(s), finish(w)]


# ------------------------------------------------------------------ gazebo

def gazebo():
    b = Builder("Kiosko", M)
    lathe(b, 0, 0, 0, [(0, 0), (11.2, 0), (11.2, 0.55), (11.0, 0.8), (10.15, 0.82), (10.15, 1.2), (0, 1.2)], segs=40, key="marble_dk")
    disc(b, 0, 1.21, 0, 10.0, "marble", 40)
    for sz in (-1, 1):
        rb(b, (0, 0.2, sz * 11.75), (5.4, 0.4, 1.1), "marble_dk")
    ang = [math.radians(-112.5 + i * 45) for i in range(8)]
    pos = [(9 * math.cos(a), 9 * math.sin(a)) for a in ang]
    for x, z in pos:
        lathe(b, x, z, 1.2, [(0, 0), (0.72, 0), (0.72, 0.25), (0.55, 0.4), (0.47, 0.55), (0.45, 7.6), (0.4, 8.0), (0.55, 8.15), (0.72, 8.5), (0.72, 8.8), (0, 8.8)], segs=16, key="white")
    for i in range(8):
        if i % 4 == 0:
            continue
        (xa, za), (xb, zb) = pos[i], pos[(i + 1) % 8]
        da = Vector((xb - xa, 0, zb - za))
        ln = da.length
        dn = da.normalized()
        pa = Vector((xa, 0, za)) + dn * 0.55
        pb = Vector((xb, 0, zb)) - dn * 0.55
        sbar(b, tuple(pa + Vector((0, 4.0, 0))), tuple(pb + Vector((0, 4.0, 0))), 0.38, "white", 0.3)
        sbar(b, tuple(pa + Vector((0, 1.45, 0))), tuple(pb + Vector((0, 1.45, 0))), 0.32, "white", 0.25)
        n = 8
        for k in range(1, n):
            p = pa + (pb - pa) * (k / n)
            lathe(b, p.x, p.z, 1.6, [(0, 0), (0.16, 0), (0.1, 0.25), (0.19, 0.95), (0.12, 1.65), (0.15, 2.25), (0, 2.25)], segs=8, key="white")
    lathe(b, 0, 0, 10.0, [(9.3, 0), (10.25, 0), (10.45, 0.2), (10.45, 0.6), (9.3, 0.6), (9.3, 0)], segs=40, key="white")
    disc(b, 0, 10.0, 0, 9.3, "teak", 40, down=True)
    roof = [(12.4, 0), (12.4, 0.25), (10.1, 0.75), (7.6, 1.45), (5.1, 2.35), (3.1, 3.25), (1.45, 4.15), (0.62, 4.75), (0, 4.8)]
    lathe(b, 0, 0, 10.6, roof, segs=8, key="teal", phase=math.radians(22.5))
    disc(b, 0, 10.6, 0, 12.4, "teak", 8, down=True)
    for k in range(8):
        a = math.radians(22.5 + k * 45)
        for i in range(1, len(roof) - 2):
            (r0, y0), (r1, y1) = roof[i], roof[i + 1]
            sbar(b, (math.cos(a) * r0, 10.6 + y0 + 0.08, math.sin(a) * r0), (math.cos(a) * r1, 10.6 + y1 + 0.08, math.sin(a) * r1), 0.22, "cream", 0.16)
    lathe(b, 0, 0, 15.3, [(0, 0), (0.5, 0), (0.32, 0.3), (0.5, 0.7), (0.26, 1.1), (0.1, 1.5), (0.2, 1.7), (0, 1.95)], segs=12, key="gilt", smooth=True)
    rbar(b, (0, 10.0, 0), (0, 9.4, 0), 0.06, "graphite", segs=6)
    lathe(b, 0, 0, 8.2, [(0, 0), (0.45, 0), (0.6, 0.15), (0.6, 0.25), (0.5, 0.25), (0, 0.25)], segs=6, key="graphite")
    lathe(b, 0, 0, 9.0, [(0, 0), (0.62, 0), (0.62, 0.12), (0.3, 0.4), (0, 0.42)], segs=6, key="graphite")
    for k in range(6):
        a = 2 * math.pi * k / 6
        rbar(b, (math.cos(a) * 0.55, 8.45, math.sin(a) * 0.55), (math.cos(a) * 0.55, 9.0, math.sin(a) * 0.55), 0.04, "graphite", segs=4)
    g = Builder("Kiosko_Glow", M)
    lathe(g, 0, 0, 8.45, [(0, 0), (0.5, 0), (0.5, 0.55), (0, 0.55)], segs=6, key="bulb")
    return [finish(b), finish(g)]


# ------------------------------------------------------------------ playground

def playground():
    b = Builder("Palaruan_Set", M)
    sw = Vector((-8, 0, -5))
    for x in (-5, 5):
        for z in (-2.5, 2.5):
            rbar(b, tuple(sw + Vector((x, 0, z))), tuple(sw + Vector((x, 9, 0))), 0.26, "dustyblue", segs=10)
        rb(b, tuple(sw + Vector((x, 0.05, 0))), (0.7, 0.1, 5.8), "graphite")
    rbar(b, tuple(sw + Vector((-5.5, 9, 0))), tuple(sw + Vector((5.5, 9, 0))), 0.3, "dustyblue", segs=10)
    for x in (-5.5, 5.5):
        lathe(b, sw.x + x, sw.z, 9.0 - 0.3, [(0, 0), (0.34, 0), (0.34, 0.6), (0, 0.6)], segs=10, key="graphite")
    for x in (-2.2, 2.2):
        for dx in (-0.7, 0.7):
            rbar(b, tuple(sw + Vector((x + dx, 8.75, 0))), tuple(sw + Vector((x + dx, 2.62, 0))), 0.045, "steel", segs=4)
            rb(b, tuple(sw + Vector((x + dx, 8.8, 0))), (0.2, 0.25, 0.3), "graphite")
        rb(b, tuple(sw + Vector((x, 2.5, 0))), (1.8, 0.16, 0.85), "rubber")
        rb(b, tuple(sw + Vector((x, 2.6, 0))), (1.85, 0.06, 0.2), "rubber")
    sl = Vector((8, 0, -3))
    for px in (-1.4, 1.4):
        for pz in (-1.4, 1.4):
            rbar(b, tuple(sl + Vector((px, 0, pz))), tuple(sl + Vector((px, 6.6, pz))), 0.18, "dustyblue", segs=10)
    rb(b, tuple(sl + Vector((0, 5.0, 0))), (3.4, 0.3, 3.4), "teak")
    for sx in (-1, 1):
        rb(b, tuple(sl + Vector((sx * 1.5, 5.75, 0.3))), (0.12, 1.2, 2.6), "terracotta")
    roof = [Vector((-2.0, 6.55, -2.0)), Vector((2.0, 6.55, -2.0)), Vector((2.0, 6.55, 2.0)), Vector((-2.0, 6.55, 2.0))]
    apex = sl + Vector((0, 8.0, 0))
    for i in range(4):
        a, c = sl + roof[i], sl + roof[(i + 1) % 4]
        mid = (a + c) / 2
        out = (mid - sl) * Vector((1, 0, 1))
        face(b, [tuple(a), tuple(c), tuple(apex)], tuple(out + Vector((0, 1.2, 0))), ("swatch", "terracotta"))
        face(b, [tuple(a + Vector((0, -0.12, 0))), tuple(c + Vector((0, -0.12, 0))), tuple(apex + Vector((0, -0.12, 0)))], tuple(-out - Vector((0, 1.2, 0))), ("swatch", "terracotta"))
    for i in range(6):
        rb(b, tuple(sl + Vector((0, 0.6 + i * 0.8, 2.6 + i * 0.05))), (2.4, 0.16, 0.42), "graphite")
    for x in (-1.3, 1.3):
        rbar(b, tuple(sl + Vector((x, 0, 2.55))), tuple(sl + Vector((x, 5.4, 2.85))), 0.12, "dustyblue", segs=8)
        rbar(b, tuple(sl + Vector((x, 5.4, 2.85))), tuple(sl + Vector((x, 6.6, 1.5))), 0.1, "dustyblue", segs=8)
    top = sl + Vector((0, 5.2, -1.7))
    low = sl + Vector((0, 0.85, -9.6))
    end = sl + Vector((0, 0.7, -10.9))
    for p0, p1 in ((top, low), (low, end)):
        sbar(b, tuple(p0), tuple(p1), 2.2, "mustard", 0.22)
        for sx in (-1.15, 1.15):
            sbar(b, tuple(p0 + Vector((sx, 0.4, 0))), tuple(p1 + Vector((sx, 0.4, 0))), 0.18, "mustard", 0.75)
    rbar(b, tuple(low + Vector((0, -0.2, 0.3))), tuple(sl + Vector((0, 0, -9.3))), 0.12, "dustyblue", segs=6)
    ss = Vector((0, 0, 7))
    for sz in (-0.45, 0.45):
        face(b, [tuple(ss + Vector((-0.6, 0, sz))), tuple(ss + Vector((0.6, 0, sz))), tuple(ss + Vector((0, 1.35, sz)))], (0, 0, sz), ("swatch", "dustyblue"))
        face(b, [tuple(ss + Vector((-0.6, 0, sz * 0.8))), tuple(ss + Vector((0.6, 0, sz * 0.8))), tuple(ss + Vector((0, 1.35, sz * 0.8)))], (0, 0, -sz), ("swatch", "dustyblue"))
    rbar(b, tuple(ss + Vector((0, 1.3, -0.55))), tuple(ss + Vector((0, 1.3, 0.55))), 0.14, "graphite", segs=8)
    a = math.radians(12)
    d = Vector((math.cos(a), math.sin(a), 0))
    piv = ss + Vector((0, 1.45, 0))
    sbar(b, tuple(piv - d * 5.5), tuple(piv + d * 5.5), 1.0, "teak", 0.28)
    for e in (-1, 1):
        c = piv + d * (e * 4.5)
        rb(b, tuple(c + Vector((0, 0.18, 0))), (1.2, 0.12, 0.95), "rubber")
        hp = piv + d * (e * 3.7)
        rbar(b, tuple(hp + Vector((0, 0.1, -0.35))), tuple(hp + Vector((0, 0.95, -0.35))), 0.06, "graphite", segs=6)
        rbar(b, tuple(hp + Vector((0, 0.1, 0.35))), tuple(hp + Vector((0, 0.95, 0.35))), 0.06, "graphite", segs=6)
        rbar(b, tuple(hp + Vector((0, 0.95, -0.35))), tuple(hp + Vector((0, 0.95, 0.35))), 0.06, "graphite", segs=6)
    return [finish(b)]


# ------------------------------------------------------------------ memorial

def memorial():
    b = Builder("Bantayog_Base", M)
    LT = ("swatch", "limestone")
    sweep_rect(b, -5, 5, -5, 5, 0, [(0, 0), (0, 0.85), (-0.12, 1.0), (-5, 1.0)], LT)
    sweep_rect(b, -3.75, 3.75, -3.75, 3.75, 1.0, [(0, 0), (0, 0.85), (-0.12, 1.0), (-3.75, 1.0)], ("swatch", "limestone_lt"))
    G = ("swatch", "granite")
    rb(b, (0, 3.2, 0), (4.6, 2.4, 4.6), "granite")
    sweep_rect(b, -2.3, 2.3, -2.3, 2.3, 2.0, [(0, 0), (0.25, 0), (0.25, 0.2), (0.1, 0.32), (0, 0.4)], G)
    sweep_rect(b, -2.3, 2.3, -2.3, 2.3, 4.25, [(0, 0), (0.1, 0.05), (0.25, 0.18), (0.25, 0.45), (0, 0.45)], G)
    rb(b, (0, 4.62, 0), (5.0, 0.16, 5.0), "granite")
    fr = Frame((0, 0, -2.3), (1, 0, 0), (0, 0, -1))
    signs = [(-1, -1), (1, -1), (1, 1), (-1, 1), (-1, -1)]
    path = [(-2.15, 2.25), (2.15, 2.25), (2.15, 4.15), (-2.15, 4.15), (-2.15, 2.25)]
    band(b, fr, path, 0.18, 0, 0.32, ("swatch", "bronze"), outward=lambda i: signs[i])
    off = Builder("Bantayog_Offerings", M)
    fl = Builder("Bantayog_Flames", M)
    for i, x in enumerate((-3.2, -2.55, -1.9, 1.9, 2.55, 3.2)):
        z = -3.0 + (i % 2) * 0.4
        if i in (0, 2, 4):
            lathe(off, x, z, 2.0, [(0, 0), (0.24, 0), (0.24, 0.62), (0.2, 0.62), (0.2, 0.08), (0, 0.08)], segs=10, key="mirror")
            lathe(off, x, z, 2.02, [(0, 0), (0.17, 0), (0.17, 0.5), (0, 0.52)], segs=10, key="wax")
            plaza.lathe(fl, x, z, 2.52, [(0, 0), (0.06, 0.04), (0.09, 0.12), (0.06, 0.22), (0, 0.32)], segs=8, key="flame", smooth=True)
        else:
            for k in range(3):
                a = k * 2.1
                tip = (x + math.cos(a) * 0.2, 2.85 + k * 0.08, z + math.sin(a) * 0.2)
                rbar(off, (x, 2.0, z), tip, 0.03, "leaf", segs=4)
                ellipsoid(off, tip, (0.36, 0.3, 0.36), ("flower_w", "flower_r", "flower_y", "flower_p")[(i + k) % 4], subdiv=1)
            ellipsoid(off, (x, 2.3, z), (0.5, 0.22, 0.3), "leaf", subdiv=1)
    return [finish(b), statue(), finish(off), finish(fl)]


def statue():
    """Rene Clert Baterbonia's memorial statue (City.reneStatue's proportions), smooth painted
    resin. Scale u = 1.55 from fig = (0, 4.7, 0), facing -Z."""
    b = Builder("Rene_Statue", M)
    u, fy = 1.55, 4.7

    def P(x, y, z):
        return (x * u, fy + y * u, z * u)
    for s in (-1, 1):
        ellipsoid(b, P(s * 0.33, 0.06, -0.12), (0.6 * u, 0.14 * u, 1.18 * u), "concrete")
        ellipsoid(b, P(s * 0.33, 0.27, -0.12), (0.56 * u, 0.42 * u, 1.05 * u), "sock")
        capsule(b, P(s * 0.33, 0.45, 0.04), P(s * 0.33, 1.75, 0.02), 0.21 * u, 0.2 * u, "sock")
        capsule(b, P(s * 0.33, 1.7, 0.02), P(s * 0.34, 2.4, 0), 0.21 * u, 0.22 * u, "skin")
        ellipsoid(b, P(s * 0.34, 2.4, -0.02), (0.46 * u, 0.5 * u, 0.48 * u), "skin")
        capsule(b, P(s * 0.34, 2.4, 0), P(s * 0.36, 3.05, 0), 0.24 * u, 0.27 * u, "skin")
        plaza.lathe_axis(b, P(s * 0.37, 2.55, 0), P(s * 0.37, 3.3, 0), [(0, 0)] + [(r * u, t) for r, t in [(0.385, 0), (0.39, 0.1), (0.38, 0.95), (0.3, 1.0)]] + [(0, 1.0)], 14, "jersey")
        plaza.lathe_axis(b, P(s * 0.37, 2.53, 0), P(s * 0.37, 2.62, 0), [(0, 0), (0.395 * u, 0), (0.395 * u, 1), (0, 1)], 14, "sock")
        rb(b, P(s * 0.745, 2.95, 0), (0.04 * u, 0.75 * u, 0.22 * u), "jersey_red")
    ellipsoid(b, P(0, 3.22, 0), (1.5 * u, 0.62 * u, 0.86 * u), "jersey")
    ellipsoid(b, P(0, 4.05, 0.01), (1.28 * u, 1.62 * u, 0.66 * u), "jersey", subdiv=3)
    for s in (-1, 1):
        ellipsoid(b, P(s * 0.62, 4.5, 0), (0.32 * u, 0.5 * u, 0.62 * u), "jersey_red")
        rb(b, P(s * 0.09, 4.72, -0.33), (0.08 * u, 0.2 * u, 0.04 * u), "jersey_red")
    capsule(b, P(0, 4.72, 0), P(0, 5.12, 0), 0.21 * u, 0.2 * u, "skin")
    head = Matrix.Translation(Vector(P(0, 5.1, 0))) @ Matrix.Rotation(math.radians(15), 4, "Y") @ Matrix.Rotation(math.radians(11), 4, "X") @ Matrix.Translation(Vector((0, 0.45 * u, 0)))

    def Hd(x, y, z):
        return tuple(head @ Vector((x * u, y * u, z * u)))
    ellipsoid(b, Hd(0, 0, 0), (0.78 * u, 0.98 * u, 0.86 * u), "skin", subdiv=3)
    ellipsoid(b, Hd(0, -0.25, -0.08), (0.66 * u, 0.5 * u, 0.7 * u), "skin")
    for s in (-1, 1):
        ellipsoid(b, Hd(s * 0.39, 0, 0.03), (0.12 * u, 0.26 * u, 0.2 * u), "skin", subdiv=1)
        ellipsoid(b, Hd(s * 0.17, 0.04, -0.37), (0.13 * u, 0.07 * u, 0.06 * u), "hair", subdiv=1)
        ellipsoid(b, Hd(s * 0.17, 0.16, -0.38), (0.2 * u, 0.05 * u, 0.06 * u), "hair", subdiv=1)
    ellipsoid(b, Hd(0, -0.08, -0.42), (0.12 * u, 0.2 * u, 0.12 * u), "skin", subdiv=1)
    ellipsoid(b, Hd(0, -0.29, -0.39), (0.18 * u, 0.06 * u, 0.06 * u), "clay_dk", subdiv=1)
    ellipsoid(b, Hd(0, 0.17, 0.04), (0.84 * u, 0.74 * u, 0.92 * u), "hair")
    ellipsoid(b, Hd(0, 0.02, 0.17), (0.8 * u, 0.74 * u, 0.62 * u), "hair")
    for x in (-0.2, 0, 0.2):
        ellipsoid(b, Hd(x * 1.1, 0.3, -0.3), (0.34 * u, 0.2 * u, 0.3 * u), "hair", subdiv=1)
    ball = Vector(P(-0.35, 3.45, -0.55))
    for arm in ((P(-0.86, 4.62, 0), P(-0.97, 3.95, 0.12), P(-0.86, 3.5, -0.52)), (P(0.86, 4.62, 0), P(0.82, 3.85, -0.12), P(0.1, 3.35, -0.75))):
        ellipsoid(b, arm[0], (0.5 * u, 0.5 * u, 0.5 * u), "skin")
        capsule(b, arm[0], arm[1], 0.2 * u, 0.18 * u, "skin")
        capsule(b, arm[1], arm[2], 0.18 * u, 0.16 * u, "skin")
        ellipsoid(b, tuple(Vector(arm[2]) + (ball - Vector(arm[2])).normalized() * 0.05), (0.3 * u, 0.4 * u, 0.42 * u), "skin", subdiv=1)
    ellipsoid(b, tuple(ball), (1.0 * u, 1.0 * u, 1.0 * u), "ball", subdiv=3)
    for ax in ("x", "y", "z"):
        b.ring(R(*ball), 0.51 * u, 0.49 * u, 0.04 * u, segs=24, key="black", axis=ax)
    return finish(b)


# ------------------------------------------------------------------ event stage

def truss_v(b, x, z, y0, y1, w=1.2, r=0.09):
    h = w / 2
    corners = [(-h, -h), (h, -h), (h, h), (-h, h)]
    for cx, cz in corners:
        rbar(b, (x + cx, y0, z + cz), (x + cx, y1, z + cz), r, "alu", segs=6)
    n = max(1, int((y1 - y0) / w))
    for i in range(n):
        ya, yb = y0 + (y1 - y0) * i / n, y0 + (y1 - y0) * (i + 1) / n
        for k in range(4):
            (ax, az), (bx, bz) = corners[k], corners[(k + 1) % 4]
            if i % 2:
                ax, az, bx, bz = bx, bz, ax, az
            rbar(b, (x + ax, ya, z + az), (x + bx, yb, z + bz), r * 0.55, "alu", segs=4)


def truss_h(b, p0, p1, w=1.2, r=0.09):
    a, c = Vector(p0), Vector(p1)
    d = (c - a).normalized()
    side = d.cross(Vector((0, 1, 0))).normalized() * (w / 2)
    up = Vector((0, w / 2, 0))
    corners = [-side - up, side - up, side + up, -side + up]
    for k in corners:
        rbar(b, tuple(a + k), tuple(c + k), r, "alu", segs=6)
    n = max(1, int((c - a).length / w))
    for i in range(n):
        pa, pb = a + (c - a) * (i / n), a + (c - a) * ((i + 1) / n)
        for k in range(4):
            ka, kb = corners[k], corners[(k + 1) % 4]
            if i % 2:
                ka, kb = kb, ka
            rbar(b, tuple(pa + ka), tuple(pb + kb), r * 0.55, "alu", segs=4)


def stage():
    b = Builder("Stage_Set", M)
    W, D, Hp = 34, 16, 3.2
    rb(b, (0, Hp - 0.1, D / 2), (W, 0.2, D), "teak")
    for k in range(1, 16):
        rb(b, (0, Hp + 0.004, k), (W, 0.01, 0.05), "teak_dk")
    rb(b, (0, (Hp - 0.2) / 2, D / 2 + 0.1), (W - 0.2, Hp - 0.2, D - 0.4), "fabric_dk")
    pleat = 0.6
    n = int(W / pleat)
    for i in range(n):
        x0 = -W / 2 + i * pleat
        za, zb = -0.08, -0.2
        face(b, [(x0, 0.05, za), (x0 + pleat / 2, 0.05, zb), (x0 + pleat / 2, Hp - 0.2, zb), (x0, Hp - 0.2, za)], (0, 0, -1), ("swatch", "fabric_dk"))
        face(b, [(x0 + pleat / 2, 0.05, zb), (x0 + pleat, 0.05, za), (x0 + pleat, Hp - 0.2, za), (x0 + pleat / 2, Hp - 0.2, zb)], (0, 0, -1), ("swatch", "fabric_dk"))
    rb(b, (0, Hp - 0.1, -0.12), (W + 0.1, 0.22, 0.3), "graphite")
    for s in (-1, 1):
        for i in range(1, 5):
            h = i * Hp / 4
            z = 2 + (4 - i) * 1.2 + 0.6
            rb(b, (s * (W / 2 + 1.5), h / 2, z), (3, h, 1.2), "concrete")
            rb(b, (s * (W / 2 + 1.5), h - 0.02, z - 0.55), (3.05, 0.06, 0.12), "concrete_dk")
        x = s * (W / 2 + 3.05)
        rbar(b, (x, 1.6 + 3.0, 6.4), (x, 4.4 + 3.0, 2.0), 0.08, "alu", segs=6)
        for z, y in ((6.4, 0.8), (2.0, 3.2)):
            rbar(b, (x, y, z), (x, y + 3.0, z), 0.07, "alu", segs=6)
    for s in (-1, 1):
        for z in (0.6, D - 0.6):
            truss_v(b, s * (W / 2 - 0.6), z, 0, 19.6)
            rb(b, (s * (W / 2 - 0.6), 0.1, z), (1.8, 0.2, 1.8), "graphite")
    for z in (0.6, D - 0.6):
        truss_h(b, (-W / 2 + 0.6, 19.6, z), (W / 2 - 0.6, 19.6, z))
    for s in (-1, 1):
        truss_h(b, (s * (W / 2 - 0.6), 19.6, 0.6), (s * (W / 2 - 0.6), 19.6, D - 0.6))
    rb(b, (0, 20.45, D / 2), (W + 2, 0.3, D + 2), "graphite")
    rb(b, (0, 20.2, -0.35), (W + 2.2, 0.8, 0.3), "graphite_dk")
    # sign frame on the backdrop (board 28 x 5 at y 12, back face on the backdrop at z 15)
    fr = Frame((0, 0, D - 1.0), (1, 0, 0), (0, 0, -1))
    signs = [(-1, -1), (1, -1), (1, 1), (-1, 1), (-1, -1)]
    band(b, fr, [(-14, 9.5), (14, 9.5), (14, 14.5), (-14, 14.5), (-14, 9.5)], 0.35, 0, 0.42, ("swatch", "alu"), outward=lambda i: signs[i])
    # speakers
    for s in (-1, 1):
        for k in range(2):
            c = (s * (W / 2 - 2), 2 + k * 4, -2)
            rb(b, c, (3.4, 4, 3), "graphite_dk")
            rb(b, (c[0], c[1], -3.52), (3.0, 3.6, 0.06), "black")
            b.ring(R(c[0], c[1] - 0.5, -3.58), 1.1, 0.9, 0.08, segs=20, key="graphite", axis="y")
            b.cyl(R(c[0], c[1] - 0.5, -3.56), 0.9, 0.04, segs=20, key="rubber", axis="y")
            b.cyl(R(c[0], c[1] + 1.2, -3.56), 0.35, 0.04, segs=12, key="graphite", axis="y")
    # par cans on the front truss
    for s in (-1, 1):
        pos = Vector((s * 10, 19, 1))
        look = Vector((0, -math.sin(math.radians(35)), -math.cos(math.radians(35))))
        plaza.lathe_axis(b, tuple(pos - look * 0.9), tuple(pos + look * 0.9), [(0, 0), (0.55, 0), (0.62, 0.15), (0.62, 0.9), (0.7, 1.0), (0, 1.0)], 14, "graphite_dk", smooth=False)
        plaza.lathe_axis(b, tuple(pos + look * 0.9), tuple(pos + look * 0.92), [(0, 0), (0.58, 0), (0.58, 1), (0, 1)], 14, "bulb", smooth=False)
        for sx in (-0.75, 0.75):
            rbar(b, tuple(pos + Vector((sx, 0, 0))), (pos.x + sx, 19.6, pos.z - 0.4), 0.06, "graphite", segs=4)
    # festoon cable through the kept Bulb parts
    prev = None
    for i in range(17):
        p = (-W / 2 + 1 + i * (W - 2) / 16, 18.4 - math.sin(i / 16 * math.pi) * 1.5 + 0.35, 0.2)
        lathe(b, p[0], p[2], p[1] - 0.12, [(0, 0), (0.16, 0), (0.16, 0.3), (0, 0.3)], segs=8, key="black")
        if prev:
            sbar(b, prev, (p[0], p[1] + 0.2, p[2]), 0.05, "black")
        prev = (p[0], p[1] + 0.2, p[2])
    return [finish(b)]


# ------------------------------------------------------------------ court

def court():
    b = Builder("Court_Fixtures", M)
    W, Lc = 44, 80
    for e in (-1, 1):
        base = e * (Lc / 2)
        pz = base + e * 2.5
        rb(b, (0, 6.5, pz), (0.8, 13, 0.8), "graphite")
        rb(b, (0, 3.0, pz), (1.3, 6, 1.3), "slate")
        rb(b, (0, 0.15, pz), (2.4, 0.3, 2.4), "concrete_dk")
        sbar(b, (0, 12.9, pz), (0, 12.9, base - e * 0.05), 0.4, "graphite")
        sbar(b, (0, 9.8, pz), (0, 11.4, base - e * 0.05), 0.3, "graphite")
        bz = base - e * 0.2
        rb(b, (0, 12.5, bz), (7.2, 4.4, 0.25), "graphite")
        rb(b, (0, 12.5, bz - e * 0.14), (6.8, 4.0, 0.04), "board")
        for (cx, cy, w, h) in ((0, 12.7, 2.4, 0.12), (0, 11.1, 2.4, 0.12), (-1.15, 11.9, 0.12, 1.6), (1.15, 11.9, 0.12, 1.6)):
            rb(b, (cx, cy, bz - e * 0.17), (w, h, 0.03), "black")
        rz = base - e * 1.9
        b.ring(R(0, 11, rz), 1.45, 1.33, 0.1, segs=24, key="ring", axis="z")
        sbar(b, (0, 11, bz - e * 0.15), (0, 11, rz - e * 1.3), 0.25, "ring", 0.08)
        for k in range(12):
            a = 2 * math.pi * k / 12
            a2 = a + math.pi / 6
            rbar(b, (math.cos(a) * 1.38, 10.95, rz + math.sin(a) * 1.38), (math.cos(a2) * 0.85, 9.6, rz + math.sin(a2) * 0.85), 0.03, "net", segs=4)
        for yy, rr in ((10.5, 1.15), (10.0, 0.98)):
            b.ring(R(0, yy, rz), rr + 0.03, rr - 0.03, 0.04, segs=16, key="net", axis="z")
    for tier in range(3):
        x = -W / 2 - 4 - tier * 2.2
        h = 1.6 + tier * 1.4
        rb(b, (x, h / 2, 0), (2.2, h, Lc - 30), "concrete")
        rb(b, (x - 0.15, h + 0.12, 0), (1.5, 0.22, Lc - 30.4), "alu")
        for z in range(-24, 25, 6):
            rb(b, (x - 0.15, h + 0.0, z), (1.2, 0.1, 0.2), "graphite")
    xt = -W / 2 - 4 - 2 * 2.2 - 1.0
    for z in range(-25, 26, 5):
        rbar(b, (xt, 4.4 + 1.6 - 1.4, z), (xt, 4.4 + 3.4, z), 0.07, "alu", segs=6)
    rbar(b, (xt, 4.4 + 3.4, -25), (xt, 4.4 + 3.4, 25), 0.08, "alu", segs=6)
    for sx in (-1, 1):
        for sz in (-1, 1):
            px, pz = sx * (W / 2 + 4), sz * (Lc / 2 + 3)
            lathe(b, px, pz, 0, [(0, 0), (0.9, 0), (0.9, 0.4), (0.55, 0.6), (0.5, 4), (0.32, 24), (0, 24)], segs=10, key="graphite")
            d = Vector((-px, 0, -pz)).normalized()
            fr = Frame((px, 0, pz), d.cross(Vector((0, 1, 0))), d)
            prism2(b, fr, [(-2.4, 23.8), (2.4, 23.8), (2.4, 24.2), (-2.4, 24.2)], -0.2, 0.2, ("swatch", "graphite"))
            for k in (-1.5, 0, 1.5):
                prism2(b, fr, [(k - 0.65, 24.3), (k + 0.65, 24.3), (k + 0.65, 25.5), (k - 0.65, 25.5)], 0.0, 0.45, ("swatch", "graphite_dk"))
                prism2(b, fr, [(k - 0.55, 24.4), (k + 0.55, 24.4), (k + 0.55, 25.4), (k - 0.55, 25.4)], 0.45, 0.47, ("swatch", "bulb"))
    sb = W / 2 + 6
    for dz in (-6, 6):
        rbar(b, (sb, 0, dz), (sb, 10.2, dz), 0.25, "graphite", segs=10)
    fr = Frame((sb + 0.15, 0, 0), (0, 0, 1), (-1, 0, 0))
    signs = [(-1, -1), (1, -1), (1, 1), (-1, 1), (-1, -1)]
    band(b, fr, [(-8, 10), (8, 10), (8, 14), (-8, 14), (-8, 10)], 0.4, 0, 0.45, ("swatch", "graphite_dk"), outward=lambda i: signs[i])
    prism2(b, fr, [(-8.4, 9.6), (8.4, 9.6), (8.4, 14.4), (-8.4, 14.4)], -0.35, 0.0, ("swatch", "graphite_dk"))
    return [finish(b)]


# ------------------------------------------------------------------ restroom

def restroom():
    b = Builder("Restroom_Shell", M)
    rb(b, (0, 0.2, 0.5), (17, 0.4, 12), "concrete")
    W_ = ("swatch", "white")
    fr = Frame((0, 0, -5), (1, 0, 0), (0, 0, -1))
    arch_wall(b, fr, -8.3, 8.3, 0.4, 10, 0.6, [{"x": -4, "w": 3.5, "y": 0.4, "h": 6.6, "round": False}, {"x": 4, "w": 3.5, "y": 0.4, "h": 6.6, "round": False}], W_)
    rb(b, (0, 5.2, 5), (16.6, 9.6, 0.6), "white")
    for s in (-1, 1):
        rb(b, (s * 8, 5.2, 0), (0.6, 9.6, 9.4), "white")
    for x0, x1 in ((-8.3, -5.75), (-2.25, 2.25), (5.75, 8.3)):
        rb(b, ((x0 + x1) / 2, 1.7, -5.33), (x1 - x0, 2.6, 0.06), "tile_teal")
        for y in (1.0, 1.65, 2.3):
            rb(b, ((x0 + x1) / 2, y, -5.37), (x1 - x0, 0.03, 0.02), "white")
        x = x0 + 0.65
        while x < x1 - 0.1:
            rb(b, (x, 1.7, -5.37), (0.03, 2.6, 0.02), "white")
            x += 0.65
    rb(b, (0, 10.3, 0), (17.4, 0.6, 11.4), "concrete_dk")
    rb(b, (0, 10.25, -5.75), (17.8, 0.7, 0.3), "graphite")
    for x in (-4, 4):
        for sx in (-1, 1):
            rb(b, (x + sx * 1.85, 3.7, -5.35), (0.2, 6.8, 0.15), "graphite")
        rb(b, (x, 7.1, -5.35), (3.9, 0.2, 0.15), "graphite")
        for k in range(4):
            rb(b, (x, 7.7 + k * 0.28, -5.36), (3.0, 0.08, 0.12), "graphite")
    lathe(b, 0, -5.8, 0.4, [(0, 0), (0.45, 0), (0.42, 0.2), (0.28, 0.45), (0.25, 2.0), (0.4, 2.3), (0, 2.3)], segs=12, key="white", smooth=True)
    rb(b, (0, 2.95, -6.0), (2.6, 0.5, 1.4), "white")
    rb(b, (0, 3.18, -6.0), (2.1, 0.06, 1.0), "concrete")
    rbar(b, (0, 3.2, -5.45), (0, 3.85, -5.45), 0.08, "steel", segs=8)
    sbar(b, (0, 3.85, -5.45), (0, 3.85, -5.95), 0.12, "steel")
    rb(b, (0, 5.2, -5.33), (1.9, 2.3, 0.06), "graphite")
    rb(b, (0, 5.2, -5.37), (1.6, 2.0, 0.03), "mirror")
    rb(b, (0, 8.6, -5.33), (11.4, 2.0, 0.06), "graphite")
    rb(b, (0, 7.3, -5.42), (1.5, 0.12, 0.3), "graphite")
    g = Builder("Restroom_Glow", M)
    rb(g, (0, 7.15, -5.5), (1.3, 0.2, 0.5), "bulb")
    return [finish(b), finish(g)]


# ------------------------------------------------------------------ bamboo poles

def bamboo(h):
    b = Builder(f"BambooPole_{h}", M)
    nodes = int(h / 1.5)
    seg = h / nodes
    for i in range(nodes):
        y0 = i * seg
        r = 0.27 - 0.03 * (i / nodes)
        lathe(b, 0, 0, y0, [(r + 0.035, 0), (r, 0.12), (r, seg)], segs=8, key="bamboo" if i % 3 else "bamboo_dk", smooth=True)
    lathe(b, 0, 0, h, [(0, 0), (0.36, 0), (0.38, 0.08), (0.36, 0.5), (0.2, 0.62), (0, 0.66)], segs=10, key="terracotta", smooth=True)
    return finish(b)


kit = []
kit += fountain()
kit += gazebo()
kit += playground()
kit += memorial()
kit += stage()
kit += court()
kit += restroom()
kit += [bamboo(15), bamboo(12)]
rbx.report(kit, "PLAZA KIT")

# preview: pieces laid out in a row (mirrored in x as seen from +Y)
by = {o.name: o for o in kit}
groups = [["Fountain_Stone", "Fountain_Water"], ["Kiosko", "Kiosko_Glow"], ["Palaruan_Set"],
          ["Bantayog_Base", "Rene_Statue", "Bantayog_Offerings", "Bantayog_Flames"], ["Stage_Set"], ["Restroom_Shell", "Restroom_Glow"],
          ["BambooPole_15", "BambooPole_12"]]
x = 0.0
for gnames in groups:
    objs = [by[n] for n in gnames]
    lo, hi = rbx.bounds(objs)
    for i, o in enumerate(objs):
        o.location.x = x - lo[0] + 2 + (4 if gnames[0] == "BambooPole_15" and i else 0)
    x += (hi[0] - lo[0]) + 6
by["Court_Fixtures"].hide_render = True
rbx.render_preview(os.path.join(rbx.EXPORTS, "plaza_kit_row.png"), cam_pos=(x / 2, 150, 40), look_at=(x / 2, 0, 6), size=(2600, 900), lens=40)
for o in kit:
    o.location = (0, 0, 0)
    o.hide_render = True
for n in ("Bantayog_Base", "Rene_Statue", "Bantayog_Offerings", "Bantayog_Flames"):
    by[n].hide_render = False
rbx.render_preview(os.path.join(rbx.EXPORTS, "plaza_kit_statue.png"), cam_pos=(5, 16, 9), look_at=(0, 0, 7.5), size=(1000, 1200), lens=40)
for o in kit:
    o.hide_render = False
by["Court_Fixtures"].location = (0, 0, 0)
rbx.save_blend("plaza_kit")
rbx.export("plaza_kit", kit)
