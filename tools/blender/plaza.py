"""Shared palette, textures and geometry helpers for the Plaza landmark kits (checklist #3):
plaza_church.py and plaza_kit.py.

Palette: the modern muted family (see design-decisions memory) plus what landmarks need: warm
limestone, aged clay tile, muted gilt and bronze, painted-statue colours, muted stained glass.
use() rebinds meshkit.S in place to this atlas and returns its image material.

Geometry works in ROBLOX-LOCAL coordinates (barangay_kit.R maps them to Blender). Walls are built
in a Frame: (a along the wall, v up, w out of the wall face).
"""

import math

import bmesh
import numpy as np
from mathutils import Matrix, Vector

import meshkit
import rbx
import textures

SWATCHES = [
    ("graphite", (50, 53, 57)), ("graphite_dk", (33, 35, 38)), ("steel", (150, 152, 154)), ("teak", (146, 102, 66)),
    ("teak_dk", (110, 76, 50)), ("concrete", (196, 190, 179)), ("concrete_dk", (152, 147, 139)), ("white", (238, 236, 230)),
    ("limestone", (222, 208, 180)), ("limestone_lt", (238, 230, 212)), ("limestone_dk", (186, 168, 136)), ("clay", (168, 96, 72)),
    ("clay_dk", (132, 74, 56)), ("bronze", (128, 98, 58)), ("gilt", (196, 160, 86)), ("wood_dk", (84, 56, 38)),
    ("wood", (128, 86, 56)), ("pew", (112, 74, 48)), ("marble", (236, 232, 224)), ("marble_dk", (204, 196, 184)),
    ("velvet", (118, 44, 50)), ("linen", (240, 236, 226)), ("niche", (150, 128, 100)), ("lead", (44, 42, 40)),
    ("skin", (178, 126, 92)), ("ivory", (226, 206, 180)), ("robe_white", (232, 228, 218)), ("mantle", (88, 110, 140)),
    ("robe_brown", (122, 92, 66)), ("jersey", (40, 72, 156)), ("jersey_red", (172, 48, 52)), ("sock", (240, 238, 232)),
    ("hair", (28, 24, 22)), ("ball", (184, 98, 52)), ("sage", (120, 140, 114)), ("sand", (198, 174, 130)),
    ("terracotta", (176, 100, 74)), ("slate", (86, 106, 124)), ("mustard", (198, 158, 78)), ("teal", (66, 114, 114)),
    ("dustyblue", (106, 128, 150)), ("dustyrose", (184, 134, 134)), ("cream", (230, 222, 202)), ("water", (96, 150, 176)),
    ("bamboo", (190, 164, 108)), ("bamboo_dk", (146, 120, 72)), ("leaf", (74, 100, 58)), ("rubber", (38, 38, 40)),
    ("black", (24, 25, 27)), ("tile_teal", (92, 132, 132)), ("alu", (176, 178, 180)), ("bulb", (255, 238, 208)),
    ("flower_w", (240, 236, 228)), ("flower_r", (176, 64, 72)), ("flower_y", (214, 170, 70)), ("flower_p", (150, 96, 150)),
    ("wax", (244, 236, 214)), ("flame", (255, 200, 120)), ("fabric_dk", (64, 66, 72)), ("net", (232, 232, 228)),
    ("ring", (196, 96, 52)), ("board", (240, 240, 236)), ("granite", (52, 52, 58)), ("mirror", (200, 214, 222)),
]
assert len(SWATCHES) <= 64, len(SWATCHES)


def atlas(cell=32, seed=93):
    n = 8
    size = n * cell
    rng = np.random.default_rng(seed)
    rgba = np.ones((size, size, 4), np.float32)
    noise = 0.94 + 0.06 * textures.fbm(size, size, 16, 16, rng, octaves=2)
    for i, (_, c) in enumerate(SWATCHES):
        r, k = divmod(i, n)
        rgba[r * cell:(r + 1) * cell, k * cell:(k + 1) * cell, :3] = np.array(c, np.float32) / 255
    rgba[..., :3] *= noise[..., None]
    return np.clip(rgba, 0, 1)


