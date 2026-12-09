"""Builds Claire's fixed partial hands (Operation 014) from her own MPFB model.

Run:  <python-with-bpy> tools/blender/build_fixed_hands.py <output.glb> [preview.png]

The first-person view never draws her full body (Operation 014); where a hand must be
seen it is one of these fixed, posed partial hands (no forearm, no IK), like the lighter
hand (build_lighter_hand.py):
  HandGrip_L - the left hand closed loosely around the antique camera's side;
  HandRest_L, HandRest_R - relaxed hands resting palm down (the cabin desk).
Each comes with a short piece of the sweater cuff (Cuff_<name>).

Output frame of every hand (Godot axes): origin at the wrist, fingers toward -Z, the palm
facing -Y (down), the back of the hand +Y.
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
OUT = args[0] if args else "fixed_hands.glb"
PREVIEW = args[1] if len(args) > 1 else ""

FINGERS = ("index", "middle", "ring", "pinky")
# name -> side, finger curls (proximal, middle, distal; degrees about local X), thumb (x, y, z)
POSES = {
    "HandGrip_L": ("l", {"index": (38, 52, 26), "middle": (44, 58, 28), "ring": (48, 60, 30), "pinky": (52, 58, 30)},
                   {"thumb_01": (10, -8, -14), "thumb_02": (16, 0, 0), "thumb_03": (10, 0, 0)}),
    "HandRest_L": ("l", {"index": (8, 12, 6), "middle": (11, 15, 8), "ring": (14, 17, 9), "pinky": (17, 18, 10)},
                   {"thumb_01": (2, 0, -4), "thumb_02": (4, 0, 0), "thumb_03": (4, 0, 0)}),
    "HandRest_R": ("r", {"index": (8, 12, 6), "middle": (11, 15, 8), "ring": (14, 17, 9), "pinky": (17, 18, 10)},
                   {"thumb_01": (2, 0, -4), "thumb_02": (4, 0, 0), "thumb_03": (4, 0, 0)}),
}

bpy.ops.wm.open_mainfile(filepath=SRC)
arm = bpy.data.objects["PlayerRig"]
mw = arm.matrix_world
bones = arm.data.bones


def head(n):
    return mw @ bones[n].head_local


def pose(side, curls, thumb):
    for pb in arm.pose.bones:
        pb.rotation_mode = "XYZ"
        pb.rotation_euler = (0.0, 0.0, 0.0)
    for name, angs in curls.items():
        for k, ang in enumerate(angs, 1):
            arm.pose.bones["%s_%02d_%s" % (name, k, side)].rotation_euler = (math.radians(ang), 0.0, 0.0)
    for name, (x, y, z) in thumb.items():
        arm.pose.bones["%s_%s" % (name, side)].rotation_euler = (math.radians(x), math.radians(y), math.radians(z))
    bpy.context.view_layer.update()


def extract(obj_name, keep, label):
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
    ob = bpy.data.objects.new(label, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


made = []
for label, (side, curls, thumb) in POSES.items():
    W = head("hand_" + side)
    K = sum((head("%s_01_%s" % (f_, side)) for f_ in FINGERS), Vector()) / 4
    f = (K - W).normalized()
    across = (head("index_01_" + side) - head("pinky_01_" + side))
    across = (across - f * across.dot(f)).normalized()
    n = f.cross(across).normalized()
    # the palm is the side the fingers curl to: try a curl and see where the tip goes
    pose(side, {k: (40, 40, 0) for k in FINGERS}, {})
    tip = mw @ arm.pose.bones["middle_02_" + side].tail
    if (tip - K).dot(n) < 0:
        n = -n
    palm = n
    pose(side, curls, thumb)

    def keep_skin(co, W=W, f=f):
        d = co - W
        return d.dot(f) > -0.06 and d.length < 0.22

    def keep_cuff(co, W=W, f=f):
        d = co - W
        return -0.085 < d.dot(f) < 0.012 and d.length < 0.13

    hand = extract("Body", keep_skin, label)
    cuff = extract("toigo_fisherman_sweater", keep_cuff, "Cuff_" + label)
    # Godot frame: fingers -Z (Blender +Y), palm -Y (Blender -Z); Blender X = Godot X
    tf, tp = Vector((0, 1, 0)), Vector((0, 0, -1))
    R = Matrix((tf, tp, tf.cross(tp))).transposed() @ Matrix((f, palm, f.cross(palm)))
    T = R.to_4x4() @ Matrix.Translation(-W)
    for ob in (hand, cuff):
        ob.data.transform(T)
        ob.matrix_world = Matrix.Identity(4)
        for p in ob.data.polygons:
            p.use_smooth = True
        made.append(ob)

for o in list(bpy.context.scene.objects):
    if o not in made:
        bpy.data.objects.remove(o, do_unlink=True)

if PREVIEW:
    scn = bpy.context.scene
    scn.render.engine = "CYCLES"
    scn.cycles.samples = 16
    scn.cycles.device = "CPU"
    scn.render.resolution_x = 900
    scn.render.resolution_y = 360
    # side by side for the preview only (moved back before export)
    offs = {"HandGrip_L": -0.25, "HandRest_L": 0.0, "HandRest_R": 0.25}
    for ob in made:
        ob.location.x = offs[ob.name.replace("Cuff_", "")]
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    scn.collection.objects.link(cam)
    scn.camera = cam
    cam.location = Vector((0.0, -0.05, 0.62))      # above, looking down at the backs of the hands
    cam.rotation_euler = (0.0, 0.0, 0.0)
    cam.data.lens = 30
    light = bpy.data.objects.new("L", bpy.data.lights.new("L", "SUN"))
    light.data.energy = 3.0
    light.rotation_euler = (0.4, 0.2, 0.0)
    scn.collection.objects.link(light)
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.4
    scn.world = w
    scn.render.filepath = PREVIEW
    bpy.ops.render.render(write_still=True)
    for ob in made:
        ob.location.x = 0.0

bpy.ops.object.select_all(action="DESELECT")
for ob in made:
    ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_apply=True, export_yup=True,
                          export_materials="EXPORT", export_image_format="AUTO", export_tangents=True)
print("exported", OUT, [(o.name, len(o.data.vertices)) for o in made])
