"""Builds Entity 001 - a life-sized vintage (1950s) fibreglass display mannequin.

Run:  <python-with-bpy> tools/blender/build_mannequin.py <output_dir>

Rigid segments (no skinning), each with its origin at its joint pivot and
parented in a joint hierarchy, so Godot poses it by rotating nodes:

  Pelvis -> Torso -> Neck -> Head
                  -> UpperArm_L/R -> Forearm_L/R -> Hand_L/R
         -> Thigh_L/R -> Shin_L/R -> Foot_L/R

Model space: feet on y = 0, facing +Z, character's left = +X. Joints are
ball-and-socket shaped so the articulation reads clearly. Materials:
"mannequin_skin" (body) and "mannequin_face" (head; planar face UVs for the
painted face texture written by tools/make_mannequin_face.py).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy  # noqa: E402
import bmesh  # noqa: E402
from mathutils import Vector  # noqa: E402

from build_models import G, box_uv, reset, smooth  # noqa: E402

OUT = sys.argv[-1] if len(sys.argv) > 1 and not sys.argv[-1].endswith(".py") else "."
N = 24  # ring resolution

# World-space joint pivots (Godot coordinates, metres).
PIVOT = {
    "Pelvis": (0.0, 0.98, 0.0),
    "Torso": (0.0, 1.08, 0.0),
    "Neck": (0.0, 1.49, -0.005),
    "Head": (0.0, 1.585, 0.005),
    "UpperArm_L": (0.185, 1.42, -0.008), "UpperArm_R": (-0.185, 1.42, -0.008),
    "Forearm_L": (0.19, 1.135, -0.012), "Forearm_R": (-0.19, 1.135, -0.012),
    "Hand_L": (0.195, 0.885, 0.0), "Hand_R": (-0.195, 0.885, 0.0),
    "Thigh_L": (0.088, 0.93, 0.0), "Thigh_R": (-0.088, 0.93, 0.0),
    "Shin_L": (0.094, 0.51, 0.0), "Shin_R": (-0.094, 0.51, 0.0),
    "Foot_L": (0.1, 0.08, -0.008), "Foot_R": (-0.1, 0.08, -0.008),
}
PARENT = {
    "Pelvis": None, "Torso": "Pelvis", "Neck": "Torso", "Head": "Neck",
    "UpperArm_L": "Torso", "UpperArm_R": "Torso", "Forearm_L": "UpperArm_L", "Forearm_R": "UpperArm_R",
    "Hand_L": "Forearm_L", "Hand_R": "Forearm_R",
    "Thigh_L": "Pelvis", "Thigh_R": "Pelvis", "Shin_L": "Thigh_L", "Shin_R": "Thigh_R",
    "Foot_L": "Shin_L", "Foot_R": "Shin_R",
}


# ---------------------------------------------------------------- geometry helpers (local coords)

def ring_y(y, rx, rz, cx=0.0, cz=0.0, n=N):
    return [(cx + rx * math.cos(2 * math.pi * i / n), y, cz + rz * math.sin(2 * math.pi * i / n)) for i in range(n)]


def loft(bm, rings):
    vs = [[bm.verts.new(G(*p)) for p in r] for r in rings]
    n = len(rings[0])
    for a, b in zip(vs[:-1], vs[1:]):
        for i in range(n):
            bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    bm.faces.new(list(reversed(vs[0])))
    bm.faces.new(vs[-1])
    return vs


def capped_profile(profile, cap_top=True, cap_bottom=True, n=N):
    """profile: [(y, rx, rz, cz)] from top to bottom along -Y. Adds dome caps."""
    rings = []
    if cap_top:
        y, rx, rz, cz = profile[0]
        r = min(rx, rz)
        for a in (80, 62, 40, 20):
            t = math.radians(a)
            rings.append(ring_y(y + r * math.sin(t) * 0.8, rx * math.cos(t), rz * math.cos(t), 0.0, cz, n))
    for (y, rx, rz, cz) in profile:
        rings.append(ring_y(y, rx, rz, 0.0, cz, n))
    if cap_bottom:
        y, rx, rz, cz = profile[-1]
        r = min(rx, rz)
        for a in (20, 40, 62, 80):
            t = math.radians(a)
            rings.append(ring_y(y - r * math.sin(t) * 0.8, rx * math.cos(t), rz * math.cos(t), 0.0, cz, n))
    return rings


def ball(bm, centre, r, segs=16):
    res = bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=segs // 2 + 2, radius=r)
    bmesh.ops.translate(bm, vec=G(*centre), verts=res["verts"])


def make(name, bm, mat, subsurf=2):
    me = bpy.data.meshes.new(name)
    bm.normal_update()
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(me)
    bm.free()
    me.materials.append(bpy.data.materials.get(mat) or bpy.data.materials.new(mat))
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    if subsurf:
        m = ob.modifiers.new("sub", "SUBSURF")
        m.levels = subsurf
        m.render_levels = subsurf
    return ob


# ---------------------------------------------------------------- segments

def pelvis():
    bm = bmesh.new()
    prof = [(0.10, 0.125, 0.088, 0.0), (0.05, 0.15, 0.1, -0.005), (0.0, 0.168, 0.108, -0.012),
            (-0.04, 0.165, 0.11, -0.012), (-0.08, 0.13, 0.095, -0.005), (-0.11, 0.06, 0.065, 0.0)]
    loft(bm, capped_profile(prof, cap_top=False))
    return bm


def torso():
    bm = bmesh.new()
    prof = [(0.41, 0.06, 0.055, -0.005), (0.39, 0.12, 0.07, -0.01), (0.35, 0.172, 0.085, -0.005),
            (0.30, 0.17, 0.1, 0.005), (0.24, 0.162, 0.108, 0.012), (0.15, 0.15, 0.1, 0.01),
            (0.06, 0.13, 0.09, 0.003), (0.0, 0.122, 0.086, 0.0)]
    vs = loft(bm, capped_profile(prof, cap_bottom=False))
    # restrained bust and shoulder blades
    for v in bm.verts:
        x, y, z = v.co.x, v.co.z, -v.co.y
        if z > 0:
            z += 0.03 * math.exp(-(((abs(x) - 0.075) / 0.04) ** 2 + ((y - 0.24) / 0.045) ** 2))
        else:
            z -= 0.012 * math.exp(-(((abs(x) - 0.08) / 0.05) ** 2 + ((y - 0.3) / 0.06) ** 2))
        v.co = G(x, y, z)
    return bm


def neck():
    bm = bmesh.new()
    loft(bm, capped_profile([(0.1, 0.046, 0.05, 0.008), (0.05, 0.045, 0.046, 0.005), (0.0, 0.05, 0.05, 0.0)]))
    return bm


def head():
    """Ellipsoid sculpted into a stylised, serene vintage mannequin face."""
    bm = bmesh.new()
    res = bmesh.ops.create_uvsphere(bm, u_segments=40, v_segments=28, radius=1.0)
    cy = 0.095
    for v in res["verts"]:
        ux, uy, uz = v.co.x, v.co.z, -v.co.y      # unit sphere, Godot axes
        x, y, z = ux * 0.074, uy * 0.112, uz * 0.094
        # jaw and chin taper
        if y < -0.015:
            t = min(1.0, (-y - 0.015) / 0.09)
            x *= 1.0 - 0.38 * t * t
            z *= 1.0 - 0.18 * t
        # back of the skull fuller, forehead upright
        if z < 0:
            z *= 1.08
        front = max(0.0, uz)
        def g(dx, dy, sx, sy):
            return math.exp(-((dx / sx) ** 2 + (dy / sy) ** 2))
        z += front * 0.024 * g(x, y + 0.012, 0.011, 0.026) * (1.0 if y < 0.02 else 0.6)   # nose
        z += front * 0.006 * g(x, y - 0.03, 0.05, 0.008)                                   # brow
        z -= front * 0.008 * g(abs(x) - 0.031, y - 0.012, 0.016, 0.011)                    # eye sockets
        z += front * 0.004 * g(abs(x) - 0.031, y - 0.01, 0.01, 0.006)                      # lids
        z += front * 0.007 * g(x, y + 0.047, 0.02, 0.007)                                  # lips
        z -= front * 0.003 * g(x, y + 0.058, 0.018, 0.004)                                 # under lip
        z += front * 0.006 * g(x, y + 0.08, 0.02, 0.012)                                   # chin
        x += math.copysign(0.004, x) * g(abs(z) - 0.03, y + 0.01, 0.03, 0.03)               # cheekbones
        v.co = G(x, y + cy, z)
    # ears: small flattened discs
    for s in (-1, 1):
        r2 = bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=1.0)
        for v in r2["verts"]:
            x, y, z = v.co.x * 0.008, v.co.z * 0.03, -v.co.y * 0.018
            v.co = G(s * 0.071 + x, cy + 0.0 + y, -0.005 + z)
    return bm


def upper_arm():
    bm = bmesh.new()
    loft(bm, capped_profile([(0.0, 0.047, 0.049, 0.0), (-0.05, 0.046, 0.047, 0.0), (-0.15, 0.04, 0.042, 0.0),
                             (-0.25, 0.034, 0.036, 0.0), (-0.275, 0.032, 0.033, 0.0)]))
    ball(bm, (0.0, 0.0, 0.0), 0.052)
    return bm


def forearm():
    bm = bmesh.new()
    loft(bm, capped_profile([(0.0, 0.032, 0.033, 0.0), (-0.04, 0.036, 0.036, 0.0), (-0.12, 0.033, 0.031, 0.0),
                             (-0.21, 0.025, 0.021, 0.0), (-0.245, 0.022, 0.019, 0.0)]))
    ball(bm, (0.0, 0.0, 0.0), 0.034)
    return bm


def hand(side):
    """Mitten-like vintage hand, fingers together, thumb separate; palm faces the thigh."""
    bm = bmesh.new()
    prof = [(0.0, 0.018, 0.024, 0.0), (-0.03, 0.017, 0.036, 0.004), (-0.08, 0.015, 0.041, 0.008),
            (-0.12, 0.013, 0.037, 0.012), (-0.16, 0.01, 0.026, 0.016), (-0.18, 0.007, 0.014, 0.018)]
    loft(bm, capped_profile(prof, n=20))
    # thumb: short tube forward-down from the base of the palm, toward the inside
    inner = -side
    pts = [(inner * 0.008, -0.03, 0.03), (inner * 0.014, -0.06, 0.045), (inner * 0.012, -0.085, 0.05)]
    for p0, p1 in zip(pts[:-1], pts[1:]):
        d = Vector(G(*p1)) - Vector(G(*p0))
        res = bmesh.ops.create_cone(bm, cap_ends=True, segments=12, radius1=0.011, radius2=0.009, depth=d.length)
        rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix()
        bmesh.ops.rotate(bm, verts=res["verts"], cent=(0, 0, 0), matrix=rot)
        bmesh.ops.translate(bm, vec=(Vector(G(*p0)) + Vector(G(*p1))) * 0.5, verts=res["verts"])
    ball(bm, pts[-1], 0.009, 10)
    ball(bm, (0.0, 0.0, 0.0), 0.022, 12)
    return bm


def thigh():
    bm = bmesh.new()
    loft(bm, capped_profile([(0.02, 0.07, 0.075, 0.0), (-0.01, 0.082, 0.085, 0.005), (-0.09, 0.078, 0.08, 0.008),
                             (-0.2, 0.066, 0.068, 0.005), (-0.32, 0.053, 0.055, 0.0), (-0.4, 0.047, 0.05, 0.004),
                             (-0.42, 0.046, 0.048, 0.0)]))
    return bm


def shin():
    bm = bmesh.new()
    loft(bm, capped_profile([(0.0, 0.045, 0.047, 0.0), (-0.05, 0.047, 0.05, -0.004), (-0.14, 0.045, 0.052, -0.01),
                             (-0.24, 0.037, 0.04, -0.004), (-0.34, 0.03, 0.031, 0.0), (-0.42, 0.025, 0.026, 0.0)]))
    ball(bm, (0.0, 0.0, 0.0), 0.048)
    return bm


def foot():
    """Lofted along +Z (heel -> toes), flat sole at local y = -0.08."""
    bm = bmesh.new()
    sole = -0.08
    prof = [(-0.07, 0.026, -0.005), (-0.05, 0.033, 0.028), (-0.01, 0.036, 0.034), (0.05, 0.04, 0.012),
            (0.11, 0.045, -0.03), (0.16, 0.042, -0.05), (0.19, 0.03, -0.06), (0.2, 0.016, -0.066)]
    rings = []
    for (z, w, top) in prof:
        cy = (top + sole) * 0.5
        hy = (top - sole) * 0.5
        ring = []
        for i in range(20):
            a = 2 * math.pi * i / 20
            y = cy + hy * math.sin(a)
            ring.append((w * math.cos(a), max(y, sole), z))
        rings.append(ring)
    loft(bm, rings)
    ball(bm, (0.0, 0.0, 0.0), 0.03, 12)
    return bm


def face_uv(ob):
    """Planar front projection for the painted face (head local space)."""
    me = ob.data
    bm = bmesh.new()
    bm.from_mesh(me)
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        for loop in f.loops:
            co = loop.vert.co
            x, y = co.x, co.z
            # projected straight through the head; the shader keeps it to the front
            loop[uv].uv = (0.5 + x / 0.2, (y + 0.02) / 0.24)
    bm.to_mesh(me)
    bm.free()


def main():
    reset()
    root = bpy.data.objects.new("Mannequin", None)
    bpy.context.scene.collection.objects.link(root)
    builders = {
        "Pelvis": pelvis, "Torso": torso, "Neck": neck, "Head": head,
        "UpperArm_L": upper_arm, "UpperArm_R": upper_arm, "Forearm_L": forearm, "Forearm_R": forearm,
        "Hand_L": lambda: hand(1), "Hand_R": lambda: hand(-1),
        "Thigh_L": thigh, "Thigh_R": thigh, "Shin_L": shin, "Shin_R": shin, "Foot_L": foot, "Foot_R": foot,
    }
    objs = {}
    for name in PIVOT:
        bm = builders[name]()
        ob = make(name, bm, "mannequin_face" if name == "Head" else "mannequin_skin", 1 if name == "Head" else 2)
        if name == "Head":
            face_uv(ob)
        else:
            box_uv(ob, 1.0)
        smooth(ob, 80)
        ob.location = G(*PIVOT[name])
        objs[name] = ob
    bpy.context.view_layer.update()
    for name, ob in objs.items():
        parent = objs.get(PARENT[name]) if PARENT[name] else root
        mw = ob.matrix_world.copy()
        ob.parent = parent
        ob.matrix_world = mw
    bpy.context.view_layer.update()
    bpy.ops.object.select_all(action="DESELECT")
    root.select_set(True)
    for ob in objs.values():
        ob.select_set(True)
        ob.modifiers.new("tri", "TRIANGULATE")
    path = OUT + "/mannequin.glb"
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True,
                              export_yup=True, export_materials="EXPORT", export_image_format="NONE",
                              export_texcoords=True, export_normals=True, export_tangents=True)
    print("exported", path)


main()
