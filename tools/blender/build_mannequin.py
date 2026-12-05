"""Builds the Operation 002 mannequins: adult male, adult female and child.

Run:  <python-with-bpy> tools/blender/build_mannequin.py <output_dir>
Writes mannequin_male.glb, mannequin_female.glb, mannequin_child.glb.

Jointed display mannequins with featureless oval heads, ball joints at the
shoulders, elbows, wrists, knees and ankles, and two-segment fingers and
thumbs. Rigid segments (no skinning), each with its origin at its joint pivot
and parented in a joint hierarchy, so Godot poses it by rotating nodes:

  Pelvis -> Torso -> Neck -> Head
                  -> UpperArm_S -> Forearm_S -> Hand_S -> Finger<i>_1_S -> Finger<i>_2_S
                                                       -> Thumb_1_S -> Thumb_2_S
         -> Thigh_S -> Shin_S -> Foot_S                 (S = L/R, i = 0 index .. 3 little)

Model space: feet on y = 0, facing +Z, character's left = +X. One material,
"mannequin_skin", for the whole figure (the head included).

Proportions come from one base figure (the female adult) scaled per body
region; see VARIANTS.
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

# Base (female) joint pivots, Godot coordinates, metres.
BASE_PIVOT = {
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

# Region scales relative to the base figure.
#   L legs (length), T trunk/neck (length), A arms (length), W trunk depth and waist,
#   SH shoulder width, HIP hip width, LW limb girth, NW neck girth, H head, HA hands, bust.
VARIANTS = {
    "female": dict(L=1.0, T=1.0, A=1.0, W=1.0, SH=1.0, HIP=1.0, LW=1.0, NW=1.0, H=1.0, HA=1.0, bust=1.0),
    "male": dict(L=1.035, T=1.05, A=1.05, W=1.08, SH=1.17, HIP=0.95, LW=1.14, NW=1.25, H=1.05, HA=1.1, bust=0.0),
    "child": dict(L=0.64, T=0.69, A=0.66, W=0.76, SH=0.72, HIP=0.78, LW=0.7, NW=0.74, H=0.87, HA=0.68, bust=0.0),
}

# Fingers: (z across the palm, length, radius), index first; the palm is flat in X and
# wide in Z (it faces the thigh), the thumb sits on the +Z (front) edge.
FINGERS = [(0.026, 0.074, 0.0085), (0.009, 0.082, 0.0088), (-0.008, 0.077, 0.0084), (-0.024, 0.061, 0.0076)]
KNUCKLE_Y = -0.092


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


def scale_bm(bm, sx, sy, sz):
    """Scales a segment in Godot axes (Blender x, -z, y)."""
    for v in bm.verts:
        v.co = Vector((v.co.x * sx, v.co.y * sz, v.co.z * sy))


def make(name, bm, subsurf=2):
    me = bpy.data.meshes.new(name)
    bm.normal_update()
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(me)
    bm.free()
    mat = bpy.data.materials.get("mannequin_skin") or bpy.data.materials.new("mannequin_skin")
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    if subsurf:
        m = ob.modifiers.new("sub", "SUBSURF")
        m.levels = subsurf
        m.render_levels = subsurf
    return ob


# ---------------------------------------------------------------- segments (base proportions)

def pelvis(v):
    bm = bmesh.new()
    prof = [(0.10, 0.125, 0.088, 0.0), (0.05, 0.15, 0.1, -0.005), (0.0, 0.168, 0.108, -0.012),
            (-0.04, 0.165, 0.11, -0.012), (-0.08, 0.13, 0.095, -0.005), (-0.11, 0.06, 0.065, 0.0)]
    loft(bm, capped_profile(prof, cap_top=False))
    scale_bm(bm, v["HIP"], (v["T"] + v["L"]) * 0.5, v["W"])
    return bm


def torso(v):
    bm = bmesh.new()
    prof = [(0.41, 0.06, 0.055, -0.005), (0.39, 0.12, 0.07, -0.01), (0.35, 0.172, 0.085, -0.005),
            (0.30, 0.17, 0.1, 0.005), (0.24, 0.162, 0.108, 0.012), (0.15, 0.15, 0.1, 0.01),
            (0.06, 0.13, 0.09, 0.003), (0.0, 0.122, 0.086, 0.0)]
    loft(bm, capped_profile(prof, cap_bottom=False))
    male = 1.0 - v["bust"]
    for vert in bm.verts:
        x, y, z = vert.co.x, vert.co.z, -vert.co.y
        if z > 0:
            # bust (female) or a flatter, squarer chest (male, child)
            z += 0.03 * v["bust"] * math.exp(-(((abs(x) - 0.075) / 0.04) ** 2 + ((y - 0.24) / 0.045) ** 2))
            z += 0.008 * male * math.exp(-(((abs(x) - 0.07) / 0.06) ** 2 + ((y - 0.27) / 0.05) ** 2))
        else:
            z -= 0.012 * math.exp(-(((abs(x) - 0.08) / 0.05) ** 2 + ((y - 0.3) / 0.06) ** 2))
        # widths: waist from W, shoulders from SH, blended up the trunk
        t = min(1.0, max(0.0, (y - 0.12) / 0.24))
        sx = v["W"] * (1 - t) + v["SH"] * t
        vert.co = G(x * sx, y * v["T"], z * v["W"])
    return bm


def neck(v):
    bm = bmesh.new()
    loft(bm, capped_profile([(0.1, 0.046, 0.05, 0.008), (0.05, 0.045, 0.046, 0.005), (0.0, 0.05, 0.05, 0.0)]))
    ball(bm, (0.0, 0.095, 0.006), 0.04)   # the head's socket ball
    scale_bm(bm, v["NW"], v["T"], v["NW"])
    return bm


def head(v):
    """A smooth, featureless egg: fuller at the crown, tapering slightly to the chin."""
    bm = bmesh.new()
    res = bmesh.ops.create_uvsphere(bm, u_segments=36, v_segments=24, radius=1.0)
    cy = 0.095
    for vert in res["verts"]:
        ux, uy, uz = vert.co.x, vert.co.z, -vert.co.y
        x, y, z = ux * 0.075, uy * 0.113, uz * 0.093
        if y < 0.0:
            t = min(1.0, -y / 0.113)
            x *= 1.0 - 0.24 * t * t
            z *= 1.0 - 0.12 * t * t
        if z < 0:
            z *= 1.07
        vert.co = G(x, y + cy, z)
    scale_bm(bm, v["H"], v["H"], v["H"])
    return bm


def upper_arm(v):
    bm = bmesh.new()
    loft(bm, capped_profile([(0.0, 0.047, 0.049, 0.0), (-0.05, 0.046, 0.047, 0.0), (-0.15, 0.04, 0.042, 0.0),
                             (-0.25, 0.034, 0.036, 0.0), (-0.275, 0.032, 0.033, 0.0)]))
    ball(bm, (0.0, 0.0, 0.0), 0.052)
    scale_bm(bm, v["LW"], v["A"], v["LW"])
    return bm


def forearm(v):
    bm = bmesh.new()
    loft(bm, capped_profile([(0.0, 0.032, 0.033, 0.0), (-0.04, 0.036, 0.036, 0.0), (-0.12, 0.033, 0.031, 0.0),
                             (-0.21, 0.025, 0.021, 0.0), (-0.245, 0.022, 0.019, 0.0)]))
    ball(bm, (0.0, 0.0, 0.0), 0.036)
    scale_bm(bm, v["LW"], v["A"], v["LW"])
    return bm


def palm(v):
    """Palm only (fingers are separate segments): flat in X, wide in Z, wrist ball."""
    bm = bmesh.new()
    prof = [(0.0, 0.017, 0.023, 0.0), (-0.025, 0.017, 0.033, 0.002), (-0.06, 0.016, 0.039, 0.002),
            (-0.085, 0.014, 0.039, 0.001), (-0.097, 0.011, 0.034, 0.001)]
    loft(bm, capped_profile(prof, n=20))
    ball(bm, (0.0, 0.0, 0.0), 0.022, 12)
    scale_bm(bm, v["HA"], v["HA"], v["HA"])
    return bm


def digit(v, length, radius, tip):
    """One finger segment along -Y from its knuckle, with a small knuckle ball."""
    bm = bmesh.new()
    r0, r1 = radius, radius * (0.82 if tip else 0.92)
    loft(bm, capped_profile([(0.0, r0, r0 * 0.95, 0.0), (-length * 0.5, (r0 + r1) * 0.5, (r0 + r1) * 0.48, 0.0),
                             (-length, r1, r1 * 0.92, 0.0)], n=12))
    ball(bm, (0.0, 0.0, 0.0), radius * 1.06, 10)
    scale_bm(bm, v["HA"], v["HA"], v["HA"])
    return bm


def thigh(v):
    bm = bmesh.new()
    loft(bm, capped_profile([(0.02, 0.07, 0.075, 0.0), (-0.01, 0.082, 0.085, 0.005), (-0.09, 0.078, 0.08, 0.008),
                             (-0.2, 0.066, 0.068, 0.005), (-0.32, 0.053, 0.055, 0.0), (-0.4, 0.047, 0.05, 0.004),
                             (-0.42, 0.046, 0.048, 0.0)]))
    scale_bm(bm, v["LW"], v["L"], v["LW"])
    return bm


def shin(v):
    bm = bmesh.new()
    loft(bm, capped_profile([(0.0, 0.045, 0.047, 0.0), (-0.05, 0.047, 0.05, -0.004), (-0.14, 0.045, 0.052, -0.01),
                             (-0.24, 0.037, 0.04, -0.004), (-0.34, 0.03, 0.031, 0.0), (-0.42, 0.025, 0.026, 0.0)]))
    ball(bm, (0.0, 0.0, 0.0), 0.049)
    scale_bm(bm, v["LW"], v["L"], v["LW"])
    return bm


def foot(v):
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
    ball(bm, (0.0, 0.0, 0.0), 0.031, 12)
    scale_bm(bm, v["LW"], v["L"], v["L"])
    return bm


# ---------------------------------------------------------------- pivots per variant

def region_scale(name, v):
    """Scale applied to a joint's offset from its parent."""
    if name == "Torso":
        return ((v["T"] + v["L"]) * 0.5, (v["T"] + v["L"]) * 0.5)
    if name in ("Neck", "Head"):
        return (1.0, v["T"])
    if name.startswith("UpperArm"):
        return (v["SH"], v["T"])
    if name.startswith(("Forearm", "Hand")):
        return (v["LW"], v["A"])
    if name.startswith("Thigh"):
        return (v["HIP"], (v["T"] + v["L"]) * 0.5)
    return (v["LW"], v["L"])   # Shin, Foot


