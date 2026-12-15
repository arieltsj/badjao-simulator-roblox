"""Street food stall kit (Shops.stall's 11 x 8 footprint), semi-realistic: a hand-built
wooden frame, painted corrugated roof with rust, painted plywood back wall, a plank
counter with a stainless top, and swappable props.

Coordinates match Shops.stall: origin = the stall's ground centre, 1 unit = 1 stud.
The stall FRONT (sign, counter, customers) is Blender +Y, which the glTF exporter turns
into Roblox -Z (the stall cf's LookVector).

Outputs (tools/blender/exports):
  stall_kit.glb   meshes Stall_Frame, Stall_Roof, Stall_Wall, Stall_Counter, Stall_CounterTop,
                  Stall_Goods, Stall_BackShelf, Stall_Grill, Stall_Fryer
                  (Roof, Wall, Counter are tinted per stall in Roblox; the rest keep their colours)
  stall_kit_preview.png / _closeup.png
"""

import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import bmesh  # noqa: E402
import bpy  # noqa: E402
import rbx  # noqa: E402
import surfaces  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

rbx.reset()
RNG = np.random.default_rng(7)

W, D = 11.0, 8.0
FRONT = D / 2  # +Y
ROOF_C, ROOF_TILT = 9.9, math.radians(4.5)  # roof height at the centre; front edge is lower


def roof_z(y):
    return ROOF_C - y * math.tan(ROOF_TILT)


# ------------------------------------------------------------------ materials
wood_col, wood_nrm = surfaces.planks(512, seed=3)
M_WOOD = rbx.image_material("StallWood", rbx.save_image("stall_wood", wood_col),
                            rbx.save_image("stall_wood_normal", wood_nrm, non_color=True), roughness=0.85)
M_ROOF = rbx.image_material("StallRoof", rbx.save_image("stall_roof", surfaces.corrugated(512, 1024, seed=4)), roughness=0.55)
M_WALL = rbx.image_material("StallWall", rbx.save_image("stall_wall", surfaces.painted_plywood(1024, 1024, seed=5)), roughness=0.9)
M_COUNTER = rbx.image_material("StallCounter", rbx.save_image("stall_counter", surfaces.painted_plywood(512, 512, seed=6, sheets=4)), roughness=0.85)
M_STEEL = rbx.image_material("StallSteel", rbx.save_image("stall_steel", surfaces.brushed_steel(256, seed=8)), roughness=0.35)
M_PROPS = rbx.image_material("StallProps", rbx.save_image("stall_props", surfaces.palette(32, seed=9)), roughness=0.6)

from meshkit import S, Builder  # noqa: E402

def jitter(a=0.02):
    return float(RNG.uniform(-a, a))


# ------------------------------------------------------------------ frame (posts, beams, rafters, braces, counter trim)
frame = Builder("Stall_Frame", M_WOOD)
PX = W / 2 - 0.4
front_y, back_y = FRONT - 0.6, -FRONT + 0.65
for x in (-PX, PX):
    top = roof_z(front_y) - 0.32
    frame.box((x, front_y, top / 2), (0.45, 0.45, top), (jitter(), jitter(), 0), uv=("world", 4.0), along="z")
    topb = roof_z(back_y) - 0.32
    frame.box((x, back_y, topb / 2), (0.4, 0.4, topb), (0, 0, 0), uv=("world", 4.0), along="z")
# Headers along X (front lower than back), rafters along Y following the roof.
for y, h in ((front_y, roof_z(front_y) - 0.5), (back_y, roof_z(back_y) - 0.5)):
    frame.box((0, y, h), (W + 0.6, 0.35, 0.36), (0, 0, 0), uv=("world", 4.0), along="x")
run = front_y - back_y
mid_y = (front_y + back_y) / 2
for x in (-PX, -PX / 3, PX / 3, PX):
    frame.box((x, mid_y, roof_z(mid_y) - 0.2), (0.3, run + 1.6, 0.24), (-ROOF_TILT, 0, 0), uv=("world", 4.0), along="y")
# Knee braces at the front posts.
for s in (-1, 1):
    frame.box((s * (PX - 0.55), front_y, roof_z(front_y) - 1.15), (1.5, 0.22, 0.22), (0, s * math.radians(45), 0), uv=("world", 4.0), along="x")
# Counter corner posts and trim (counter body: x -1.2, y FRONT-1.6, 6.6 x 2.2, z 0.4..3.8).
CX, CY, CW, CD = -1.2, FRONT - 1.6, W - 4.4, 2.2
for x in (CX - CW / 2, CX + CW / 2):
    for y in (CY - CD / 2, CY + CD / 2):
        frame.box((x, y, 2.1), (0.26, 0.26, 3.4), (0, 0, 0), uv=("world", 4.0), along="z")