def use(name):
    meshkit.S.clear()
    meshkit.S.update({n: i for i, (n, _) in enumerate(SWATCHES)})
    return rbx.image_material(name + "Props", rbx.save_image(name.lower() + "_props", atlas()), roughness=0.6)


# ------------------------------------------------------------------ textures

def _c(rgb):
    return np.array(rgb, np.float32) / 255


def ashlar(size=512, seed=5, base=(224, 210, 182), studs=8.0):
    """Dressed limestone blocks: 1-stud courses, staggered blocks 1.5-3 studs long, fine mortar,
    gentle per-block tone shifts and weathering. Tiles every `studs` studs (world UVs / studs)."""
    rng = np.random.default_rng(seed)
    px = size / studs
    col = np.ones((size, size, 3), np.float32) * _c(base)
    grain = 0.95 + 0.05 * textures.fbm(size, size, 24, 24, rng, octaves=3)
    weather = 0.96 + 0.04 * textures.fbm(size, size, 4, 4, rng, octaves=3)
    tone = np.ones((size, size), np.float32)
    mortar = np.zeros((size, size), np.float32)
    rows = int(studs)
    for r in range(rows):
        y0, y1 = int(r * px), int((r + 1) * px)
        mortar[y0:y0 + 2, :] = 1
        x = rng.uniform(0, 1.5) * px
        x0 = 0
        while x0 < size:
            ln = rng.uniform(1.5, 3.0) * px
            x1 = min(size, int(x + ln))
            tone[y0:y1, int(x0):x1] = rng.uniform(0.94, 1.05)
            if x1 < size:
                mortar[y0:y1, x1:x1 + 2] = 1
            x0, x = x1, x + ln
        tone[y0:y1, :] *= 1 - 0.03 * np.linspace(0, 1, y1 - y0)[:, None]  # soft shade at each course's foot
    col *= (grain * weather * tone)[..., None]
    col = col * (1 - mortar[..., None] * 0.22) + mortar[..., None] * 0.22 * _c((200, 192, 176))
    rgba = np.ones((size, size, 4), np.float32)
    rgba[..., :3] = np.clip(col, 0, 1)
    return rgba


def clay_tiles(w=320, h=640, seed=6):
    """Spanish barrel tiles: U across the roof (4 studs, five 0.8-stud columns), V down the slope
    (8 studs, 1-stud courses). Aged clay with per-tile variation and soft shadows under each lap."""
    rng = np.random.default_rng(seed)
    col = np.zeros((h, w, 3), np.float32)
    xs = (np.arange(w) % 64) / 64.0
    shade_x = 0.72 + 0.28 * np.sin(xs * math.pi)  # barrel crown
    for r in range(8):
        y0, y1 = r * 80, (r + 1) * 80
        for c in range(5):
            x0, x1 = c * 64, (c + 1) * 64
            tint = _c((168, 96, 72)) * rng.uniform(0.86, 1.08) + rng.uniform(-0.03, 0.03, 3)
            col[y0:y1, x0:x1] = tint
        lap = np.linspace(0.78, 1.0, 14)[:, None]
        col[y1 - 14:y1, :] *= lap[..., None] if lap.ndim == 2 else lap
    col *= shade_x[None, :, None]
    col *= (0.93 + 0.07 * textures.fbm(h, w, 8, 4, rng, octaves=3))[..., None]
    dirt = textures.fbm(h, w, 3, 2, rng, octaves=2)
    col *= (1 - 0.12 * np.clip(dirt - 0.45, 0, 1) * 2)[..., None]
    rgba = np.ones((h, w, 4), np.float32)
    rgba[..., :3] = np.clip(col, 0, 1)
    return rgba


GLASS = [(146, 70, 70), (70, 90, 132), (192, 156, 88), (82, 120, 96), (112, 88, 128), (196, 178, 140)]