def pivots(v):
    out = {}
    # pelvis height: hips (0.05 below the pelvis pivot) plus the scaled leg
    hip_drop = 0.05 * (v["T"] + v["L"]) * 0.5
    out["Pelvis"] = (0.0, hip_drop + (0.93 - 0.08) * v["L"] + 0.08 * v["L"], 0.0)
    for name in BASE_PIVOT:
        if name == "Pelvis":
            continue
        chain = [name]
        while PARENT[chain[-1]] != "Pelvis" and PARENT[chain[-1]] is not None:
            chain.append(PARENT[chain[-1]])
        # accumulate scaled offsets from the pelvis outwards
        pos = Vector(out["Pelvis"])
        for j in reversed(chain):
            p = Vector(BASE_PIVOT[j]) - Vector(BASE_PIVOT[PARENT[j]])
            sx, sy = region_scale(j, v)
            pos = pos + Vector((p.x * sx, p.y * sy, p.z * (v["W"] if j == "Torso" else sx)))
        out[name] = tuple(pos)
    return out


# ---------------------------------------------------------------- build

def build_variant(variant):
    v = VARIANTS[variant]
    reset()
    root = bpy.data.objects.new("Mannequin", None)
    bpy.context.scene.collection.objects.link(root)
    builders = {
        "Pelvis": pelvis, "Torso": torso, "Neck": neck, "Head": head,
        "UpperArm_L": upper_arm, "UpperArm_R": upper_arm, "Forearm_L": forearm, "Forearm_R": forearm,
        "Hand_L": palm, "Hand_R": palm,
        "Thigh_L": thigh, "Thigh_R": thigh, "Shin_L": shin, "Shin_R": shin, "Foot_L": foot, "Foot_R": foot,
    }
    piv = pivots(v)
    objs = {}
    parents = dict(PARENT)
    for name in BASE_PIVOT:
        ob = make(name, builders[name](v), 1 if name == "Head" else 2)
        box_uv(ob, 1.0)
        smooth(ob, 80)
        ob.location = G(*piv[name])
        objs[name] = ob
    # fingers and thumbs, two segments each
    for s, side in (("_L", 1), ("_R", -1)):
        hp = Vector(piv["Hand" + s])
        ha = v["HA"]
        for i, (fz, length, radius) in enumerate(FINGERS):
            l1, l2 = length * 0.56, length * 0.44
            n1, n2 = "Finger%d_1%s" % (i, s), "Finger%d_2%s" % (i, s)
            o1 = make(n1, digit(v, l1, radius, False), 1)
            o2 = make(n2, digit(v, l2, radius * 0.92, True), 1)
            o1.location = G(*(hp + Vector((0.0, KNUCKLE_Y * ha, fz * ha))))
            o2.location = G(*(hp + Vector((0.0, (KNUCKLE_Y - l1) * ha, fz * ha))))
            for o in (o1, o2):
                box_uv(o, 1.0)
                smooth(o, 80)
            objs[n1], objs[n2] = o1, o2
            parents[n1], parents[n2] = "Hand" + s, n1
        # thumb: from the front edge of the palm, pointing forward-down
        t1, t2 = "Thumb_1" + s, "Thumb_2" + s
        ot1 = make(t1, digit(v, 0.038, 0.0105, False), 1)
        ot2 = make(t2, digit(v, 0.032, 0.0095, True), 1)
        base = hp + Vector((-side * 0.006 * ha, -0.03 * ha, 0.034 * ha))
        ot1.location = G(*base)
        ot2.location = G(*(base + Vector((0.0, -0.038 * ha, 0.0))))
        # thumb segments angle forward (towards +Z) and slightly inward
        for o in (ot1, ot2):
            o.rotation_mode = "XYZ"
            box_uv(o, 1.0)
            smooth(o, 80)
        objs[t1], objs[t2] = ot1, ot2
        parents[t1], parents[t2] = "Hand" + s, t1
    bpy.context.view_layer.update()
    for name, ob in objs.items():
        parent = objs.get(parents[name]) if parents[name] else root
        mw = ob.matrix_world.copy()
        ob.parent = parent
        ob.matrix_world = mw
    bpy.context.view_layer.update()
    # the thumbs rest angled forward off the palm (rotation about the hand's X axis)
    for s in ("_L", "_R"):
        ob = objs["Thumb_1" + s]
        ob.rotation_euler[0] = math.radians(-35.0)   # Blender X == Godot X
    bpy.context.view_layer.update()
    bpy.ops.object.select_all(action="DESELECT")
    root.select_set(True)
    for ob in objs.values():
        ob.select_set(True)
        ob.modifiers.new("tri", "TRIANGULATE")
    path = os.path.join(OUT, "mannequin_%s.glb" % variant)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True,
                              export_yup=True, export_materials="EXPORT", export_image_format="NONE",
                              export_texcoords=True, export_normals=True, export_tangents=True)
    top = piv["Head"][1] + 0.208 * v["H"]
    print("exported %s (height %.2f m, pelvis %.3f, leg %.3f)" % (path, top, piv["Pelvis"][1],
                                                                  piv["Thigh_L"][1] - 0.0))


def main():
    for variant in VARIANTS:
        build_variant(variant)


main()
