"""Plaza fiesta tent and street-vendor push cart, semi-realistic, to replace TownPlaza's
part-built tent() and cart().

Coordinates match the Roblox builders (1 unit = 1 stud, front = Blender +Y = Roblox -Z):
  Tent  origin = front-centre at ground; footprint 10 x 9 behind it (Blender y in [-9, 0]).
  Cart  origin = cart centre at ground; body 5 x 2.6, front face at y = +1.3 (the sign sits there).

Outputs (tools/blender/exports):
  fiesta_kit.glb
    Tent_Frame, Tent_Canopy*, Tent_Cloth*, Tent_Goods
    Cart_Body*, Cart_Frame, Cart_UmbrellaA*, Cart_UmbrellaB*,
    Cart_TopLids (sorbetes), Cart_TopPot (mais), Cart_TopTaho, Cart_TopCandy (cotton candy)
    (* = tinted per tent / cart in Roblox)
  fiesta_kit_preview.png / _closeup.png
"""

import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import bpy  # noqa: E402
import rbx  # noqa: E402
import surfaces  # noqa: E402
from mathutils import Vector  # noqa: E402
from meshkit import Builder  # noqa: E402

rbx.reset()
RNG = np.random.default_rng(11)

M_PROPS = rbx.image_material("FiestaProps", rbx.save_image("fiesta_props", surfaces.palette(32, seed=12)), roughness=0.6)
M_CANVAS = rbx.image_material("FiestaCanvas", rbx.save_image("fiesta_canvas", surfaces.canvas_stripes(512, 512, seed=13)), roughness=0.95)
M_CLOTH = rbx.image_material("FiestaCloth", rbx.save_image("fiesta_cloth", surfaces.gingham(512, seed=14)), roughness=0.5)
M_CART = rbx.image_material("CartPaint", rbx.save_image("cart_paint", surfaces.painted_plywood(512, 512, seed=15, sheets=2)), roughness=0.7)


def bar(b, p0, p1, r, key="steel", segs=8):
    """A round bar between two points."""
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    q = d.to_track_quat("Z", "Y")
    from mathutils import Matrix
    m = Matrix.Translation((p0 + p1) / 2) @ q.to_matrix().to_4x4()
    import bmesh
    verts = bmesh.ops.create_cone(b.bm, cap_ends=True, segments=segs, radius1=r, radius2=r, depth=d.length, matrix=m)["verts"]
    faces = {f for v in verts for f in v.link_faces}
    b.bm.normal_update()
    b._swatch_uv(faces, key)


# =================================================================== TENT
TW, TD, TH = 10.0, 9.0, 8.0
YC = -TD / 2
PX, PY0, PY1 = TW / 2 - 0.3, -0.3, -TD + 0.3
RIDGE, SLOPE = 9.8, (9.8 - 7.95) / (YC - PY0) * -1  # z drop per stud away from the ridge


def canopy_z(x, y):
    sag = 0.14 * math.sin(math.pi * min(max((x + PX) / (2 * PX), 0), 1)) * min(1, abs(y - YC) / 1.5)
    return RIDGE - SLOPE * abs(y - YC) - sag


frame = Builder("Tent_Frame", M_PROPS)


def bar_z(y):
    return RIDGE - SLOPE * abs(y - YC) - 0.42  # under the canopy even where the cloth sags


for x in (-PX, PX):
    for y in (PY0, PY1):
        bar(frame, (x, y, 0.05), (x, y, bar_z(y)), 0.13, "white")
        frame.box((x, y, 0.04), (0.7, 0.7, 0.08), uv=("swatch", "darksteel"))
        frame.blob((x + 0.45, y, 0.2), 0.32, "cardboard", squash=0.45)  # sandbag on the foot
for y in (PY0, PY1):
    bar(frame, (-PX, y, bar_z(y)), (PX, y, bar_z(y)), 0.07, "white")
for x in (-PX, PX):
    for y in (PY0, PY1):
        bar(frame, (x, y, bar_z(y)), (x, YC, bar_z(YC)), 0.07, "white")
