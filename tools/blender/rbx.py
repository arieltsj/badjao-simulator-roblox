"""Shared helpers for building Roblox assets in headless Blender.

Conventions (every asset script follows these):
- 1 Blender unit = 1 Roblox stud. Roblox imports GLB at 1 unit = 1 stud,
  so we model in studs directly and need no rescale after import.
- Blender is Z-up; the glTF exporter converts to Y-up for Roblox.
- The asset's base sits on Z = 0 at the origin (X = 0, Y = 0).
- Every mesh and material gets a unique, meaningful name: import repairs
  match parts to materials by name.
- Roblox rejects meshes over 20,000 triangles; report() warns before export.

Run an asset script with:
  blender --background --factory-startup --python tools/blender/assets/<name>.py
or use tools/blender/build.ps1 <name>.
"""

import math
import os
import sys

import bpy
import bmesh

HERE = os.path.dirname(os.path.abspath(__file__))
EXPORTS = os.path.join(HERE, "exports")
TRI_LIMIT = 20000


def reset():
    """Start from an empty scene (no default cube, camera or light)."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = "NONE"


def material(name, color, roughness=0.8, metallic=0.0):
    """Plain Principled material. color is sRGB 0-255 (converted to linear)."""
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*[srgb_to_linear(c / 255) for c in color], 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    return mat


def srgb_to_linear(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def save_image(name, rgba, non_color=False):
    """Save a float RGBA numpy array (h, w, 4), values 0-1 and row 0 = bottom, as
    exports/textures/<name>.png and return the Blender image (embedded on GLB export)."""
    h, w, _ = rgba.shape
    folder = os.path.join(EXPORTS, "textures")
    os.makedirs(folder, exist_ok=True)
    path = os.path.join(folder, name + ".png")
    img = bpy.data.images.new(name, w, h, alpha=True)
    img.pixels.foreach_set(rgba.astype("float32").ravel())
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    if non_color:
        img.colorspace_settings.name = "Non-Color"
    return img


def image_material(name, color_img, normal_img=None, alpha=False, roughness=0.9):
    """Principled material driven by a colour texture (and optional normal map).
    alpha=True wires the texture's alpha for cutout leaves."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = roughness
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = color_img
    links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    if alpha:
        links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
        try:
            mat.surface_render_method = "DITHERED"
        except AttributeError:
            mat.blend_method = "CLIP"
    if normal_img is not None:
        ntex = nodes.new("ShaderNodeTexImage")
        ntex.image = normal_img
        nmap = nodes.new("ShaderNodeNormalMap")
        links.new(ntex.outputs["Color"], nmap.inputs["Color"])
        links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def render_preview(path, cam_pos, look_at, size=(1600, 900), lens=35):
    """Render the scene to a PNG with a sun, sky colour and grass ground, for review."""
    from mathutils import Vector

    scene = bpy.context.scene
    world = bpy.data.worlds.new("Sky")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.55, 0.72, 0.95, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 1.0
    scene.world = world

    sun_data = bpy.data.lights.new("Sun", "SUN")
    sun_data.energy = 4.0
    sun_data.angle = 0.05
    sun = bpy.data.objects.new("Sun", sun_data)
    sun.rotation_euler = (math.radians(50), 0, math.radians(35))
    scene.collection.objects.link(sun)

    bpy.ops.mesh.primitive_plane_add(size=600, location=(0, 0, -0.01))
    ground = bpy.context.active_object
    ground.name = "_PreviewGround"
    ground.data.materials.append(material("_PreviewGrass", (95, 140, 70), roughness=1))

    cam_data = bpy.data.cameras.new("Cam")
    cam_data.lens = lens
    cam_data.clip_end = 2000
    cam = bpy.data.objects.new("Cam", cam_data)
    cam.location = cam_pos
    direction = Vector(look_at) - Vector(cam_pos)
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(cam)
    scene.camera = cam

    scene.render.resolution_x, scene.render.resolution_y = size
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = path
    try:
        scene.render.engine = "BLENDER_EEVEE_NEXT"
    except TypeError:
        scene.render.engine = "BLENDER_EEVEE"
    try:
        # "Standard" shows colours like Roblox does (AgX washes them out).
        scene.view_settings.view_transform = "Standard"
    except TypeError:
        pass
    bpy.ops.render.render(write_still=True)
    # Remove preview-only objects so they are never exported.
    for o in (ground, sun, cam):
        bpy.data.objects.remove(o, do_unlink=True)
    print(f"RENDERED {path}")


