"""Builds Claire's lighter hand (Operation 005) from her own MPFB model.

Run:  <python-with-bpy> tools/blender/build_lighter_hand.py <output.glb> [preview.png]

The right hand's fingers are posed around a flip-top lighter, the skinned body and the
sweater are evaluated in that pose, and only the hand with a short piece of the sleeve
cuff is kept (no forearm, no elbow): a partial hand for a first-person view. The lighter
is modelled here too: a body ("LighterBody"), a lid hinged on its right edge
("LighterLid", origin on the hinge axis, which is local Z), the flint wheel and an empty
"FlameAnchor" at the wick.

Output frame (Godot axes): origin at the wrist, fingers toward -Z, the palm facing +X,
the index knuckle above the little finger's (+Y). The lighter stands along +Y in the fist.
"""
import math
import os
import sys

import bpy
import bmesh
from mathutils import Matrix, Vector

SRC = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "player_body", "source",
                   "player_body.blend")
args = [a for a in sys.argv if a.endswith((".glb", ".png"))]
OUT = args[0] if args else "lighter_hand.glb"
PREVIEW = args[1] if len(args) > 1 else ""

# finger curls (degrees about each bone's local X): proximal, middle, distal
CURL = {"index": (62, 78, 40), "middle": (70, 84, 42), "ring": (74, 86, 44), "pinky": (78, 84, 44)}
THUMB = {"thumb_01_r": (8, -10, -18), "thumb_02_r": (20, 0, 0), "thumb_03_r": (14, 0, 0)}

bpy.ops.wm.open_mainfile(filepath=SRC)
arm = bpy.data.objects["PlayerRig"]
mw = arm.matrix_world
bones = arm.data.bones


def head(n):
    return mw @ bones[n].head_local


W = head("hand_r")
K = (head("index_01_r") + head("middle_01_r") + head("ring_01_r") + head("pinky_01_r")) / 4
f = (K - W).normalized()                                       # wrist -> knuckles
up = (head("index_01_r") - head("pinky_01_r")).normalized()     # along the knuckle line
up = (up - f * up.dot(f)).normalized()
n = f.cross(up).normalized()                                    # palm normal candidate
# the palm faces the thumb's side
if (head("thumb_02_r") - W).dot(n) < 0:
    n = -n

# pose the fingers (before the mesh is evaluated)
for name, (a, b, c) in CURL.items():
    for k, ang in enumerate((a, b, c), 1):
        pb = arm.pose.bones["%s_%02d_r" % (name, k)]
        pb.rotation_mode = "XYZ"
        pb.rotation_euler = (math.radians(ang), 0.0, 0.0)
for name, (x, y, z) in THUMB.items():
    pb = arm.pose.bones[name]
    pb.rotation_mode = "XYZ"
    pb.rotation_euler = (math.radians(x), math.radians(y), math.radians(z))
bpy.context.view_layer.update()


def extract(obj_name, keep):
    src = bpy.data.objects[obj_name]
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(src.evaluated_get(dg))
    me.transform(src.matrix_world)
    bm = bmesh.new()
    bm.from_mesh(me)
    gone = [v for v in bm.verts if not keep(v.co)]
    bmesh.ops.delete(bm, geom=gone, context="VERTS")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("Hand_" + obj_name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def keep_skin(co):
    d = co - W
    return d.dot(f) > -0.06 and d.length < 0.22


def keep_cuff(co):
    d = co - W
    return -0.085 < d.dot(f) < 0.012 and d.length < 0.13


hand = extract("Body", keep_skin)
cuff = extract("toigo_fisherman_sweater", keep_cuff)

# ---------------------------------------------------------------- the lighter
LW, LH, LD = 0.038, 0.040, 0.013     # body width (along f), height (along up), depth (along n)
LID_H = 0.017
# centre of the body inside the fist: between palm and curled fingers, its top a little
# above the index knuckle
centre = K - f * 0.012 + n * 0.022
top = head("index_01_r").dot(up) - centre.dot(up) + 0.024
centre = centre + up * (top - LH / 2)
Lb = Matrix((f, up, n)).transposed()   # columns: lighter X (width), Y (height), Z (depth)


def box(bm, lo, hi, mat=0):
    res = bmesh.ops.create_cube(bm, size=1.0)
    vs = res["verts"]
    bmesh.ops.scale(bm, vec=Vector(hi) - Vector(lo), verts=vs)
    bmesh.ops.translate(bm, vec=(Vector(hi) + Vector(lo)) / 2, verts=vs)
    for fc in {fc for v in vs for fc in v.link_faces}:
        fc.material_index = mat
    return vs


def bevelled(bm, lo, hi, r, mat=0):
    vs = box(bm, lo, hi, mat)
    edges = list({e for v in vs for e in v.link_edges})
    bmesh.ops.bevel(bm, geom=vs + edges, offset=r, segments=3, affect="EDGES", profile=0.5)


def material(name, color, metal, rough):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = m.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value = (*color, 1.0)
    p.inputs["Metallic"].default_value = metal
    p.inputs["Roughness"].default_value = rough
    return m


chrome = material("lighter_chrome", (0.62, 0.6, 0.57), 1.0, 0.32)
steel = material("lighter_steel", (0.16, 0.15, 0.14), 0.9, 0.55)


def obj(name, bm, mats, at):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for m in mats:
        me.materials.append(m)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    ob.matrix_world = Matrix.Translation(at) @ Lb.to_4x4()
    for p in me.polygons:
        p.use_smooth = True
    return ob


bm = bmesh.new()
bevelled(bm, (-LW / 2, -LH / 2, -LD / 2), (LW / 2, LH / 2, LD / 2), 0.004)
# chimney (windscreen) with holes suggested by darker bands, and the flint wheel
box(bm, (-0.011, LH / 2, -0.0045), (0.009, LH / 2 + 0.014, 0.0045), 1)
res = bmesh.ops.create_cone(bm, cap_ends=True, segments=16, radius1=0.0042, radius2=0.0042, depth=0.006)
bmesh.ops.rotate(bm, verts=res["verts"], cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, "Z") @ Matrix.Rotation(math.pi / 2, 3, "Y"))
bmesh.ops.rotate(bm, verts=res["verts"], cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, "X"))
bmesh.ops.translate(bm, vec=(0.0125, LH / 2 + 0.008, 0.0), verts=res["verts"])
for fc in {fc for v in res["verts"] for fc in v.link_faces}:
    fc.material_index = 1