def stained_glass(size=512, seed=7):
    """Muted stained glass. Left half (u 0-0.5): a lancet panel (diamond quarries, a border and a
    medallion). Top right (u 0.5-1, v 0.5-1): a rose window. Bottom right: plain amber quarries."""
    rng = np.random.default_rng(seed)
    img = np.ones((size, size, 3), np.float32)
    lead = _c((40, 38, 36))
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    # lancet (left half): u in 0..256, v in 0..512
    lw, lh = size // 2, size
    u = xx[:, :lw] / lw
    v = yy[:, :lw] / lh
    d = (np.floor(u * 6 + v * 12) + np.floor(u * 6 - v * 12)).astype(int)
    pal = [_c(c) for c in GLASS]
    cell = np.zeros((lh, lw, 3), np.float32)
    for k in range(-30, 30):
        cell[d == k] = pal[(k * 7) % 5] * rng.uniform(0.9, 1.08)
    border = (u < 0.1) | (u > 0.9)
    cell[border] = pal[1] * 0.9
    cx, cy = 0.5, 0.55
    rr = np.sqrt(((u - cx) * 1.0) ** 2 + ((v - cy) * 2.0) ** 2)
    cell[rr < 0.28] = pal[2]
    cell[rr < 0.18] = pal[0]
    lines = (np.abs(((u * 6 + v * 12) % 1) - 0.5) > 0.47) | (np.abs(((u * 6 - v * 12) % 1) - 0.5) > 0.47)
    lines |= np.abs(u - 0.1) < 0.012
    lines |= np.abs(u - 0.9) < 0.012
    lines |= np.abs(rr - 0.28) < 0.012
    lines |= np.abs(rr - 0.18) < 0.012
    lines &= ~(rr < 0.17)
    cell[lines] = lead
    img[:, :lw] = cell
    # rose (top right quadrant): rows 256..512 (v 0.5..1), cols 256..512
    q = size // 2
    ru = (xx[q:, q:] - q) / q - 0.5
    rv = (yy[q:, q:] - q) / q - 0.5
    rad = np.sqrt(ru ** 2 + rv ** 2)
    ang = np.arctan2(rv, ru)
    rose = np.zeros((q, q, 3), np.float32)
    petal = (np.floor((ang + math.pi) / (2 * math.pi) * 12)).astype(int)
    for k in range(12):
        rose[petal == k] = pal[k % 2 * 3] if k % 2 == 0 else pal[1]
    rose[rad < 0.32] = pal[2]
    rose[rad < 0.16] = pal[0]
    rose[rad > 0.46] = pal[1] * 0.85
    rl = (np.abs(rad - 0.32) < 0.01) | (np.abs(rad - 0.16) < 0.01) | (np.abs(rad - 0.46) < 0.01)
    rl |= (np.abs(((ang + math.pi) / (2 * math.pi) * 12) % 1 - 0.5) > 0.47) & (rad > 0.16)
    rose[rl] = lead
    img[q:, q:] = rose
    # plain quarries (bottom right)
    pu = (xx[:q, q:] - q) / q
    pv = yy[:q, q:] / q
    plain = np.ones((q, q, 3), np.float32) * _c((206, 182, 128))
    pl = (np.abs(((pu * 4 + pv * 8) % 1) - 0.5) > 0.46) | (np.abs(((pu * 4 - pv * 8) % 1) - 0.5) > 0.46)
    plain[pl] = lead
    img[:q, q:] = plain
    img *= (0.92 + 0.08 * textures.fbm(size, size, 32, 32, rng, octaves=2))[..., None]
    rgba = np.ones((size, size, 4), np.float32)
    rgba[..., :3] = np.clip(img, 0, 1)
    return rgba


def stone_material(name="PlazaStone", base=(224, 210, 182), seed=5):
    return rbx.image_material(name, rbx.save_image(name.lower(), ashlar(512, seed, base)), roughness=0.92)


def tile_material(name="PlazaTile"):
    return rbx.image_material(name, rbx.save_image(name.lower(), clay_tiles()), roughness=0.8)


def glass_material(name="PlazaGlass"):
    return rbx.image_material(name, rbx.save_image(name.lower(), stained_glass()), roughness=0.3)


