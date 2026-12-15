"""Barangay compound kit (Area A): architecture and furniture for the Barangay Hall, Tanod Outpost
and Health Station, semi-realistic, to dress TownAreas' part-built buildings.

Everything is modelled in ROBLOX-LOCAL coordinates through R(x, y, z) (Roblox x, y up, z back;
the GLB import turns the kit half a turn so Roblox local = (x_b, z_b, -y_b)). Front = Roblox -Z.

Outputs (tools/blender/exports):
  barangay_arch.glb   origin = building cf at ground (B.shell convention) unless noted
    Hall_Trim*, Hall_Roof*, Hall_RoofTrim, Hall_Gable*        (W 56, D 34, 2 x 14 high, gable)
    Tanod_Trim*, Tanod_Roof*, Tanod_RoofTrim, Tanod_Gable*    (W 24, D 22, 14 high, shed)
    Health_Trim*, Health_Roof*, Health_RoofTrim, Health_Gable* (W 32, D 26, 14 high, shed)
    Win_<w>x<h>_Trim*, Win_<w>x<h>_Metal       origin = opening bottom centre, wall centre plane
    Door_<w>x<h>_Trim*, Door_<w>x<h>_Leaf (+ _Glass)   leaves swung open into +Z (inside)
    Column14, BalconyEdge*, Balustrade_<len>, SteelRail_<len> (along local Z, origin = mid, floor)
    Walk_Roof<len> (origin = walkway centre at ground), Walk_Post
  barangay_props.glb  origin = floor point, front = -Z (the cf LookVector)
    Desk7, OfficeChair, GangChair, FilingCabinet, Locker, WaterDispenser, Toilet, Lavatory,
    MirrorFrame, CeilingFan (origin = ceiling point), FanBlades, LightFixture (origin = tube),
    ACOutdoor (origin = box centre), FlagStand, TrophyShelf, Counter12_Body*, Counter12_Top,
    Counter10_Body*, Counter10_Top, SessionTable, PortraitFrame (centre), Safe (centre), Radio,
    ExamBed, Curtain10*, MedCabinet8, MedCabinet8_Glass, Scale, WallClock (centre),
    PlantSnake, PlantRubber
  (* = tinted per instance in Roblox with SurfaceAppearance.Color)
"""

import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import bmesh  # noqa: E402
import bpy  # noqa: E402
import rbx  # noqa: E402
import surfaces  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
from meshkit import Builder  # noqa: E402

rbx.reset()
RNG = np.random.default_rng(404)

M_PROPS = rbx.image_material("BrgyProps", rbx.save_image("brgy_props", surfaces.palette(32, seed=41)), roughness=0.55)
M_PLASTER = rbx.image_material("BrgyPlaster", rbx.save_image("brgy_plaster", surfaces.plaster(512, seed=42)), roughness=0.9)
M_ROOF = rbx.image_material("BrgyRoof", rbx.save_image("brgy_roof", surfaces.longspan(256, 512, seed=43)), roughness=0.5)

T = 0.8


def R(x, y, z):
    """Roblox-local point -> Blender point."""
    return (x, -z, y)


# ------------------------------------------------------------------ geometry helpers

def face(b, pts, want, uv):
    """One polygon from Roblox-local points; flipped so its normal agrees with `want` (Roblox
    vector). uv = ("swatch", key) | ("world", scale) | ("list", [(u, v), ...])."""
    vs = [b.bm.verts.new(R(*p)) for p in pts]
    f = b.bm.faces.new(vs)
    f.normal_update()
    if want is not None and f.normal.dot(Vector(R(*want))) < 0:
        f.normal_flip()
    if uv[0] == "swatch":
        b._swatch_uv([f], uv[1])
    elif uv[0] == "world":
        b._world_uv([f], uv[1])
    else:
        by_vert = dict(zip(vs, uv[1]))
        for loop in f.loops:
            loop[b.uv].uv = by_vert[loop.vert]
    return f


def rb(b, c, s, key="white", rot_y=0.0, uv=None):
    """Box from a Roblox-local centre and size, turned rot_y about the vertical."""
    return b.box(R(*c), (s[0], s[2], s[1]), rot=(0, 0, rot_y), uv=uv or ("swatch", key))


def sbar(b, p0, p1, w, key="black", d=None):
    """Square bar between two Roblox-local points."""
    a, c = Vector(R(*p0)), Vector(R(*p1))
    v = c - a
    q = v.to_track_quat("Z", "X" if abs(v.normalized().y) > 0.99 else "Y")
    b.box(tuple((a + c) / 2), (w, d or w, v.length), rot=tuple(q.to_euler()), uv=("swatch", key))


def rbar(b, p0, p1, r, key="steel", segs=8):
    """Round bar between two Roblox-local points."""
    a, c = Vector(R(*p0)), Vector(R(*p1))
    v = c - a
    q = v.to_track_quat("Z", "X" if abs(v.normalized().y) > 0.99 else "Y")
    m = Matrix.Translation((a + c) / 2) @ q.to_matrix().to_4x4()
    verts = bmesh.ops.create_cone(b.bm, cap_ends=True, segments=segs, radius1=r, radius2=r, depth=v.length, matrix=m)["verts"]
    faces = {f for vv in verts for f in vv.link_faces}
    b.bm.normal_update()
    b._swatch_uv(faces, key)


def lathe(b, cx, cz, y0, prof, segs=12, key="white", uv=None):
    """Solid of revolution about a vertical axis at (cx, cz). prof = [(r, dy), ...] from the axis
    at the bottom, out, up and back to the axis at the top (r = 0 ends close to a point)."""
    rings = []
    for r, dy in prof:
        if r <= 1e-6:
            rings.append([(cx, y0 + dy, cz)])
        else:
            rings.append([(cx + r * math.cos(2 * math.pi * s / segs), y0 + dy, cz + r * math.sin(2 * math.pi * s / segs)) for s in range(segs)])
    for i in range(len(prof) - 1):
        (r0, y_a), (r1, y_b) = prof[i], prof[i + 1]
        for s in range(segs):
            t = 2 * math.pi * (s + 0.5) / segs
            want = (math.cos(t) * (y_b - y_a), -(r1 - r0), math.sin(t) * (y_b - y_a))
            if abs(y_b - y_a) < 1e-6 and abs(r1 - r0) < 1e-6:
                continue
            A, Bv = rings[i], rings[i + 1]
            s2 = (s + 1) % segs
            if len(A) == 1:
                pts = [A[0], Bv[s], Bv[s2]]
            elif len(Bv) == 1:
                pts = [A[s], A[s2], Bv[0]]
            else:
                pts = [A[s], A[s2], Bv[s2], Bv[s]]
            face(b, pts, want, uv or ("swatch", key))


def sweep_rect(b, x0, x1, z0, z1, y0, prof, uv=("world", 10.0), sides=(0, 1, 2, 3)):
    """Moulding profile run around a rectangle (outer wall faces x0..x1, z0..z1) with mitred
    corners. prof = [(out, dy), ...] from the wall at the bottom, outward and up, back to the
    wall at the top. sides: 0 = front (-z), 1 = right (+x), 2 = back (+z), 3 = left (-x)."""
    def corner(k, out, y):
        return [(x0 - out, y, z0 - out), (x1 + out, y, z0 - out), (x1 + out, y, z1 + out), (x0 - out, y, z1 + out)][k]
    outdirs = [(0, 0, -1), (1, 0, 0), (0, 0, 1), (-1, 0, 0)]
    for i in range(len(prof) - 1):
        (o0, d0), (o1, d1) = prof[i], prof[i + 1]
        if abs(o0 - o1) < 1e-6 and abs(d0 - d1) < 1e-6:
            continue
        for k in sides:
            k2 = (k + 1) % 4
            n = outdirs[k]
            want = (n[0] * (d1 - d0), -(o1 - o0), n[2] * (d1 - d0))
            face(b, [corner(k, o0, y0 + d0), corner(k2, o0, y0 + d0), corner(k2, o1, y0 + d1), corner(k, o1, y0 + d1)], want, uv)


def end_caps_rect(b, x0, x1, z0, z1, y0, prof, at_side_start, uv=("world", 10.0)):
    """Close an open profile run (used where a moulding stops against a wall)."""
    pass


def ribbed_sheet(b, x0, x1, low, high, period=1.25, rib=0.16, uv_u=4.0):
    """Long-span rib roofing across x0..x1 from the low edge `low` (y, z) up to `high` (y, z).
    Ribs run down the slope. Also an underside so it reads from below."""
    ly, lz = low
    hy, hz = high
    dy, dz = hy - ly, hz - lz
    L = math.hypot(dy, dz)
    ny, nz = dz / L, -dy / L  # normal to the slope in the (y, z) plane
    if ny < 0:
        ny, nz = -ny, -nz
    xs, hs = [], []
    x = x0
    while x < x1 - 1e-6:
        for fx, h in ((0, 0), (0.55, 0), (0.68, rib), (0.92, rib), (1.05, 0)):
            xx = x + fx * period
            if xx <= x1 and (not xs or xx > xs[-1] + 1e-6):
                xs.append(xx)
                hs.append(h)
        x += period
    if xs[-1] < x1:
        xs.append(x1)
        hs.append(0)
    for i in range(len(xs) - 1):
        xa, xb, ha, hb = xs[i], xs[i + 1], hs[i], hs[i + 1]
        p = [(xa, ly + ny * ha, lz + nz * ha), (xb, ly + ny * hb, lz + nz * hb), (xb, hy + ny * hb, hz + nz * hb), (xa, hy + ny * ha, hz + nz * ha)]
        face(b, p, (-(hb - ha) * 0, ny, nz), ("list", [(xa / uv_u, 0), (xb / uv_u, 0), (xb / uv_u, 1), (xa / uv_u, 1)]))
    under = [(x0, ly - 0.03, lz), (x1, ly - 0.03, lz), (x1, hy - 0.03, hz), (x0, hy - 0.03, hz)]
    face(b, under, (0, -ny, -nz), ("list", [(x0 / uv_u, 0), (x1 / uv_u, 0), (x1 / uv_u, 1), (x0 / uv_u, 1)]))


