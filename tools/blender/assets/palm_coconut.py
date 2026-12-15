"""Coconut palm (Cocos nucifera): tall, leaning, gently curved trunk with ring
scars, a round crown of long drooping fronds, a few dead fronds hanging below,
and a cluster of green and brown coconuts. Builds three seeded variants that
share one trunk texture and one frond atlas.

Outputs (tools/blender/exports):
  palm_coconut_A.glb / _B / _C   <Name>_Trunk + <Name>_Canopy1..3 + <Name>_Coconuts
  palm_coconut_preview.png / _closeup.png
  palm_coconut.blend
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import palms  # noqa: E402
import rbx  # noqa: E402
import textures  # noqa: E402
from mathutils import Vector  # noqa: E402

rbx.reset()

trunk_col, trunk_nrm = textures.palm_trunk(512, seed=61, rings=6)
mats = {
    "trunk": rbx.image_material("CoconutTrunk", rbx.save_image("coconut_trunk", trunk_col),
                                rbx.save_image("coconut_trunk_normal", trunk_nrm, non_color=True), roughness=0.9),
    "frond": rbx.image_material("CoconutFronds", rbx.save_image("coconut_fronds", textures.frond_atlas(seed=62)),
                                alpha=True, roughness=0.7),
    "nut_green": rbx.material("CoconutGreen", (96, 122, 44), roughness=0.6),
    "nut_brown": rbx.material("CoconutBrown", (122, 86, 48), roughness=0.8),
}

variants = {"A": 1501, "B": 1602, "C": 1703}
built = {}
for key, seed in variants.items():
    built[key] = palms.build("coconut", seed, f"Coconut{key}", mats)
    rbx.report(built[key], title=f"ASSET REPORT Coconut{key}")

offsets = {"A": Vector((-26, 0, 0)), "B": Vector((0, 0, 0)), "C": Vector((26, 0, 0))}
for key, objs in built.items():
    for o in objs:
        o.location += offsets[key]
people = rbx.person((-20, -8, 0)) + rbx.person((5, -10, 0))
rbx.render_preview(
    os.path.join(rbx.EXPORTS, "palm_coconut_preview.png"),
    cam_pos=(0, -100, 14), look_at=(0, 0, 17), size=(1800, 900), lens=36,
)
rbx.render_preview(
    os.path.join(rbx.EXPORTS, "palm_coconut_closeup.png"),
    cam_pos=(14, -34, 12), look_at=(0, 0, 22), size=(1400, 900), lens=32,
)
for o in people:
    rbx.bpy.data.objects.remove(o, do_unlink=True)
for key, objs in built.items():
    for o in objs:
        o.location -= offsets[key]

rbx.save_blend("palm_coconut")
for key, objs in built.items():
    rbx.export(f"palm_coconut_{key}", objs)