# ------------------------------------------------------------------ geometry

def R(x, y, z):
    return (x, -z, y)


def face(b, pts, want, uv):
    """Polygon from Roblox-local points (duplicates dropped), oriented to `want`."""
    clean = []
    for p in pts:
        if not clean or (Vector(p) - Vector(clean[-1])).length > 1e-5:
            clean.append(p)
    if len(clean) > 2 and (Vector(clean[0]) - Vector(clean[-1])).length < 1e-5:
        clean.pop()
    if len(clean) < 3:
        return None
    vs = [b.bm.verts.new(R(*p)) for p in clean]
    f = b.bm.faces.new(vs)
    f.normal_update()
    if want is not None and f.normal.dot(Vector(R(*want))) < 0:
        f.normal_flip()
    if uv[0] == "swatch":
        b._swatch_uv([f], uv[1])
    elif uv[0] == "world":
        b._world_uv([f], uv[1])
    elif uv[0] == "fn":
        for loop in f.loops:
            co = loop.vert.co
            loop[b.uv].uv = uv[1]((co.x, co.z, -co.y))
    return f


class Frame:
    """Wall frame: point(a, v, w) = origin + u*a + up*v + n*w (Roblox-local)."""

    def __init__(self, origin, u, n):
        self.o, self.u, self.n = Vector(origin), Vector(u).normalized(), Vector(n).normalized()
        self.up = Vector((0, 1, 0))

    def p(self, a, v, w=0.0):
        q = self.o + self.u * a + self.up * v + self.n * w
        return (q.x, q.y, q.z)

    def d(self, da, dv, dw):
        q = self.u * da + self.up * dv + self.n * dw
        return (q.x, q.y, q.z)


def arch_points(cx, w, y, h, seg=12):
    """Outline of a round-headed opening, left foot -> up -> over -> right foot."""
    r = w / 2
    s = y + h - r
    pts = [(cx - r, y)]
    pts += [(cx + r * math.cos(math.pi * (1 - k / seg)), s + r * math.sin(math.pi * (1 - k / seg))) for k in range(seg + 1)]
    pts.append((cx + r, y))
    return pts


def arch_wall(b, fr, a0, a1, v0, v1, th, openings, uv=("world", 8.0), seg=12, ends=True, top=True):
    """Solid wall a0..a1 x v0..v1, thickness th centred on the frame plane, with round-headed
    (default) or square openings {x, w, y, h, round}. Reveals line every opening."""
    hw = th / 2
    n, u, up = fr.n, fr.u, Vector((0, 1, 0))

    def both(pts2):
        face(b, [fr.p(a, v, hw) for a, v in pts2], tuple(n), uv)
        face(b, [fr.p(a, v, -hw) for a, v in pts2], tuple(-n), uv)

    def rect(x0, x1, y0, y1):
        if x1 - x0 > 1e-4 and y1 - y0 > 1e-4:
            both([(x0, y0), (x1, y0), (x1, y1), (x0, y1)])

    def reveal(p0, p1, inward):
        want = u * inward[0] + up * inward[1]
        face(b, [fr.p(p0[0], p0[1], hw), fr.p(p1[0], p1[1], hw), fr.p(p1[0], p1[1], -hw), fr.p(p0[0], p0[1], -hw)], tuple(want), uv)

    cur = a0
    for o in sorted(openings, key=lambda o: o["x"]):
        xl, xr = o["x"] - o["w"] / 2, o["x"] + o["w"] / 2
        rect(cur, xl, v0, v1)
        rect(xl, xr, v0, o["y"])
        top_y = o["y"] + o["h"]
        if o.get("round", True):
            r = o["w"] / 2
            s = top_y - r
            arc = [(o["x"] + r * math.cos(math.pi * (1 - k / seg)), s + r * math.sin(math.pi * (1 - k / seg))) for k in range(seg + 1)]
            for k in range(seg):
                (xa, ya), (xb, yb) = arc[k], arc[k + 1]
                if v1 - min(ya, yb) > 1e-4:
                    both([(xa, ya), (xb, yb), (xb, v1), (xa, v1)])
                reveal(arc[k], arc[k + 1], (o["x"] - (xa + xb) / 2, s - (ya + yb) / 2))
            reveal((xl, o["y"]), (xl, s), (1, 0))
            reveal((xr, o["y"]), (xr, s), (-1, 0))
        else:
            rect(xl, xr, top_y, v1)
            reveal((xl, o["y"]), (xl, top_y), (1, 0))
            reveal((xr, o["y"]), (xr, top_y), (-1, 0))
            reveal((xl, top_y), (xr, top_y), (0, -1))
        if o["y"] > v0 + 1e-4:
            reveal((xl, o["y"]), (xr, o["y"]), (0, 1))
        cur = xr
    rect(cur, a1, v0, v1)
    if ends:
        for a, s in ((a0, -1), (a1, 1)):
            face(b, [fr.p(a, v0, hw), fr.p(a, v1, hw), fr.p(a, v1, -hw), fr.p(a, v0, -hw)], tuple(u * s), uv)
    if top:
        face(b, [fr.p(a0, v1, hw), fr.p(a1, v1, hw), fr.p(a1, v1, -hw), fr.p(a0, v1, -hw)], (0, 1, 0), uv)


