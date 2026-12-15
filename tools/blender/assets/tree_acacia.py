"""Acacia / rain tree (Samanea saman), the big umbrella tree of Filipino plazas
and old streets. Builds three seeded variants that share one bark and one leaf
texture, renders a review image, and exports one GLB per variant.

Outputs (tools/blender/exports):
  tree_acacia_A.glb / _B / _C   one tree each: <Name>_Trunk + <Name>_Canopy1..N
  tree_acacia_preview.png       the three variants with a 5.5-stud person for scale
  tree_acacia.blend             everything, to open and tweak by hand
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import rbx  # noqa: E402
import textures  # noqa: E402
import trees  # noqa: E402
from mathutils import Vector  # noqa: E402

rbx.reset()

bark_col, bark_nrm = textures.bark(512, seed=7, dark=(38, 26, 18), light=(104, 76, 54), lichen=(112, 104, 80), lichen_amount=0.25)  # dark brown, deeply furrowed
bark_mat = rbx.image_material(
    "AcaciaBark",
    rbx.save_image("acacia_bark", bark_col),
    rbx.save_image("acacia_bark_normal", bark_nrm, non_color=True),
    roughness=0.95,
)
leaf_mat = rbx.image_material(
    "AcaciaLeaves",
    rbx.save_image("acacia_leaves", textures.leaf_spray(1024, seed=3)),
    alpha=True,
    roughness=0.75,
)

variants = {"A": 11, "B": 23, "C": 37}
built = {}
for key, seed in variants.items():
    trunk, canopies = trees.build("acacia", seed, f"Acacia{key}", bark_mat, leaf_mat)
    built[key] = [trunk] + canopies
    rbx.report(built[key], title=f"ASSET REPORT Acacia{key}")

# Preview: spread the three trees out, add a person for scale, render.
offsets = {"A": Vector((-38, 0, 0)), "B": Vector((0, 0, 0)), "C": Vector((38, 0, 0))}
for key, objs in built.items():
    for o in objs:
        o.location += offsets[key]
people = rbx.person((-30, -10, 0)) + rbx.person((7, -12, 0))
rbx.render_preview(
    os.path.join(rbx.EXPORTS, "tree_acacia_preview.png"),
    cam_pos=(0, -96, 18), look_at=(0, 0, 10), size=(1800, 820), lens=38,
)
rbx.render_preview(
    os.path.join(rbx.EXPORTS, "tree_acacia_closeup.png"),
    cam_pos=(10, -27, 4.5), look_at=(1, 0, 9), size=(1400, 900), lens=30,
)
for o in people:
    rbx.bpy.data.objects.remove(o, do_unlink=True)
for key, objs in built.items():
    for o in objs:
        o.location -= offsets[key]

rbx.save_blend("tree_acacia")
for key, objs in built.items():
    rbx.export(f"tree_acacia_{key}", objs)