bar(frame, (-PX, YC, bar_z(YC)), (PX, YC, bar_z(YC)), 0.08, "white")
tent_frame = frame.finish()

canopy = Builder("Tent_Canopy", M_CANVAS)
CX0, CX1, CY0, CY1 = -TW / 2 - 0.4, TW / 2 + 0.4, -TD - 0.6, 0.6
canopy.surface(lambda u, v: (u, v, canopy_z(u, v)), (CX0, CX1), (CY0, CY1), 24, 20,
               uv=lambda u, v: ((u - CX0) / (CX1 - CX0), (v - CY0) / (CY1 - CY0)))


def scallop(s):
    return 0.55 + 0.35 * abs(math.sin(s * math.pi / 1.3))


# Valances hanging from all four edges with scalloped hems.
for y in (CY1, CY0):
    canopy.surface(lambda u, v, y=y: (u, y, canopy_z(u, y) - v * scallop(u)), (CX0, CX1), (0, 1), 40, 2, thickness=0.02,
                   uv=lambda u, v: ((u - CX0) / (CX1 - CX0), 0.02 + 0.08 * v))
for x in (CX0, CX1):
    canopy.surface(lambda u, v, x=x: (x, u, canopy_z(x, u) - v * scallop(u)), (CY0, CY1), (0, 1), 36, 2, thickness=0.02,
                   uv=lambda u, v: ((u - CY0) / (CY1 - CY0), 0.02 + 0.08 * v))
tent_canopy = canopy.finish()

# Table with a draped gingham cloth (the invisible Roblox counter underneath keeps the collision).
cloth = Builder("Tent_Cloth", M_CLOTH)
TX, TY, TWD, TDP, TTOP = 0.0, -1.6, 8.4, 2.6, 3.63
cloth.box((TX, TY, TTOP - 0.02), (TWD, TDP, 0.06), uv=("world", 2.2))


def skirt(p0, p1, outward):
    p0, p1, n = Vector(p0), Vector(p1), Vector(outward)
    length = (p1 - p0).length

    def fn(u, v):
        p = p0 + (p1 - p0) * u
        fold = 0.05 * math.sin(u * length * 3.3) * v
        off = n * (0.04 + 0.16 * v + fold)
        return (p.x + off.x, p.y + off.y, TTOP - 0.04 - v * (TTOP - 0.55))

    cloth.surface(fn, (0, 1), (0, 1), max(8, int(length * 4)), 4, thickness=0.02,
                  uv=lambda u, v: (u * length / 2.2, (TTOP - v * (TTOP - 0.55)) / 2.2))


hx, hy = TWD / 2, TDP / 2
skirt((TX - hx, TY + hy, 0), (TX + hx, TY + hy, 0), (0, 1, 0))
skirt((TX + hx, TY - hy, 0), (TX - hx, TY - hy, 0), (0, -1, 0))
skirt((TX + hx, TY + hy, 0), (TX + hx, TY - hy, 0), (1, 0, 0))
skirt((TX - hx, TY - hy, 0), (TX - hx, TY + hy, 0), (-1, 0, 0))
tent_cloth = cloth.finish()

goods = Builder("Tent_Goods", M_PROPS)
Z = TTOP + 0.02
for i, x in enumerate((-2.7, 0.0, 2.7)):
    goods.cyl((x, TY, Z + 0.07), 0.78, 0.14, segs=16, key="cardboard")  # woven bilao
    goods.cyl((x, TY, Z + 0.15), 0.68, 0.02, segs=16, key="green")  # banana leaf
    foods = (("purple", "rice", "golden"), ("golden", "dough", "purple"), ("rice", "purple", "dough"))[i]
    for k in range(7):
        a = k * 2 * math.pi / 7 + i
        r = 0.36 if k else 0.0
        key = foods[k % 3]
        if key == "golden":  # suman / turon: little logs
            goods.box((x + r * math.cos(a), TY + r * math.sin(a), Z + 0.25), (0.42, 0.16, 0.16), (0, 0, a), uv=("swatch", key))
        else:  # puto / kutsinta / ube slices
            goods.cyl((x + r * math.cos(a), TY + r * math.sin(a), Z + 0.25), 0.13, 0.18, segs=8, key=key)