def gutter(b, x0, x1, y, z, outward, key="white"):
    """Box gutter along X at height y (top), z = outer edge of the fascia; outward = +-1 in z."""
    zc = z + outward * 0.3
    rb(b, ((x0 + x1) / 2, y - 0.35, zc), (x1 - x0, 0.08, 0.6), key)  # floor
    rb(b, ((x0 + x1) / 2, y - 0.17, zc + outward * 0.3), (x1 - x0, 0.42, 0.07), key)  # lip
    for xe in (x0, x1):
        rb(b, (xe, y - 0.17, zc), (0.07, 0.42, 0.6), key)


def downspout(b, x, z_top, y_top, z_wall, key="white"):
    """Downspout from a gutter at (x, y_top, z_top) kinked back to z_wall and down to the ground."""
    k = 1 if z_wall > 0 else -1
    rbar(b, (x, y_top, z_top), (x, y_top - 1.0, z_top), 0.2, key)
    rbar(b, (x, y_top - 1.0, z_top), (x, y_top - 2.0, z_wall), 0.2, key)
    rbar(b, (x, y_top - 2.0, z_wall), (x, 0.7, z_wall), 0.2, key)
    rbar(b, (x, 0.7, z_wall), (x, 0.3, z_wall + k * 0.5), 0.2, key)
    for y in (3, 10, 17, 24):
        if y < y_top - 2.2:
            rb(b, (x, y, z_wall - k * 0.5), (0.14, 0.14, 1.0), key)


# ------------------------------------------------------------------ building trim, roofs, gables

PLINTH = [(0, 0), (0.22, 0), (0.22, 0.45), (0.1, 0.58), (0, 0.58)]
BAND = [(0, -0.55), (0.12, -0.5), (0.3, -0.38), (0.3, 0.22), (0.45, 0.3), (0.45, 0.48), (0, 0.55)]
CORNICE = [(0, -1.1), (0.15, -1.0), (0.15, -0.72), (0.32, -0.62), (0.55, -0.3), (0.78, -0.24), (0.78, 0.12), (0, 0.12)]


def pilaster(b, x, z, h, uv):
    """Square corner pilaster with a moulded base and capital."""
    for y0, prof in ((0, [(0.95, 0), (0.95, 0.7), (0.85, 0.8), (0.85, 0.95)]), ):
        pass
    sweep_rect(b, x - 0.75, x + 0.75, z - 0.75, z + 0.75, 0, [(0.0, 0.58), (0.0, h - 1.7), (0.12, h - 1.6), (0.12, h - 1.35), (0.0, h - 1.25), (0.0, h - 1.1)], uv)
    sweep_rect(b, x - 0.75, x + 0.75, z - 0.75, z + 0.75, 0, [(0.3, 0), (0.3, 0.6), (0.18, 0.75), (0.08, 0.85), (0.0, 0.95)], uv)


def trim(name, W, D, floors, H):
    b = Builder(name, M_PLASTER)
    hw, hd = W / 2 + T / 2, D / 2 + T / 2
    Ht = floors * H
    uv = ("world", 10.0)
    sweep_rect(b, -hw, hw, -hd, hd, 0, PLINTH, uv)
    for f in range(1, floors):
        sweep_rect(b, -hw, hw, -hd, hd, f * H, BAND, uv)
    sweep_rect(b, -hw, hw, -hd, hd, Ht, CORNICE, uv)
    for sx in (-1, 1):
        for sz in (-1, 1):
            pilaster(b, sx * W / 2, sz * D / 2, Ht, uv)
    return b.finish()


def gable_roof(prefix, W, D, Ht):
    """Hall roof: ridge along X, eaves front and back, gable ends at x = +-W/2."""
    rise, run = 4.5, D / 2 + 1.5
    s = rise / run
    top = Ht + 0.6 + rise
    ze = D / 2 + T / 2 + 2.0  # eave line
    ye = top - s * ze
    xr = W / 2 + 1.9
    roof = Builder(prefix + "_Roof", M_ROOF)
    for k in (-1, 1):
        ribbed_sheet(roof, -xr, xr, (ye, k * ze), (top + 0.02, 0.0))
    rt = Builder(prefix + "_RoofTrim", M_PROPS)
    # ridge cap: two flanges and a roll
    for k in (-1, 1):
        face(rt, [(-xr - 0.05, top + 0.2, 0), (xr + 0.05, top + 0.2, 0), (xr + 0.05, top + 0.2 - s * 1.1, k * 1.1), (-xr - 0.05, top + 0.2 - s * 1.1, k * 1.1)], (0, 1, 0), ("swatch", "white"))
    rbar(rt, (-xr - 0.05, top + 0.22, 0), (xr + 0.05, top + 0.22, 0), 0.24, "white", segs=8)
    # fascia and gutters along both eaves, barge boards up the gable edges
    for k in (-1, 1):
        rb(rt, (0, ye - 0.25, k * (ze + 0.08)), (2 * xr + 0.3, 0.8, 0.16), "white")
        gutter(rt, -xr - 0.1, xr + 0.1, ye - 0.35, k * (ze + 0.16), k)
        for sx in (-1, 1):
            p0 = (sx * (xr + 0.08), ye - 0.2, k * (ze + 0.1))
            p1 = (sx * (xr + 0.08), top - 0.2, 0)
            sbar(rt, p0, p1, 0.16, "white", d=0.85)
            downspout(rt, sx * (W / 2 - 2), k * (ze + 0.45), ye - 0.6, k * (D / 2 + T / 2 + 1.05))
    # soffit boards under the eaves overhang
    for k in (-1, 1):
        zin, zout = D / 2 + T / 2, ze
        face(rt, [(-xr, ye - 0.62, k * zout), (xr, ye - 0.62, k * zout), (xr, Ht + 0.62, k * zin), (-xr, Ht + 0.62, k * zin)], (0, -1, 0), ("swatch", "cream"))
    # gable infill walls with a round louvre vent
    g = Builder(prefix + "_Gable", M_PLASTER)
    zw = D / 2 + T / 2
    for sx in (-1, 1):
        xo, xi = sx * (W / 2 + T / 2), sx * (W / 2 - T / 2)
        yb = Ht + 0.6
        ya = top - s * zw - 0.05
        for xx, n in ((xo, sx), (xi, -sx)):
            face(g, [(xx, yb, -zw), (xx, yb, zw), (xx, ya, zw), (xx, top - 0.08, 0), (xx, ya, -zw)], (n, 0, 0), ("world", 10.0))
        for zz in (-zw, zw):
            face(g, [(xo, yb, zz), (xi, yb, zz), (xi, ya, zz), (xo, ya, zz)], (0, 0, zz), ("world", 10.0))
        vy = yb + (top - yb) * 0.42
        lathe_ring = [(0.0, 0), (1.35, 0), (1.35, 0.25), (1.05, 0.25), (0.0, 0.25)]
        # vent: a ring disc on the outer face (lathe about X: build points by hand)
        segs = 16
        for i in range(segs):
            a0, a1 = 2 * math.pi * i / segs, 2 * math.pi * (i + 1) / segs
            for r_out, r_in, off in ((1.35, 1.0, 0.18),):
                pts = [(xo + sx * off, vy + r_out * math.sin(a0), r_out * math.cos(a0)), (xo + sx * off, vy + r_out * math.sin(a1), r_out * math.cos(a1)),
                       (xo + sx * off, vy + r_in * math.sin(a1), r_in * math.cos(a1)), (xo + sx * off, vy + r_in * math.sin(a0), r_in * math.cos(a0))]
                face(g, pts, (sx, 0, 0), ("world", 10.0))
                face(g, [(xo, vy + r_out * math.sin(a0), r_out * math.cos(a0)), (xo, vy + r_out * math.sin(a1), r_out * math.cos(a1)),
                         (xo + sx * off, vy + r_out * math.sin(a1), r_out * math.cos(a1)), (xo + sx * off, vy + r_out * math.sin(a0), r_out * math.cos(a0))],
                     (sx * 0, math.sin((a0 + a1) / 2), math.cos((a0 + a1) / 2)), ("world", 10.0))
        for j in range(5):
            yy = vy - 0.8 + j * 0.4
            half = math.sqrt(max(0.0, 1.0 - (yy - vy) ** 2)) * 0.98
            sbar(rt, (xo + sx * 0.08, yy, -half), (xo + sx * 0.08, yy, half), 0.1, "charcoal", d=0.25)
        rb(rt, (xo + sx * 0.02, vy, 0), (0.04, 2.0, 2.0), "charcoal")
    return [roof.finish(), rt.finish(), g.finish()]


