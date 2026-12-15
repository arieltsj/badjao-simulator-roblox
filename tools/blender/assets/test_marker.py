"""Pipeline smoke test: a small, deliberately asymmetric marker.

A 4x4x8 stud grey post with a red arrow on its +X side and a blue cap on top.
After import into Roblox: the post is 8 studs tall, the red arrow points +X,
and the blue cap is on top. Used to verify scale, up axis and orientation.
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import rbx  # noqa: E402
from rbx import bpy  # noqa: E402

rbx.reset()

bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 4))
post = bpy.context.active_object
post.name = "Post"
post.scale = (4, 4, 8)
post.data.materials.append(rbx.material("PostGrey", (150, 150, 155)))

bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=1.5, depth=3, location=(3.5, 0, 4), rotation=(0, 1.5708, 0))
arrow = bpy.context.active_object
arrow.name = "ArrowPlusX"
arrow.data.materials.append(rbx.material("ArrowRed", (220, 40, 40)))

bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 8.5))
cap = bpy.context.active_object
cap.name = "CapTop"
cap.scale = (4.5, 4.5, 1)
cap.data.materials.append(rbx.material("CapBlue", (40, 90, 220)))

rbx.finish("test_marker")