def arch_fill(b, fr, cx, w, y, h, wpos, uv, seg=12, two_sided=True, round_top=True):
    """Flat pane filling an opening at depth wpos (glass, niche backs)."""
    pts = arch_points(cx, w, y, h, seg) if round_top else [(cx - w / 2, y), (cx - w / 2, y + h), (cx + w / 2, y + h), (cx + w / 2, y)]
    face(b, [fr.p(a, v, wpos) for a, v in pts], tuple(fr.n), uv)
    if two_sided:
        face(b, [fr.p(a, v, wpos - 0.04) for a, v in pts], tuple(-fr.n), uv)


def band(b, fr, path, width, w0, proud, uv, outward=None):
    """Flat moulding band of `width` along a 2D path (list of (a, v)), on the wall face w0 and
    standing `proud` out of it. The band lies on the side of the path given by outward(i) (2D
    unit vectors), default: left of the direction of travel."""
    pts = [Vector((a, v)) for a, v in path]
    offs = []
    for i, p in enumerate(pts):
        if outward:
            o = Vector(outward(i))
        else:
            t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            o = Vector((-t.y, t.x))
        offs.append(p + o * width)
    wf = w0 + proud
    for i in range(len(pts) - 1):
        a, bb, c, d = pts[i], pts[i + 1], offs[i + 1], offs[i]
        face(b, [fr.p(a.x, a.y, wf), fr.p(bb.x, bb.y, wf), fr.p(c.x, c.y, wf), fr.p(d.x, d.y, wf)], tuple(fr.n), uv)
        for e0, e1, sgn in ((a, bb, -1), (d, c, 1)):
            mid = (e0 + e1) / 2
            ctr = (a + bb + c + d) / 4
            dd = mid - ctr
            want = fr.u * dd.x + Vector((0, 1, 0)) * dd.y
            face(b, [fr.p(e0.x, e0.y, w0), fr.p(e1.x, e1.y, w0), fr.p(e1.x, e1.y, wf), fr.p(e0.x, e0.y, wf)], tuple(want), uv)
    for i in (0, len(pts) - 1):
        a, d = pts[i], offs[i]
        nxt = pts[1] if i == 0 else pts[-2]
        dd = a - nxt
        want = fr.u * dd.x + Vector((0, 1, 0)) * dd.y
        face(b, [fr.p(a.x, a.y, w0), fr.p(d.x, d.y, w0), fr.p(d.x, d.y, wf), fr.p(a.x, a.y, wf)], tuple(want), uv)