def shed_roof(prefix, W, D, Ht):
    """Shed roof high at the front (-z) as B.roof builds it: rise 3 over D + 3."""
    rise, run = 3.0, D + 3
    s = rise / run
    y0 = Ht + 0.6 + rise / 2  # height at z = 0

    def yat(z):
        return y0 - s * z
    zf, zb = -(D / 2 + 1.9), D / 2 + 1.9
    xr = W / 2 + 1.7
    roof = Builder(prefix + "_Roof", M_ROOF)
    ribbed_sheet(roof, -xr, xr, (yat(zb), zb), (yat(zf), zf))
    rt = Builder(prefix + "_RoofTrim", M_PROPS)
    # deep fascia along the high front, flashing cap, gutter at the low back
    rb(rt, (0, yat(zf) - 0.3, zf - 0.1), (2 * xr + 0.3, 1.3, 0.16), "white")
    rb(rt, (0, yat(zf) + 0.4, zf + 0.2), (2 * xr + 0.3, 0.08, 0.75), "white")
    rb(rt, (0, yat(zb) - 0.25, zb + 0.08), (2 * xr + 0.3, 0.7, 0.16), "white")
    gutter(rt, -xr - 0.1, xr + 0.1, yat(zb) - 0.3, zb + 0.16, 1)
    for sx in (-1, 1):
        sbar(rt, (sx * (xr + 0.08), yat(zb) - 0.15, zb + 0.1), (sx * (xr + 0.08), yat(zf) - 0.15, zf - 0.1), 0.16, "white", d=0.8)
        downspout(rt, sx * (W / 2 - 1.5), zb + 0.45, yat(zb) - 0.6, D / 2 + T / 2 + 1.05)
    zin = D / 2 + T / 2
    face(rt, [(-xr, yat(zb) - 0.55, zb), (xr, yat(zb) - 0.55, zb), (xr, Ht + 0.62, zin), (-xr, Ht + 0.62, zin)], (0, -1, 0), ("swatch", "cream"))
    face(rt, [(-xr, yat(zf) - 0.9, zf), (xr, yat(zf) - 0.9, zf), (xr, Ht + 0.62, -zin), (-xr, Ht + 0.62, -zin)], (0, -1, 0), ("swatch", "cream"))
    for sx in (-1, 1):
        face(rt, [(sx * (W / 2 + T / 2), Ht + 0.62, -zin), (sx * xr, Ht + 0.62, -zin), (sx * xr, Ht + 0.62, zin), (sx * (W / 2 + T / 2), Ht + 0.62, zin)], (0, -1, 0), ("swatch", "cream"))
    g = Builder(prefix + "_Gable", M_PLASTER)
    for sx in (-1, 1):
        xo, xi = sx * (W / 2 + T / 2), sx * (W / 2 - T / 2)
        yb = Ht + 0.6
        for xx, n in ((xo, sx), (xi, -sx)):
            face(g, [(xx, yb, -zin), (xx, yb, zin), (xx, yat(zin) - 0.05, zin), (xx, yat(-zin) - 0.05, -zin)], (n, 0, 0), ("world", 10.0))
        for zz in (-zin, zin):
            face(g, [(xo, yb, zz), (xi, yb, zz), (xi, yat(zz), zz), (xo, yat(zz), zz)], (0, 0, zz), ("world", 10.0))
    # front parapet band above the cornice, in the wall colour: hides the roof edge like a facade
    for zz, n in ((-zin, -1), (-zin + T, 1)):
        face(g, [(-W / 2 - T / 2, yb, zz), (W / 2 + T / 2, yb, zz), (W / 2 + T / 2, yat(zf) - 0.9, zz), (-W / 2 - T / 2, yat(zf) - 0.9, zz)], (0, 0, n), ("world", 10.0))
    return [roof.finish(), rt.finish(), g.finish()]


# ------------------------------------------------------------------ windows and doors

def fmt(v):
    return f"{v:g}"


def architrave(b, w, h, sill):
    """Outer moulded surround (wall outer face at z = -0.4), inner trim (z = +0.4)."""
    zo = -T / 2
    for sx in (-1, 1):
        rb(b, (sx * (w / 2 + 0.22), (h + (0 if sill else 0)) / 2, zo - 0.08), (0.44, h + 0.1, 0.16), "white")
        rb(b, (sx * (w / 2 + 0.22), h / 2, -zo + 0.04), (0.36, h + 0.1, 0.08), "white")
    rb(b, (0, h + 0.3, zo - 0.1), (w + 1.3, 0.55, 0.2), "white")
    rb(b, (0, h + 0.65, zo - 0.2), (w + 1.7, 0.16, 0.4), "white")
    rb(b, (0, h + 0.62, zo - 0.07), (w + 1.5, 0.1, 0.14), "white")
    rb(b, (0, h + 0.3, zo - 0.2), (0.55, 0.75, 0.28), "white")
    rb(b, (0, h + 0.18, -zo + 0.04), (w + 0.8, 0.36, 0.08), "white")
    if sill:
        rb(b, (0, -0.12, zo - 0.22), (w + 1.0, 0.26, 0.66), "white")
        rb(b, (0, 0.03, zo - 0.25), (w + 1.1, 0.06, 0.72), "white")
        rb(b, (0, -0.48, zo - 0.08), (w + 0.4, 0.4, 0.16), "white")
        for sx in (-1, 1):
            rb(b, (sx * w / 2, -0.45, zo - 0.3), (0.35, 0.45, 0.42), "white")
        rb(b, (0, -0.05, -zo + 0.22), (w + 0.7, 0.12, 0.5), "white")  # inside window stool


def window(w, h, grille):
    name = f"Win_{fmt(w)}x{fmt(h)}"
    tb = Builder(name + "_Trim", M_PLASTER)
    architrave(tb, w, h, True)
    mb = Builder(name + "_Metal", M_PROPS)
    alu = "alu"
    # outer aluminium frame in the opening
    for sx in (-1, 1):
        rb(mb, (sx * (w / 2 - 0.08), h / 2, 0), (0.16, h, 0.34), alu)
    for y in (0.08, h - 0.08):
        rb(mb, (0, y, 0), (w, 0.16, 0.34), alu)
    if h >= 4:
        ytr = h * 0.72
        rb(mb, (0, ytr, 0), (w, 0.14, 0.3), alu)
        ytop = ytr
    else:
        ytop = h
    # two sliding sashes below the transom, overlapping at the middle
    for k, (xa, xb) in enumerate(((-w / 2 + 0.1, 0.06), (-0.06, w / 2 - 0.1))):
        z = -0.07 if k == 0 else 0.07
        for xx in (xa, xb):
            rb(mb, (xx + (0.05 if xx == xa else -0.05), ytop / 2, z), (0.12, ytop - 0.2, 0.07), alu)
        for yy in (0.14, ytop - 0.1):
            rb(mb, ((xa + xb) / 2, yy, z), (xb - xa, 0.1, 0.07), alu)
    rb(mb, (0.2, ytop * 0.45, 0.13), (0.05, 0.6, 0.06), "darksteel")  # latch
    if not grille and h < 4:
        for j in range(1, 5):  # jalousie clips for the high CR windows
            yy = h * j / 5
            for sx in (-1, 1):
                rb(mb, (sx * (w / 2 - 0.25), yy, 0), (0.18, 0.08, 0.3), "darksteel")
    if grille:
        zg = -0.33
        col = "black"
        n = max(3, round(w / 0.75))
        for i in range(1, n):
            x = -w / 2 + i * w / n
            rb(mb, (x, h / 2, zg), (0.08, h, 0.08), col)
        for yy in (0.1, h * 0.36, h * 0.64, h - 0.1):
            rb(mb, (0, yy, zg), (w, 0.1, 0.1), col)
        for sx in (-1, 1):
            rb(mb, (sx * (w / 2 - 0.05), h / 2, zg), (0.1, h, 0.1), col)
        # a row of diamonds between the middle rails, a ball at each centre
        y0, y1 = h * 0.36, h * 0.64
        ym = (y0 + y1) / 2
        for i in range(n):
            xa, xb = -w / 2 + i * w / n, -w / 2 + (i + 1) * w / n
            xm = (xa + xb) / 2
            for p0, p1 in (((xa, ym, zg), (xm, y1, zg)), ((xm, y1, zg), (xb, ym, zg)), ((xb, ym, zg), (xm, y0, zg)), ((xm, y0, zg), (xa, ym, zg))):
                sbar(mb, p0, p1, 0.06, col)
            mb.blob(R(xm, ym, zg), 0.09, col, squash=1.0, subdiv=1)
        # little arched tops on each bay of the top section
        for i in range(n):
            xa, xb = -w / 2 + i * w / n, -w / 2 + (i + 1) * w / n
            prev = None
            for j in range(5):
                t = j / 4
                p = (xa + (xb - xa) * t, h * 0.64 + 0.12 + 0.35 * math.sin(math.pi * t), zg)
                if prev:
                    sbar(mb, prev, p, 0.05, col)
                prev = p
    return [tb.finish(), mb.finish()]


