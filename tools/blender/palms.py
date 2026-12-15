"""Procedural palm generator (coconut first; royal/foxtail palms reuse it with
other presets). Palms don't branch, so this is separate from trees.py.

Output per palm (Z-up, base at the origin, 1 unit = 1 stud):
- "<Name>_Trunk": the curved, ringed trunk plus the fibrous crown base.
- "<Name>_Canopy<N>": the fronds, split into a few groups around the crown so
  a Roblox client script can sway them separately.
- "<Name>_Coconuts": the nut cluster under the crown (if the preset has nuts).

Each frond is a folded ribbon (a V cross-section, so it has volume from the
side) textured with a pinnate frond image (alpha cutout). Dead fronds hang
below the crown using the atlas's second column.
"""

import math
import random

import bmesh
import bpy
from mathutils import Matrix, Quaternion, Vector

UP = Vector((0, 0, 1))

PALMS = {
    # Coconut palm (Cocos nucifera): tall, slender, leaning and gently curved
    # trunk with ring scars; a round crown of long drooping fronds; coconuts.
    "coconut": {
        "height": (24.0, 30.0),
        "radius": 0.85,
        "base_swell": 1.45,
        "lean_deg": (6, 16),
        "straighten": 0.6,       # how much the trunk curves back toward vertical near the top
        "trunk_segs": 12,
        "trunk_sides": 9,
        "fronds": (24, 28),
        "frond_len": (11.0, 14.0),
        "frond_width": 4.4,
        "frond_segs": 8,
        "elev_deg": (-15, 62),   # spread of frond start angles above the horizon
        "arch": 75,              # degrees each frond bends down over its length
        "fold_deg": 28,          # leaflets droop down from the midrib
        "dead_fronds": (2, 3),
        "groups": 3,
        "nuts": (6, 10),
        "nut_radius": (0.5, 0.62),
        "crown_base": (1.15, 1.6),  # (radius multiplier, height) of the fibrous crown base
    },
    # Royal palm (Roystonea regia): the avenue palm of BGC and Makati. Ruler-straight,
    # smooth pale trunk bulging mid-height, a glossy green crownshaft, and a neat
    # crown of arching feathery fronds. Self-cleaning: no dead fronds, no nuts.
    "royal": {
        "height": (22.0, 26.0),
        "radius": 1.0,
        "base_swell": 1.25,
        "mid_swell": 1.14,
        "taper": 0.22,
        "lean_deg": (0, 1.5),
        "straighten": 0.0,
        "trunk_segs": 10,
        "trunk_sides": 10,
        "crownshaft": (1.08, 5.5),  # (radius multiplier, height)
        "fronds": (20, 23),
        "frond_len": (11.0, 13.0),
        "frond_width": 5.0,
        "frond_segs": 8,
        "elev_deg": (-5, 70),
        "arch": 85,
        "fold_deg": -12,         # leaflets lift slightly above the midrib: a feathery, plume-like frond
        "dead_fronds": (0, 0),
        "groups": 3,
    },
}


def _rand(rng, v):
    return rng.uniform(*v) if isinstance(v, tuple) else v


def _new_bm():
    bm = bmesh.new()
    return bm, bm.loops.layers.uv.new("UVMap")


def _object(name, bm, mats):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    for m in mats:
        me.materials.append(m)
    return obj


def _trunk_path(p, rng):
    """Curved trunk: leans out from the base, then bends back toward vertical."""
    h = _rand(rng, p["height"])
    lean = math.radians(_rand(rng, p["lean_deg"]))
    az = rng.uniform(0, 2 * math.pi)
    n = p["trunk_segs"]
    pts = [Vector((0, 0, -0.3))]
    for i in range(n):
        t = (i + 0.5) / n
        tilt = lean * (1 - p["straighten"] * t * t)
        d = Vector((math.sin(tilt) * math.cos(az), math.sin(tilt) * math.sin(az), math.cos(tilt)))
        pts.append(pts[-1] + d * (h / n))
    return pts