def arch_band(b, fr, cx, w, y, h, width, w0, proud, uv, seg=12, keystone=True):
    """Archivolt and jamb surround outside a round-headed opening, with a keystone."""
    path = arch_points(cx, w, y, h, seg)
    r = w / 2
    s = y + h - r

    def out(i):
        a, v = path[i]
        if i == 0:
            return (-1, 0)
        if i == len(path) - 1:
            return (1, 0)
        d = Vector((a - cx, v - s))
        return tuple(d.normalized()) if d.length > 1e-6 else (0, 1)
    band(b, fr, path, width, w0, proud, uv, outward=out)
    if keystone:
        kv = y + h
        pts = [(cx - 0.45, kv - 0.1), (cx + 0.45, kv - 0.1), (cx + 0.65, kv + width + 0.35), (cx - 0.65, kv + width + 0.35)]
        prism2(b, fr, pts, w0, w0 + proud + 0.15, uv)


def prism2(b, fr, pts2, w0, w1, uv):
    """Extrude a 2D polygon (wall plane) from w0 to w1."""
    face(b, [fr.p(a, v, w1) for a, v in pts2], tuple(fr.n), uv)
    face(b, [fr.p(a, v, w0) for a, v in pts2], tuple(-fr.n), uv)
    cx = sum(p[0] for p in pts2) / len(pts2)
    cy = sum(p[1] for p in pts2) / len(pts2)
    for i in range(len(pts2)):
        (xa, ya), (xb, yb) = pts2[i], pts2[(i + 1) % len(pts2)]
        if abs(xa - xb) < 1e-6 and abs(ya - yb) < 1e-6:
            continue
        mx, my = (xa + xb) / 2 - cx, (ya + yb) / 2 - cy
        nx, ny = yb - ya, -(xb - xa)
        if nx * mx + ny * my < 0:
            nx, ny = -nx, -ny
        want = fr.u * nx + Vector((0, 1, 0)) * ny
        face(b, [fr.p(xa, ya, w0), fr.p(xb, yb, w0), fr.p(xb, yb, w1), fr.p(xa, ya, w1)], tuple(want), uv)


def run_profile(b, fr, a0, a1, v0, prof, w0, uv, caps=True):
    """Straight moulding along a (a0..a1) on the wall face w0: prof = [(out, dy), ...] from the wall
    at the bottom, outward and up, back to the wall at the top."""
    for i in range(len(prof) - 1):
        (o0, d0), (o1, d1) = prof[i], prof[i + 1]
        if abs(o0 - o1) < 1e-6 and abs(d0 - d1) < 1e-6:
            continue
        want = fr.n * (d1 - d0) - Vector((0, 1, 0)) * (o1 - o0)
        face(b, [fr.p(a0, v0 + d0, w0 + o0), fr.p(a1, v0 + d0, w0 + o0), fr.p(a1, v0 + d1, w0 + o1), fr.p(a0, v0 + d1, w0 + o1)], tuple(want), uv)
    if caps:
        for a, s in ((a0, -1), (a1, 1)):
            face(b, [fr.p(a, v0 + d, w0 + o) for o, d in prof], tuple(fr.u * s), uv)


def lathe(b, cx, cz, y0, prof, segs=12, key="white", uv=None, smooth=False, phase=0.0):
    """Solid of revolution about the vertical at (cx, cz); prof = [(r, dy), ...] bottom to top."""
    rings = []
    for r, dy in prof:
        if r <= 1e-6:
            rings.append([(cx, y0 + dy, cz)])
        else:
            rings.append([(cx + r * math.cos(2 * math.pi * s / segs + phase), y0 + dy, cz + r * math.sin(2 * math.pi * s / segs + phase)) for s in range(segs)])
    out = []
    for i in range(len(prof) - 1):
        (r0, ya), (r1, yb) = prof[i], prof[i + 1]
        if abs(yb - ya) < 1e-6 and abs(r1 - r0) < 1e-6:
            continue
        A, Bv = rings[i], rings[i + 1]
        for s in range(segs):
            t = 2 * math.pi * (s + 0.5) / segs + phase
            want = (math.cos(t) * (yb - ya), -(r1 - r0), math.sin(t) * (yb - ya))
            s2 = (s + 1) % segs
            if len(A) == 1:
                pts = [A[0], Bv[s], Bv[s2]]
            elif len(Bv) == 1:
                pts = [A[s], A[s2], Bv[0]]
            else:
                pts = [A[s], A[s2], Bv[s2], Bv[s]]
            f = face(b, pts, want, uv or ("swatch", key))
            if f is not None:
                f.smooth = smooth
                out.append(f)
    return out


