"""Narra (Pterocarpus indicus), the national tree of the Philippines: a broad dome
crown on a buttressed trunk, arching limbs with weeping outer branches, and
hanging sprays of glossy pointed leaflets. Builds three seeded variants that
share one bark and one leaf texture, renders review images, exports one GLB each.

Outputs (tools/blender/exports):
  tree_narra_A.glb / _B / _C   <Name>_Trunk + <Name>_Canopy1..N (one canopy per main limb)
  tree_narra_preview.png / _closeup.png
  tree_narra.blend
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import rbx  # noqa: E402
import textures  # noqa: E402
import trees  # noqa: E402
from mathutils import Vector  # noqa: E402

rbx.reset()

# Narra bark: brown with a greyish cast, flaky rather than deeply furrowed.
bark_col, bark_nrm = textures.bark(512, seed=31, dark=(60, 44, 32), light=(130, 104, 80), lichen=(124, 116, 92),
                                   furrow_cells=12, lichen_amount=0.2)
bark_mat = rbx.image_material(
    "NarraBark",
    rbx.save_image("narra_bark", bark_col),
    rbx.save_image("narra_bark_normal", bark_nrm, non_color=True),
    roughness=0.9,
)
leaves = textures.leaf_spray(
    1024, seed=9,
    greens=((44, 100, 34), (56, 114, 40), (38, 88, 30), (66, 124, 46)),
    leaves=5, pinna_pairs=0, leaflet_pairs=4, leaflet_len=0.052, leaflet_wid=0.028,
    spread_deg=120, alternate=True, leaflet_taper=-0.35, laterals=5, rachis_len=(0.55, 0.75),
)
leaf_mat = rbx.image_material("NarraLeaves", rbx.save_image("narra_leaves", leaves), alpha=True, roughness=0.7)

variants = {"A": 401, "B": 502, "C": 603}
built = {}
for key, seed in variants.items():
    trunk, canopies = trees.build("narra", seed, f"Narra{key}", bark_mat, leaf_mat)
    built[key] = [trunk] + canopies
    rbx.report(built[key], title=f"ASSET REPORT Narra{key}")

offsets = {"A": Vector((-36, 0, 0)), "B": Vector((0, 0, 0)), "C": Vector((36, 0, 0))}
for key, objs in built.items():
    for o in objs:
        o.location += offsets[key]
people = rbx.person((-28, -10, 0)) + rbx.person((7, -12, 0))
rbx.render_preview(
    os.path.join(rbx.EXPORTS, "tree_narra_preview.png"),
    cam_pos=(0, -92, 17), look_at=(0, 0, 11), size=(1800, 820), lens=38,
)
rbx.render_preview(
    os.path.join(rbx.EXPORTS, "tree_narra_closeup.png"),
    cam_pos=(10, -26, 4.5), look_at=(1, 0, 10), size=(1400, 900), lens=28,
)
for o in people:
    rbx.bpy.data.objects.remove(o, do_unlink=True)
for key, objs in built.items():
    for o in objs:
        o.location -= offsets[key]

rbx.save_blend("tree_narra")
for key, objs in built.items():
    rbx.export(f"tree_narra_{key}", objs)
