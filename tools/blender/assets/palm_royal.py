"""Royal palm (Roystonea regia): the avenue palm of BGC, Makati and upscale
developments. Ruler-straight, smooth pale trunk with a slight mid-height bulge,
a glossy green crownshaft, and a neat crown of arching feathery fronds. Meant
for the Business District. Builds three seeded variants.

Outputs (tools/blender/exports):
  palm_royal_A.glb / _B / _C   <Name>_Trunk (trunk + crownshaft materials) + <Name>_Canopy1..3
  palm_royal_preview.png / _closeup.png
  palm_royal.blend
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import palms  # noqa: E402
import rbx  # noqa: E402
import textures  # noqa: E402
from mathutils import Vector  # noqa: E402

rbx.reset()

# Smooth, pale grey-tan trunk with faint rings (warm, so it sits with the brown trees).
trunk_col, trunk_nrm = textures.palm_trunk(512, seed=71, dark=(106, 88, 68), light=(162, 142, 116), rings=4, ring_strength=0.45)
mats = {
    "trunk": rbx.image_material("RoyalTrunk", rbx.save_image("royal_trunk", trunk_col),
                                rbx.save_image("royal_trunk_normal", trunk_nrm, non_color=True), roughness=0.8),
    "crownshaft": rbx.material("RoyalCrownshaft", (86, 124, 54), roughness=0.35),
    "frond": rbx.image_material(
        "RoyalFronds",
        rbx.save_image("royal_fronds", textures.frond_atlas(
            seed=72, greens=((62, 112, 38), (74, 126, 44), (54, 100, 34), (86, 134, 50)), leaflets=54, leaflet_len=0.5)),
        alpha=True, roughness=0.65),
}

variants = {"A": 1801, "B": 1902, "C": 2003}
built = {}
for key, seed in variants.items():
    built[key] = palms.build("royal", seed, f"Royal{key}", mats)
    rbx.report(built[key], title=f"ASSET REPORT Royal{key}")

offsets = {"A": Vector((-24, 0, 0)), "B": Vector((0, 0, 0)), "C": Vector((24, 0, 0))}
for key, objs in built.items():
    for o in objs:
        o.location += offsets[key]
people = rbx.person((-18, -8, 0)) + rbx.person((5, -10, 0))
rbx.render_preview(
    os.path.join(rbx.EXPORTS, "palm_royal_preview.png"),
    cam_pos=(0, -96, 14), look_at=(0, 0, 17), size=(1800, 900), lens=36,
)
rbx.render_preview(
    os.path.join(rbx.EXPORTS, "palm_royal_closeup.png"),
    cam_pos=(12, -32, 12), look_at=(0, 0, 24), size=(1400, 900), lens=32,
)
for o in people:
    rbx.bpy.data.objects.remove(o, do_unlink=True)
for key, objs in built.items():
    for o in objs:
        o.location -= offsets[key]

rbx.save_blend("palm_royal")
for key, objs in built.items():
    rbx.export(f"palm_royal_{key}", objs)