def lathe_axis(b, p0, p1, prof, segs=10, key="white", smooth=True):
    """Solid of revolution along p0 -> p1 (Roblox-local); prof = [(r, t)] with t in 0..1."""
    a, c = Vector(p0), Vector(p1)
    ax = c - a
    L = ax.length
    z = ax.normalized()
    x = z.cross(Vector((0, 1, 0)) if abs(z.y) < 0.95 else Vector((1, 0, 0))).normalized()
    y = z.cross(x)
    rings = []
    for r, t in prof:
        ctr = a + z * (t * L)
        if r <= 1e-6:
            rings.append([tuple(ctr)])
        else:
            rings.append([tuple(ctr + (x * math.cos(2 * math.pi * s / segs) + y * math.sin(2 * math.pi * s / segs)) * r) for s in range(segs)])
    for i in range(len(prof) - 1):
        A, Bv = rings[i], rings[i + 1]
        for s in range(segs):
            s2 = (s + 1) % segs
            th = 2 * math.pi * (s + 0.5) / segs
            radial = x * math.cos(th) + y * math.sin(th)
            dr = prof[i + 1][0] - prof[i][0]
            dt = (prof[i + 1][1] - prof[i][1]) * L
            want = radial * dt - z * dr
            if len(A) == 1:
                pts = [A[0], Bv[s], Bv[s2]]
            elif len(Bv) == 1:
                pts = [A[s], A[s2], Bv[0]]
            else:
                pts = [A[s], A[s2], Bv[s2], Bv[s]]
            f = face(b, pts, tuple(want), ("swatch", key))
            if f is not None:
                f.smooth = smooth


def capsule(b, p0, p1, r0, r1=None, key="white", segs=10):
    """Rounded limb from p0 (radius r0) to p1 (radius r1)."""
    r1 = r0 if r1 is None else r1
    L = (Vector(p1) - Vector(p0)).length
    e0, e1 = min(r0 / max(L, 1e-3), 0.45), min(r1 / max(L, 1e-3), 0.45)
    prof = [(0, -e0)]
    for k in range(1, 4):
        a = math.pi / 2 * k / 4
        prof.append((r0 * math.sin(a), -e0 * math.cos(a)))
    prof += [(r0, 0), (r1, 1)]
    for k in range(3, 0, -1):
        a = math.pi / 2 * k / 4
        prof.append((r1 * math.sin(a), 1 + e1 * math.cos(a)))
    prof.append((0, 1 + e1))
    lathe_axis(b, p0, p1, prof, segs, key, True)


def ellipsoid(b, c, s, key, subdiv=2, rot=None, smooth=True):
    """Ellipsoid at Roblox-local centre c with Roblox diameters s; rot = Matrix (Roblox frame)."""
    m = Matrix.Translation(R(*c))
    if rot is not None:
        m = m @ rot
    m = m @ Matrix.Diagonal((s[0] / 2, s[2] / 2, s[1] / 2, 1))
    verts = bmesh.ops.create_icosphere(b.bm, subdivisions=subdiv, radius=1.0, matrix=m)["verts"]
    faces = {f for v in verts for f in v.link_faces}
    b.bm.normal_update()
    b._swatch_uv(faces, key)
    for f in faces:
        f.smooth = smooth
    return faces


def rb(b, c, s, key="white", rot_y=0.0, uv=None):
    return b.box(R(*c), (s[0], s[2], s[1]), rot=(0, 0, rot_y), uv=uv or ("swatch", key))