frame.box((CX, CY + CD / 2, 3.65), (CW + 0.2, 0.18, 0.3), uv=("world", 4.0), along="x")
frame.box((CX, CY + CD / 2, 0.55), (CW + 0.2, 0.18, 0.3), uv=("world", 4.0), along="x")
# A wooden price rail above the counter front (hooks for hanging snacks would go here).
frame.box((0, front_y, roof_z(front_y) - 1.2), (W - 1.2, 0.16, 0.16), uv=("world", 4.0), along="x")
frame_obj = frame.finish()

# ------------------------------------------------------------------ corrugated roof (two-sided, 2 overlapping sheets)
roof = Builder("Stall_Roof", M_ROOF)
RW, RD = W + 2.0, D + 2.0
period, amp = 0.62, 0.09


def sheet(x0, x1, sag):
    nx = int((x1 - x0) / period * 8)
    ny = 6
    grid_top, grid_bot = [], []
    for j in range(ny + 1):
        y = -RD / 2 + RD * j / ny
        rt, rb = [], []
        for i in range(nx + 1):
            x = x0 + (x1 - x0) * i / nx
            z = roof_z(y) + amp * math.sin(2 * math.pi * x / period) - sag * math.sin(math.pi * j / ny) * math.sin(math.pi * i / nx)
            rt.append(roof.bm.verts.new((x, y, z + 0.02)))
            rb.append(roof.bm.verts.new((x, y, z - 0.02)))
        grid_top.append(rt)
        grid_bot.append(rb)
    faces = []
    for j in range(ny):
        for i in range(nx):
            faces.append(roof.bm.faces.new((grid_top[j][i], grid_top[j][i + 1], grid_top[j + 1][i + 1], grid_top[j + 1][i])))
            faces.append(roof.bm.faces.new((grid_bot[j + 1][i], grid_bot[j + 1][i + 1], grid_bot[j][i + 1], grid_bot[j][i])))
    roof.bm.normal_update()
    for f in faces:
        for loop in f.loops:
            p = loop.vert.co
            loop[roof.uv].uv = ((p.x + RW / 2) / 6.5, (FRONT + 1 - p.y) / RD)  # V = 0 at the low front edge


sheet(-RW / 2, 0.35, 0.06)
sheet(-0.35, RW / 2, 0.08)
roof_obj = roof.finish()

# ------------------------------------------------------------------ back wall + short side panels
wall = Builder("Stall_Wall", M_WALL)
wall_y = -FRONT + 0.4
wall_top = roof_z(wall_y) - 0.1
faces = wall.box((0, wall_y, wall_top / 2), (W, 0.3, wall_top), uv=("world", 1.0))
for f in faces:
    for loop in f.loops:
        p = loop.vert.co
        loop[wall.uv].uv = ((p.x + W / 2) / W if abs(f.normal.y) > 0.5 else (p.y + FRONT) / D, p.z / wall_top)
for s in (-1, 1):
    x = s * (W / 2 - 0.15)
    side = wall.box((x, -FRONT + 2.2, 2.0), (0.25, 3.4, 4.0), uv=("world", 1.0))
    for f in side:
        for loop in f.loops:
            p = loop.vert.co
            loop[wall.uv].uv = ((p.y + FRONT) / 11.0, p.z / wall_top)
wall_obj = wall.finish()

# ------------------------------------------------------------------ counter body (tinted) and stainless top
counter = Builder("Stall_Counter", M_COUNTER)
faces = counter.box((CX, CY, 2.1), (CW, CD, 3.4), uv=("world", 1.0))
for f in faces:
    for loop in f.loops:
        p = loop.vert.co
        u = (p.x - CX + CW / 2) / CW if abs(f.normal.y) > 0.5 else (p.y - CY + CD / 2) / CW
        loop[counter.uv].uv = (u, (p.z - 0.4) / 3.4)
# A recessed front shelf lip near the bottom.
counter.box((CX, CY + CD / 2 + 0.12, 1.3), (CW - 0.4, 0.22, 0.12), uv=("world", 1.0))
counter_obj = counter.finish()

top = Builder("Stall_CounterTop", M_STEEL)
top.box((CX, CY, 3.9), (CW + 0.3, CD + 0.3, 0.2), uv=("world", 3.0))
top.box((CX, CY + CD / 2 + 0.16, 3.83), (CW + 0.3, 0.04, 0.3), uv=("world", 3.0))  # drip edge
top_obj = top.finish()

# ------------------------------------------------------------------ goods on the counter (every stall)
goods = Builder("Stall_Goods", M_PROPS)
TZ = 4.0
for i, (x, food) in enumerate(((-3.6, "meat"), (-2.3, "orange"), (-1.0, "golden"))):
    goods.cyl((x, CY + 0.15, TZ + 0.05), 0.52, 0.1, segs=14, key="alu")
    for k in range(5):
        a = k * 2 * math.pi / 5 + i
        goods.blob((x + 0.27 * math.cos(a), CY + 0.15 + 0.27 * math.sin(a), TZ + 0.17), 0.13, food)
    goods.blob((x, CY + 0.15, TZ + 0.2), 0.14, food)
