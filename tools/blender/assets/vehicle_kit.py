"""Vehicle kit (checklist #5): traffic cars (sedan, AUV, pickup, jeepney), the TODA tricycle and the
bangka.

ROBLOX-LOCAL coordinates through plaza.R; front = -Z; ground at y = 0; the GLB import turns it half
a turn. Every vehicle is split so the game can colour and light it:
  <Kind>_Body   paint (one colour: the texture is dropped and MeshPart.Color is set per vehicle)
  <Kind>_Trim   tyres, chrome, plastics, lamps housings, interior (textured)
  <Kind>_Glass  tinted glass (transparent)
  <Kind>_Head, <Kind>_Tail   lamp lenses (Neon)
The cars keep CarModels' own Windshield (wiping prompt), Grime, Driver and Root parts, so the
windshield openings here match CarModels' windshield lines exactly.
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import rbx  # noqa: E402

rbx.reset()
import plaza  # noqa: E402
from meshkit import Builder  # noqa: E402
from plaza import R, capsule, ellipsoid, face, finish, lathe, lathe_axis, rb, rbar, rbox, sbar  # noqa: E402

M = plaza.use("Vehicle")
W = ("swatch", "white")


# ------------------------------------------------------------------ helpers

def ring(sec):
    """Closed cross-section from a right half (bottom centre -> top centre)."""
    return list(sec) + [(-x, y) for x, y in reversed(sec[1:-1])]


def loft(b, stations, key, inward=False, caps=True):
    rings = [(z, ring(sec)) for z, sec in stations]
    n = len(rings[0][1])
    for i in range(len(rings) - 1):
        za, ra = rings[i]
        zb, rn = rings[i + 1]
        cy = sum(p[1] for p in ra) / n
        for k in range(n):
            k2 = (k + 1) % n
            pts = [(ra[k][0], ra[k][1], za), (ra[k2][0], ra[k2][1], za), (rn[k2][0], rn[k2][1], zb), (rn[k][0], rn[k][1], zb)]
            mx, my = (ra[k][0] + ra[k2][0]) / 2, (ra[k][1] + ra[k2][1]) / 2
            want = (mx, my - cy, 0)
            if inward:
                want = (-want[0], -want[1], 0)
            face(b, pts, want, ("swatch", key))
    if caps:
        for (z, r), s in ((rings[0], -1), (rings[-1], 1)):
            face(b, [(x, y, z) for x, y in r], (0, 0, s), ("swatch", key))


def car_body(b, keys, wheels, wheel_y, key="white", dz=0.45):
    """Lofted car shell. keys = [(z, half width, bottom y, top y)] front -> back; wheels = [(z, arch r)].
    Returns the stations (for the wheel-arch liners)."""
    z0, z1 = keys[0][0], keys[-1][0]
    zs = {k[0] for k in keys}
    z = z0
    while z < z1:
        zs.add(round(z, 4))
        z += dz
    for zc, ra in wheels:
        for i in range(17):
            zz = zc - ra * math.cos(math.pi * i / 16)
            if z0 < zz < z1:
                zs.add(round(zz, 4))
    zs = sorted(zs)

    def interp(z):
        for i in range(len(keys) - 1):
            a, c = keys[i], keys[i + 1]
            if a[0] <= z <= c[0]:
                t = (z - a[0]) / (c[0] - a[0]) if c[0] > a[0] else 0
                return [a[j] + (c[j] - a[j]) * t for j in (1, 2, 3)]
        return list(keys[-1][1:])
    stations = []
    for z in zs:
        w, yb, yt = interp(z)
        for zc, ra in wheels:
            d = abs(z - zc)
            if d < ra:
                yb = max(yb, wheel_y + math.sqrt(ra * ra - d * d))
        yb = min(yb, yt - 0.45)
        h = yt - yb
        sec = [(0, yb), (w - 0.25, yb), (w, yb + min(0.3, h * 0.25)), (w, yt - min(0.35, h * 0.3)), (w - 0.15, yt - 0.07), (w - 0.4, yt), (0, yt)]
        stations.append((z, sec))
    loft(b, stations, key)
    return stations


def arch_liners(trim, stations, wheels, x_in):
    """Dark wheel-arch liners under the raised shell (between x_in and the body side)."""
    for zc, ra in wheels:
        sel = [(z, s) for z, s in stations if abs(z - zc) <= ra + 1e-6]
        for i in range(len(sel) - 1):
            (za, sa), (zb, sb) = sel[i], sel[i + 1]
            ya, yb_ = sa[0][1] - 0.01, sb[0][1] - 0.01
            xa, xb = sa[1][0], sb[1][0]
            for s in (1, -1):
                face(trim, [(s * x_in, ya, za), (s * xa, ya, za), (s * xb, yb_, zb), (s * x_in, yb_, zb)], (0, -1, 0), ("swatch", "black"))
        for s in (1, -1):
            pts = [(s * x_in, 0.6, zc - ra)] + [(s * x_in, s_[0][1], z) for z, s_ in sel] + [(s * x_in, 0.6, zc + ra)]
            face(trim, pts, (-s, 0, 0), ("swatch", "black"))


def greenhouse(paint, glass, trim, zfb, zrb, yb, zft, zrt, yt, wb, wt, n=6, bposts=(), rear_glass=True):
    """Cabin from the windshield line (t = 0, left open for CarModels' Windshield part) to the rear
    window (t = 1): side glass, painted roof and pillars."""
    secs = []
    for i in range(n + 1):
        t = i / n
        zb_, zt_ = zfb + (zrb - zfb) * t, zft + (zrt - zft) * t
        secs.append(((wb, yb, zb_), (wt, yt - 0.18, zt_), (wt - 0.35, yt, zt_), (0, yt, zt_)))
    for i in range(n):
        a, c = secs[i], secs[i + 1]
        for s in (1, -1):
            def m(p):
                return (p[0] * s, p[1], p[2])
            face(glass, [m(a[0]), m(c[0]), m(c[1]), m(a[1])], (s, 0.25, 0), W)
            face(paint, [m(a[1]), m(c[1]), m(c[2]), m(a[2])], (s, 1, 0), W)
            face(paint, [m(a[2]), m(c[2]), m(c[3]), m(a[3])], (0, 1, 0), W)
    r = secs[-1]
    rear = [(-r[0][0], r[0][1], r[0][2]), r[0], r[1], r[2], (-r[2][0], r[2][1], r[2][2]), (-r[1][0], r[1][1], r[1][2])]
    face(glass if rear_glass else paint, rear, (0, 0.3, 1), W)
    # front header strip (roof edge over the windshield) and pillars
    f = secs[0]
    for s in (1, -1):
        sbar(paint, (s * (wb - 0.1), yb + 0.02, zfb + 0.06), (s * (wt - 0.1), yt - 0.15, zft + 0.06), 0.32, "white", 0.14)
        sbar(paint, (s * (r[0][0] - 0.12), yb + 0.02, r[0][2] - 0.1), (s * (r[1][0] - 0.12), yt - 0.15, r[1][2] - 0.1), 0.5, "white", 0.16)
        for t in bposts:
            za, zb_ = zfb + (zrb - zfb) * t, zft + (zrt - zft) * t
            sbar(trim, (s * (wb + 0.03), yb + 0.05, za), (s * (wt + 0.03), yt - 0.2, zb_), 0.3, "black", 0.05)
    face(paint, [(-f[1][0], f[1][1], f[1][2]), f[1], f[2], (-f[2][0], f[2][1], f[2][2])], (0, 0.2, -1), W)


def wheel(trim, x, y, z, r, w):
    """Tyre and rim; x is the wheel centre (the rim faces outward, away from x = 0)."""
    s = 1 if x > 0 else -1
    p0, p1 = (x - s * w / 2, y, z), (x + s * w / 2, y, z)
    lathe_axis(trim, p0, p1, [(r * 0.64, 0), (r * 0.9, 0), (r, 0.14), (r, 0.86), (r * 0.9, 1), (r * 0.64, 1)], 14, "rubber", smooth=True)
    lathe_axis(trim, p0, p1, [(0, 0.06), (r * 0.66, 0.06), (r * 0.66, 0.9), (0, 0.9)], 12, "alu", smooth=False)
    lathe_axis(trim, p0, p1, [(0, 0.88), (r * 0.24, 0.88), (r * 0.18, 0.95), (0, 0.95)], 8, "graphite", smooth=False)
    for k in range(5):
        a = 2 * math.pi * k / 5
        dy, dz = math.cos(a) * r * 0.42, math.sin(a) * r * 0.42
        rb(trim, (x + s * (w / 2 - 0.08), y + dy, z + dz), (0.03, r * 0.2, r * 0.2), "graphite")


def lamp(b, c, s, rot_y=0.0):
    rbox(b, (c, (rot_y, 0, 0)), s, "bulb")


def interior(trim, half, z_dash, y_floor, z_front_seat, z_rear_seat, driver_x=-1.2, shirt="dustyblue", head_y=3.8, head_z=-0.45):
    rb(trim, (0, y_floor + 0.55, z_dash), (2 * half - 0.4, 0.5, 0.8), "graphite_dk")
    trim.ring(R(driver_x, y_floor + 1.0, z_dash + 0.65), 0.55, 0.44, 0.08, segs=12, key="black", axis="y")
    for x in (-1.2, 1.2):
        rb(trim, (x, y_floor + 0.05, z_front_seat - 0.75), (1.6, 0.35, 1.4), "fabric_dk")
        rb(trim, (x, y_floor + 0.75, z_front_seat), (1.6, 1.5, 0.35), "fabric_dk")
    if z_rear_seat is not None:
        rb(trim, (0, y_floor + 0.05, z_rear_seat - 0.75), (2 * half - 0.8, 0.35, 1.3), "fabric_dk")
        rb(trim, (0, y_floor + 0.7, z_rear_seat), (2 * half - 0.8, 1.4, 0.35), "fabric_dk")
    ellipsoid(trim, (driver_x, head_y - 0.95, head_z + 0.1), (1.5, 1.2, 0.8), shirt, subdiv=1)


# ------------------------------------------------------------------ sedan

def sedan():
    K = "Sedan"
    body, trim, glass, head, tail = (Builder(f"{K}_{s}", M) for s in ("Body", "Trim", "Glass", "Head", "Tail"))
    wheels_ = [(-4.2, 1.38), (4.2, 1.38)]
    keys = [(-6.6, 2.45, 1.05, 2.15), (-6.35, 2.72, 0.85, 2.45), (-5.4, 2.8, 0.75, 2.62), (-3.4, 2.8, 0.75, 2.9),
            (3.4, 2.8, 0.75, 2.95), (5.6, 2.8, 0.75, 2.98), (6.35, 2.72, 0.85, 2.8), (6.6, 2.45, 1.05, 2.4)]
    st = car_body(body, keys, wheels_, 1.15)
    rb(trim, (0, 1.3, 0), (3.5, 1.4, 12.2), "graphite_dk")
    arch_liners(trim, st, wheels_, 1.75)
    greenhouse(body, glass, trim, -3.4, 3.4, 2.9, -1.75, 1.9, 4.72, 2.55, 2.15, n=6, bposts=(0.47,))
    for z in (-4.2, 4.2):
        for s in (-1, 1):
            wheel(trim, s * 2.3, 1.15, z, 1.15, 0.8)
    common_trim(trim, head, tail, 2.8, -6.6, 6.6, 1.05, 2.15, 2.4)
    for z in (-1.2, 1.6):
        for s in (-1, 1):
            rb(trim, (s * 2.81, 1.85, z), (0.02, 1.6, 0.04), "black")
    for s in (-1, 1):
        rb(trim, (s * 2.83, 2.4, -0.9), (0.04, 0.12, 0.5), "alu")
        rb(trim, (s * 2.83, 2.4, 2.0), (0.04, 0.12, 0.5), "alu")
        rb(trim, (s * 2.95, 3.25, -2.6), (0.35, 0.32, 0.5), "graphite")
    interior(trim, 2.55, -2.75, 2.35, 0.55, 2.6)
    return [finish(x) for x in (body, trim, glass, head, tail)]


def common_trim(trim, head, tail, w, zf, zr, ybf, ytf, ytr):
    """Bumpers, grille, plate, lamp housings and lenses for a lofted car."""
    rb(trim, (0, ybf + 0.2, zf - 0.08), (2 * w - 0.3, 0.55, 0.3), "graphite_dk")
    rb(trim, (0, ybf + 0.2, zr + 0.08), (2 * w - 0.3, 0.55, 0.3), "graphite_dk")
    rb(trim, (0, ybf + 0.75, zf - 0.02), (2.0, 0.45, 0.06), "black")
    for k in range(4):
        rb(trim, (0, ybf + 0.6 + k * 0.1, zf - 0.05), (1.9, 0.03, 0.02), "graphite")
    rb(trim, (0, ybf + 0.75, zr + 0.03), (1.7, 0.5, 0.05), "board")
    for s in (-1, 1):
        lamp(head, (s * (w - 0.75), ytf - 0.35, zf + 0.06), (1.0, 0.32, 0.12))
        rb(trim, (s * (w - 0.75), ytf - 0.35, zf + 0.1), (1.12, 0.42, 0.06), "graphite_dk")
        lamp(tail, (s * (w - 0.7), ytr - 0.4, zr - 0.04), (1.0, 0.35, 0.12))
        rb(trim, (s * (w - 0.7), ytr - 0.4, zr - 0.08), (1.12, 0.45, 0.06), "graphite_dk")


# ------------------------------------------------------------------ AUV

def auv():
    K = "AUV"
    body, trim, glass, head, tail = (Builder(f"{K}_{s}", M) for s in ("Body", "Trim", "Glass", "Head", "Tail"))
    wheels_ = [(-4.6, 1.42), (4.4, 1.42)]
    keys = [(-7.15, 2.65, 1.1, 2.6), (-6.9, 2.92, 0.9, 2.95), (-5.6, 2.95, 0.8, 3.1), (-3.3, 2.95, 0.8, 3.2),
            (6.6, 2.95, 0.8, 3.25), (6.9, 2.9, 0.9, 3.2), (7.15, 2.7, 1.1, 3.0)]
    st = car_body(body, keys, wheels_, 1.2)
    rb(trim, (0, 1.3, 0), (3.6, 1.4, 13.2), "graphite_dk")
    arch_liners(trim, st, wheels_, 1.8)
    greenhouse(body, glass, trim, -3.3, 6.95, 3.2, -2.7, 6.75, 5.62, 2.82, 2.7, n=8, bposts=(0.33, 0.66))
    for z in (-4.6, 4.4):
        for s in (-1, 1):
            wheel(trim, s * 2.42, 1.2, z, 1.2, 0.85)
    common_trim(trim, head, tail, 2.95, -7.15, 7.15, 1.1, 2.6, 3.0)
    for s in (-1, 1):
        rb(trim, (s * 3.08, 3.6, -2.95), (0.35, 0.35, 0.5), "graphite")
        for z in (-0.9, 3.0):
            rb(trim, (s * 2.96, 2.15, z), (0.02, 1.9, 0.04), "black")
        rb(trim, (s * 2.4, 5.75, 2.0), (0.14, 0.14, 8.6), "alu")
        for z in (-2.0, 2.0, 6.0):
            rb(trim, (s * 2.4, 5.68, z), (0.2, 0.12, 0.3), "graphite")
    rb(trim, (0, 2.5, 7.2), (1.4, 1.4, 0.25), "graphite_dk")  # spare-tyre cover
    interior(trim, 2.8, -2.9, 2.6, 0.2, 3.4, head_y=4.6, head_z=-1.4)
    return [finish(x) for x in (body, trim, glass, head, tail)]


# ------------------------------------------------------------------ pickup

def pickup():
    K = "Pickup"
    body, trim, glass, head, tail = (Builder(f"{K}_{s}", M) for s in ("Body", "Trim", "Glass", "Head", "Tail"))
    wheels_ = [(-4.6, 1.5), (4.6, 1.5)]
    keys = [(-7.35, 2.6, 1.15, 2.75), (-7.1, 2.85, 0.95, 3.05), (-5.6, 2.9, 0.9, 3.15), (-4.3, 2.9, 0.9, 3.25),
            (7.0, 2.9, 0.9, 3.3), (7.3, 2.75, 1.05, 3.2)]
    st = car_body(body, keys, wheels_, 1.25)
    rb(trim, (0, 1.4, 0), (3.5, 1.4, 13.8), "graphite_dk")
    arch_liners(trim, st, wheels_, 1.75)
    greenhouse(body, glass, trim, -4.3, 1.6, 3.25, -2.6, 1.45, 5.4, 2.72, 2.55, n=5, bposts=(0.55,))
    # bed walls, tailgate, liner, roll bar
    for s in (-1, 1):
        rb(body, (s * 2.77, 3.8, 4.5), (0.26, 1.1, 5.6), "white")
        rb(trim, (s * 2.77, 4.37, 4.5), (0.3, 0.06, 5.6), "graphite")
    rb(body, (0, 3.8, 1.85), (5.8, 1.1, 0.25), "white")
    rb(body, (0, 3.8, 7.18), (5.8, 1.1, 0.25), "white")
    rb(trim, (0, 3.33, 4.5), (5.25, 0.04, 5.1), "graphite_dk")
    for z in range(5):
        rb(trim, (0, 3.36, 2.4 + z * 1.05), (5.2, 0.04, 0.12), "black")
    rb(trim, (0, 3.9, 7.33), (1.6, 0.45, 0.04), "board")
    for z in (-4.6, 4.6):
        for s in (-1, 1):
            wheel(trim, s * 2.38, 1.25, z, 1.25, 0.9)
    common_trim(trim, head, tail, 2.9, -7.35, 7.3, 1.15, 2.75, 4.2)
    rb(trim, (0, 1.42, -7.48), (5.6, 0.55, 0.35), "alu")
    for s in (-1, 1):
        rb(trim, (s * 3.02, 3.6, -3.85), (0.35, 0.35, 0.5), "graphite")
        rb(trim, (s * 2.92, 2.2, -1.2), (0.02, 1.8, 0.04), "black")
        rb(trim, (s * 3.0, 0.95, -1.5), (0.3, 0.12, 4.0), "graphite")  # side step
    interior(trim, 2.7, -3.85, 2.65, 0.6, None, head_y=4.35, head_z=-1.3)
    return [finish(x) for x in (body, trim, glass, head, tail)]


# ------------------------------------------------------------------ jeepney

def jeepney():
    K = "Jeepney"
    body, trim, head, tail = (Builder(f"{K}_{s}", M) for s in ("Body", "Trim", "Head", "Tail"))
    # chassis, wheels, fenders
    rb(trim, (0, 2.2, 0), (4.4, 0.6, 19.6), "graphite_dk")
    for z in (-6.4, 6.6):
        for s in (-1, 1):
            wheel(trim, s * 2.55, 1.5, z, 1.5, 1.0)
    for s in (-1, 1):
        prev = None
        for i in range(10):
            a = math.pi * i / 9
            p = (s * 2.55, 1.5 + 1.75 * math.sin(a), -6.4 - 1.75 * math.cos(a))
            if prev:
                sbar(body, prev, p, 1.3, "white", 0.14)
            prev = p
    # hood with a sloped nose, cowl
    fr = plaza.Frame((-2.5, 0, 0), (0, 0, 1), (-1, 0, 0))
    plaza.prism2(body, fr, [(-9.95, 2.6), (-4.85, 2.6), (-4.85, 4.95), (-9.4, 4.78), (-9.95, 4.25)], -5.0, 0.0, W)
    rb(trim, (0, 4.8, -7.2), (0.12, 0.06, 4.4), "alu")
    # grille, bumper, round headlights, horses
    rb(trim, (0, 3.5, -10.0), (4.0, 1.5, 0.1), "alu")
    for k in range(6):
        rb(trim, (0, 2.9 + k * 0.24, -10.06), (3.6, 0.08, 0.04), "black")
    rb(trim, (0, 2.35, -10.2), (6.4, 0.6, 0.4), "alu")
    for s in (-1, 1):
        lathe_axis(trim, (s * 2.1, 4.1, -9.85), (s * 2.1, 4.1, -10.08), [(0, 0), (0.62, 0), (0.62, 1), (0, 1)], 14, "alu", smooth=False)
        lathe_axis(head, (s * 2.1, 4.1, -10.06), (s * 2.1, 4.1, -10.12), [(0, 0), (0.5, 0), (0.5, 1), (0, 1)], 14, "bulb", smooth=False)
        hx = s * 1.3
        capsule(trim, (hx, 5.05, -8.9), (hx, 5.15, -9.6), 0.18, 0.15, "alu", segs=8)
        capsule(trim, (hx, 5.15, -9.6), (hx, 5.6, -9.95), 0.1, 0.12, "alu", segs=8)
        for dz in (-8.75, -9.45):
            rbar(trim, (hx, 4.92, dz), (hx, 5.0, dz), 0.05, "alu", segs=4)
    # passenger body: lower side panels with the rear-wheel arch, stripes, back with the entrance
    for s in (-1, 1):
        x = s * 3.1
        rb(body, (x, 3.85, -0.025), (0.3, 2.7, 9.75), "white")
        rb(body, (x, 3.85, 9.125), (0.3, 2.7, 1.55), "white")
        rb(body, (x, 4.25, 6.6), (0.3, 1.9, 3.5), "white")
        prev = None
        for i in range(10):
            a = math.pi * i / 9
            p = (x, 1.5 + 1.75 * math.sin(a), 6.6 - 1.75 * math.cos(a))
            if prev:
                sbar(body, prev, p, 0.32, "white", 0.16)
            prev = p
        rb(trim, (s * 3.27, 4.6, 2.5), (0.04, 0.32, 14.8), "cream")
        rb(trim, (s * 3.27, 3.38, 0.0), (0.04, 0.22, 9.8), "terracotta")
        rb(trim, (s * 3.27, 3.38, 9.1), (0.04, 0.22, 1.6), "terracotta")
        rb(trim, (s * 3.27, 5.25, 2.5), (0.06, 0.1, 14.9), "steel")
        for z in (-4.7, 0.1, 4.9, 9.75):
            rb(trim, (x, 6.25, z), (0.22, 2.1, 0.22), "alu")
        rb(trim, (x, 7.1, 2.5), (0.12, 0.08, 14.9), "alu")
        rb(body, (s * 2.1, 3.85, 9.88), (2.0, 2.7, 0.25), "white")
        rb(trim, (s * 1.1, 6.2, 9.88), (0.18, 2.2, 0.18), "alu")
        # benches along the sides
        rb(trim, (s * 2.3, 3.55, 2.6), (1.2, 0.35, 12.8), "velvet")
        rb(trim, (s * 2.88, 4.4, 2.6), (0.2, 1.4, 12.8), "velvet")
        # windshield frame, mirror arms
        rb(trim, (s * 2.8, 6.1, -4.85), (0.2, 2.35, 0.2), "alu")
        rbar(trim, (s * 2.85, 6.4, -4.9), (s * 3.9, 6.8, -5.4), 0.05, "alu", segs=4)
        rb(trim, (s * 3.95, 6.6, -5.45), (0.3, 0.7, 0.45), "graphite")
    rb(body, (0, 3.85, -4.95), (6.2, 2.7, 0.25), "white")
    rb(trim, (0, 7.28, -4.85), (5.8, 0.2, 0.2), "alu")
    rb(trim, (0, 3.05, 5.0), (4.0, 0.1, 10.0), "graphite_dk")  # floor
    rb(trim, (0, 1.55, 10.25), (2.4, 0.15, 0.6), "alu")  # step
    for s in (-1, 1):
        rbar(trim, (s * 1.0, 3.2, 10.0), (s * 1.0, 7.1, 10.0), 0.06, "alu", segs=6)
    # roof, visor, rails
    rb(trim, (0, 7.45, 2.4), (6.6, 0.4, 15.4), "white")
    rb(trim, (0, 7.47, 2.4), (6.7, 0.18, 15.5), "concrete")
    rb(body, (0, 7.05, -5.25), (6.0, 0.55, 0.5), "white")
    for s in (-1, 1):
        rb(trim, (s * 3.0, 7.85, 2.4), (0.12, 0.12, 14.0), "alu")
        for z in (-3.5, 2.4, 8.3):
            rb(trim, (s * 3.0, 7.75, z), (0.12, 0.25, 0.12), "alu")
    # rear lamps
    for s in (-1, 1):
        lamp(tail, (s * 2.4, 3.2, 10.02), (1.0, 0.5, 0.1))
    # driver seat and shirt
    rb(trim, (-1.2, 4.2, -2.6), (1.6, 0.35, 1.4), "fabric_dk")
    rb(trim, (-1.2, 5.0, -1.9), (1.6, 1.6, 0.3), "fabric_dk")
    trim.ring(R(-1.2, 5.9, -4.2), 0.6, 0.5, 0.08, segs=12, key="black", axis="y")
    ellipsoid(trim, (-1.2, 5.4, -3.4), (1.5, 1.2, 0.8), "dustyblue", subdiv=1)
    return [finish(x) for x in (body, trim, head, tail)]


# ------------------------------------------------------------------ tricycle

def tricycle():
    K = "Tricycle"
    body, trim, glass, head = (Builder(f"{K}_{s}", M) for s in ("Body", "Trim", "Glass", "Head"))
    bx = -1.4
    for z in (-2.4, 1.8):
        wheel(trim, bx + 0.22, 1.0, z, 1.0, 0.45)
    # motorcycle: tank and side covers (paint), engine, exhaust, fork, bars, seat
    capsule(body, (bx, 2.55, -1.55), (bx, 2.35, -0.2), 0.45, 0.4, "white", segs=10)
    rb(body, (bx, 2.15, 1.25), (0.75, 0.55, 1.5), "white")
    prev = None
    for i in range(7):
        a = math.pi * (0.15 + 0.7 * i / 6)
        p = (bx, 1.0 + 1.2 * math.sin(a), -2.4 - 1.2 * math.cos(a))
        if prev:
            sbar(body, prev, p, 0.55, "white", 0.1)
        prev = p
    rb(trim, (bx, 1.5, -0.45), (0.7, 0.8, 1.2), "graphite")
    rbar(trim, (bx + 0.42, 1.15, -0.1), (bx + 0.42, 1.45, 2.5), 0.13, "steel", segs=8)
    for dx in (-0.2, 0.2):
        rbar(trim, (bx + dx, 1.0, -2.4), (bx + dx, 3.25, -2.05), 0.07, "alu", segs=6)
    rbar(trim, (bx - 0.9, 3.45, -2.0), (bx + 0.9, 3.45, -2.0), 0.06, "graphite", segs=6)
    for s in (-1, 1):
        rb(trim, (bx + s * 0.9, 3.45, -2.0), (0.3, 0.14, 0.14), "rubber")
    rb(trim, (bx, 2.75, 0.75), (0.8, 0.28, 1.8), "fabric_dk")
    rbar(trim, (bx, 1.6, -0.9), (bx, 2.3, -1.6), 0.08, "graphite", segs=6)
    lathe_axis(trim, (bx, 3.1, -2.25), (bx, 3.1, -2.48), [(0, 0), (0.34, 0), (0.34, 1), (0, 1)], 12, "graphite", smooth=False)
    lathe_axis(head, (bx, 3.1, -2.46), (bx, 3.1, -2.52), [(0, 0), (0.28, 0), (0.28, 1), (0, 1)], 12, "bulb", smooth=False)
    # sidecar: base, shell (paint), seats, posts, roof with the name board, windscreen
    rb(trim, (1.25, 1.3, 0), (2.9, 0.35, 4.4), "graphite_dk")
    rbar(trim, (-0.9, 1.3, -1.2), (0.0, 1.3, -1.2), 0.08, "graphite", segs=6)
    rbar(trim, (-0.9, 1.3, 1.2), (0.0, 1.3, 1.2), 0.08, "graphite", segs=6)
    wheel(trim, 2.25, 0.8, 0.4, 0.8, 0.4)
    rb(body, (1.25, 2.55, -2.08), (2.9, 2.3, 0.25), "white")
    rb(body, (2.55, 2.45, 0), (0.25, 2.1, 4.4), "white")
    rb(body, (1.25, 2.45, 2.08), (2.9, 2.1, 0.25), "white")
    rb(body, (-0.05, 1.95, 1.3), (0.2, 1.0, 1.6), "white")
    for p0, p1 in (((-0.2, 3.72, -2.08), (2.7, 3.72, -2.08)), ((2.55, 3.52, -2.2), (2.55, 3.52, 2.2)), ((-0.2, 3.52, 2.08), (2.7, 3.52, 2.08))):
        rbar(trim, p0, p1, 0.09, "alu", segs=6)
    rb(trim, (1.25, 1.95, 0.8), (2.2, 0.45, 1.6), "velvet")
    rb(trim, (1.25, 2.85, 1.8), (2.2, 1.5, 0.25), "velvet")
    for x in (-0.05, 2.5):
        for z in (-2.0, 2.0):
            rbar(trim, (x, 3.5, z), (x, 5.48, z), 0.07, "alu", segs=6)
    rb(body, (1.2, 5.58, 0), (3.5, 0.18, 4.9), "white")
    rb(body, (1.2, 5.4, -2.42), (3.5, 0.4, 0.08), "white")
    rb(trim, (1.2, 5.88, -2.32), (3.2, 0.5, 0.1), "cream")
    for s in (-1, 1):
        rb(trim, (1.2 + s * 1.75, 5.58, 0), (0.06, 0.24, 4.9), "alu")
    rb(trim, (1.2, 4.5, -2.08), (2.5, 0.08, 0.1), "alu")
    rb(trim, (1.2, 3.68, -2.08), (2.5, 0.08, 0.1), "alu")
    rb(glass, (1.2, 4.55, -2.07), (2.4, 1.7, 0.05), "white")
    return [finish(x) for x in (body, trim, glass, head)]


# ------------------------------------------------------------------ bangka

def bangka():
    body, trim = Builder("Bangka_Body", M), Builder("Bangka_Trim", M)
    Lh = 5.6
    zs = [-Lh + i * (2 * Lh) / 24 for i in range(25)]

    def wz(z):
        u = min(1.0, abs(z) / Lh)
        return max(0.03, 1.22 * (1 - u ** 2.2) ** 0.6)

    def sheer(z):
        return 1.1 + 0.5 * (abs(z) / Lh) ** 2.4

    def keel(z):
        return -0.1 + 0.3 * (abs(z) / Lh) ** 2
    low, up, inner = [], [], []
    for z in zs:
        w, k, s = wz(z), keel(z), sheer(z)
        low.append((z, [(0, k), (w * 0.55, k + 0.22), (w * 0.93, 0.78), (0, 0.78)]))
        up.append((z, [(0, 0.78), (w * 0.93, 0.78), (w, s), (0, s)]))
        inner.append((z, [(0, k + 0.18), (max(0.02, w * 0.5), k + 0.38), (max(0.02, w - 0.1), s - 0.02), (0, s - 0.02)]))
    loft_open(body, low, "white", skip_top=True)
    loft_open(trim, up, "board", skip_top=True, skip_bottom=True)
    loft_open(trim, inner, "wood_dk", inward=True, skip_top=True)
    for i in range(len(zs) - 1):
        za, zb = zs[i], zs[i + 1]
        for sgn in (1, -1):
            wa, wb_ = wz(za), wz(zb)
            face(trim, [(sgn * (wa - 0.1), sheer(za) - 0.02, za), (sgn * wa, sheer(za), za), (sgn * wb_, sheer(zb), zb), (sgn * (wb_ - 0.1), sheer(zb) - 0.02, zb)], (0, 1, 0), ("swatch", "teak"))
    rb(trim, (0, 0.95, 1.0), (2.0, 0.12, 0.6), "teak")
    rb(trim, (0, 0.95, -1.6), (1.7, 0.12, 0.5), "teak")
    # outriggers: bamboo floats on curved arms
    for x in (-5.5, 5.5):
        n = 5
        for k in range(n):
            za, zb = -5 + k * 2, -5 + (k + 1) * 2
            rbar(trim, (x, 0.4, za), (x, 0.4, zb - 0.06), 0.25, "bamboo" if k % 2 else "bamboo_dk", segs=8)
            lathe_axis(trim, (x, 0.4, zb - 0.08), (x, 0.4, zb + 0.06), [(0, 0), (0.28, 0), (0.28, 1), (0, 1)], 8, "bamboo_dk", smooth=False)
        lathe_axis(trim, (x, 0.4, 5.0), (x, 0.65, 5.6), [(0, 0), (0.25, 0), (0.1, 1), (0, 1)], 8, "bamboo_dk", smooth=False)
        lathe_axis(trim, (x, 0.4, -5.0), (x, 0.65, -5.6), [(0, 0), (0.25, 0), (0.1, 1), (0, 1)], 8, "bamboo_dk", smooth=False)
    for z in (-2.4, 2.4):
        for s in (-1, 1):
            pts = [(s * 0.6, 1.3, z), (s * 3.2, 1.5, z), (s * 4.9, 1.05, z), (s * 5.5, 0.55, z)]
            for a, c in zip(pts, pts[1:]):
                rbar(trim, a, c, 0.13, "bamboo", segs=6)
    # painted eye at the bow
    for s in (-1, 1):
        rb(trim, (s * 0.75, 1.15, -4.6), (0.05, 0.3, 0.45), "board")
        rb(trim, (s * 0.77, 1.15, -4.62), (0.05, 0.16, 0.2), "black")
    return [finish(body), finish(trim)]


def loft_open(b, stations, key, inward=False, skip_top=False, skip_bottom=False):
    """Loft of the outer polyline only (centre-to-centre, mirrored), no caps; the top edge (last
    segment back to the centre) can be skipped."""
    rings = [(z, ring(sec)) for z, sec in stations]
    n = len(rings[0][1])
    half = len(stations[0][1]) - 1
    skip = set()
    if skip_top:
        skip |= {half - 1, half}
    if skip_bottom:
        skip |= {0, n - 1}
    for i in range(len(rings) - 1):
        za, ra = rings[i]
        zb, rn = rings[i + 1]
        cy = sum(p[1] for p in ra) / n
        for k in range(n):
            if k in skip:
                continue
            k2 = (k + 1) % n
            pts = [(ra[k][0], ra[k][1], za), (ra[k2][0], ra[k2][1], za), (rn[k2][0], rn[k2][1], zb), (rn[k][0], rn[k][1], zb)]
            mx, my = (ra[k][0] + ra[k2][0]) / 2, (ra[k][1] + ra[k2][1]) / 2
            want = (mx, my - cy, 0)
            if inward:
                want = (-want[0], -want[1], 0)
            face(b, pts, want, ("swatch", key))


kit = []
kit += sedan()
kit += auv()
kit += pickup()
kit += jeepney()
kit += tricycle()
kit += bangka()
rbx.report(kit, "VEHICLE KIT")

# preview: one of each in a row, painted in a few muted colours
paint = {"Sedan": (146, 50, 48), "AUV": (226, 224, 216), "Pickup": (46, 66, 104), "Jeepney": (196, 156, 74), "Tricycle": (88, 120, 92), "Bangka": (78, 104, 140)}
import bpy  # noqa: E402
for o in kit:
    base = o.name.split("_")[0]
    suffix = o.name.split("_")[-1]
    if suffix in ("Body", "Glass", "Head", "Tail"):
        c = {"Glass": (52, 66, 78), "Head": (255, 246, 220), "Tail": (190, 40, 40)}.get(suffix, paint.get(base, (200, 200, 200)))
        mat = rbx.material(f"prev_{o.name}", c, roughness=0.4)
        o.data.materials.clear()
        o.data.materials.append(mat)
groups = ["Sedan", "AUV", "Pickup", "Jeepney", "Tricycle", "Bangka"]
x = 0.0
saved = {}
for g in groups:
    objs = [o for o in kit if o.name.startswith(g + "_")]
    lo, hi = rbx.bounds(objs)
    for o in objs:
        o.location.x = x - lo[0] + 2
    x += (hi[0] - lo[0]) + 4
rbx.render_preview(os.path.join(rbx.EXPORTS, "vehicle_kit_row.png"), cam_pos=(x / 2, 55, 22), look_at=(x / 2, 0, 3), size=(2600, 900), lens=40)
for o in kit:
    o.location = (0, 0, 0)
    o.hide_render = not o.name.startswith("Sedan_")
rbx.render_preview(os.path.join(rbx.EXPORTS, "vehicle_kit_sedan.png"), cam_pos=(11, 12, 7), look_at=(0, 0, 2.2), size=(1400, 900), lens=40)
for o in kit:
    o.hide_render = not o.name.startswith("Jeepney_")
rbx.render_preview(os.path.join(rbx.EXPORTS, "vehicle_kit_jeep.png"), cam_pos=(14, 18, 8), look_at=(0, 0, 3.5), size=(1400, 900), lens=40)
for o in kit:
    o.hide_render = False
rbx.save_blend("vehicle_kit")
# the export carries the atlas material on every mesh (previews used flat colours)
atlas = M
for o in kit:
    o.data.materials.clear()
    o.data.materials.append(atlas)
rbx.export("vehicle_kit", kit)