for x in (-4.0, 4.0):
    goods.cyl((x, TY - 0.6, Z + 0.4), 0.26, 0.8, segs=12, key="glass")
    goods.cyl((x, TY - 0.6, Z + 0.84), 0.28, 0.08, segs=12, key="blue")
goods.cyl((3.9, TY + 0.6, Z + 0.35), 0.2, 0.7, segs=10, key="white")  # styro cups
goods.box((-3.9, TY + 0.6, Z + 0.12), (0.5, 0.36, 0.24), uv=("swatch", "red"))  # cash tin
# Behind the table: a cooler box and a red monobloc chair for the vendor.
goods.box((3.0, -6.6, 0.75), (2.0, 1.3, 1.4), uv=("swatch", "blue"))
goods.box((3.0, -6.6, 1.5), (2.06, 1.36, 0.14), uv=("swatch", "white"))
goods.box((-3.0, -6.8, 1.6), (1.4, 1.3, 0.12), uv=("swatch", "red"))  # seat
goods.box((-3.0, -7.4, 2.5), (1.4, 0.12, 1.6), (math.radians(-10), 0, 0), uv=("swatch", "red"))  # back
for dx in (-0.6, 0.6):
    for dy in (-0.55, 0.55):
        bar(goods, (-3.0 + dx * 1.15, -6.8 + dy * 1.15, 0.0), (-3.0 + dx, -6.8 + dy, 1.55), 0.07, "red", segs=6)
tent_goods = goods.finish()

# =================================================================== CART
cart_body = Builder("Cart_Body", M_CART)
faces = cart_body.box((0, 0, 2.6), (5.0, 2.6, 2.4), uv=("world", 1.0))
for f in faces:
    for loop in f.loops:
        p = loop.vert.co
        u = (p.x + 2.5) / 5.0 if abs(f.normal.y) > 0.5 else (p.y + 1.3) / 5.0
        loop[cart_body.uv].uv = (u, (p.z - 1.4) / 2.4)
cart_body_obj = cart_body.finish()

cf = Builder("Cart_Frame", M_PROPS)
cf.box((0, 0, 3.86), (5.2, 2.8, 0.12), uv=("swatch", "steel"))  # top rim
for z in (1.45, 3.7):  # moulding bands
    cf.box((0, 1.31, z), (5.04, 0.04, 0.12), uv=("swatch", "white"))
    cf.box((0, -1.31, z), (5.04, 0.04, 0.12), uv=("swatch", "white"))
for y in (-0.9, 0.9):  # chassis rails
    cf.box((0, y, 1.22), (5.2, 0.16, 0.16), uv=("swatch", "darksteel"))
for x in (-1.6, 1.6):
    bar(cf, (x, -1.6, 0.9), (x, 1.6, 0.9), 0.06, "darksteel")  # axle
    for y in (-1.45, 1.45):
        cf.ring((x, y, 0.9), 0.9, 0.72, 0.2, segs=18, key="rubber", axis="y")
        cf.cyl((x, y, 0.9), 0.18, 0.26, segs=10, key="steel", axis="y")
        for k in range(8):
            a = k * math.pi / 4
            bar(cf, (x, y, 0.9), (x + 0.72 * math.cos(a), y, 0.9 + 0.72 * math.sin(a)), 0.025, "steel", segs=4)
# Push handle at the +X end.
for y in (-0.9, 0.9):
    bar(cf, (2.5, y, 3.3), (3.6, y, 3.9), 0.06, "steel")
bar(cf, (3.6, -1.0, 3.9), (3.6, 1.0, 3.9), 0.07, "black")
# Umbrella pole (umbrella at Roblox cf*(2.2, 0, 0.9) -> Blender (2.2, -0.9)).
UX, UY = 2.2, -0.9
bar(cf, (UX, UY, 3.9), (UX, UY, 9.65), 0.08, "white")
cf.cone((UX, UY, 9.72), 0.1, 0.02, 0.2, segs=8, key="white")
cart_frame = cf.finish()

