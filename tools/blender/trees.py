"""Procedural tree generator for semi-realistic city trees.

One generator, many species: each species is a preset (dict) of branching
rules. A tree is built from a seed, so every seed gives a different but
consistent variant of the species.

Output per tree (all Z-up, base at the origin, 1 unit = 1 stud):
- "<Name>_Trunk": one bark mesh for the trunk and every branch.
- "<Name>_Canopy<N>": one leaf-card mesh per main limb. Separate meshes so
  a Roblox client script can sway each limb's leaves on its own.

Leaf cards are double-sided quads with a leaf-spray texture (alpha cutout).
Their normals are bent outward from the canopy centre, so the crown shades
like one soft volume instead of flat cards.
"""

import math
import random

import bmesh
import bpy
from mathutils import Matrix, Quaternion, Vector

UP = Vector((0, 0, 1))


# --- Species presets -------------------------------------------------------
# Per level (0 = trunk): children = (min, max) branches, pitch = degrees from
# vertical, length = studs, radius = studs at the branch base, segs = bends,
# wobble = random bend per segment (degrees), sides = tube sides.
SPECIES = {
    # Acacia / rain tree (Samanea saman): short trunk splitting low into a few
    # sinuous limbs, a wide umbrella crown, fine bipinnate leaves.
    "acacia": {
        "levels": [
            {"children": (4, 5), "pitch": 4, "length": (6.5, 8.0), "radius": 1.9, "segs": 3, "wobble": 5, "sides": 9},
            {"children": (3, 3), "pitch": (38, 52), "length": (8.0, 10.0), "radius": 1.05, "segs": 4, "wobble": 12, "sides": 7},
            {"children": (2, 3), "pitch": (58, 72), "length": (6.0, 7.5), "radius": 0.62, "segs": 3, "wobble": 14, "sides": 5},
            {"children": (2, 3), "pitch": (70, 84), "length": (4.0, 5.5), "radius": 0.36, "segs": 2, "wobble": 16, "sides": 4},
            {"children": (0, 0), "pitch": (62, 80), "length": (2.4, 3.4), "radius": 0.2, "segs": 1, "wobble": 18, "sides": 3},
        ],
        "spread_deg": 75,        # how far children fan around the parent's direction (azimuth)
        "base_flare": 1.35,      # trunk base radius multiplier (root flare)
        "trunk_taper": 0.6,      # trunk top close to the limbs' thickness, so the fork reads as one piece
        "lean_deg": (0, 6),
        "cards_per_tip": (5, 6),
        "card_size": (5.5, 7.5),
        "card_up_bias": 0.55,    # 0 = cards follow the branch, 1 = cards face the sky
        "tip_lift": 1.2,         # leaf cloud raised above the tip (studs)
        "cluster_radius": 2.6,
        "crown_flatten": 0.55,   # bends leaf normals toward up for a flat-topped umbrella crown
        "scale": 0.72,           # whole tree: about 38-40 studs wide, 24 tall
    },
    # Talisay / tropical almond (Terminalia catappa): straight trunk with flat
    # tiers of branches (pagoda shape), big glossy leaves in rosettes at the
    # twig ends, and a few red/orange leaves before they drop.
    "talisay": {
        "levels": [
            {"children": (0, 0), "pitch": 2, "length": (20.0, 23.0), "radius": 1.15, "segs": 5, "wobble": 3, "sides": 8},
            {"children": (2, 3), "pitch": 88, "length": (8.0, 10.0), "radius": 0.55, "segs": 3, "wobble": 8, "sides": 5},
            {"children": (2, 2), "pitch": (75, 88), "length": (3.0, 4.5), "radius": 0.3, "segs": 2, "wobble": 14, "sides": 3},
            {"children": (0, 0), "pitch": (55, 75), "length": (1.4, 2.2), "radius": 0.15, "segs": 1, "wobble": 15, "sides": 3},
        ],
        "tiers": {"count": (5, 6), "per_tier": (3, 4), "start": 0.42, "end": 0.97, "taper": 0.6,
                  "pitch_bottom": 92, "pitch_top": 76},
        "spread_deg": 80,
        "base_flare": 1.25,
        "lean_deg": (0, 3),
        "upturn_from": 2,
        "upturn": 0.1,
        "droop": 0.04,
        "trunk_taper": 0.2,      # thin leader top, hidden in the top tier's leaves
        "card_mode": "rosette",
        "card_tilt": 30,
        "cards_per_tip": (2, 3),
        "card_size": (3.6, 4.6),
        "leaf_levels": [1],   # rosettes also along the tier limbs, for dense flat layers
        "tip_lift": 0.4,
        "cluster_radius": 0.9,
        "crown_flatten": 0.45,
        "atlas_cols": 2,          # leaf atlas: green rosette | rosette with red/orange leaves
        "alt_leaf_chance": 0.07,
    },
    # Narra (Pterocarpus indicus), the national tree: buttressed trunk, a few
    # rising limbs that arch out into a broad dome, weeping outer branches with
    # hanging sprays of glossy pointed leaflets.
    "narra": {
        "levels": [
            {"children": (3, 4), "pitch": 3, "length": (8.5, 10.0), "radius": 1.7, "segs": 3, "wobble": 5, "sides": 9},
            {"children": (3, 3), "pitch": (18, 30), "length": (9.5, 11.5), "radius": 1.0, "segs": 4, "wobble": 9, "sides": 6},
            {"children": (2, 3), "pitch": (38, 55), "length": (6.5, 8.0), "radius": 0.55, "segs": 3, "wobble": 12, "sides": 5},
            {"children": (2, 3), "pitch": (62, 82), "length": (4.0, 5.0), "radius": 0.3, "segs": 2, "wobble": 14, "sides": 4, "droop": 0.08},
            {"children": (0, 0), "pitch": (110, 140), "length": (3.5, 5.0), "radius": 0.15, "segs": 2, "wobble": 15, "sides": 3, "droop": 0.25},
        ],
        "spread_deg": 85,
        "base_flare": 1.6,       # narra trunks flare into low buttresses
        "leader": {"pitch": (0, 10), "shrink": 0.8},  # central upright limb fills the top of the dome
        "lean_deg": (0, 5),
        "upturn_from": 99,       # no upturned twigs: everything weeps
        "cards_per_tip": (4, 5),
        "card_size": (5.5, 7.0),
        "card_hang": 0.55,
        "card_hang_share": 0.5,  # half the sprays hang, half rise to close the top of the dome
        "card_up_bias": 0.5,
        "tip_lift": 0.8,
        "leaf_levels": [2, 3],
        "cluster_radius": 2.8,
        "crown_flatten": 0.35,
        "scale": 0.8,            # about 34-38 studs wide, 24-26 tall
    },
    # Fire tree / caballero (Delonix regia): short trunk, a low and very wide
    # flat-topped umbrella, fine fern-like leaves, red-orange flowers on top.
    "firetree": {
        "levels": [
            {"children": (4, 5), "pitch": 4, "length": (5.0, 6.5), "radius": 1.6, "segs": 3, "wobble": 5, "sides": 9},
            {"children": (3, 3), "pitch": (52, 66), "length": (9.0, 11.0), "radius": 0.95, "segs": 4, "wobble": 11, "sides": 6},
            {"children": (2, 3), "pitch": (70, 82), "length": (6.0, 7.5), "radius": 0.55, "segs": 3, "wobble": 13, "sides": 5},
            {"children": (2, 3), "pitch": (74, 88), "length": (3.5, 4.5), "radius": 0.3, "segs": 2, "wobble": 15, "sides": 4},
            {"children": (0, 0), "pitch": (55, 75), "length": (2.0, 3.0), "radius": 0.15, "segs": 1, "wobble": 16, "sides": 3},
        ],
        "spread_deg": 80,
        "base_flare": 1.4,
        "lean_deg": (0, 5),
        "upturn_from": 3,
        "upturn": 0.14,
        "cards_per_tip": (5, 6),
        "card_size": (5.0, 6.5),
        "card_up_bias": 0.75,    # flat crown: cards face the sky
        "tip_lift": 1.0,
        "cluster_radius": 2.4,
        "crown_flatten": 0.65,
        "atlas_cols": 2,         # leaf atlas: fern-like leaves | leaves topped with red flowers
        "alt_leaf_chance": 0.35, # share of flowering cards (variants override this)
        "scale": 0.72,           # about 38-40 studs wide, 18-20 tall
    },
    # Banaba (Lagerstroemia speciosa): a medium street tree with a rounded crown,
    # smooth mottled bark, big oval leaves and upright purple flower cones.
    "banaba": {
        "levels": [
            {"children": (3, 4), "pitch": 4, "length": (6.5, 8.0), "radius": 1.25, "segs": 3, "wobble": 6, "sides": 8},
            {"children": (2, 3), "pitch": (18, 30), "length": (7.0, 8.5), "radius": 0.75, "segs": 3, "wobble": 12, "sides": 6},
            {"children": (2, 3), "pitch": (40, 56), "length": (4.0, 5.5), "radius": 0.42, "segs": 3, "wobble": 14, "sides": 4},
            {"children": (2, 3), "pitch": (55, 75), "length": (2.8, 3.8), "radius": 0.24, "segs": 2, "wobble": 15, "sides": 3},
            {"children": (0, 0), "pitch": (40, 65), "length": (1.6, 2.4), "radius": 0.12, "segs": 1, "wobble": 16, "sides": 3},
        ],
        "spread_deg": 80,
        "base_flare": 1.3,
        "leader": {"pitch": (0, 8), "shrink": 0.75},
        "lean_deg": (0, 5),
        "upturn_from": 3,
        "upturn": 0.12,
        "cards_per_tip": (4, 5),
        "card_size": (4.5, 6.0),
        "card_up_bias": 0.55,
        "tip_lift": 0.8,
        "cluster_radius": 2.6,
        "leaf_levels": [2, 3],   # leaves along the inner branches too, for a full rounded crown
        "crown_flatten": 0.4,
        "atlas_cols": 2,         # leaf atlas: oval leaves | leaves with purple flower cones
        "alt_leaf_chance": 0.3,  # share of flowering cards (variants override this)
        "scale": 0.9,            # about 26-30 studs wide, 25 tall
    },
}