def door(w, h, kind):
    name = f"Door_{fmt(w)}x{fmt(h)}"
    tb = Builder(name + "_Trim", M_PLASTER)
    architrave(tb, w, h, False)
    lb = Builder(name + "_Leaf", M_PROPS)
    gl = Builder(name + "_Glass", M_PROPS) if kind == "glass" else None
    double = w >= 6
    lw = (w / 2 if double else w) - 0.15
    lh = 9.0 if h > 10 else h - 0.15
    hinges = (-1, 1) if double else (-1,)
    jamb = "alu" if kind == "glass" else "darkwood"
    for sx in (-1, 1):
        rb(lb, (sx * (w / 2 - 0.1), h / 2, 0), (0.2, h, 0.82), jamb)
    rb(lb, (0, h - 0.1, 0), (w, 0.2, 0.82), jamb)
    if h > 10:
        rb(lb, (0, lh + 0.12, 0), (w, 0.25, 0.4), jamb)
        gl.box(R(0, (lh + 0.25 + h - 0.2) / 2, 0), (w - 0.4, 0.04, h - 0.2 - lh - 0.25), uv=("swatch", "glass"))
    for sx in hinges:
        xh = sx * (w / 2 - 0.22)
        z0, z1 = T / 2 + 0.05, T / 2 + 0.05 + lw
        zc = (z0 + z1) / 2
        if kind == "glass":
            st = 0.28
            for zz in (z0 + st / 2, z1 - st / 2):
                rb(lb, (xh, lh / 2, zz), (0.14, lh, st), "alu")
            rb(lb, (xh, 0.4, zc), (0.14, 0.8, lw), "alu")
            rb(lb, (xh, lh - 0.15, zc), (0.14, 0.3, lw), "alu")
            rb(lb, (xh, lh * 0.45, zc), (0.14, 0.14, lw), "alu")
            gl.box(R(xh, (0.8 + lh - 0.3) / 2, zc), (0.04, lw - 2 * st, lh - 1.1), uv=("swatch", "glass"))
            rbar(lb, (xh - sx * 0.25, lh * 0.35, z1 - 0.5), (xh - sx * 0.25, lh * 0.6, z1 - 0.5), 0.06, "chrome")
            for yy in (lh * 0.35, lh * 0.6):
                rbar(lb, (xh, yy, z1 - 0.5), (xh - sx * 0.25, yy, z1 - 0.5), 0.04, "chrome")
        else:
            rb(lb, (xh, lh / 2, zc), (0.16, lh, lw), "lightwood")
            for yy, hh in ((lh * 0.27, lh * 0.36), (lh * 0.72, lh * 0.38)):
                for sxx in (-1, 1):
                    rb(lb, (xh + sxx * 0.09, yy, zc), (0.04, hh, lw - 0.7), "wood")
            for sxx in (-1, 1):
                rbar(lb, (xh, lh * 0.47, z1 - 0.35), (xh + sxx * 0.25, lh * 0.47, z1 - 0.35), 0.05, "chrome")
                lb.blob(R(xh + sxx * 0.28, lh * 0.47, z1 - 0.35), 0.13, "chrome", squash=1.0)
            for yy in (0.6, lh - 0.6):
                rb(lb, (xh, yy, z0 + 0.05), (0.2, 0.4, 0.1), "darksteel")
    out = [tb.finish(), lb.finish()]
    if gl:
        out.append(gl.finish())
    return out


# ------------------------------------------------------------------ portico, railings, walkway

def column14():
    b = Builder("Column14", M_PLASTER)
    uv = ("world", 6.0)
    rb(b, (0, 0.25, 0), (1.9, 0.5, 1.9), uv=uv)
    lathe(b, 0, 0, 0.5, [(0, 0), (0.85, 0), (0.88, 0.12), (0.82, 0.28), (0.66, 0.34), (0.62, 0.45), (0.6, 11.9), (0.56, 12.2),
                        (0.66, 12.3), (0.66, 12.42), (0.54, 12.5), (0.72, 12.62), (0.86, 12.78), (0.9, 12.82), (0, 12.82)], segs=16, uv=uv)
    rb(b, (0, 13.48, 0), (1.9, 0.44, 1.9), uv=uv)
    return b.finish()


def balcony_edge():
    """Moulded fascia round the balcony slab: front at z = -24.1 (hall frame), sides x = +-10.3,
    back against the wall (open). Slab top at 14.3."""
    b = Builder("BalconyEdge", M_PLASTER)
    sweep_rect(b, -10.0, 10.0, -23.8, -17.4, 13.7, [(0, -0.05), (0.15, 0.0), (0.3, 0.1), (0.3, 0.45), (0.42, 0.5), (0.42, 0.66), (0.0, 0.7)], ("world", 10.0), sides=(0, 1, 3))
    return b.finish()


def balustrade(L):
    """Concrete balustrade along local Z (-L/2..L/2): pedestals, vase balusters, rails."""
    b = Builder(f"Balustrade_{L:.1f}", M_PLASTER)
    uv = ("world", 6.0)
    rb(b, (0, 0.2, 0), (0.7, 0.4, L), uv=uv)
    rb(b, (0, 0.47, 0), (0.55, 0.14, L), uv=uv)
    rb(b, (0, 3.0, 0), (0.7, 0.2, L), uv=uv)
    rb(b, (0, 3.18, 0), (0.85, 0.16, L + 0.1), uv=uv)
    rb(b, (0, 3.32, 0), (0.6, 0.12, L), uv=uv)
    npost = max(1, round(L / 6))
    posts = [-L / 2 + 0.45 + i * (L - 0.9) / npost for i in range(npost + 1)]
    for z in posts:
        rb(b, (0, 1.75, z), (0.9, 3.5, 0.9), uv=uv)
        rb(b, (0, 3.5, z), (1.05, 0.18, 1.05), uv=uv)
        rb(b, (0, 0.25, z), (1.05, 0.5, 1.05), uv=uv)
    vase = [(0, 0), (0.2, 0), (0.2, 0.12), (0.13, 0.22), (0.17, 0.55), (0.26, 1.05), (0.24, 1.35), (0.12, 1.85), (0.1, 2.15), (0.18, 2.3), (0.2, 2.42), (0, 2.42)]
    for i in range(len(posts) - 1):
        za, zb = posts[i] + 0.45, posts[i + 1] - 0.45
        n = max(1, int((zb - za) / 0.72))
        for j in range(n):
            z = za + (j + 0.5) * (zb - za) / n
            lathe(b, 0, z, 0.54, vase, segs=8, uv=uv)
    return b.finish()


def steel_rail(L):
    b = Builder(f"SteelRail_{L:.1f}", M_PROPS)
    rb(b, (0, 3.25, 0), (0.42, 0.18, L + 0.1), "darkwood")
    rbar(b, (0, 3.35, -L / 2 - 0.05), (0, 3.35, L / 2 + 0.05), 0.16, "darkwood")
    rb(b, (0, 0.35, 0), (0.12, 0.12, L), "black")
    rb(b, (0, 3.05, 0), (0.12, 0.12, L), "black")
    n = max(2, round(L / 0.45))
    for i in range(n + 1):
        z = -L / 2 + i * L / n
        w = 0.16 if i % 8 == 0 else 0.07
        rb(b, (0, 1.6, z), (w, 3.2, w), "black")
    return b.finish()


def walk_roof(L, nposts):
    """Covered walkway roof (origin = walkway centre at ground, local x toward the highway)."""
    roof = Builder(f"Walk_Roof{L:g}", M_ROOF)
    xi, xo = -3.3, 3.9
    yi, yo = 11.15, 10.45
    for i in range(2):
        pass
    # ribbed sheet: the slope runs along x here, so build it in a rotated way: ribs along x
    period, rib = 1.25, 0.14
    zs, hs = [], []
    z = -L / 2
    while z < L / 2 - 1e-6:
        for fz, h in ((0, 0), (0.55, 0), (0.68, rib), (0.92, rib), (1.05, 0)):
            zz = z + fz * period
            if zz <= L / 2 and (not zs or zz > zs[-1] + 1e-6):
                zs.append(zz)
                hs.append(h)
        z += period
    if zs[-1] < L / 2:
        zs.append(L / 2)
        hs.append(0)
    for i in range(len(zs) - 1):
        za, zb, ha, hb = zs[i], zs[i + 1], hs[i], hs[i + 1]
        face(roof, [(xo, yo + ha, za), (xo, yo + hb, zb), (xi, yi + hb, zb), (xi, yi + ha, za)], (0, 1, 0),
             ("list", [(za / 4, 0), (zb / 4, 0), (zb / 4, 1), (za / 4, 1)]))
    face(roof, [(xo, yo - 0.03, -L / 2), (xo, yo - 0.03, L / 2), (xi, yi - 0.03, L / 2), (xi, yi - 0.03, -L / 2)], (0, -1, 0),
         ("list", [(-L / 8, 0), (L / 8, 0), (L / 8, 1), (-L / 8, 1)]))
    fr = Builder(f"Walk_Frame{L:g}", M_PROPS)
    rb(fr, (xo + 0.08, yo - 0.25, 0), (0.16, 0.75, L + 0.2), "white")
    gutter_z = Builder  # noqa: F841 (gutter along z: build by hand)
    rb(fr, (xo + 0.45, yo - 0.6, 0), (0.6, 0.08, L + 0.2), "white")
    rb(fr, (xo + 0.75, yo - 0.42, 0), (0.07, 0.42, L + 0.2), "white")
    for zz in (-L / 2 - 0.1, L / 2 + 0.1):
        rb(fr, (xo + 0.45, yo - 0.42, zz), (0.6, 0.42, 0.07), "white")
    for xx in (-2.0, 0.2, 2.4):
        y = yi + (yo - yi) * (xx - xi) / (xo - xi)
        rb(fr, (xx, y - 0.22, 0), (0.15, 0.4, L), "darksteel")
    for i in range(nposts + 1):
        z = -L / 2 + i * L / nposts
        sbar(fr, (xi, yi - 0.35, z), (xo, yo - 0.35, z), 0.45, "darksteel", d=0.22)
        rb(fr, (xi + 0.1, yi - 0.5, z), (0.2, 1.0, 0.7), "darksteel")  # wall plate
    return [roof.finish(), fr.finish()]