# Glass jars of snacks with red lids, sauce bottles, a stack of plastic cups.
for x in (0.3, 0.95):
    goods.cyl((x, CY - 0.45, TZ + 0.4), 0.28, 0.8, segs=12, key="glass")
    goods.cyl((x, CY - 0.45, TZ + 0.84), 0.3, 0.1, segs=12, key="red")
for x, key in ((1.5, "sauce"), (1.75, "soy")):
    goods.cyl((x, CY + 0.35, TZ + 0.25), 0.11, 0.5, segs=8, key=key)
    goods.cyl((x, CY + 0.35, TZ + 0.55), 0.05, 0.12, segs=6, key="white")
goods.cyl((-4.3, CY - 0.4, TZ + 0.3), 0.18, 0.6, segs=10, key="white")
goods.box((-4.3, CY + 0.35, TZ + 0.15), (0.5, 0.35, 0.3), uv=("swatch", "pink"))  # tissue box
goods_obj = goods.finish()

# ------------------------------------------------------------------ back shelf (every stall)
shelf = Builder("Stall_BackShelf", M_PROPS)
SY = -FRONT + 1.1
for z in (0.9, 2.4):
    shelf.box((-2.4, SY, z), (4.0, 1.0, 0.12), uv=("swatch", "darkwood"))
for x in (-4.3, -0.5):
    shelf.box((x, SY, 1.5), (0.12, 1.0, 3.0), uv=("swatch", "darkwood"))
for x, r, h in ((-3.4, 0.5, 0.8), (-2.2, 0.42, 0.6)):  # big aluminium pots with lids
    shelf.cyl((x, SY, 2.46 + h / 2), r, h, segs=14, key="alu")
    shelf.cyl((x, SY, 2.46 + h + 0.03), r + 0.03, 0.06, segs=14, key="darksteel")
for k in range(6):  # stacked plates
    shelf.cyl((-1.1, SY, 0.98 + k * 0.06), 0.4, 0.05, segs=12, key="white")
shelf.box((-3.2, SY, 1.25), (1.2, 0.8, 0.6), uv=("swatch", "cardboard"))  # carton
# Blue plastic water drum and a stack of red monobloc stools by the wall.
shelf.cyl((3.6, -FRONT + 1.3, 1.7), 0.8, 2.6, segs=16, key="blue")
shelf.cyl((3.6, -FRONT + 1.3, 3.05), 0.82, 0.1, segs=16, key="blue")
for k in range(4):
    z = 0.4 + 1.5 + k * 0.18
    shelf.cyl((1.6, -FRONT + 1.4, z), 0.55, 0.08, segs=12, key="red")
for a in range(4):
    t = a * math.pi / 2 + math.pi / 4
    shelf.box((1.6 + 0.42 * math.cos(t), -FRONT + 1.4 + 0.42 * math.sin(t), 1.15), (0.1, 0.1, 1.5),
              (0.12 * math.sin(t), -0.12 * math.cos(t), 0), uv=("swatch", "red"))
shelf_obj = shelf.finish()

# ------------------------------------------------------------------ charcoal grill (ihaw): open tray on legs
grill = Builder("Stall_Grill", M_PROPS)
GX, GY = W / 2 - 2.1, CY
for dx in (-1.15, 1.15):
    for dy in (-0.85, 0.85):
        grill.box((GX + dx, GY + dy, 1.65), (0.12, 0.12, 2.5), uv=("swatch", "black"))
grill.box((GX, GY, 2.95), (2.6, 2.0, 0.08), uv=("swatch", "darksteel"))  # tray floor
for dx, dy, sx, sy in ((0, 1.0, 2.6, 0.08), (0, -1.0, 2.6, 0.08), (1.3, 0, 0.08, 2.0), (-1.3, 0, 0.08, 2.0)):
    grill.box((GX + dx, GY + dy, 3.2), (sx, sy, 0.5), uv=("swatch", "darksteel"))
for k in range(14):  # charcoal lumps (the glowing neon part in Roblox sits just above)
    grill.blob((GX + RNG.uniform(-1.0, 1.0), GY + RNG.uniform(-0.75, 0.75), 3.08), 0.16, "charcoal", squash=0.6, subdiv=0)
for k in range(11):  # grate bars
    grill.box((GX, GY - 0.9 + k * 0.18, 3.5), (2.5, 0.04, 0.04), uv=("swatch", "black"))
