"""Mesh-building helpers shared by the built-prop kits (stall_kit, fiesta_kit).

Builder accumulates bmesh geometry for one exported mesh, with even-density planar UVs
("world"), plank UVs along a board, or UVs inside one swatch of surfaces.palette ("swatch").
"""

import math

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

import surfaces

S = {name: i for i, name in enumerate([
    "steel", "darksteel", "black", "charcoal", "wood", "lightwood", "red", "blue",
    "yellow", "white", "green", "meat", "sauce", "soy", "rice", "orange",
    "banana", "glass", "tangerine", "lpg", "alu", "golden", "darkwood", "dough",
    "lightblue", "pink", "lime", "purple", "palegold", "cardboard", "rubber", "tomato",
    "navy", "cream", "chrome", "cork", "fabric", "bluefabric", "porcelain", "leaf",
    "darkleaf", "terracotta", "vinyl", "gold", "paper", "screen", "concrete", "granite",
])}




class Builder:
    """Accumulates geometry for one exported mesh."""

    def __init__(self, name, mat):
        self.name, self.mat = name, mat
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")

    def _new_faces(self, verts):
        return {f for v in verts for f in v.link_faces}

    def _world_uv(self, faces, su, sv=None, origin=(0, 0, 0)):
        """Planar UVs by dominant normal axis, in studs / scale (even texel density)."""
        sv = sv or su
        for f in faces:
            n = f.normal
            ax = max(range(3), key=lambda i: abs(n[i]))
            for loop in f.loops:
                p = loop.vert.co - Vector(origin)
                if ax == 2:
                    u, v = p.x, p.y
                elif ax == 1:
                    u, v = p.x, p.z
                else:
                    u, v = p.y, p.z
                loop[self.uv].uv = (u / su, v / sv)

    def _swatch_uv(self, faces, key):
        (cu, cv), half = surfaces.swatch_uv(S[key])
        for f in faces:
            for loop in f.loops:
                p = loop.vert.co
                loop[self.uv].uv = (cu + half * math.sin(p.x * 3.1 + p.z), cv + half * math.sin(p.y * 2.7 + p.z * 1.3))

    def box(self, center, size, rot=(0, 0, 0), uv=("world", 2.0), along=None):
        """Box at center with size (x, y, z), rotated by Euler rot (radians).
        uv = ("world", scale) or ("swatch", key). along="x"/"y"/"z" turns world UVs so the
        texture's U runs along that axis (for planks)."""
        from mathutils import Euler
        m = Matrix.Translation(center) @ Euler(rot).to_matrix().to_4x4() @ Matrix.Diagonal((*size, 1))
        verts = bmesh.ops.create_cube(self.bm, size=1.0, matrix=m)["verts"]
        faces = self._new_faces(verts)
        self.bm.normal_update()
        if uv[0] == "swatch":
            self._swatch_uv(faces, uv[1])
        elif along:
            self._plank_uv(faces, uv[1], along, m)
        else:
            self._world_uv(faces, uv[1])
        return faces

    def _plank_uv(self, faces, scale, along, m):
        """UVs in the box's own frame with U along its long axis (grain follows the board)."""
        inv = m.inverted()
        axis = {"x": 0, "y": 1, "z": 2}[along]
        for f in faces:
            for loop in f.loops:
                local = inv @ loop.vert.co
                world_len = (m.to_3x3() @ Vector([1 if i == axis else 0 for i in range(3)])).length
                u = local[axis] * world_len
                others = [i for i in range(3) if i != axis]
                v = sum(local[i] * (m.to_3x3() @ Vector([1 if j == i else 0 for j in range(3)])).length for i in others)
                loop[self.uv].uv = (u / scale, v / scale + 0.37 * axis)

    def cyl(self, center, radius, depth, segs=12, key="steel", axis="z", cap=True):
        rot = {"z": (0, 0, 0), "x": (0, math.pi / 2, 0), "y": (math.pi / 2, 0, 0)}[axis]
        from mathutils import Euler
        m = Matrix.Translation(center) @ Euler(rot).to_matrix().to_4x4()
        verts = bmesh.ops.create_cone(self.bm, cap_ends=cap, segments=segs, radius1=radius, radius2=radius,
                                      depth=depth, matrix=m)["verts"]
        faces = self._new_faces(verts)
        self.bm.normal_update()
        self._swatch_uv(faces, key)
        return faces

    def cone(self, center, r1, r2, depth, segs=12, key="steel"):
        m = Matrix.Translation(center)
        verts = bmesh.ops.create_cone(self.bm, cap_ends=True, segments=segs, radius1=r1, radius2=r2,
                                      depth=depth, matrix=m)["verts"]
        faces = self._new_faces(verts)
        self.bm.normal_update()
        self._swatch_uv(faces, key)
        return faces

    def blob(self, center, radius, key, squash=0.8, subdiv=1):
        m = Matrix.Translation(center) @ Matrix.Diagonal((radius, radius, radius * squash, 1))
        verts = bmesh.ops.create_icosphere(self.bm, subdivisions=subdiv, radius=1.0, matrix=m)["verts"]
        faces = self._new_faces(verts)
        self.bm.normal_update()
        self._swatch_uv(faces, key)
        return faces

    def bowl(self, center, radius, depth, segs=14, key="darksteel"):
        """Open half-sphere (a wok), rim at center.z."""
        rings = 4
        faces = set()
        # Outer and inner shells (separate vertices, so both sides render), each a fan at the bottom.
        for shell, k in ((0, 1.0), (1, 0.96)):
            bottom = self.bm.verts.new((center[0], center[1], center[2] - depth * k))
            grid = []
            for r in range(1, rings + 1):
                a = (math.pi / 2) * r / rings
                ring = []
                for s in range(segs):
                    t = 2 * math.pi * s / segs
                    rr = radius * k * math.sin(a)
                    ring.append(self.bm.verts.new((center[0] + rr * math.cos(t), center[1] + rr * math.sin(t),
                                                   center[2] - depth * k * math.cos(a))))
                grid.append(ring)
            def face(vs):
                faces.add(self.bm.faces.new(vs if shell == 0 else tuple(reversed(vs))))
            for s in range(segs):
                face((bottom, grid[0][(s + 1) % segs], grid[0][s]))
            for r in range(rings - 1):
                for s in range(segs):
                    face((grid[r][s], grid[r][(s + 1) % segs], grid[r + 1][(s + 1) % segs], grid[r + 1][s]))
        self.bm.normal_update()
        self._swatch_uv(faces, key)
        return faces

    def ring(self, center, r_out, r_in, width, segs=16, key="rubber", axis="x"):
        """A tyre: annulus of thickness `width` around `axis`, closed (outer, inner, both sides)."""
        faces = set()
        rot = {"x": Euler((0, math.pi / 2, 0)), "y": Euler((math.pi / 2, 0, 0)), "z": Euler((0, 0, 0))}[axis].to_matrix()
        c = Vector(center)
        def pt(r, t, h):
            return c + rot @ Vector((r * math.cos(t), r * math.sin(t), h))
        grid = []
        for s in range(segs):
            t = 2 * math.pi * s / segs
            grid.append([self.bm.verts.new(pt(r_out, t, -width / 2)), self.bm.verts.new(pt(r_out, t, width / 2)),
                         self.bm.verts.new(pt(r_in, t, width / 2)), self.bm.verts.new(pt(r_in, t, -width / 2))])
        for s in range(segs):
            a, b = grid[s], grid[(s + 1) % segs]
            for k in range(4):
                k2 = (k + 1) % 4
                faces.add(self.bm.faces.new((a[k], b[k], b[k2], a[k2])))
        self.bm.normal_update()
        self._swatch_uv(faces, key)
        return faces

    def surface(self, fn, u_range, v_range, nu, nv, thickness=0.03, uv=None):
        """Two-sided surface z = fn(u, v) -> (x, y, z) sampled on a grid; uv(u, v) -> texture coords."""
        top, bot = [], []
        for j in range(nv + 1):
            v = v_range[0] + (v_range[1] - v_range[0]) * j / nv
            rt, rb = [], []
            for i in range(nu + 1):
                u = u_range[0] + (u_range[1] - u_range[0]) * i / nu
                x, y, z = fn(u, v)
                rt.append(self.bm.verts.new((x, y, z + thickness / 2)))
                rb.append(self.bm.verts.new((x, y, z - thickness / 2)))
            top.append(rt)
            bot.append(rb)
        faces = []
        for j in range(nv):
            for i in range(nu):
                faces.append((self.bm.faces.new((top[j][i], top[j][i + 1], top[j + 1][i + 1], top[j + 1][i])), i, j))
                faces.append((self.bm.faces.new((bot[j + 1][i], bot[j + 1][i + 1], bot[j][i + 1], bot[j][i])), i, j))
        self.bm.normal_update()
        if uv:
            index = {}
            for j in range(nv + 1):
                for i in range(nu + 1):
                    index[top[j][i]] = (i, j)
                    index[bot[j][i]] = (i, j)
            for f, _, _ in faces:
                for loop in f.loops:
                    i, j = index[loop.vert]
                    u = u_range[0] + (u_range[1] - u_range[0]) * i / nu
                    v = v_range[0] + (v_range[1] - v_range[0]) * j / nv
                    loop[self.uv].uv = uv(u, v)
        return [f for f, _, _ in faces]

    def finish(self):
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=0.0001)
        mesh = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(mesh)
        self.bm.free()
        mesh.materials.append(self.mat)
        for p in mesh.polygons:
            p.use_smooth = False
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        return obj