def walk_post():
    b = Builder("Walk_Post", M_PROPS)
    rbar(b, (0, 0.1, 0), (0, 10.5, 0), 0.25, "white", segs=10)
    rb(b, (0, 0.05, 0), (0.9, 0.1, 0.9), "white")
    lathe(b, 0, 0, 0.1, [(0, 0), (0.4, 0), (0.4, 0.25), (0.28, 0.4), (0, 0.4)], segs=10, key="white")
    rbar(b, (0, 8.6, 0), (-1.6, 10.6, 0), 0.1, "white")  # knee brace to the beam
    return b.finish()


# ------------------------------------------------------------------ furniture

def desk7():
    b = Builder("Desk7", M_PROPS)
    w = 7
    rb(b, (0, 3.12, 0), (w + 0.4, 0.16, 3.3), "wood")
    rb(b, (0, 1.75, -1.35), (w, 2.5, 0.12), "darkwood")  # modesty panel on the visitor side
    rb(b, (-w / 2 + 0.15, 1.52, 0), (0.18, 3.04, 3.0), "darkwood")
    px = w / 2 - 1.1
    rb(b, (px, 1.52, 0), (2.0, 3.04, 3.0), "darkwood")
    for j, (y, hh) in enumerate(((2.6, 0.7), (1.75, 0.8), (0.8, 1.0))):
        rb(b, (px, y, 1.52), (1.8, hh - 0.08, 0.06), "wood")
        rb(b, (px, y + hh * 0.2, 1.57), (0.6, 0.06, 0.06), "chrome")
    rb(b, (-1.0, 2.85, 1.3), (3.0, 0.3, 0.08), "wood")  # centre drawer
    # monitor facing the sitter (+z), keyboard, mouse, papers, mug, pen cup, stamp pad
    mx = w / 2 - 1.4
    rb(b, (mx, 3.24, 0.2), (0.7, 0.06, 0.5), "black")
    rb(b, (mx, 3.6, 0.2), (0.12, 0.7, 0.08), "black")
    rb(b, (mx, 4.15, 0.25), (1.7, 1.05, 0.1), "black")
    rb(b, (mx, 4.15, 0.31), (1.56, 0.9, 0.02), "screen")
    rb(b, (mx - 1.1, 3.24, 0.9), (1.4, 0.05, 0.45), "charcoal")
    rb(b, (mx + 0.1, 3.23, 0.95), (0.18, 0.05, 0.28), "charcoal")
    for i in range(5):
        rb(b, (-w / 2 + 1.4 + RNG.uniform(-0.05, 0.05), 3.23 + i * 0.03, 0.3), (1.2, 0.03, 1.6), "paper", rot_y=RNG.uniform(-0.15, 0.15))
    lathe(b, -0.6, -0.6, 3.2, [(0, 0), (0.16, 0), (0.17, 0.32), (0, 0.32)], segs=8, key="white")
    lathe(b, 0.0, -0.8, 3.2, [(0, 0), (0.14, 0), (0.14, 0.38), (0, 0.38)], segs=8, key="charcoal")
    for i in range(3):
        rbar(b, (0.0 + 0.04 * (i - 1), 3.4, -0.8), (0.02 * (i - 1), 3.75, -0.82), 0.025, ("blue", "red", "black")[i], segs=4)
    rb(b, (-0.2, 3.24, 0.5), (0.5, 0.06, 0.35), "blue")
    rb(b, (0.8, 3.28, -0.5), (1.0, 0.12, 0.7), "steel")  # in-tray
    return b.finish()


def office_chair():
    b = Builder("OfficeChair", M_PROPS)
    for i in range(5):
        a = 2 * math.pi * i / 5
        x, z = math.cos(a) * 1.0, math.sin(a) * 1.0
        sbar(b, (0, 0.35, 0), (x, 0.25, z), 0.14, "charcoal")
        b.blob(R(x, 0.12, z), 0.13, "black", squash=0.9)
    rbar(b, (0, 0.3, 0), (0, 1.45, 0), 0.12, "chrome")
    rb(b, (0, 1.5, 0), (0.6, 0.12, 0.6), "charcoal")
    rb(b, (0, 1.7, 0), (1.95, 0.32, 1.9), "fabric")
    rb(b, (0, 1.88, 0), (1.8, 0.06, 1.75), "fabric")
    sbar(b, (0, 1.6, 0.85), (0, 2.4, 1.05), 0.25, "charcoal", d=0.12)
    rb(b, (0, 3.4, 1.12), (1.85, 2.2, 0.28), "fabric", uv=None)
    for sx in (-1, 1):
        sbar(b, (sx * 1.0, 1.8, 0.2), (sx * 1.0, 2.5, 0.2), 0.12, "charcoal")
        rb(b, (sx * 1.0, 2.55, 0.0), (0.25, 0.1, 1.1), "black")
    return b.finish()


def gang_chair():
    """Four-seat steel waiting chairs on a beam (sit height ~1.8), 7 wide."""
    b = Builder("GangChair", M_PROPS)
    rb(b, (0, 1.2, 0.15), (7.0, 0.22, 0.25), "darksteel")
    for sx in (-1, 1):
        x = sx * 2.9
        sbar(b, (x, 0.05, -0.7), (x, 1.2, 0.15), 0.16, "darksteel")
        sbar(b, (x, 0.05, 0.9), (x, 1.2, 0.15), 0.16, "darksteel")
        rb(b, (x, 0.04, 0.1), (0.25, 0.08, 1.8), "darksteel")
    for i in range(4):
        x = -2.62 + i * 1.75
        rb(b, (x, 1.36, 0.15), (0.2, 0.2, 0.4), "darksteel")
        for k in range(4):
            a0 = k * 0.12
            rb(b, (x, 1.52 + k * 0.012, -0.55 + k * 0.4), (1.6, 0.08, 0.42), "chrome", uv=None)
        for k in range(5):
            y = 1.9 + k * 0.42
            rb(b, (x, y, 0.85 + k * 0.08), (1.6, 0.42, 0.08), "chrome")
        sbar(b, (x, 1.45, 0.6), (x, 1.95, 0.85), 0.14, "darksteel")
        if i < 3:
            xa = x + 0.875
            sbar(b, (xa, 1.5, 0.3), (xa, 2.35, 0.3), 0.1, "darksteel")
            rb(b, (xa, 2.4, -0.05), (0.2, 0.1, 1.2), "black")
    return b.finish()


def filing_cabinet():
    b = Builder("FilingCabinet", M_PROPS)
    rb(b, (0, 2.6, 0.05), (2.0, 5.2, 1.9), "steel")
    for j in range(4):
        y = 0.75 + j * 1.25
        rb(b, (0, y, -0.93), (1.85, 1.15, 0.08), "steel")
        rb(b, (0, y + 0.3, -1.0), (0.7, 0.1, 0.12), "chrome")
        rb(b, (0, y - 0.05, -0.98), (0.5, 0.25, 0.04), "paper")
    rb(b, (0.6, 5.0, -0.99), (0.2, 0.2, 0.04), "chrome")
    for i, key in enumerate(("cardboard", "paper", "blue")):
        rb(b, (-0.5 + i * 0.45, 5.45, 0), (0.4, 0.5 + i * 0.05, 1.2), key)
    return b.finish()


def locker():
    b = Builder("Locker", M_PROPS)
    rb(b, (0, 3.0, 0.05), (2.0, 6.0, 1.9), "lightblue")
    rb(b, (0, 3.1, -0.93), (1.86, 5.6, 0.06), "lightblue")
    for j in range(4):
        rb(b, (0, 5.1 - j * 0.22, -0.97), (1.0, 0.07, 0.04), "darksteel")
    rb(b, (0.7, 3.2, -1.0), (0.12, 0.6, 0.1), "chrome")
    rb(b, (0, 4.2, -0.97), (0.6, 0.3, 0.03), "paper")
    return b.finish()


def water_dispenser():
    b = Builder("WaterDispenser", M_PROPS)
    rb(b, (0, 1.75, 0), (1.5, 3.5, 1.5), "white")
    rb(b, (0, 2.3, -0.76), (1.3, 1.2, 0.05), "steel")
    rb(b, (-0.3, 2.6, -0.85), (0.22, 0.3, 0.22), "blue")
    rb(b, (0.3, 2.6, -0.85), (0.22, 0.3, 0.22), "red")
    rb(b, (0, 1.75, -0.9), (1.0, 0.12, 0.45), "darksteel")
    lathe(b, 0, 0, 3.5, [(0, 0), (0.25, 0), (0.25, 0.25), (0.62, 0.45), (0.66, 1.6), (0.62, 1.9), (0.3, 2.1), (0, 2.12)], segs=12, key="lightblue")
    return b.finish()