def _tube(bm, uv, pts, radii, sides, v_scale, mat_index=0):
    tangents = [(pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized() for i in range(len(pts))]
    normal = tangents[0].cross(Vector((1, 0, 0))).normalized()
    rings, vs, v = [], [], 0.0
    for i, (c, r) in enumerate(zip(pts, radii)):
        if i:
            normal = (tangents[i - 1].rotation_difference(tangents[i]) @ normal).normalized()
            v += (pts[i] - pts[i - 1]).length * v_scale
        bi = tangents[i].cross(normal)
        rings.append([bm.verts.new(c + (normal * math.cos(2 * math.pi * s / sides) + bi * math.sin(2 * math.pi * s / sides)) * r)
                      for s in range(sides)])
        vs.append(v)
    for i in range(len(rings) - 1):
        for s in range(sides):
            s2 = (s + 1) % sides
            f = bm.faces.new((rings[i][s], rings[i][s2], rings[i + 1][s2], rings[i + 1][s]))
            f.material_index = mat_index
            f.smooth = True
            for loop, (uu, vv) in zip(f.loops, ((s / sides, vs[i]), ((s + 1) / sides, vs[i]),
                                                ((s + 1) / sides, vs[i + 1]), (s / sides, vs[i + 1]))):
                loop[uv].uv = (uu, vv)
    top = bm.verts.new(pts[-1] + tangents[-1] * radii[-1] * 0.3)
    for s in range(sides):
        f = bm.faces.new((rings[-1][s], rings[-1][(s + 1) % sides], top))
        f.material_index = mat_index
        for loop in f.loops:
            loop[uv].uv = (0.5, v)


def _frond(bm, uv, normals, crown, start, az, elev, length, width, segs, arch, fold, col, cols, rng):
    """One folded frond ribbon (double-sided). Texture V runs base -> tip."""
    pts, dirs = [start], []
    step = length / segs
    for i in range(segs):
        t = (i + 0.5) / segs
        e = elev - arch * (t ** 1.4) + rng.uniform(-3, 3)
        d = Vector((math.cos(math.radians(e)) * math.cos(az), math.cos(math.radians(e)) * math.sin(az), math.sin(math.radians(e))))
        dirs.append(d)
        pts.append(pts[-1] + d * step)
    dirs.append(dirs[-1])
    u0, u1 = col / cols, (col + 1) / cols
    um = (u0 + u1) / 2
    rows = []
    for i, (p, d) in enumerate(zip(pts, dirs)):
        side = d.cross(UP)
        side = side.normalized() if side.length > 1e-4 else Vector((1, 0, 0))
        up = side.cross(d).normalized()
        t = i / segs
        hw = width / 2 * min(1.0, t / 0.25 + 0.15) * (1.0 - 0.75 * t ** 2)  # narrow at the base and tip
        f = math.radians(fold)
        left = p + (-side * math.cos(f) - up * math.sin(f)) * hw
        right = p + (side * math.cos(f) - up * math.sin(f)) * hw
        rows.append((left, p, right, t))
    for order in (0, 1):  # front and back faces, own verts each
        for i in range(segs):
            a, b = rows[i], rows[i + 1]
            quads = [((a[0], u0, a[3]), (a[1], um, a[3]), (b[1], um, b[3]), (b[0], u0, b[3])),
                     ((a[1], um, a[3]), (a[2], u1, a[3]), (b[2], u1, b[3]), (b[1], um, b[3]))]
            for q in quads:
                q = q if order == 0 else q[::-1]
                verts = [bm.verts.new(c[0]) for c in q]
                face = bm.faces.new(verts)
                for loop, c in zip(face.loops, q):
                    loop[uv].uv = (c[1], c[2])
                    n = (c[0] - crown)
                    n.z = max(n.z, 0) + 1.5
                    normals.append(n.normalized().lerp(UP, 0.35).normalized())


def build(preset, seed, name, mats):
    """mats: dict with "trunk", "frond", and optionally "nut_green", "nut_brown".
    Returns a list of objects: trunk, canopy groups, coconuts."""
    p = PALMS[preset]
    rng = random.Random(seed)
    objs = []

    # Trunk with a swollen base and a fibrous crown base at the top.
    pts = _trunk_path(p, rng)
    n = len(pts)
    r0 = p["radius"]
    radii = []
    for i in range(n):
        t = i / (n - 1)
        swell = 1 + (p["base_swell"] - 1) * max(0.0, 1 - t / 0.12) ** 2
        mid = 1 + (p.get("mid_swell", 1.0) - 1) * math.sin(math.pi * t)  # royal palms bulge mid-trunk
        radii.append(r0 * swell * mid * (1 - p.get("taper", 0.18) * t))
    bm, uv = _new_bm()
    _tube(bm, uv, pts, radii, p["trunk_sides"], v_scale=1 / 4.0)
    top = pts[-1]
    axis = (pts[-1] - pts[-2]).normalized()
    trunk_mats = [mats["trunk"]]
    if "crownshaft" in p:
        # Smooth glossy green column between the trunk and the fronds (second material).
        cs_r, cs_h = p["crownshaft"]
        cs = [top - axis * 0.3, top + axis * cs_h * 0.15, top + axis * cs_h * 0.85, top + axis * cs_h]
        rr = radii[-1]
        _tube(bm, uv, cs, [rr * 0.98, rr * cs_r, rr * cs_r * 0.92, rr * 0.55], p["trunk_sides"], v_scale=1 / 4.0, mat_index=1)
        trunk_mats.append(mats["crownshaft"])
        crown = top + axis * cs_h
    else:
        cb_r, cb_h = p["crown_base"]
        cb = [top - axis * 0.4, top + axis * cb_h * 0.5, top + axis * cb_h]
        _tube(bm, uv, cb, [radii[-1] * cb_r, radii[-1] * cb_r * 1.05, radii[-1] * 0.6], p["trunk_sides"], v_scale=1 / 4.0)
        crown = top + axis * cb_h
    objs.append(_object(f"{name}_Trunk", bm, trunk_mats))

    # Fronds, grouped by direction around the crown.
    count = rng.randint(*p["fronds"])
    dead = rng.randint(*p["dead_fronds"])
    groups = p["groups"]
    group_bms = [_new_bm() + ([],) for _ in range(groups)]
    golden = math.pi * (3 - math.sqrt(5))
    for i in range(count + dead):
        is_dead = i >= count
        az = (i * golden + rng.uniform(-0.15, 0.15)) % (2 * math.pi)
        if is_dead:
            elev = rng.uniform(-80, -62)
            length = _rand(rng, p["frond_len"]) * 0.85
            arch, col = 10, 1
        else:
            # Spread start angles evenly from high (young) to low (old) fronds.
            frac = i / max(count - 1, 1)
            lo, hi = p["elev_deg"]
            elev = hi - (hi - lo) * frac + rng.uniform(-6, 6)
            length = _rand(rng, p["frond_len"])
            arch, col = p["arch"] * rng.uniform(0.8, 1.15), 0
        g = int(az / (2 * math.pi) * groups) % groups
        gbm, guv, gnormals = group_bms[g]
        start = crown + Vector((math.cos(az), math.sin(az), 0)) * 0.4
        _frond(gbm, guv, gnormals, crown, start, az, elev, length, p["frond_width"], p["frond_segs"],
               arch, p["fold_deg"] if not is_dead else 10, col, 2, rng)
    for g, (gbm, guv, gnormals) in enumerate(group_bms):
        obj = _object(f"{name}_Canopy{g + 1}", gbm, [mats["frond"]])
        try:
            obj.data.normals_split_custom_set(gnormals)
        except Exception as e:
            print("custom normals skipped:", e)
        objs.append(obj)

    # Coconut cluster tucked under the crown.
    if p.get("nuts") and "nut_green" in mats:
        bm = bmesh.new()
        n_nuts = rng.randint(*p["nuts"])
        for k in range(n_nuts):
            a = 2 * math.pi * k / n_nuts + rng.uniform(-0.3, 0.3)
            r = _rand(rng, p["nut_radius"])
            c = top + axis * rng.uniform(-0.3, 0.6) + Vector((math.cos(a), math.sin(a), 0)) * (radii[-1] * cb_r + r * 0.7)
            res = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=r)
            vs = res["verts"]
            bmesh.ops.scale(bm, vec=(1, 1, 1.15), verts=vs)
            bmesh.ops.translate(bm, vec=c, verts=vs)
            faces = {f for v in vs for f in v.link_faces}
            mi = 0 if rng.random() < 0.65 else 1
            for f in faces:
                f.material_index = mi
                f.smooth = True
        objs.append(_object(f"{name}_Coconuts", bm, [mats["nut_green"], mats["nut_brown"]]))
    return objs