PANELS, UR, UTOP, UEDGE = 8, 3.6, 9.6, 8.45


def umbrella(name, parity):
    b = Builder(name, M_CANVAS)
    for k in range(PANELS):
        if k % 2 != parity:
            continue
        t0, t1 = 2 * math.pi * k / PANELS, 2 * math.pi * (k + 1) / PANELS

        def fn(u, v, t0=t0, t1=t1):
            t = t0 + (t1 - t0) * u
            mid = math.sin(math.pi * u)
            r = UR * v * (1 - 0.06 * mid)  # scalloped edge between ribs
            z = UTOP - (UTOP - UEDGE) * v - 0.12 * mid * v
            return (UX + r * math.cos(t), UY + r * math.sin(t), z)

        b.surface(fn, (0, 1), (0.03, 1), 6, 6, thickness=0.02, uv=lambda u, v: (0.06 + u * 0.1, v))
    return b.finish()


umb_a = umbrella("Cart_UmbrellaA", 0)
umb_b = umbrella("Cart_UmbrellaB", 1)

TOPZ = 3.92
lids = Builder("Cart_TopLids", M_PROPS)  # sorbetes: three ice-cream canisters
for x in (-1.4, 0.0, 1.4):
    lids.cyl((x, 0, TOPZ + 0.1), 0.6, 0.2, segs=16, key="steel")
    lids.cone((x, 0, TOPZ + 0.38), 0.56, 0.14, 0.36, segs=16, key="alu")
    lids.blob((x, 0, TOPZ + 0.6), 0.1, "black")
lids.cyl((2.0, 0.7, TOPZ + 0.3), 0.14, 0.6, segs=8, key="palegold")  # cone stack
lids_obj = lids.finish()