def toilet():
    b = Builder("Toilet", M_PROPS)
    lathe(b, 0, -0.1, 0, [(0, 0), (0.55, 0), (0.5, 0.4), (0.62, 1.0), (0.85, 1.35), (0.85, 1.45), (0, 1.45)], segs=14, key="porcelain")
    rb(b, (0, 1.5, -0.15), (1.5, 0.08, 1.6), "porcelain")
    rb(b, (0, 2.25, 0.75), (1.6, 1.4, 0.55), "porcelain")
    rb(b, (0, 3.0, 0.75), (1.7, 0.12, 0.65), "porcelain")
    rb(b, (0.55, 2.7, 0.45), (0.3, 0.08, 0.08), "chrome")
    rb(b, (0, 1.3, 0.4), (0.7, 1.0, 0.6), "porcelain")
    return b.finish()


def lavatory():
    b = Builder("Lavatory", M_PROPS)
    lathe(b, 0, 0.15, 0, [(0, 0), (0.45, 0), (0.32, 0.3), (0.25, 2.0), (0.4, 2.7), (0, 2.7)], segs=12, key="porcelain")
    rb(b, (0, 2.95, 0), (2.6, 0.55, 1.4), "porcelain")
    rb(b, (0, 3.22, -0.05), (2.2, 0.04, 1.0), "lightblue")
    rbar(b, (0, 3.2, 0.55), (0, 3.75, 0.55), 0.09, "chrome")
    rbar(b, (0, 3.75, 0.55), (0, 3.7, 0.15), 0.07, "chrome")
    rb(b, (0.45, 3.4, 0.5), (0.35, 0.1, 0.1), "chrome")
    rb(b, (-0.8, 3.27, 0.4), (0.45, 0.12, 0.3), "yellow")  # soap
    return b.finish()


def mirror_frame():
    b = Builder("MirrorFrame", M_PROPS)
    for sx in (-1, 1):
        rb(b, (sx * 1.1, 0, 0), (0.18, 2.4, 0.12), "chrome")
    for sy in (-1, 1):
        rb(b, (0, sy * 1.2, 0), (2.4, 0.18, 0.12), "chrome")
    rb(b, (0, -1.45, -0.2), (2.2, 0.08, 0.4), "porcelain")
    return b.finish()


def ceiling_fan():
    b = Builder("CeilingFan", M_PROPS)
    lathe(b, 0, 0, -0.25, [(0, 0), (0.45, 0), (0.45, 0.25), (0, 0.25)], segs=10, key="white")
    rbar(b, (0, -0.2, 0), (0, -1.1, 0), 0.09, "white")
    lathe(b, 0, 0, -1.6, [(0, 0), (0.3, 0.02), (0.6, 0.15), (0.62, 0.3), (0.5, 0.45), (0.15, 0.5), (0, 0.5)], segs=14, key="white")
    blades = Builder("FanBlades", M_PROPS)
    for i in range(3):
        a = 2 * math.pi * i / 3
        ca, sa = math.cos(a), math.sin(a)
        rb(blades, (ca * 0.75, -1.42, sa * 0.75), (0.7, 0.06, 0.18), "chrome", rot_y=-a)
        rb(blades, (ca * 2.0, -1.4, sa * 2.0), (2.6, 0.05, 0.7), "lightwood", rot_y=-a)
    return [b.finish(), blades.finish()]


def light_fixture():
    b = Builder("LightFixture", M_PROPS)
    rb(b, (0, 0.12, 0), (3.5, 0.1, 0.95), "white")
    for sz in (-1, 1):
        rb(b, (0, -0.02, sz * 0.52), (3.5, 0.25, 0.04), "white", uv=None)
    for sx in (-1, 1):
        rb(b, (sx * 1.72, -0.02, 0), (0.08, 0.28, 1.1), "white")
    return b.finish()


def ac_outdoor():
    b = Builder("ACOutdoor", M_PROPS)
    rb(b, (0, 0, 0.05), (2.4, 1.6, 1.3), "cream")
    for i in range(8):
        a0, a1 = 2 * math.pi * i / 8, 2 * math.pi * (i + 1) / 8
        for r in (0.62, 0.42, 0.22):
            sbar(b, (-0.35 + r * math.cos(a0), r * math.sin(a0), -0.66), (-0.35 + r * math.cos(a1), r * math.sin(a1), -0.66), 0.04, "darksteel")
    sbar(b, (-0.97, 0, -0.66), (0.27, 0, -0.66), 0.04, "darksteel")
    sbar(b, (-0.35, -0.62, -0.66), (-0.35, 0.62, -0.66), 0.04, "darksteel")
    rb(b, (-0.35, 0, -0.62), (1.35, 1.35, 0.04), "charcoal")
    for j in range(6):
        rb(b, (0.85, -0.5 + j * 0.2, -0.62), (0.45, 0.05, 0.05), "darksteel")
    for sx in (-1, 1):
        rb(b, (sx * 0.9, -0.9, 0.0), (0.12, 0.12, 1.9), "darksteel")
        sbar(b, (sx * 0.9, -0.9, -0.8), (sx * 0.9, 0.3, 0.75), 0.1, "darksteel")
    rbar(b, (1.1, -0.3, 0.6), (1.6, -0.3, 0.6), 0.08, "white")
    return b.finish()


def flag_stand():
    b = Builder("FlagStand", M_PROPS)
    lathe(b, 0, 0, 0, [(0, 0), (0.85, 0), (0.85, 0.2), (0.6, 0.45), (0.45, 0.55), (0.2, 0.9), (0.18, 1.1), (0, 1.1)], segs=10, key="darkwood")
    rbar(b, (0, 1.0, 0), (0, 9.2, 0), 0.12, "gold")
    lathe(b, 0, 0, 9.2, [(0, 0), (0.2, 0.05), (0.2, 0.2), (0.12, 0.3), (0.22, 0.5), (0.05, 1.1), (0, 1.15)], segs=8, key="gold")
    rbar(b, (0, 8.6, 0), (2.8, 8.6, 0), 0.05, "gold")
    return b.finish()


def trophy_shelf():
    """Low wooden display cabinet (26 x 1.6 x 1.6, top at 2.0) with trophies, plaques, medals."""
    b = Builder("TrophyShelf", M_PROPS)
    rb(b, (0, 1.0, 0), (26, 1.9, 1.6), "darkwood")
    rb(b, (0, 2.0, 0), (26.3, 0.12, 1.8), "wood")
    for i in range(8):
        x = -11.4 + i * 3.25
        rb(b, (x, 1.05, -0.82), (3.0, 1.5, 0.06), "wood")
        rb(b, (x + 1.2, 1.1, -0.88), (0.08, 0.3, 0.06), "gold")
    for i in range(7):
        x = -10.5 + i * 3.5
        tall = 1.0 + 0.35 * ((i * 3) % 4)
        rb(b, (x, 2.3, 0), (0.9, 0.5, 0.9), "black")
        rb(b, (x, 2.58, -0.46), (0.5, 0.18, 0.02), "gold")
        lathe(b, x, 0, 2.55, [(0, 0), (0.35, 0), (0.35, 0.1), (0.1, 0.2), (0.08, tall * 0.5), (0.18, tall * 0.55), (0.45, tall * 0.85), (0.5, tall),
                              (0.42, tall), (0.0, tall * 0.7)], segs=12, key="gold")
        for sx in (-1, 1):
            sbar(b, (x + sx * 0.45, 2.55 + tall * 0.95, 0), (x + sx * 0.7, 2.55 + tall * 0.8, 0), 0.07, "gold")
            sbar(b, (x + sx * 0.7, 2.55 + tall * 0.8, 0), (x + sx * 0.4, 2.55 + tall * 0.6, 0), 0.07, "gold")
        lathe(b, x, 0, 2.55 + tall + 0.02, [(0, 0), (0.12, 0.05), (0.0, 0.4)], segs=6, key="gold")
    for i in range(6):
        x = -8.75 + i * 3.5
        rb(b, (x, 2.55, 0.3), (1.2, 1.0, 0.12), "wood", uv=None)
        rb(b, (x, 2.58, 0.23), (0.9, 0.65, 0.03), "palegold")
    return b.finish()