class Branch:
    __slots__ = ("points", "radii", "level", "limb", "children")

    def __init__(self, level, limb):
        self.points = []
        self.radii = []
        self.level = level
        self.limb = limb
        self.children = []


def _rand(rng, v):
    return rng.uniform(*v) if isinstance(v, tuple) else v


def _direction(azimuth, pitch):
    """Unit vector from azimuth (around Z) and pitch (degrees from vertical)."""
    a, p = math.radians(azimuth), math.radians(pitch)
    return Vector((math.sin(p) * math.cos(a), math.sin(p) * math.sin(a), math.cos(p)))


def _grow(sp, rng, start, azimuth, pitch, radius, level, limb, out):
    cfg = sp["levels"][level]
    b = Branch(level, limb)
    out.append(b)
    length = _rand(rng, cfg["length"])
    segs = cfg["segs"]
    tip_radius = radius * (0.62 if level else sp.get("trunk_taper", 0.7))
    p = start.copy()
    d = _direction(azimuth, pitch)
    b.points.append(p.copy())
    b.radii.append(radius * (sp["base_flare"] if level == 0 else 1.0))
    for i in range(segs):
        # Random bend each segment for sinuous, natural limbs.
        w = math.radians(cfg["wobble"])
        axis = d.cross(Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1)))).normalized()
        d = (Quaternion(axis, rng.uniform(-w, w)) @ d).normalized()
        if level >= sp.get("upturn_from", 3):
            d = (d + UP * sp.get("upturn", 0.12)).normalized()  # outer twigs turn up toward the light
        droop = cfg.get("droop", sp.get("droop", 0) if level >= 1 else 0)
        if droop:
            d = (d - UP * droop).normalized()  # limbs sag; per-level "droop" gives weeping outer branches
        p = p + d * (length / segs)
        b.points.append(p.copy())
        t = (i + 1) / segs
        b.radii.append(radius + (tip_radius - radius) * t)
    if level + 1 >= len(sp["levels"]):
        return b
    nxt = sp["levels"][level + 1]
    if level == 0 and "tiers" in sp:
        _tiers(sp, rng, b, azimuth, out)
        return b
    n = rng.randint(*cfg["children"])
    tip_az = math.degrees(math.atan2(d.y, d.x))
    for k in range(n):
        if level == 0:
            az = azimuth + 360 * k / n + rng.uniform(-20, 20)  # limbs spread evenly around the trunk
            child_limb = k
        else:
            fan = sp["spread_deg"]
            az = tip_az + (-fan / 2 + fan * (k + 0.5) / n if n > 1 else 0) + rng.uniform(-15, 15)
            child_limb = limb
        # Start the child inside the parent so the joint has no visible seam. Main limbs
        # start deeper inside the trunk, which hides the trunk's end ring (the "collar").
        child_r = min(nxt["radius"], tip_radius * 0.95)
        start_pt = p - d * tip_radius * (2.2 if level == 0 else 0.9)
        c = _grow(sp, rng, start_pt, az, _rand(rng, nxt["pitch"]), child_r, level + 1, child_limb, out)
        b.children.append(c)
    if level == 0 and "leader" in sp:
        # A central limb growing nearly straight up fills the middle of the crown
        # (otherwise the outward-leaning limbs leave a hollow top centre).
        ld = sp["leader"]
        start_pt = p - d * tip_radius * 0.9
        first = len(out)
        c = _grow(sp, rng, start_pt, rng.uniform(0, 360), _rand(rng, ld["pitch"]),
                  min(nxt["radius"], tip_radius * 0.95), 1, n, out)
        for br in out[first:]:
            br.points = [start_pt + (q - start_pt) * ld["shrink"] for q in br.points]
        b.children.append(c)
    return b