body = obj("LighterBody", bm, [chrome, steel], centre)

# lid: hinged at the body's top edge on the -X side (wrist side), pivot on its axis
hinge = centre + f * (-LW / 2) + up * (LH / 2)
bm = bmesh.new()
bevelled(bm, (0.0, 0.0, -LD / 2), (LW, LID_H, LD / 2), 0.004)
lid = obj("LighterLid", bm, [chrome], hinge)

anchor = bpy.data.objects.new("FlameAnchor", None)
bpy.context.scene.collection.objects.link(anchor)
anchor.matrix_world = Matrix.Translation(centre + up * (LH / 2 + 0.016) + f * (-0.001)) @ Lb.to_4x4()

# ---------------------------------------------------------------- re-frame and export
# Godot frame: fingers -Z, palm +X, knuckle line +Y. Blender (x, y, z) = Godot (x, -z, y).
gf = Vector((0, 1, 0))     # Godot -Z  -> Blender +Y
gu = Vector((0, 0, 1))     # Godot +Y  -> Blender +Z
gn = Vector((1, 0, 0))     # Godot +X  -> Blender +X
R = Matrix((gf, gu, gn)).transposed() @ Matrix((f, up, n))      # maps (f, up, n) onto (gf, gu, gn)
T = R.to_4x4() @ Matrix.Translation(-W)
for ob in (hand, cuff, body, lid, anchor):
    ob.matrix_world = T @ ob.matrix_world
for ob in (hand, cuff):
    ob.data.transform(ob.matrix_world)
    ob.matrix_world = Matrix.Identity(4)
    for p in ob.data.polygons:
        p.use_smooth = True

for o in list(bpy.context.scene.objects):
    if o not in (hand, cuff, body, lid, anchor):
        bpy.data.objects.remove(o, do_unlink=True)

if PREVIEW:
    scn = bpy.context.scene
    scn.render.engine = "CYCLES"
    scn.cycles.samples = 24
    scn.cycles.device = "CPU"
    scn.render.resolution_x = 640
    scn.render.resolution_y = 400
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    scn.collection.objects.link(cam)
    scn.camera = cam
    # first-person-ish: from behind and left of the hand, looking at the lighter
    target = Vector((0.0, 0.07, 0.05))
    cam.location = Vector((-0.28, -0.32, 0.16))
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 35
    light = bpy.data.objects.new("L", bpy.data.lights.new("L", "POINT"))
    light.data.energy = 6.0
    light.location = Vector((-0.1, -0.05, 0.3))
    scn.collection.objects.link(light)
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.3
    scn.world = w
    scn.render.filepath = PREVIEW
    bpy.ops.render.render(write_still=True)

bpy.ops.object.select_all(action="DESELECT")
for ob in (hand, cuff, body, lid, anchor):
    ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_apply=True, export_yup=True,
                          export_materials="EXPORT", export_image_format="AUTO", export_tangents=True)
print("exported", OUT, len(hand.data.vertices), len(cuff.data.vertices))