for k in range(6):  # skewers with meat
    x = GX - 0.95 + k * 0.38
    grill.box((x, GY, 3.56), (0.04, 2.3, 0.04), uv=("swatch", "lightwood"))
    for m in range(4):
        grill.blob((x, GY - 0.6 + m * 0.4, 3.62), 0.12, "meat" if k % 2 == 0 else "sauce", squash=0.7, subdiv=0)
# A fan for the coals and a tray of raw skewers on the side.
grill.box((GX + 1.5, GY - 0.4, 3.2), (0.04, 0.5, 0.6), (0, 0, 0.3), uv=("swatch", "yellow"))
grill_obj = grill.finish()

# ------------------------------------------------------------------ fishball fryer: steel cart, wok, LPG tank
fry = Builder("Stall_Fryer", M_PROPS)
fry.box((GX, GY, 1.85), (2.6, 2.0, 2.9), uv=("swatch", "steel"))
fry.box((GX, GY + 1.01, 1.7), (2.2, 0.03, 2.2), uv=("swatch", "darksteel"))  # door panel
fry.box((GX + 0.8, GY + 1.04, 1.9), (0.08, 0.06, 0.5), uv=("swatch", "black"))  # handle
fry.bowl((GX - 0.15, GY, 3.62), 0.85, 0.42, key="darksteel")
fry.cyl((GX - 0.15, GY, 3.47), 0.78, 0.03, segs=16, key="golden", cap=True)  # hot oil
for k in range(9):
    a = k * 2 * math.pi / 9
    r = 0.25 + 0.3 * (k % 2)
    fry.blob((GX - 0.15 + r * math.cos(a), GY + r * math.sin(a), 3.53), 0.1, "orange" if k % 3 else "soy", subdiv=1)
fry.cyl((GX + 1.0, GY - 0.55, 3.55), 0.15, 0.3, segs=10, key="glass")  # sauce jar
fry.cyl((GX + 1.0, GY + 0.45, 3.6), 0.12, 0.4, segs=8, key="red")  # skewer cup
for k in range(7):
    fry.box((GX + 1.0 + RNG.uniform(-0.06, 0.06), GY + 0.45 + RNG.uniform(-0.06, 0.06), 3.9), (0.025, 0.025, 0.7),
            (RNG.uniform(-0.15, 0.15), RNG.uniform(-0.15, 0.15), 0), uv=("swatch", "lightwood"))
# LPG tank and hose on the floor beside the cart.
fry.cyl((GX + 0.6, GY - 1.6, 1.15), 0.42, 1.5, segs=14, key="lpg")
fry.cone((GX + 0.6, GY - 1.6, 2.05), 0.42, 0.16, 0.3, segs=14, key="lpg")
fry.cyl((GX + 0.6, GY - 1.6, 2.3), 0.12, 0.2, segs=8, key="steel")
fry_obj = fry.finish()

objs = [frame_obj, roof_obj, wall_obj, counter_obj, top_obj, goods_obj, shelf_obj, grill_obj, fry_obj]
rbx.report(objs, title="ASSET REPORT stall_kit")

# Preview: an ihaw stall (grill) and a fishball stall (fryer) side by side, plus the pad.
pad = Builder("_PreviewPad", rbx.material("_PreviewConcrete", (170, 168, 160)))
pad.box((0, 0, 0.2), (W, D, 0.4), uv=("world", 4.0))
pad_obj = pad.finish()
for o in objs + [pad_obj]:
    o.location.x -= 7
copies = []
for o in [frame_obj, roof_obj, wall_obj, counter_obj, top_obj, goods_obj, shelf_obj, fry_obj, pad_obj]:
    c = o.copy()
    c.data = o.data
    c.name = "_Preview" + o.name
    c.location.x += 14
    bpy.context.scene.collection.objects.link(c)
    copies.append(c)
grill_obj.hide_render = False
fry_obj.hide_render = True  # left stall shows the grill only
rbx.person((-6.2, 0.6, 0.4))
rbx.person((5, 6.5, 0))
rbx.render_preview(os.path.join(rbx.EXPORTS, "stall_kit_preview.png"), cam_pos=(10, 26, 9), look_at=(0, 0, 4.5), size=(1700, 900), lens=32)
rbx.render_preview(os.path.join(rbx.EXPORTS, "stall_kit_closeup.png"), cam_pos=(-3, 9, 6.5), look_at=(-5, 2, 3.6), size=(1400, 900), lens=32)
fry_obj.hide_render = False
for o in copies + [pad_obj]:
    bpy.data.objects.remove(o, do_unlink=True)
for o in list(bpy.context.scene.objects):
    if o.name.startswith("_Preview"):
        bpy.data.objects.remove(o, do_unlink=True)
for o in objs:
    o.location.x = 0

rbx.save_blend("stall_kit")
rbx.export("stall_kit", objs)
