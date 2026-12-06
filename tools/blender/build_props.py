"""Builds the Operation 002 props with Blender (bpy 5.x).

Run:  <python-with-bpy> tools/blender/build_props.py <output_dir>

Writes (all Godot space, metres; see build_models.G):
  hanging_bulb.glb    ceiling rose, cloth flex, pull-switch lampholder, pear bulb, pull cord
                      (origin = ceiling attachment; hangs along -Y)
  fuse_box.glb        1950s open knife-switch master fuse on a timber board (origin = wall
                      surface, +Z out of the wall); "Lever" has its origin on the hinge
  crib.glb            painted iron hospital cot with drop sides and a thin mattress
  cane.glb            varnished crook-handled walking cane with rubber ferrule (stands on +Y)
  doll.glb            sitting porcelain-headed doll with a cloth body (faces +Z)
  blanket_figure.glb  an old fire blanket draped by cloth simulation over a human figure
                      on hands and knees (the figure itself is not exported); faces +X
  creatures.glb       "Spider" and "Roach" (face +Z); vertex colours drive leg animation:
                      R = leg index / 8 (1 = body), G = 0 at the body .. 1 at the foot

Material slot names map to res://assets/materials/<name>.tres (tools/patch_imports.py).
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy  # noqa: E402
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

from build_models import G, add_box, add_cyl, add_tube_path, finish, new_obj, reset, smooth  # noqa: E402

OUT = sys.argv[-1] if len(sys.argv) > 1 and not sys.argv[-1].endswith(".py") else "."
RNG = random.Random(2002)


def export(path, objects, colors=False):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
        o.modifiers.new("tri", "TRIANGULATE")
    kw = dict(filepath=path, export_format="GLB", use_selection=True, export_apply=True, export_yup=True,
              export_materials="EXPORT", export_image_format="NONE", export_texcoords=True, export_normals=True,
              export_tangents=True)
    if colors:
        kw["export_vertex_color"] = "ACTIVE"
    bpy.ops.export_scene.gltf(**kw)
    print("exported", path)


def lathe(bm, profile, centre=(0, 0, 0), segs=24, mat=0, cap_top=True, cap_bottom=True):
    """Surface of revolution about Godot +Y. profile: [(radius, y)] bottom -> top."""
    cx, cy, cz = centre
    rings = []
    for r, y in profile:
        ring = []
        for i in range(segs):
            a = 2 * math.pi * i / segs
            ring.append(bm.verts.new(G(cx + r * math.cos(a), cy + y, cz + r * math.sin(a))))
        rings.append(ring)
    faces = []
    for a, b in zip(rings[:-1], rings[1:]):
        for i in range(segs):
            faces.append(bm.faces.new((a[i], b[i], b[(i + 1) % segs], a[(i + 1) % segs])))
    if cap_bottom and profile[0][0] > 1e-5:
        faces.append(bm.faces.new(list(reversed(rings[0]))))
    if cap_top and profile[-1][0] > 1e-5:
        faces.append(bm.faces.new(rings[-1]))
    for f in faces:
        f.material_index = mat
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    return [v for r in rings for v in r]


def ellipsoid(bm, centre, radii, mat=0, segs=16, rot=None):
    res = bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=max(8, segs // 2), radius=1.0)
    verts = res["verts"]
    # radii in Godot axes -> Blender axes (x, -z, y)
    bmesh.ops.scale(bm, vec=Vector((radii[0], radii[2], radii[1])), verts=verts)
    if rot is not None:
        bmesh.ops.rotate(bm, verts=verts, cent=(0, 0, 0), matrix=rot)
    bmesh.ops.translate(bm, vec=G(*centre), verts=verts)
    for f in {f for v in verts for f in v.link_faces}:
        f.material_index = mat
    return verts


def vcolor(ob, fn):
    """Per-corner colours from fn(godot_pos) -> (r, g, b)."""
    me = ob.data
    if not me.color_attributes:
        me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    attr = me.color_attributes[0]
    me.color_attributes.active_color = attr
    for poly in me.polygons:
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            r, g, b = fn((co.x, co.z, -co.y))
            attr.data[li].color = (r, g, b, 1.0)


# ---------------------------------------------------------------- hanging bulb

def build_bulb():
    rose = bmesh.new()
    lathe(rose, [(0.048, -0.028), (0.05, -0.022), (0.046, -0.008), (0.032, 0.0)])
    lathe(rose, [(0.012, -0.045), (0.016, -0.028)])                      # cord grip
    flex = bmesh.new()
    # twisted twin flex: two tubes winding around each other
    pts_a, pts_b = [], []
    for i in range(41):
        y = -0.045 - (0.62 - 0.045) * i / 40
        a = i * 1.3
        pts_a.append((0.0022 * math.cos(a), y, 0.0022 * math.sin(a)))
        pts_b.append((-0.0022 * math.cos(a), y, -0.0022 * math.sin(a)))
    add_tube_path(flex, pts_a, 0.0024, segs=6)
    add_tube_path(flex, pts_b, 0.0024, segs=6)
    holder = bmesh.new()
    # bakelite pull-switch lampholder: cord grip, switch body, skirt
    lathe(holder, [(0.008, -0.62), (0.014, -0.632), (0.022, -0.64), (0.026, -0.66), (0.026, -0.69),
                   (0.03, -0.70), (0.03, -0.712), (0.021, -0.718)])
    add_box(holder, (0.024, -0.692, -0.006), (0.034, -0.676, 0.006), bevel=0.002)   # switch boss
    bulb = bmesh.new()
    prof = [(0.0001, -0.835)]
    for i in range(1, 13):
        t = i / 12
        y = -0.835 + 0.072 * t
        prof.append((0.032 * math.sin(math.pi * min(t * 0.92, 1.0) * 0.98 + 0.06), y))
    prof += [(0.024, -0.752), (0.0145, -0.735), (0.0135, -0.718)]
    lathe(bulb, prof, segs=28, cap_bottom=False)
    cap = bmesh.new()
    lathe(cap, [(0.0136, -0.735), (0.0136, -0.716)], segs=20)                # brass cap
    cord = bmesh.new()
    pts = [(0.034, -0.684, 0.0), (0.04, -0.70, 0.004)]
    for i in range(1, 16):
        pts.append((0.041 + 0.002 * math.sin(i * 0.7), -0.70 - 0.6 * i / 15, 0.004 + 0.002 * math.cos(i)))
    add_tube_path(cord, pts, 0.0012, segs=5)
    lathe(cord, [(0.004, -1.335), (0.009, -1.325), (0.0095, -1.31), (0.006, -1.29), (0.003, -1.285)],
          centre=(0.041 + 0.002 * math.sin(15 * 0.7), 0.0, 0.004 + 0.002 * math.cos(15)), segs=12)
    objs = [finish(new_obj("Rose", rose, ["bakelite"]), 1.0, 40),
            finish(new_obj("Flex", flex, ["flex_cloth"]), 1.0, 60),
            finish(new_obj("Holder", holder, ["bakelite"]), 1.0, 40),
            finish(new_obj("Bulb", bulb, ["bulb_glass"]), 1.0, 60),
            finish(new_obj("Cap", cap, ["brass"]), 1.0, 60),
            finish(new_obj("Cord", cord, ["flex_cloth"]), 1.0, 60)]
    return objs


# ---------------------------------------------------------------- master fuse

def build_fuse_box():
    board = bmesh.new()
    add_box(board, (-0.27, -0.36, 0.0), (0.27, 0.36, 0.024), bevel=0.004)
    slate = bmesh.new()
    add_box(slate, (-0.17, -0.26, 0.024), (0.17, 0.27, 0.046), bevel=0.003)
    porc = bmesh.new()
    metal = bmesh.new()
    for x in (-0.06, 0.06):
        # fixed contact clips (top) and hinge posts (bottom)
        add_box(metal, (x - 0.012, 0.13, 0.046), (x + 0.012, 0.16, 0.085), bevel=0.002)
        add_box(metal, (x - 0.012, -0.07, 0.046), (x + 0.012, -0.045, 0.075), bevel=0.002)
        # porcelain fuse carriers below
        add_box(porc, (x - 0.028, -0.23, 0.046), (x + 0.028, -0.12, 0.076), bevel=0.008)
        add_box(metal, (x - 0.004, -0.235, 0.05), (x + 0.004, -0.115, 0.058))
        # terminal studs
        for y in (0.2, -0.25):
            add_cyl(metal, (x, y, 0.052), 0.008, 0.014, axis="z", segs=10)
    # cables in conduit up to the ceiling and down out of the board
    add_tube_path(metal, [(-0.06, 0.2, 0.06), (-0.06, 0.32, 0.06), (-0.06, 0.36, 0.03), (-0.06, 1.5, 0.03)], 0.011, segs=10)
    add_tube_path(metal, [(0.06, 0.2, 0.06), (0.06, 0.32, 0.06), (0.06, 0.36, 0.03), (0.06, 1.5, 0.03)], 0.011, segs=10)
    add_tube_path(metal, [(0.0, -0.3, 0.05), (0.0, -0.36, 0.03), (0.0, -0.36, 0.03), (0.16, -0.36, 0.03), (0.16, -1.6, 0.03)], 0.009, segs=10)
    # lever: two copper blades joined by a cross bar with a bakelite handle, hinged at y=-0.058
    lever_cu = bmesh.new()
    lever_bk = bmesh.new()
    for x in (-0.06, 0.06):
        add_box(lever_cu, (x - 0.003, 0.0, -0.009), (x + 0.003, 0.205, 0.009), bevel=0.001)
    add_box(lever_cu, (-0.075, 0.17, -0.006), (0.075, 0.185, 0.006), bevel=0.002)
    add_cyl(lever_bk, (0.0, 0.178, 0.045), 0.011, 0.075, axis="z", segs=14)
    add_cyl(lever_bk, (0.0, 0.178, 0.085), 0.015, 0.012, axis="z", segs=14)
    lever = new_obj("Lever", lever_cu, ["brass", "bakelite"])
    me_bk = bpy.data.meshes.new("tmp")
    lever_bk.to_mesh(me_bk)
    lever_bk.free()
    bm2 = bmesh.new()
    bm2.from_mesh(lever.data)
    n_cu = len(bm2.faces)
    bm2.from_mesh(me_bk)
    bm2.faces.ensure_lookup_table()
    for i, f in enumerate(bm2.faces):
        f.material_index = 1 if i >= n_cu else 0
    bm2.to_mesh(lever.data)
    bm2.free()
    bpy.data.meshes.remove(me_bk)
    # the lever mesh is authored around its hinge; the node sits on the hinge line
    lever.location = G(0.0, -0.058, 0.066)
    objs = [finish(new_obj("Board", board, ["wood_varnish"]), 1.0, 30),
            finish(new_obj("Slate", slate, ["slate"]), 1.0, 30),
            finish(new_obj("Porcelain", porc, ["ceramic_aged"]), 1.0, 40),
            finish(new_obj("Fittings", metal, ["brass"]), 1.0, 50),
            finish(lever, 1.0, 40)]
    return objs


# ---------------------------------------------------------------- crib

def build_crib():
    iron = bmesh.new()
    L, W = 1.2, 0.66
    x0, x1, z0, z1 = -L / 2, L / 2, -W / 2, W / 2
    for x in (x0, x1):
        for z in (z0, z1):
            add_tube_path(iron, [(x, 0.08, z), (x, 1.06, z)], 0.014, segs=12)
            add_cyl(iron, (x, 1.075, z), 0.02, 0.03, segs=12)                 # finial
            add_cyl(iron, (x, 0.05, z), 0.03, 0.05, axis="z", segs=14)         # castor
    for y in (0.5, 1.0):
        for z in (z0, z1):
            add_tube_path(iron, [(x0, y, z), (x1, y, z)], 0.01, segs=10)
        for x in (x0, x1):
            add_tube_path(iron, [(x, y, z0), (x, y, z1)], 0.01, segs=10)
    n = 14
    for i in range(1, n):
        x = x0 + L * i / n
        for z in (z0, z1):
            add_tube_path(iron, [(x, 0.5, z), (x, 1.0, z)], 0.0055, segs=8)
    for i in range(1, 8):
        z = z0 + W * i / 8
        for x in (x0, x1):
            add_tube_path(iron, [(x, 0.5, z), (x, 1.0, z)], 0.0055, segs=8)
    # spring base under the mattress
    for i in range(9):
        z = z0 + 0.04 + (W - 0.08) * i / 8
        add_tube_path(iron, [(x0, 0.48, z), (x1, 0.48, z)], 0.004, segs=6)
    mat = bmesh.new()
    add_box(mat, (x0 + 0.03, 0.49, z0 + 0.025), (x1 - 0.03, 0.56, z1 - 0.025), bevel=0.025, segs=3)
    for v in mat.verts:
        v.co.z += 0.006 * math.sin(v.co.x * 7.0) * math.cos(v.co.y * 5.0)
    return [finish(new_obj("Crib", iron, ["iron_paint"]), 1.0, 40),
            finish(new_obj("CribMattress", mat, ["mattress_ticking"]), 1.0, 30)]


# ---------------------------------------------------------------- cane

def build_cane():
    wood = bmesh.new()
    pts = [(0.0, 0.03, 0.0)]
    for i in range(1, 9):
        pts.append((0.0, 0.03 + 0.83 * i / 8, 0.0))
    for i in range(1, 15):
        a = math.pi * i / 14 * 1.12
        pts.append((0.052 - 0.052 * math.cos(a), 0.86 + 0.052 * math.sin(a), 0.0))
    add_tube_path(wood, pts, 0.0115, segs=14)
    rub = bmesh.new()
    add_cyl(rub, (0.0, 0.016, 0.0), 0.0135, 0.032, segs=14)
    ob = finish(new_obj("Cane", wood, ["wood_varnish"]), 1.0, 60)
    return [ob, finish(new_obj("Ferrule", rub, ["bakelite"]), 1.0, 40)]


# ---------------------------------------------------------------- doll

def _rot_y(p, pivot, deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    x, z = p[0] - pivot[0], p[2] - pivot[2]
    return (pivot[0] + x * c + z * s, p[1], pivot[2] - x * s + z * c)


def _smooth01(e0, e1, x):
    t = min(max((x - e0) / (e1 - e0), 0.0), 1.0)
    return t * t * (3.0 - 2.0 * t)


def _pose_doll(bm):
    """Slumped resting pose: head rolled to one side and nodding, torso sagging back.
    Vertices are bent in Godot space; legs and shoes (low and forward) stay put."""
    neck, hip = Vector((0.0, 0.205, 0.0)), Vector((0.0, 0.035, -0.01))
    head_rot = Matrix.Rotation(math.radians(-15.0), 3, "Z") @ Matrix.Rotation(math.radians(9.0), 3, "X")
    for v in bm.verts:
        p = Vector((v.co.x, v.co.z, -v.co.y))
        if p.z > 0.1 and p.y < 0.06:
            continue
        wh = _smooth01(0.19, 0.215, p.y)
        if wh > 0.0:
            p = p.lerp(neck + head_rot @ (p - neck), wh)
        wt = _smooth01(0.03, 0.09, p.y)
        if wt > 0.0:
            slump = Matrix.Rotation(math.radians(-11.0 * wt), 3, "X") @ Matrix.Rotation(math.radians(4.0 * wt), 3, "Z")
            p = hip + slump @ (p - hip)
        v.co = G(*p)


def build_doll():
    porc = bmesh.new()
    dress = bmesh.new()
    paint = bmesh.new()
    hair = bmesh.new()
    ellipsoid(dress, (0, 0.125, 0.0), (0.05, 0.07, 0.038), segs=18)                       # cloth torso
    lathe(dress, [(0.092, 0.012), (0.088, 0.04), (0.07, 0.08), (0.052, 0.12), (0.046, 0.15)], segs=22,
          cap_top=False)                                                                    # skirt
    ellipsoid(porc, (0, 0.257, 0.004), (0.052, 0.058, 0.05), segs=22)                      # head
    lathe(porc, [(0.03, 0.18), (0.024, 0.2), (0.02, 0.215)], segs=16, cap_top=False)      # shoulder plate
    hv = ellipsoid(hair, (0, 0.266, -0.004), (0.056, 0.055, 0.054), segs=22)
    for v in list(hv):
        p = Vector((v.co.x, v.co.z, -v.co.y))
        if p.y < 0.262 and p.z > -0.01:           # open the face and neck
            hair.verts.remove(v)
    for s in (-1, 1):
        ellipsoid(paint, (s * 0.019, 0.262, 0.049), (0.0085, 0.0065, 0.004), segs=12)      # eyes
        add_box(paint, (s * 0.019 - 0.008, 0.276, 0.046), (s * 0.019 + 0.008, 0.2775, 0.049))   # brows
    # arms (cloth upper arm, porcelain forearm and hand): the right hand has slid into the
    # lap, the left arm hangs loose with the hand resting on the mattress beside the skirt
    add_tube_path(dress, [(0.048, 0.165, 0.0), (0.064, 0.118, 0.022)], 0.013, segs=10)
    add_tube_path(porc, [(0.064, 0.118, 0.022), (0.03, 0.082, 0.062)], 0.009, segs=10)
    ellipsoid(porc, (0.018, 0.077, 0.07), (0.013, 0.009, 0.011), segs=10)
    add_tube_path(dress, [(-0.048, 0.165, 0.0), (-0.07, 0.115, -0.004)], 0.013, segs=10)
    add_tube_path(porc, [(-0.07, 0.115, -0.004), (-0.092, 0.05, 0.012)], 0.009, segs=10)
    ellipsoid(porc, (-0.097, 0.034, 0.016), (0.011, 0.009, 0.013), segs=10)
    # legs forward and splayed, unequally; the left foot rolled outward
    for s, splay, roll in ((1, 13.0, 0.0), (-1, -21.0, -25.0)):
        hipj = (s * 0.028, 0.03, 0.02)
        pts = [hipj, (s * 0.03, 0.025, 0.12), (s * 0.032, 0.025, 0.17)]
        add_tube_path(porc, [_rot_y(q, hipj, splay) for q in pts], 0.0125, segs=10)
        shoe = Matrix.Rotation(math.radians(splay), 4, "Z") @ Matrix.Rotation(math.radians(roll), 4, "Y")
        ellipsoid(paint, _rot_y((s * 0.032, 0.03, 0.19), hipj, splay), (0.016, 0.018, 0.028), segs=12, rot=shoe)
    ellipsoid(paint, (0, 0.238, 0.05), (0.008, 0.004, 0.003), segs=10)                     # lips
    for bm in (porc, dress, paint, hair):
        _pose_doll(bm)
    objs = [finish(new_obj("DollPorcelain", porc, ["doll_porcelain"]), 1.0, 50),
            finish(new_obj("DollDress", dress, ["doll_dress"]), 1.0, 50),
            finish(new_obj("DollPaint", paint, ["doll_paint"]), 1.0, 50),
            finish(new_obj("DollHair", hair, ["doll_hair"]), 1.0, 50)]
    for o in objs:
        smooth(o, 80)
    return objs


# ---------------------------------------------------------------- blanket figure

def _beads(out, a, b, r0, r1, step=0.03):
    a, b = Vector(a), Vector(b)
    n = max(1, int((b - a).length / step))
    for i in range(n + 1):
        t = i / n
        p = a.lerp(b, t)
        out.append((p.x, p.y, p.z, r0 + (r1 - r0) * t))


def figure_spheres():
    """Human on hands and knees facing +X, head hanging; a union of spheres (Godot space)."""
    sp = []
    for s in (-1, 1):
        sh = (0.5, 0.6, s * 0.18)
        hip = (-0.08, 0.62, s * 0.13)
        _beads(sp, sh, (0.54, 0.32, s * 0.2), 0.055, 0.045)          # upper arm
        _beads(sp, (0.54, 0.32, s * 0.2), (0.6, 0.04, s * 0.21), 0.045, 0.035)
        _beads(sp, (0.6, 0.03, s * 0.21), (0.7, 0.025, s * 0.22), 0.035, 0.026)   # hand on the floor
        _beads(sp, hip, (-0.06, 0.07, s * 0.14), 0.085, 0.06)       # thigh, vertical
        _beads(sp, (-0.06, 0.06, s * 0.14), (-0.5, 0.05, s * 0.13), 0.06, 0.045)  # shin on the floor
        _beads(sp, (-0.5, 0.05, s * 0.13), (-0.56, 0.1, s * 0.13), 0.045, 0.04)   # foot, toes down
        _beads(sp, (0.46, 0.6, s * 0.12), (0.12, 0.6, s * 0.1), 0.12, 0.11)       # ribcage sides
    _beads(sp, (-0.1, 0.63, 0.0), (0.5, 0.64, 0.0), 0.15, 0.14)       # trunk
    _beads(sp, (0.2, 0.67, 0.0), (0.42, 0.65, 0.0), 0.15, 0.145)      # upper back
    _beads(sp, (0.5, 0.6, 0.0), (0.62, 0.5, 0.0), 0.06, 0.055)        # neck, head hanging low
    _beads(sp, (0.66, 0.43, 0.0), (0.69, 0.39, 0.0), 0.1, 0.095)      # head
    return sp


def simulate_blanket(spheres, nx=100, ny=84, size=(2.1, 1.7), centre=(0.26, 1.0, 0.03), yaw_deg=7.0,
                     frames=320, substeps=8, iters=5, thick=0.012):
    """Position-based cloth (distance, shear and bending constraints) dropped onto the
    spheres and the floor, with strong contact friction. Returns (positions (ny, nx, 3), uv)."""
    import numpy as np
    sx, sz = size
    u = np.linspace(-0.5, 0.5, nx) * sx
    v = np.linspace(-0.5, 0.5, ny) * sz
    U, V = np.meshgrid(u, v)
    c, s = math.cos(math.radians(yaw_deg)), math.sin(math.radians(yaw_deg))
    X = centre[0] + U * c + V * s
    Z = centre[2] - U * s + V * c
    Y = np.full_like(X, centre[1]) + 0.02 * np.sin(U * 5.0) * np.cos(V * 4.0)
    P = np.stack([X, Y, Z], -1).reshape(-1, 3)
    prev = P.copy()
    idx = np.arange(nx * ny).reshape(ny, nx)
    cons = []
    for (a, b, k) in ((idx[:, :-1], idx[:, 1:], 1.0), (idx[:-1, :], idx[1:, :], 1.0),
                      (idx[:-1, :-1], idx[1:, 1:], 0.4), (idx[:-1, 1:], idx[1:, :-1], 0.4),
                      (idx[:, :-2], idx[:, 2:], 0.05), (idx[:-2, :], idx[2:, :], 0.05)):
        cons.append((a.ravel(), b.ravel(), k))
    rest = [np.linalg.norm(P[a] - P[b], axis=1) for a, b, _ in cons]
    S = np.array(spheres, dtype=float)
    C, R = S[:, :3], S[:, 3] + thick
    g = np.array([0.0, -9.81, 0.0])
    dt = 1.0 / 60.0 / substeps
    for f in range(frames):
        for _ in range(substeps):
            vel = (P - prev) * 0.995
            prev = P.copy()
            P = P + vel + g * dt * dt
            for _ in range(iters):
                for (a, b, k), r0 in zip(cons, rest):
                    d = P[b] - P[a]
                    L = np.linalg.norm(d, axis=1) + 1e-9
                    corr = (d * ((L - r0) / L * 0.5 * k)[:, None])
                    np.add.at(P, a, corr)
                    np.add.at(P, b, -corr)
            # contacts: spheres and floor, with friction (cancel most tangential motion)
            D = P[:, None, :] - C[None, :, :]
            dist = np.linalg.norm(D, axis=2) + 1e-9
            pen = R[None, :] - dist
            hit = pen > 0
            touched = hit.any(axis=1)
            if touched.any():
                k_i = np.argmax(np.where(hit, pen, -1e9), axis=1)
                rows = np.nonzero(touched)[0]
                n = D[rows, k_i[rows]] / dist[rows, k_i[rows]][:, None]
                P[rows] = C[k_i[rows]] + n * R[k_i[rows]][:, None]
                prev[rows] = P[rows] - (P[rows] - prev[rows]) * 0.55
            low = P[:, 1] < thick * 0.5
            P[low, 1] = thick * 0.5
            prev[low] = P[low] - (P[low] - prev[low]) * 0.05
            prev[low, 1] = P[low, 1]
    # remove simulation crinkle, keep the large folds: a few Laplacian passes over the
    # grid, never pushing points back inside the figure or below the floor
    G3 = P.reshape(ny, nx, 3)
    for _ in range(3):
        avg = G3.copy()
        avg[1:-1, 1:-1] = (G3[:-2, 1:-1] + G3[2:, 1:-1] + G3[1:-1, :-2] + G3[1:-1, 2:]) * 0.25
        G3 = G3 * 0.5 + avg * 0.5
        Q = G3.reshape(-1, 3)
        D = Q[:, None, :] - C[None, :, :]
        dist = np.linalg.norm(D, axis=2) + 1e-9
        pen = R[None, :] - dist
        hit = pen > 0
        rows = np.nonzero(hit.any(axis=1))[0]
        if rows.size:
            k_i = np.argmax(np.where(hit, pen, -1e9), axis=1)
            Q[rows] = C[k_i[rows]] + D[rows, k_i[rows]] / dist[rows, k_i[rows]][:, None] * R[k_i[rows]][:, None]
        Q[:, 1] = np.maximum(Q[:, 1], thick * 0.5)
        G3 = Q.reshape(ny, nx, 3)
    uv = np.stack([(U / sx + 0.5), (V / sz + 0.5)], -1)
    return G3, uv


# Operation 006: the figure now reads as a collapsed person: lying almost prone, rolled a
# little onto its left side, cheek on the floor, the left leg drawn up, the left arm bent
# under the chest and the right arm flung forward, its charred hand clawing at the floor
# beyond the blanket's edge. Head towards +X; Godot space (Y up), floor at y = 0.
# limb: (joint chain [(x, y, z)], radii per joint)
VICTIM = {
    "torso": ([(-0.30, 0.145, 0.0), (-0.08, 0.15, 0.0), (0.12, 0.165, 0.0), (0.27, 0.155, 0.0)], [0.15, 0.14, 0.16, 0.145]),
    "chest_r": ([(0.0, 0.13, -0.12), (0.24, 0.135, -0.14)], [0.115, 0.115]),
    "chest_l": ([(0.0, 0.15, 0.12), (0.24, 0.16, 0.14)], [0.115, 0.115]),
    "shoulders": ([(0.27, 0.15, -0.21), (0.27, 0.18, 0.21)], [0.075, 0.075]),
    "hips": ([(-0.34, 0.14, -0.11), (-0.34, 0.155, 0.11)], [0.135, 0.135]),
    "buttocks": ([(-0.42, 0.19, -0.08), (-0.42, 0.2, 0.08)], [0.1, 0.1]),
    "neck": ([(0.33, 0.14, 0.0), (0.43, 0.125, 0.02)], [0.06, 0.055]),
    "head": ([(0.5, 0.115, 0.035), (0.58, 0.11, 0.045)], [0.105, 0.095]),
    "arm_r": ([(0.27, 0.14, -0.22), (0.5, 0.07, -0.31), (0.76, 0.04, -0.33)], [0.058, 0.047, 0.037]),
    "arm_l": ([(0.26, 0.17, 0.22), (0.02, 0.08, 0.31), (0.16, 0.04, 0.28)], [0.058, 0.047, 0.037]),
    "hand_l": ([(0.16, 0.04, 0.28), (0.25, 0.028, 0.26)], [0.034, 0.026]),
    "leg_r": ([(-0.4, 0.13, -0.1), (-0.8, 0.075, -0.13), (-1.2, 0.06, -0.13)], [0.1, 0.062, 0.045]),
    "foot_r": ([(-1.2, 0.06, -0.13), (-1.27, 0.095, -0.135), (-1.29, 0.15, -0.14)], [0.045, 0.04, 0.034]),
    "leg_l": ([(-0.4, 0.14, 0.1), (-0.57, 0.08, 0.44), (-0.98, 0.06, 0.37)], [0.1, 0.062, 0.045]),
    "foot_l": ([(-0.98, 0.06, 0.37), (-1.06, 0.085, 0.38), (-1.1, 0.13, 0.38)], [0.045, 0.04, 0.034]),
}
# the exposed right hand: wrist, palm and four clawed fingers and a thumb (joint chains)
WRIST = (0.76, 0.04, -0.33)
HAND = {
    "forearm": ([(0.66, 0.05, -0.325), WRIST], [0.04, 0.036]),
    "palm": ([WRIST, (0.835, 0.034, -0.335)], [0.033, 0.035]),
    "index": ([(0.845, 0.036, -0.36), (0.89, 0.046, -0.366), (0.917, 0.03, -0.368), (0.923, 0.009, -0.366)], [0.0115, 0.01, 0.009, 0.0075]),
    "middle": ([(0.85, 0.036, -0.338), (0.9, 0.048, -0.339), (0.928, 0.031, -0.34), (0.934, 0.009, -0.339)], [0.012, 0.0105, 0.009, 0.0075]),
    "ring": ([(0.845, 0.034, -0.316), (0.89, 0.044, -0.312), (0.913, 0.027, -0.31), (0.917, 0.008, -0.309)], [0.0115, 0.01, 0.0088, 0.0072]),
    "pinky": ([(0.835, 0.031, -0.297), (0.868, 0.037, -0.288), (0.885, 0.022, -0.284), (0.888, 0.007, -0.283)], [0.01, 0.0088, 0.0076, 0.0065]),
    "thumb": ([(0.79, 0.034, -0.365), (0.825, 0.034, -0.392), (0.852, 0.024, -0.404), (0.863, 0.009, -0.4)], [0.014, 0.0115, 0.0095, 0.0075]),
}


def victim_spheres():
    sp = []
    for chain, radii in VICTIM.values():
        for i in range(len(chain) - 1):
            _beads(sp, chain[i], chain[i + 1], radii[i], radii[i + 1], step=0.025)
    for chain, radii in HAND.values():
        for i in range(len(chain) - 1):
            _beads(sp, chain[i], chain[i + 1], radii[i], radii[i + 1], step=0.01)
    return sp


def _metaball_mesh(name, chains, resolution, mat, threshold=0.6):
    """A smooth organic surface round the joint chains (metaball capsules), as a mesh."""
    mb = bpy.data.metaballs.new(name)
    mb.resolution = resolution
    mb.render_resolution = resolution
    mb.threshold = threshold
    ob = bpy.data.objects.new(name + "_mb", mb)
    bpy.context.scene.collection.objects.link(ob)
    for chain, radii in chains.values():
        for i in range(len(chain) - 1):
            a, b = Vector(G(*chain[i])), Vector(G(*chain[i + 1]))
            r = (radii[i] + radii[i + 1]) * 0.5
            d = b - a
            el = mb.elements.new()
            el.type = "CAPSULE"
            el.co = (a + b) * 0.5
            el.radius = r * 1.25
            el.size_x = max(d.length * 0.5, 0.0005)
            el.rotation = Vector((1, 0, 0)).rotation_difference(d.normalized())
            el.stiffness = 2.0
    bpy.context.view_layer.update()
    deps = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(deps))
    bpy.data.objects.remove(ob)
    out = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(out)
    m = bpy.data.materials.get(mat) or bpy.data.materials.new(mat)
    me.materials.append(m)
    for p in me.polygons:
        p.use_smooth = True
    return out


def build_blanket_figure():
    """An old fire blanket draped over a collapsed, burnt person (head towards +X); the
    right hand reaches out from under the edge."""
    spheres = victim_spheres()
    pos, uv = simulate_blanket(spheres, size=(1.95, 1.55), centre=(-0.16, 0.75, 0.0), yaw_deg=-6.0,
                               frames=360, thick=0.009)
    ny, nx, _ = pos.shape
    bm = bmesh.new()
    verts = [[bm.verts.new(G(*pos[j, i])) for i in range(nx)] for j in range(ny)]
    uvl = bm.loops.layers.uv.new("UVMap")
    for j in range(ny - 1):
        for i in range(nx - 1):
            f = bm.faces.new((verts[j][i], verts[j][i + 1], verts[j + 1][i + 1], verts[j + 1][i]))
            for loop, (jj, ii) in zip(f.loops, ((j, i), (j, i + 1), (j + 1, i + 1), (j + 1, i))):
                loop[uvl].uv = (uv[jj, ii, 0] * 2.1, uv[jj, ii, 1] * 1.7)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    ob = new_obj("Blanket", bm, ["fire_blanket"])
    # the cloth faces up: make sure normals point away from the figure
    up = sum((p.normal.z for p in ob.data.polygons), 0.0)
    if up < 0:
        ob.data.flip_normals()
    sol = ob.modifiers.new("solid", "SOLIDIFY")
    sol.thickness = 0.005
    sol.offset = -1.0
    for p in ob.data.polygons:
        p.use_smooth = True
    body = _metaball_mesh("Body", VICTIM, 0.018, "charred_skin")
    hand = _metaball_mesh("Hand", HAND, 0.004, "charred_skin", threshold=0.5)
    return [ob, body, hand]


# ---------------------------------------------------------------- creatures

def build_spider():
    bm = bmesh.new()
    ellipsoid(bm, (0, 0.0045, 0.004), (0.0034, 0.0028, 0.0042), segs=12)        # cephalothorax
    ellipsoid(bm, (0, 0.0055, -0.0065), (0.0042, 0.0038, 0.0062), segs=12)      # abdomen
    body = set(bm.verts)
    legs = []
    for i, (z0, fwd) in enumerate(((0.0068, 1.0), (0.0052, 0.45), (0.0035, -0.25), (0.0018, -0.85))):
        for s in (-1, 1):
            before = set(bm.verts)
            root = (s * 0.0028, 0.0045, z0)
            knee = (s * 0.013, 0.012, z0 + fwd * 0.008)
            tip = (s * 0.026, 0.0, z0 + fwd * 0.019)
            add_tube_path(bm, [root, knee, tip], 0.00065, segs=5)
            legs.append(([v for v in bm.verts if v not in before], i * 2 + (0 if s < 0 else 1), root, tip))
    ob = new_obj("Spider", bm, ["creature_chitin"])
    return ob, legs


def build_roach():
    bm = bmesh.new()
    ellipsoid(bm, (0, 0.0042, -0.002), (0.0068, 0.0032, 0.0155), segs=14)         # body / wings
    ellipsoid(bm, (0, 0.0045, 0.0125), (0.0058, 0.0022, 0.0045), segs=12)         # pronotum
    ellipsoid(bm, (0, 0.0032, 0.0175), (0.0026, 0.0022, 0.0022), segs=10)         # head
    legs = []
    for i, (z0, fwd) in enumerate(((0.009, 0.8), (0.003, 0.1), (-0.004, -0.9))):
        for s in (-1, 1):
            before = set(bm.verts)
            root = (s * 0.004, 0.003, z0)
            knee = (s * 0.011, 0.0065, z0 + fwd * 0.004)
            tip = (s * 0.019, 0.0, z0 + fwd * 0.013)
            add_tube_path(bm, [root, knee, tip], 0.0006, segs=5)
            legs.append(([v for v in bm.verts if v not in before], i * 2 + (0 if s < 0 else 1), root, tip))
    for s in (-1, 1):
        add_tube_path(bm, [(s * 0.0012, 0.004, 0.019), (s * 0.006, 0.006, 0.03), (s * 0.012, 0.004, 0.042)], 0.00025, segs=4)
    ob = new_obj("Roach", bm, ["creature_chitin"])
    return ob, legs


def creature_colors(ob, legs):
    """R = leg index / 8 for leg vertices (1 for the body), G = position along the leg."""
    paths = [(idx, [Vector(root), (Vector(root) + Vector(tip)) * 0.5, Vector(tip)]) for _, idx, root, tip in legs]

    def fn(p):
        P = Vector(p)
        best = None
        for idx, (r, _m, t) in paths:
            if abs(P.x) < abs(r.x) * 0.95:
                continue
            # distance along the leg's sideways reach
            g = (abs(P.x) - abs(r.x)) / max(abs(t.x) - abs(r.x), 1e-6)
            dz = abs(P.z - (r.z + (t.z - r.z) * min(max(g, 0.0), 1.0)))
            if (P.x > 0) != (r.x > 0):
                continue
            if best is None or dz < best[2]:
                best = (idx, min(max(g, 0.0), 1.0), dz)
        if best is None:
            return (1.0, 0.0, 0.0)
        return (best[0] / 8.0, best[1], 0.0)
    vcolor(ob, fn)


def main():
    if os.environ.get("PROPS_ONLY") == "blanket_figure":
        reset()
        export(OUT + "/blanket_figure.glb", build_blanket_figure())
        return
    reset()
    export(OUT + "/hanging_bulb.glb", build_bulb())
    reset()
    export(OUT + "/fuse_box.glb", build_fuse_box())
    reset()
    export(OUT + "/crib.glb", build_crib())
    reset()
    export(OUT + "/cane.glb", build_cane())
    reset()
    export(OUT + "/doll.glb", build_doll())
    reset()
    export(OUT + "/blanket_figure.glb", build_blanket_figure())
    reset()
    sp, sl = build_spider()
    rc, rl = build_roach()
    creature_colors(sp, sl)
    creature_colors(rc, rl)
    for o in (sp, rc):
        smooth(o, 60)
    export(OUT + "/creatures.glb", [sp, rc], colors=True)


if __name__ == "__main__":
    main()
