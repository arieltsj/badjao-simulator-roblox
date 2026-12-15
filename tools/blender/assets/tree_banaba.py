"""Banaba (Lagerstroemia speciosa): a medium Philippine street and park tree with a
rounded crown, smooth bark peeling in brown and tan patches, big oval leaves and
upright cones of purple flowers. Narrower than the shade trees, so it suits
sidewalks. Builds three seeded variants with different amounts of bloom.

Outputs (tools/blender/exports):
  tree_banaba_A.glb / _B / _C   <Name>_Trunk + <Name>_Canopy1..N (one canopy per main limb)
  tree_banaba_preview.png / _closeup.png
  tree_banaba.blend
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

# Smooth brown bark with large tan patches where the outer bark has peeled.
bark_col, bark_nrm = textures.bark(512, seed=53, dark=(84, 60, 42), light=(132, 100, 74), lichen=(182, 150, 112),
                                   furrow_cells=6, lichen_amount=0.55)
bark_mat = rbx.image_material(
    "BanabaBark",
    rbx.save_image("banaba_bark", bark_col),
    rbx.save_image("banaba_bark_normal", bark_nrm, non_color=True),
    roughness=0.8,
)

# Leaf atlas, two 512px tiles: big opposite oval leaves | the same with purple flower cones.
greens = ((50, 104, 38), (62, 118, 44), (42, 92, 32), (74, 128, 50))
oval = dict(greens=greens, leaves=4, pinna_pairs=0, leaflet_pairs=3, leaflet_len=0.085, leaflet_wid=0.04,
            spread_deg=130, leaflet_taper=-0.1, laterals=7, rachis_len=(0.5, 0.7))
plain = textures.leaf_spray(512, seed=21, **oval)
flowering = textures.panicles(textures.leaf_spray(512, seed=22, **oval), seed=23)
atlas = np.concatenate([plain, flowering], axis=1)
leaf_mat = rbx.image_material("BanabaLeaves", rbx.save_image("banaba_leaves", atlas), alpha=True, roughness=0.7)

# Each variant blooms differently.
variants = {"A": (1101, 0.45), "B": (1202, 0.3), "C": (1303, 0.12)}
built = {}
for key, (seed, bloom) in variants.items():
    trunk, canopies = trees.build("banaba", seed, f"Banaba{key}", bark_mat, leaf_mat, {"alt_leaf_chance": bloom})
    built[key] = [trunk] + canopies
    rbx.report(built[key], title=f"ASSET REPORT Banaba{key} (bloom {bloom:.0%})")

offsets = {"A": Vector((-30, 0, 0)), "B": Vector((0, 0, 0)), "C": Vector((30, 0, 0))}
for key, objs in built.items():
    for o in objs:
        o.location += offsets[key]
people = rbx.person((-22, -9, 0)) + rbx.person((6, -11, 0))
rbx.render_preview(
    os.path.join(rbx.EXPORTS, "tree_banaba_preview.png"),
    cam_pos=(0, -80, 16), look_at=(0, 0, 11), size=(1800, 820), lens=38,
)
rbx.render_preview(
    os.path.join(rbx.EXPORTS, "tree_banaba_closeup.png"),
    cam_pos=(-18, -34, 9), look_at=(-30, 0, 14), size=(1400, 900), lens=30,
)
for o in people:
    rbx.bpy.data.objects.remove(o, do_unlink=True)
for key, objs in built.items():
    for o in objs:
        o.location -= offsets[key]

rbx.save_blend("tree_banaba")
for key, objs in built.items():
    rbx.export(f"tree_banaba_{key}", objs)
