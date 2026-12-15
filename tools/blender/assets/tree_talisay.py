"""Talisay / tropical almond (Terminalia catappa): the pagoda-shaped shade tree of
Filipino schoolyards, plazas and roadsides. Builds three seeded variants that
share one bark and one leaf atlas, renders review images, exports one GLB each.

Outputs (tools/blender/exports):
  tree_talisay_A.glb / _B / _C   <Name>_Trunk + <Name>_Canopy1..N (one canopy per tier)
  tree_talisay_preview.png / _closeup.png
  tree_talisay.blend
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import rbx  # noqa: E402
import textures  # noqa: E402
import trees  # noqa: E402
from mathutils import Vector  # noqa: E402

rbx.reset()

# Talisay bark: a lighter brown than the acacia, with finer fissures.
bark_col, bark_nrm = textures.bark(512, seed=19, dark=(56, 40, 28), light=(126, 98, 72), lichen=(128, 118, 94), furrow_cells=28, lichen_amount=0.25)  # medium brown, finer fissures
bark_mat = rbx.image_material(
    "TalisayBark",
    rbx.save_image("talisay_bark", bark_col),
    rbx.save_image("talisay_bark_normal", bark_nrm, non_color=True),
    roughness=0.92,
)
leaf_mat = rbx.image_material(
    "TalisayLeaves",
    rbx.save_image("talisay_leaves", textures.leaf_rosette(512, seed=5, cols=2, greens=((58, 112, 36), (72, 128, 42), (48, 98, 32), (86, 138, 48)))),
    alpha=True,
    roughness=0.72,  # glossy, but not mirror-like (too much sky reflection looks grey)
)

variants = {"A": 101, "B": 202, "C": 303}
built = {}
for key, seed in variants.items():
    trunk, canopies = trees.build("talisay", seed, f"Talisay{key}", bark_mat, leaf_mat)
    built[key] = [trunk] + canopies
    rbx.report(built[key], title=f"ASSET REPORT Talisay{key}")

offsets = {"A": Vector((-32, 0, 0)), "B": Vector((0, 0, 0)), "C": Vector((32, 0, 0))}
for key, objs in built.items():
    for o in objs:
        o.location += offsets[key]
people = rbx.person((-24, -10, 0)) + rbx.person((6, -12, 0))
rbx.render_preview(
    os.path.join(rbx.EXPORTS, "tree_talisay_preview.png"),
    cam_pos=(0, -84, 16), look_at=(0, 0, 11), size=(1800, 820), lens=38,
)
rbx.render_preview(
    os.path.join(rbx.EXPORTS, "tree_talisay_closeup.png"),
    cam_pos=(8, -22, 5), look_at=(0, 0, 11), size=(1400, 900), lens=28,
)
for o in people:
    rbx.bpy.data.objects.remove(o, do_unlink=True)
for key, objs in built.items():
    for o in objs:
        o.location -= offsets[key]

rbx.save_blend("tree_talisay")
for key, objs in built.items():
    rbx.export(f"tree_talisay_{key}", objs)