def _along(b, f):
    """Point and radius at fraction f (0-1) of a branch's length."""
    lengths = [(b.points[i + 1] - b.points[i]).length for i in range(len(b.points) - 1)]
    target = sum(lengths) * f
    for i, seg in enumerate(lengths):
        if target <= seg or i == len(lengths) - 1:
            t = min(target / seg, 1.0) if seg else 0.0
            return b.points[i].lerp(b.points[i + 1], t), b.radii[i] + (b.radii[i + 1] - b.radii[i]) * t
        target -= seg
    return b.points[-1], b.radii[-1]


def _tiers(sp, rng, trunk, azimuth, out):
    """Talisay-style crown: whorls of near-horizontal limbs along a straight trunk,
    long at the bottom and short at the top (a pagoda shape). Each tier is one
    sway group (its limb id), and the trunk top carries leaves too."""
    t = sp["tiers"]
    n = rng.randint(*t["count"])
    nxt = sp["levels"][1]
    for i in range(n):
        f = t["start"] + (t["end"] - t["start"]) * i / max(n - 1, 1)
        p, r = _along(trunk, f + rng.uniform(-0.02, 0.02))
        k_count = rng.randint(*t["per_tier"])
        rot = rng.uniform(0, 360)
        shrink = 1.0 - t["taper"] * i / max(n - 1, 1)  # shorter limbs higher up
        pitch = t["pitch_bottom"] + (t["pitch_top"] - t["pitch_bottom"]) * i / max(n - 1, 1)
        for k in range(k_count):
            az = rot + 360 * k / k_count + rng.uniform(-18, 18)
            child = _grow(sp, rng, p, az, pitch + rng.uniform(-4, 4), min(nxt["radius"], r * 0.75), 1, i, out)
            # Scale this limb's whole sub-tree toward the trunk for the pagoda taper.
            for br in out[out.index(child):]:
                br.points = [p + (q - p) * shrink for q in br.points]
            trunk.children.append(child)
    trunk.limb = n - 1  # the leader's own leaves sway with the top tier