def rbox(b, cf, s, key="white", uv=None):
    """Box with a Roblox-local centre and a rotation given as (yaw, pitch, roll) in radians
    (applied as Roblox CFrame.Angles(pitch, yaw, roll) would be about Y then X then Z)."""
    c, (yaw, pitch, roll) = cf
    m = Matrix.Translation(R(*c)) @ Matrix.Rotation(yaw, 4, "Z") @ Matrix.Rotation(pitch, 4, "X") @ Matrix.Rotation(-roll, 4, "Y") @ Matrix.Diagonal((s[0], s[2], s[1], 1))
    verts = bmesh.ops.create_cube(b.bm, size=1.0, matrix=m)["verts"]
    faces = {f for v in verts for f in v.link_faces}
    b.bm.normal_update()
    if uv and uv[0] == "world":
        b._world_uv(faces, uv[1])
    else:
        b._swatch_uv(faces, (uv[1] if uv else key))
    return faces


def sbar(b, p0, p1, w, key="black", d=None):
    a, c = Vector(R(*p0)), Vector(R(*p1))
    v = c - a
    q = v.to_track_quat("Z", "X" if abs(v.normalized().y) > 0.99 else "Y")
    b.box(tuple((a + c) / 2), (w, d or w, v.length), rot=tuple(q.to_euler()), uv=("swatch", key))


def rbar(b, p0, p1, r, key="steel", segs=8):
    a, c = Vector(R(*p0)), Vector(R(*p1))
    v = c - a
    q = v.to_track_quat("Z", "X" if abs(v.normalized().y) > 0.99 else "Y")
    m = Matrix.Translation((a + c) / 2) @ q.to_matrix().to_4x4()
    verts = bmesh.ops.create_cone(b.bm, cap_ends=True, segments=segs, radius1=r, radius2=r, depth=v.length, matrix=m)["verts"]
    faces = {f for vv in verts for f in vv.link_faces}
    b.bm.normal_update()
    b._swatch_uv(faces, key)


def sweep_rect(b, x0, x1, z0, z1, y0, prof, uv, sides=(0, 1, 2, 3)):
    """Moulding run around a rectangle (outer faces x0..x1, z0..z1), mitred corners.
    sides: 0 = -z, 1 = +x, 2 = +z, 3 = -x."""
    def corner(k, out, y):
        return [(x0 - out, y, z0 - out), (x1 + out, y, z0 - out), (x1 + out, y, z1 + out), (x0 - out, y, z1 + out)][k]
    outdirs = [(0, 0, -1), (1, 0, 0), (0, 0, 1), (-1, 0, 0)]
    for i in range(len(prof) - 1):
        (o0, d0), (o1, d1) = prof[i], prof[i + 1]
        if abs(o0 - o1) < 1e-6 and abs(d0 - d1) < 1e-6:
            continue
        for k in sides:
            k2 = (k + 1) % 4
            nn = outdirs[k]
            want = (nn[0] * (d1 - d0), -(o1 - o0), nn[2] * (d1 - d0))
            face(b, [corner(k, o0, y0 + d0), corner(k2, o0, y0 + d0), corner(k2, o1, y0 + d1), corner(k, o1, y0 + d1)], want, uv)


def finish(b, smooth_all=False):
    """Like Builder.finish but keeps per-face smooth flags (smooth_all forces smooth)."""
    import bpy
    bmesh.ops.remove_doubles(b.bm, verts=b.bm.verts, dist=0.0001)
    if smooth_all:
        for f in b.bm.faces:
            f.smooth = True
    mesh = bpy.data.meshes.new(b.name)
    b.bm.to_mesh(mesh)
    b.bm.free()
    mesh.materials.append(b.mat)
    obj = bpy.data.objects.new(b.name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


# common moulding profiles (out, dy)
CORNICE = [(0, 0), (0.15, 0.05), (0.15, 0.3), (0.35, 0.4), (0.6, 0.62), (0.9, 0.7), (0.9, 0.95), (0, 0.95)]
PLINTH = [(0, 0), (0.32, 0), (0.32, 0.7), (0.18, 0.85), (0.1, 1.0), (0, 1.0)]
STRING = [(0, 0), (0.2, 0.05), (0.3, 0.2), (0.3, 0.4), (0.15, 0.5), (0, 0.5)]