pot = Builder("Cart_TopPot", M_PROPS)  # mais: steamer pot and a pile of corn
pot.cyl((-0.9, 0, TOPZ + 0.55), 0.95, 1.1, segs=18, key="alu")
pot.cyl((-0.9, 0.15, TOPZ + 1.15), 0.98, 0.07, segs=18, key="darksteel")
for k in range(7):
    x = 0.6 + (k % 4) * 0.42
    y = -0.5 + (k // 4) * 0.55 + RNG.uniform(-0.05, 0.05)
    z = TOPZ + 0.18 + (k // 4) * 0.2
    pot.blob((x, y, z), 0.2, "banana", squash=1.0)
    pot.box((x, y, z), (0.36, 0.7, 0.3), (0, 0, 0.1 * k), uv=("swatch", "banana"))
    pot.box((x + 0.1, y - 0.42, z + 0.05), (0.28, 0.25, 0.2), uv=("swatch", "lime"))  # husk
pot.cyl((2.1, 0.8, TOPZ + 0.2), 0.08, 0.4, segs=6, key="white")  # salt
pot_obj = pot.finish()

taho = Builder("Cart_TopTaho", M_PROPS)  # taho: two aluminium buckets, ladle, cups
for x, h in ((-1.3, 1.0), (0.2, 0.8)):
    taho.cyl((x, 0, TOPZ + h / 2), 0.68, h, segs=18, key="alu")
    taho.cyl((x, 0, TOPZ + h + 0.03), 0.72, 0.06, segs=18, key="steel")
    taho.cyl((x, 0, TOPZ + h + 0.12), 0.12, 0.12, segs=8, key="black")
bar(taho, (0.9, -0.2, TOPZ + 0.1), (1.0, 0.4, TOPZ + 1.0), 0.04, "steel")
taho.cyl((1.0, -0.25, TOPZ + 0.1), 0.18, 0.18, segs=8, key="steel")
for k in range(3):
    taho.cyl((1.7, -0.6 + k * 0.5, TOPZ + 0.35), 0.2, 0.7, segs=10, key="glass")
taho_obj = taho.finish()

candy = Builder("Cart_TopCandy", M_PROPS)  # cotton candy machine and a holder of fluffs
candy.cyl((-0.7, 0, TOPZ + 0.25), 1.05, 0.5, segs=20, key="alu")
candy.cyl((-0.7, 0, TOPZ + 0.52), 0.98, 0.04, segs=20, key="glass")
candy.cyl((-0.7, 0, TOPZ + 0.4), 0.25, 0.3, segs=10, key="darksteel")
candy.blob((-0.7, 0, TOPZ + 0.6), 0.32, "pink", squash=0.6)
candy.box((1.4, 0, TOPZ + 0.3), (1.2, 0.6, 0.6), uv=("swatch", "white"))
for k in range(6):
    x = 1.0 + (k % 3) * 0.4
    y = -0.15 + (k // 3) * 0.3
    bar(candy, (x, y, TOPZ + 0.6), (x, y, TOPZ + 1.5), 0.025, "white", segs=4)
    candy.blob((x, y, TOPZ + 1.75), 0.32, "pink" if k % 2 else "lightblue", squash=1.2, subdiv=2)
candy_obj = candy.finish()

objs = [tent_frame, tent_canopy, tent_cloth, tent_goods, cart_body_obj, cart_frame, umb_a, umb_b, lids_obj, pot_obj, taho_obj, candy_obj]
rbx.report(objs, title="ASSET REPORT fiesta_kit")

# ------------------------------------------------------------------ preview (tinted like Roblox would)
tint = {
    "Tent_Canopy": (220, 60, 70), "Tent_Cloth": (240, 160, 170), "Cart_Body": (240, 110, 150),
    "Cart_UmbrellaA": (250, 210, 60), "Cart_UmbrellaB": (240, 90, 130),
}
preview_mats = []
for o in objs:
    if o.name in tint:
        m = o.data.materials[0].copy()
        bsdf = m.node_tree.nodes["Principled BSDF"]
        mix = m.node_tree.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs["Factor"].default_value = 1.0
        tex = [n for n in m.node_tree.nodes if n.type == "TEX_IMAGE"][0]
        m.node_tree.links.new(tex.outputs["Color"], mix.inputs["A"])
        mix.inputs["B"].default_value = (*[rbx.srgb_to_linear(c / 255) for c in tint[o.name]], 1)
        m.node_tree.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
        preview_mats.append((o, o.data.materials[0]))
        o.data.materials[0] = m
carts = [cart_body_obj, cart_frame, umb_a, umb_b, lids_obj, pot_obj, taho_obj, candy_obj]
for o in carts:
    o.location.x += 9
    o.location.y += 2
for o in (pot_obj, taho_obj, candy_obj):
    o.hide_render = True
rbx.person((0.0, -3.8, 0))
rbx.person((9.0, 5.0, 0))
rbx.render_preview(os.path.join(rbx.EXPORTS, "fiesta_kit_preview.png"), cam_pos=(14, 22, 9), look_at=(3, -2, 4.5), size=(1700, 950), lens=30)
for o in carts:
    o.location.x -= 9
    o.location.y -= 2
for o in (tent_frame, tent_canopy, tent_cloth, tent_goods, lids_obj):
    o.hide_render = True
taho_obj.location.x += 7
candy_obj.location.x += 14
for o in (pot_obj, taho_obj, candy_obj):
    o.hide_render = False
rbx.render_preview(os.path.join(rbx.EXPORTS, "fiesta_kit_closeup.png"), cam_pos=(7, 12, 7), look_at=(7, 0, 4), size=(1600, 800), lens=35)
taho_obj.location.x -= 7
candy_obj.location.x -= 14
for o in objs:
    o.hide_render = False
for o, m in preview_mats:
    o.data.materials[0] = m
for o in list(bpy.context.scene.objects):
    if o.name.startswith("_Preview"):
        bpy.data.objects.remove(o, do_unlink=True)

rbx.save_blend("fiesta_kit")
rbx.export("fiesta_kit", objs)