def skeleton(species, seed, sp=None):
    sp = sp or SPECIES[species]
    rng = random.Random(seed)
    out = []
    lean = _rand(rng, sp["lean_deg"])
    _grow(sp, rng, Vector((0, 0, -0.4)), rng.uniform(0, 360), lean, sp["levels"][0]["radius"], 0, -1, out)
    return out, rng


def _tube(bm, uv_layer, points, radii, sides, tex_size=6.0):
    """Append a tapered tube along points to bm, with tiling bark UVs."""
    # Parallel-transport frames keep the tube from twisting.
    tangents = []
    for i in range(len(points)):
        a = points[max(i - 1, 0)]
        b = points[min(i + 1, len(points) - 1)]
        tangents.append((b - a).normalized())
    normal = tangents[0].cross(UP if abs(tangents[0].dot(UP)) < 0.95 else Vector((1, 0, 0))).normalized()
    rings = []
    v_coord = 0.0
    vs = []
    u_repeat = max(1, round(2 * math.pi * radii[0] / tex_size))
    for i, (p, r) in enumerate(zip(points, radii)):
        if i > 0:
            rot = tangents[i - 1].rotation_difference(tangents[i])
            normal = (rot @ normal).normalized()
            v_coord += (points[i] - points[i - 1]).length / tex_size
        binormal = tangents[i].cross(normal)
        ring = []
        for s in range(sides):
            a = 2 * math.pi * s / sides
            ring.append(bm.verts.new(p + (normal * math.cos(a) + binormal * math.sin(a)) * r))
        rings.append(ring)
        vs.append(v_coord)
    for i in range(len(rings) - 1):
        for s in range(sides):
            s2 = (s + 1) % sides
            f = bm.faces.new((rings[i][s], rings[i][s2], rings[i + 1][s2], rings[i + 1][s]))
            us = (s / sides * u_repeat, (s + 1) / sides * u_repeat)
            for loop, (u, v) in zip(f.loops, ((us[0], vs[i]), (us[1], vs[i]), (us[1], vs[i + 1]), (us[0], vs[i + 1]))):
                loop[uv_layer].uv = (u, v)
    # Cap the tip so the mesh is closed.
    tip = bm.verts.new(points[-1] + tangents[-1] * radii[-1] * 0.5)
    for s in range(sides):
        f = bm.faces.new((rings[-1][s], rings[-1][(s + 1) % sides], tip))
        for loop in f.loops:
            loop[uv_layer].uv = (0.5, v_coord)