def person(location=(0, 0, 0)):
    """A 5.5-stud grey stand-in figure for scale in previews (named _Preview*, not exported)."""
    x, y, z = location
    bpy.ops.mesh.primitive_cylinder_add(radius=0.9, depth=4, location=(x, y, z + 2))
    body = bpy.context.active_object
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.75, location=(x, y, z + 4.75))
    head = bpy.context.active_object
    grey = material("_PreviewPerson", (200, 200, 205))
    for o, n in ((body, "_PreviewBody"), (head, "_PreviewHead")):
        o.name = n
        o.data.materials.append(grey)
    return [body, head]


def triangles(obj):
    """Triangle count of an object after modifiers."""
    deps = bpy.context.evaluated_depsgraph_get()
    mesh = obj.evaluated_get(deps).to_mesh()
    n = sum(len(p.vertices) - 2 for p in mesh.polygons)
    obj.evaluated_get(deps).to_mesh_clear()
    return n


def bounds(objs):
    """World-space min/max corners over the evaluated vertices of objs."""
    deps = bpy.context.evaluated_depsgraph_get()
    lo = [math.inf] * 3
    hi = [-math.inf] * 3
    for obj in objs:
        ev = obj.evaluated_get(deps)
        mesh = ev.to_mesh()
        for v in mesh.vertices:
            w = ev.matrix_world @ v.co
            for i in range(3):
                lo[i] = min(lo[i], w[i])
                hi[i] = max(hi[i], w[i])
        ev.to_mesh_clear()
    return lo, hi


def meshes():
    """Exportable meshes: everything except preview-only helpers named _Preview*."""
    return [o for o in bpy.context.scene.objects if o.type == "MESH" and not o.name.startswith("_Preview")]


def report(objs=None, title="ASSET REPORT"):
    """Print per-mesh triangle counts and overall size; fail on the tri limit."""
    objs = objs or meshes()
    ok = True
    print(title)
    for o in objs:
        t = triangles(o)
        mats = ", ".join(s.material.name for s in o.material_slots if s.material)
        flag = ""
        if t > TRI_LIMIT:
            flag = "  <-- OVER the 20,000 triangle limit"
            ok = False
        print(f"  mesh {o.name}: {t} tris  [{mats}]{flag}")
    lo, hi = bounds(objs)
    size = [hi[i] - lo[i] for i in range(3)]
    # Blender X, Y, Z -> Roblox X, Z, Y (height is Blender Z).
    print(f"  size (studs): width {size[0]:.2f}, depth {size[1]:.2f}, height {size[2]:.2f}")
    print(f"  total tris: {sum(triangles(o) for o in objs)}")
    if not ok:
        sys.exit(1)


def export(name, objs=None):
    """Export objs (default: every exportable mesh) to exports/<name>.glb (textures embedded)."""
    os.makedirs(EXPORTS, exist_ok=True)
    path = os.path.join(EXPORTS, name + ".glb")
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs or meshes():
        o.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_cameras=False,
        export_lights=False,
        export_image_format="AUTO",
    )
    print(f"EXPORTED {path}")
    return path


def save_blend(name):
    """Also save a .blend next to the GLB so the asset can be opened and tweaked by hand."""
    os.makedirs(EXPORTS, exist_ok=True)
    path = os.path.join(EXPORTS, name + ".blend")
    bpy.ops.wm.save_as_mainfile(filepath=path)
    print(f"SAVED {path}")


def finish(name):
    report()
    save_blend(name)
    export(name)


__all__ = ["bmesh", "bpy", "reset", "material", "triangles", "bounds", "meshes", "report", "export", "save_blend", "finish"]