def counter(w):
    body = Builder(f"Counter{w}_Body", M_PLASTER)
    uv = ("world", 6.0)
    rb(body, (0, 1.75, 0.1), (w, 3.5, 2.0), uv=uv)
    rb(body, (0, 2.2, -1.05), (w + 0.2, 4.0, 0.3), uv=uv)  # raised front panel (visitor side)
    for i in range(int(w // 2)):
        x = -w / 2 + 1 + i * 2
        rb(body, (x, 2.0, -1.22), (1.6, 2.8, 0.06), uv=uv)
    rb(body, (0, 0.2, -0.95), (w + 0.2, 0.4, 0.45), uv=uv)
    top = Builder(f"Counter{w}_Top", M_PROPS)
    rb(top, (0, 3.55, 0.15), (w + 0.3, 0.12, 2.3), "granite")
    rb(top, (0, 4.26, -1.05), (w + 0.5, 0.12, 0.8), "granite")
    rb(top, (0, 0.06, -1.2), (w + 0.3, 0.12, 0.1), "charcoal")
    return [body.finish(), top.finish()]


def session_table():
    b = Builder("SessionTable", M_PROPS)
    rb(b, (0, 2.85, 0), (4.6, 0.25, 20), "darkwood")
    rb(b, (0, 2.65, 0), (4.3, 0.35, 19.6), "wood")
    for z in (-8.5, 0, 8.5):
        rb(b, (0, 1.3, z), (3.2, 2.6, 0.5), "darkwood")
        rb(b, (0, 0.08, z), (3.8, 0.16, 1.0), "darkwood")
    for z in (-7.5, -4.5, -1.5, 1.5, 4.5, 7.5):
        for sx in (-1, 1):
            x = sx * 1.6
            rb(b, (x, 3.03, z), (0.35, 0.1, 0.5), "black")
            sbar(b, (x, 3.05, z), (x, 3.6, z), 0.04, "black")
            sbar(b, (x, 3.6, z), (x - sx * 0.45, 3.85, z), 0.04, "black")
            b.blob(R(x - sx * 0.5, 3.87, z), 0.08, "black", squash=1.3)
            rb(b, (sx * 1.0, 3.1, z + 0.7), (0.9, 0.03, 1.2), "paper", rot_y=RNG.uniform(-0.2, 0.2))
            lathe(b, sx * 1.4, z + 1.1, 2.98, [(0, 0), (0.1, 0), (0.12, 0.35), (0, 0.35)], segs=6, key="glass")
    rb(b, (0, 3.1, -9.2), (0.9, 0.18, 0.5), "gold")  # gavel block
    rbar(b, (0.5, 3.15, -9.0), (0.8, 3.15, -9.4), 0.06, "wood")
    return b.finish()


def portrait_frame():
    b = Builder("PortraitFrame", M_PROPS)
    for sx in (-1, 1):
        rb(b, (sx * 1.25, 0, 0), (0.32, 3.4, 0.18), "gold")
        rb(b, (sx * 1.08, 0, -0.08), (0.06, 3.0, 0.06), "palegold")
    for sy in (-1, 1):
        rb(b, (0, sy * 1.55, 0), (2.8, 0.32, 0.18), "gold")
        rb(b, (0, sy * 1.38, -0.08), (2.2, 0.06, 0.06), "palegold")
        b.blob(R(0, sy * 1.72, -0.06), 0.22, "gold", squash=0.6)
    return b.finish()


def safe():
    b = Builder("Safe", M_PROPS)
    rb(b, (0, 0, 0.05), (2.6, 3.0, 2.1), "darksteel")
    rb(b, (0, 0.05, -1.03), (2.2, 2.6, 0.08), "charcoal")
    b.cyl(R(-0.3, 0.3, -1.13), 0.38, 0.12, segs=14, key="chrome", axis="y")
    b.cyl(R(-0.3, 0.3, -1.2), 0.12, 0.1, segs=8, key="black", axis="y")
    rbar(b, (0.6, 0.3, -1.1), (0.6, 0.3, -1.4), 0.05, "chrome")
    for a in (0, 2.1, 4.2):
        rbar(b, (0.6, 0.3, -1.38), (0.6 + 0.4 * math.cos(a), 0.3 + 0.4 * math.sin(a), -1.38), 0.04, "chrome")
    for sx in (-1, 1):
        for sz in (-1, 1):
            b.blob(R(sx * 1.1, -1.5, sz * 0.9), 0.12, "black", squash=0.8)
    return b.finish()


def radio():
    b = Builder("Radio", M_PROPS)
    rb(b, (0, 0.35, 0), (1.4, 0.6, 0.9), "charcoal")
    rb(b, (0, 0.4, -0.46), (0.8, 0.3, 0.03), "lime")
    for i in range(3):
        b.cyl(R(-0.5 + i * 0.25, 0.25, -0.48), 0.07, 0.06, segs=6, key="steel", axis="y")
    rbar(b, (0.4, 0.65, 0.3), (0.4, 2.3, 0.3), 0.025, "black", segs=4)
    rb(b, (-0.9, 0.15, -0.1), (0.35, 0.3, 0.2), "black")
    rbar(b, (-0.9, 0.3, -0.1), (-0.6, 0.45, 0.1), 0.02, "black", segs=4)
    return b.finish()


def exam_bed():
    b = Builder("ExamBed", M_PROPS)
    for sx in (-1, 1):
        for sz in (-1, 1):
            rbar(b, (sx * 3.6, 0.1, sz * 1.4), (sx * 3.6, 2.2, sz * 1.4), 0.1, "chrome")
            b.blob(R(sx * 3.6, 0.08, sz * 1.4), 0.12, "black", squash=0.7)
        rbar(b, (sx * 3.6, 0.6, -1.4), (sx * 3.6, 0.6, 1.4), 0.07, "chrome")
    for sz in (-1, 1):
        rbar(b, (-3.6, 0.6, sz * 1.4), (3.6, 0.6, sz * 1.4), 0.07, "chrome")
    rb(b, (0, 0.62, 0), (7.0, 0.06, 2.7), "steel")
    rb(b, (0.6, 2.35, 0), (6.6, 0.35, 3.2), "darksteel")
    rb(b, (0.6, 2.7, 0), (6.5, 0.45, 3.1), "vinyl")
    sbar(b, (-2.6, 2.75, 0), (-3.9, 3.6, 0), 0.45, "vinyl", d=3.0)
    rb(b, (-3.15, 3.35, 0), (1.0, 0.25, 2.1), "white", rot_y=0)
    rb(b, (1.6, 2.96, 0), (3.5, 0.04, 3.15), "paper")  # paper sheet roll
    rb(b, (5.2, 0.7, 0.4), (1.4, 0.15, 1.2), "steel")
    for sx in (-1, 1):
        rbar(b, (5.2 + sx * 0.6, 0, 0.4), (5.2 + sx * 0.6, 0.7, 0.4), 0.05, "chrome")
    return b.finish()


def curtain10():
    b = Builder("Curtain10", M_PROPS)

    def fn(u, v):
        z = 0.22 * math.sin(u * 2.4) + 0.05 * math.sin(u * 7.1)
        return R(u, 1.0 + v, z)
    b.surface(fn, (-5.0, 5.0), (0.0, 8.3), 60, 2, thickness=0.04)
    b._swatch_uv(list(b.bm.faces), "white")
    rail = Builder("CurtainRail10", M_PROPS)
    rbar(rail, (-5.3, 9.5, 0), (5.3, 9.5, 0), 0.08, "chrome")
    for i in range(14):
        x = -4.9 + i * 0.75
        rail.ring(R(x, 9.45, 0), 0.14, 0.08, 0.05, segs=8, key="chrome", axis="x")
    return [b.finish(), rail.finish()]


def med_cabinet8():
    b = Builder("MedCabinet8", M_PROPS)
    rb(b, (0, 3.2, 0.55), (8, 6.4, 0.12), "white")
    for sx in (-1, 1):
        rb(b, (sx * 3.95, 3.2, -0.15), (0.1, 6.4, 1.5), "white")
    for y in (0.1, 1.7, 3.2, 4.7, 6.35):
        rb(b, (0, y, -0.15), (8, 0.12, 1.5), "white")
    rb(b, (0, 0.9, -0.88), (8, 1.4, 0.06), "white")
    rb(b, (0, 6.9, 0.1), (1.0, 0.3, 0.06), "red")
    rb(b, (0, 6.9, 0.1), (0.3, 1.0, 0.06), "red")
    keys = ["white", "red", "blue", "orange", "lime", "yellow", "pink", "cardboard", "lightblue", "porcelain"]
    for y in (1.76, 3.26, 4.76):
        x = -3.6
        while x < 3.5:
            k = keys[int(RNG.integers(0, len(keys)))]
            if RNG.random() < 0.45:
                r = RNG.uniform(0.13, 0.22)
                hh = RNG.uniform(0.45, 0.95)
                lathe(b, x + r, -0.2, y, [(0, 0), (r, 0), (r, hh * 0.8), (r * 0.45, hh), (0, hh)], segs=6, key=k)
                x += 2 * r + 0.08
            else:
                sw, sh = RNG.uniform(0.35, 0.7), RNG.uniform(0.5, 1.1)
                rb(b, (x + sw / 2, y + sh / 2, -0.15), (sw, sh, 0.8), k)
                x += sw + 0.06
    gl = Builder("MedCabinet8_Glass", M_PROPS)
    for sx in (-1, 1):
        gl.box(R(sx * 1.98, 4.0, -0.92), (3.9, 0.04, 4.6), uv=("swatch", "glass"))
        rb(b, (sx * 0.15, 4.0, -0.97), (0.1, 0.7, 0.1), "chrome")
    return [b.finish(), gl.finish()]


def scale():
    b = Builder("Scale", M_PROPS)
    rb(b, (0, 0.2, 0), (1.8, 0.3, 2.0), "white")
    rb(b, (0, 0.37, -0.1), (1.5, 0.04, 1.5), "black")
    rbar(b, (0, 0.3, 0.8), (0, 5.0, 0.8), 0.1, "white")
    rb(b, (0, 4.6, 0.7), (1.8, 0.18, 0.12), "chrome")
    rb(b, (0.3, 4.6, 0.62), (0.15, 0.3, 0.2), "black")
    rbar(b, (0, 5.0, 0.8), (0, 6.2, 0.8), 0.05, "chrome")
    rb(b, (0, 6.2, 0.4), (0.12, 0.08, 0.8), "chrome")
    return b.finish()


def wall_clock():
    b = Builder("WallClock", M_PROPS)
    b.cyl(R(0, 0, 0.05), 1.1, 0.25, segs=20, key="black", axis="y")
    b.cyl(R(0, 0, -0.08), 1.0, 0.04, segs=20, key="white", axis="y")
    for i in range(12):
        a = 2 * math.pi * i / 12
        r0 = 0.72 if i % 3 == 0 else 0.8
        sbar(b, (math.sin(a) * r0, math.cos(a) * r0, -0.11), (math.sin(a) * 0.93, math.cos(a) * 0.93, -0.11), 0.06, "black", d=0.02)
    sbar(b, (0, 0, -0.12), (0.35, 0.3, -0.12), 0.06, "black")
    sbar(b, (0, 0, -0.13), (-0.1, -0.75, -0.13), 0.04, "black")
    return b.finish()


def plant_snake():
    b = Builder("PlantSnake", M_PROPS)
    lathe(b, 0, 0, 0, [(0, 0), (0.55, 0), (0.7, 1.4), (0.78, 1.45), (0.78, 1.55), (0.66, 1.55), (0, 1.4)], segs=12, key="porcelain")
    for i in range(11):
        a = 2 * math.pi * i / 11 + RNG.uniform(-0.2, 0.2)
        r = RNG.uniform(0.1, 0.4)
        x, z = math.cos(a) * r, math.sin(a) * r
        h = RNG.uniform(1.8, 3.3)
        lean = RNG.uniform(0.05, 0.3)
        tip = (x + math.cos(a) * lean * h, 1.45 + h, z + math.sin(a) * lean * h)
        wv = RNG.uniform(0.18, 0.28)
        px, pz = -math.sin(a) * wv, math.cos(a) * wv
        mid = (x + (tip[0] - x) * 0.45, 1.45 + h * 0.45, z + (tip[2] - z) * 0.45)
        key = "leaf" if i % 2 else "darkleaf"
        for sgn in (1, -1):
            face(b, [(x, 1.4, z), (mid[0] + px, mid[1], mid[2] + pz), tip, (mid[0] - px, mid[1], mid[2] - pz)], (sgn * math.cos(a + 1.57), 0, sgn * math.sin(a + 1.57)), ("swatch", key))
    return b.finish()


def plant_rubber():
    b = Builder("PlantRubber", M_PROPS)
    lathe(b, 0, 0, 0, [(0, 0), (0.6, 0), (0.75, 1.2), (0.85, 1.3), (0.85, 1.4), (0.7, 1.4), (0, 1.3)], segs=12, key="terracotta")
    for st in range(3):
        a = 2 * math.pi * st / 3 + 0.4
        top = (math.cos(a) * 0.35, 1.3 + 2.2 + st * 0.5, math.sin(a) * 0.35)
        rbar(b, (0, 1.3, 0), top, 0.06, "darkwood", segs=5)
        for k in range(6):
            t = 0.35 + 0.65 * k / 5
            p = (top[0] * t, 1.3 + (top[1] - 1.3) * t, top[2] * t)
            la = a + k * 2.3
            L = RNG.uniform(0.9, 1.3)
            d = (math.cos(la), 0.45, math.sin(la))
            tip = (p[0] + d[0] * L, p[1] + d[1] * L - 0.2, p[2] + d[2] * L)
            m = (p[0] + d[0] * L * 0.5, p[1] + d[1] * L * 0.5, p[2] + d[2] * L * 0.5)
            side = (-math.sin(la) * 0.32, 0, math.cos(la) * 0.32)
            for sgn in (1, -1):
                face(b, [p, (m[0] + side[0], m[1] + 0.06, m[2] + side[2]), tip, (m[0] - side[0], m[1] + 0.06, m[2] - side[2])], (0, sgn, 0), ("swatch", "darkleaf" if sgn > 0 else "leaf"))
    return b.finish()


# ------------------------------------------------------------------ build everything

def build_all():
    """Build, preview and export both kits (run as a script; sari_kit imports the helpers only)."""

    arch = []
    arch.append(trim("Hall_Trim", 56, 34, 2, 14))
    arch += gable_roof("Hall", 56, 34, 28)
    arch.append(trim("Tanod_Trim", 24, 22, 1, 14))
    arch += shed_roof("Tanod", 24, 22, 14)
    arch.append(trim("Health_Trim", 32, 26, 1, 14))
    arch += shed_roof("Health", 32, 26, 14)
    WINDOWS = [(6, 6.5, True), (6, 5.5, True), (5, 5.5, True), (4, 2.5, False), (8, 6, False), (7, 5, True), (6, 5, True)]
    DOORS = [(8, 11, "glass"), (6, 9.5, "glass"), (5, 9, "glass"), (3.6, 8, "wood"), (6, 9, "wood"), (4, 8.5, "wood")]
    for w, h, g in WINDOWS:
        arch += window(w, h, g)
    for w, h, k in DOORS:
        arch += door(w, h, k)
    arch.append(column14())
    arch.append(balcony_edge())
    for L in (20.0, 6.1):
        arch.append(balustrade(L))
    for L in (19.6, 5.2):
        arch.append(steel_rail(L))
    arch += walk_roof(52, 5)
    arch += walk_roof(60, 6)
    arch.append(walk_post())

    props = [desk7(), office_chair(), gang_chair(), filing_cabinet(), locker(), water_dispenser(), toilet(), lavatory(), mirror_frame()]
    props += ceiling_fan()
    props += [light_fixture(), ac_outdoor(), flag_stand(), trophy_shelf()]
    props += counter(12)
    props += counter(10)
    props += [session_table(), portrait_frame(), safe(), radio(), exam_bed()]
    props += curtain10()
    props += med_cabinet8()
    props += [scale(), wall_clock(), plant_snake(), plant_rubber()]

    rbx.report(arch, "ARCH")
    rbx.report(props, "PROPS")

    # ------------------------------------------------------------------ previews
    # Hall dressing in place (+ a window and door on its front) and the props in a row.
    preview = []


    def inst(src, loc, rotz=0.0, name=None):
        o = bpy.data.objects.new(name or "_Preview" + src.name, src.data)
        o.location = loc
        o.rotation_euler = (0, 0, rotz)
        bpy.context.scene.collection.objects.link(o)
        preview.append(o)
        return o


    hide = [o for o in arch + props]
    for o in hide:
        o.hide_render = True
    byname = {o.name: o for o in arch + props}
    for n in ("Hall_Trim", "Hall_Roof", "Hall_RoofTrim", "Hall_Gable"):
        byname[n].hide_render = False
    # simple wall box for context
    wall = rbx.material("_PreviewWall", (238, 234, 226))
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 14))
    wb = bpy.context.active_object
    wb.name = "_PreviewWalls"
    wb.scale = (56.8, 34.8, 28)
    wb.data.materials.append(wall)
    for x in (-21, -11, 11, 21):
        for y0 in (3.5, 17.5):
            h = 6.5 if y0 < 10 else 5.5
            inst(byname[f"Win_6x{fmt(h)}_Trim"], (x, 17.4 - 0.4 + 0.0, y0))
            inst(byname[f"Win_6x{fmt(h)}_Metal"], (x, 17.4 - 0.4, y0))
    inst(byname["Door_8x11_Trim"], (0, 17.0, 0))
    inst(byname["Door_8x11_Leaf"], (0, 17.0, 0))
    for x in (-9, 9):
        inst(byname["Column14"], (x, 17.4 + 6, 0))
    inst(byname["BalconyEdge"], (0, 0, 0))
    inst(byname["Balustrade_20.0"], (0, 17.4 + 6.3, 14.3), rotz=math.pi / 2)
    rbx.person((4, 26, 0))
    rbx.render_preview(os.path.join(rbx.EXPORTS, "barangay_arch_preview.png"), cam_pos=(48, 70, 22), look_at=(0, 10, 12), size=(1700, 1000), lens=32)
    for o in preview + [wb]:
        o.hide_render = True
    for n in ("Hall_Trim", "Hall_Roof", "Hall_RoofTrim", "Hall_Gable"):
        byname[n].hide_render = True
    row = ["Desk7", "OfficeChair", "GangChair", "FilingCabinet", "Locker", "WaterDispenser", "Toilet", "Lavatory", "TrophyShelf",
           "Counter12_Body", "Counter12_Top", "SessionTable", "Safe", "ExamBed", "Curtain10", "MedCabinet8", "Scale", "PlantSnake", "PlantRubber",
           "FlagStand", "Radio", "ACOutdoor"]
    x = 0
    offs = {}
    for n in row:
        o = byname[n]
        o.hide_render = False
        lo, hi = rbx.bounds([o])
        if n == "Counter12_Top":
            o.location.x = offs["Counter12_Body"]
            continue
        if n == "Curtain10":
            pass
        width = hi[0] - lo[0]
        o.location.x = x - lo[0] + 1
        offs[n] = o.location.x
        x += width + 2
    rbx.render_preview(os.path.join(rbx.EXPORTS, "barangay_props_preview.png"), cam_pos=(x / 2, -60, 22), look_at=(x / 2, 0, 3), size=(2000, 800), lens=40)
    for n in row:
        byname[n].location.x = 0
    for o in list(bpy.context.scene.objects):
        if o.name.startswith("_Preview"):
            bpy.data.objects.remove(o, do_unlink=True)
    for o in arch + props:
        o.hide_render = False

    rbx.save_blend("barangay_kit")
    rbx.export("barangay_arch", arch)
    rbx.export("barangay_props", props)



if __name__ == "__main__":
    build_all()