def _mesh_object(name, bm, mat):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    me.materials.append(mat)
    return obj


def build(species, seed, name, bark_mat, leaf_mat, overrides=None):
    """Build one tree. Returns (trunk object, [canopy objects]).
    overrides: preset keys to change for this variant only (e.g. how much it flowers)."""
    sp = dict(SPECIES[species], **(overrides or {}))
    branches, rng = skeleton(species, seed, sp)

    # Bark: all branches in one mesh.
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    for b in branches:
        _tube(bm, uv, b.points, b.radii, sp["levels"][b.level]["sides"])
    for f in bm.faces:
        f.smooth = True
    trunk = _mesh_object(f"{name}_Trunk", bm, bark_mat)

    # Leaves: cards around every terminal tip and along the outer twigs, one mesh per limb.
    tips = [b for b in branches if not b.children]
    if "tiers" in sp:
        tips.append(branches[0])  # the straight leader carries a tuft of leaves on top
    cols = sp.get("atlas_cols", 1)
    crown = Vector((0, 0, 0))
    for b in tips:
        crown += b.points[-1]
    crown /= max(len(tips), 1)
    limbs = sorted({b.limb for b in tips})
    canopies = []
    for limb in limbs:
        bm = bmesh.new()
        uv = bm.loops.layers.uv.new("UVMap")
        normals = []  # one custom normal per loop, in face order
        jobs = []  # (branch, anchor, card count)
        for b in (t for t in tips if t.limb == limb):
            jobs.append((b, b.points[-1], rng.randint(*sp["cards_per_tip"])))
            if b.level > 0:
                jobs.append((b, b.points[len(b.points) // 2], 2))
        for b in branches:
            if b.limb == limb and b.children and b.level in sp.get("leaf_levels", ()):
                for q in b.points[1:]:
                    jobs.append((b, q, 1))
        for b, anchor, n_cards in jobs:
            tip_dir = (b.points[-1] - b.points[-2]).normalized()
            for _ in range(n_cards):
                size = rng.uniform(*sp["card_size"])
                jitter = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-0.4, 1))) * sp["cluster_radius"]
                base = anchor + jitter + UP * sp["tip_lift"] * rng.uniform(0.3, 1.0)
                if sp.get("card_mode") == "rosette":
                    # Card centred on the twig end, lying nearly flat (leaves radiate from the centre).
                    tilt = math.radians(rng.uniform(0, sp.get("card_tilt", 30)))
                    tilt_axis = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), 0)).normalized()
                    nrm_c = (Quaternion(tilt_axis, tilt) @ UP).normalized()
                    u_axis = nrm_c.cross(Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1)))).normalized()
                    v_axis = nrm_c.cross(u_axis).normalized()
                    h = size / 2
                    corners = [base - u_axis * h - v_axis * h, base + u_axis * h - v_axis * h,
                               base + u_axis * h + v_axis * h, base - u_axis * h + v_axis * h]
                else:
                    # Card "up" (texture V) points away from the twig, tilted toward the sky.
                    out_dir = (tip_dir + Vector((rng.uniform(-0.8, 0.8), rng.uniform(-0.8, 0.8), rng.uniform(-0.2, 0.6)))).normalized()
                    if sp.get("card_hang") and rng.random() < sp.get("card_hang_share", 1.0):
                        # Hanging sprays (narra): the card's base stays on the twig, leaves droop below it.
                        v_axis = (out_dir.lerp(-UP, sp["card_hang"] * rng.uniform(0.5, 1.2))).normalized()
                    else:
                        v_axis = (out_dir.lerp(UP, sp["card_up_bias"] * rng.uniform(0.3, 1.0))).normalized()
                    u_axis = v_axis.cross(Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1)))).normalized()
                    corners = [
                        base - u_axis * size / 2,
                        base + u_axis * size / 2,
                        base + u_axis * size / 2 + v_axis * size,
                        base - u_axis * size / 2 + v_axis * size,
                    ]
                # Atlas column: column 0 is the normal foliage, later columns are rarer
                # variants (e.g. talisay's red autumn leaves).
                col = 1 if cols > 1 and rng.random() < sp.get("alt_leaf_chance", 0) else 0
                u0, u1 = col / cols, (col + 1) / cols
                uvs = [(u0, 0), (u1, 0), (u1, 1), (u0, 1)]
                for order in ((0, 1, 2, 3), (3, 2, 1, 0)):  # front and back face (own verts each)
                    verts = [bm.verts.new(c) for c in corners]
                    f = bm.faces.new([verts[i] for i in order])
                    for loop, i in zip(f.loops, order):
                        loop[uv].uv = uvs[i]
                        # Volume normals: away from the crown centre, flattened toward up.
                        nrm = (corners[i] - crown)
                        nrm.z = max(nrm.z, 0) + 2.0
                        nrm = nrm.normalized().lerp(UP, sp["crown_flatten"]).normalized()
                        normals.append(nrm)
        obj = _mesh_object(f"{name}_Canopy{limb + 1}", bm, leaf_mat)
        try:
            obj.data.normals_split_custom_set(normals)
        except Exception as e:  # older/newer API differences: keep default normals
            print("custom normals skipped:", e)
        canopies.append(obj)
    # Uniform species scale, baked into the mesh data (custom normals are unaffected).
    s = sp.get("scale", 1.0)
    if s != 1.0:
        for o in [trunk] + canopies:
            o.data.transform(Matrix.Scale(s, 4))
    return trunk, canopies
