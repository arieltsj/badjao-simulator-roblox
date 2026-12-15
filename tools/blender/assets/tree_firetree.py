"""Fire tree / caballero (Delonix regia): the flame-red tree of Philippine streets
and campuses in April-June. A low, very wide, flat-topped umbrella with fine
fern-like leaves and red-orange flowers on top. Builds three seeded variants with
different amounts of bloom, sharing one bark and one leaf atlas.

Outputs (tools/blender/exports):
  tree_firetree_A.glb / _B / _C   <Name>_Trunk + <Name>_Canopy1..N (one canopy per main limb)
  tree_firetree_preview.png / _closeup.png
  tree_firetree.blend
"""

import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import rbx  # noqa: E402
import textures  # noqa: E402
import trees  # noqa: E402
from mathutils import Vector  # noqa: E402

rbx.reset()

# Fire tree bark is fairly smooth: medium brown, shallow fissures.
bark_col, bark_nrm = textures.bark(512, seed=43, dark=(70, 50, 36), light=(140, 112, 86), lichen=(130, 120, 96),
                                   furrow_cells=10, lichen_amount=0.15)
bark_mat = rbx.image_material(
    "FiretreeBark",
    rbx.save_image("firetree_bark", bark_col),
    rbx.save_image("firetree_bark_normal", bark_nrm, non_color=True),
    roughness=0.85,
)

# Leaf atlas, two 512px tiles: fern-like leaves | the same with flower clusters on top.
greens = ((80, 134, 46), (96, 148, 54), (68, 120, 40), (108, 156, 60))
fern = dict(greens=greens, leaves=4, pinna_pairs=6, leaflet_pairs=9, leaflet_len=0.016, leaflet_wid=0.007, spread_deg=120)
plain = textures.leaf_spray(512, seed=13, **fern)
flowering = textures.flower_clusters(textures.leaf_spray(512, seed=14, **fern), seed=15)
atlas = np.concatenate([plain, flowering], axis=1)
leaf_mat = rbx.image_material("FiretreeLeaves", rbx.save_image("firetree_leaves", atlas), alpha=True, roughness=0.8)

# Each variant blooms differently: full flower, half, mostly green.
variants = {"A": (701, 0.6), "B": (802, 0.35), "C": (903, 0.1)}
built = {}
for key, (seed, bloom) in variants.items():
    trunk, canopies = trees.build("firetree", seed, f"Firetree{key}", bark_mat, leaf_mat, {"alt_leaf_chance": bloom})
    built[key] = [trunk] + canopies
    rbx.report(built[key], title=f"ASSET REPORT Firetree{key} (bloom {bloom:.0%})")

offsets = {"A": Vector((-40, 0, 0)), "B": Vector((0, 0, 0)), "C": Vector((40, 0, 0))}
for key, objs in built.items():
    for o in objs:
        o.location += offsets[key]
people = rbx.person((-31, -10, 0)) + rbx.person((7, -12, 0))
rbx.render_preview(
    os.path.join(rbx.EXPORTS, "tree_firetree_preview.png"),
    cam_pos=(0, -98, 22), look_at=(0, 0, 9), size=(1800, 820), lens=38,
)
rbx.render_preview(
    os.path.join(rbx.EXPORTS, "tree_firetree_closeup.png"),
    cam_pos=(-30, -30, 8), look_at=(-40, 0, 11), size=(1400, 900), lens=30,
)
for o in people:
    rbx.bpy.data.objects.remove(o, do_unlink=True)
for key, objs in built.items():
    for o in objs:
        o.location -= offsets[key]

rbx.save_blend("tree_firetree")
for key, objs in built.items():
    rbx.export(f"tree_firetree_{key}", objs)
