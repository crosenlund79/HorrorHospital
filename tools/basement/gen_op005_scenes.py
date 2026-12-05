"""Writes src/elevator/elevator.tscn and src/basement/basement.tscn (Operation 005).

The geometry comes from tools/blender/build_op005.py; each part is wired by
src/environment/room.gd (collision, Steam Audio acoustic geometry). Props are the
CC0 models already used in the ward. Run from the project root: python3 tools/basement/gen_op005_scenes.py
"""
import math
import os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")


def xform(x, y, z, yaw_deg=0.0, roll_deg=0.0):
    """Transform3D text: yaw about Y, then an optional tilt (roll) about the local Z."""
    cy, sy = math.cos(math.radians(yaw_deg)), math.sin(math.radians(yaw_deg))
    cr, sr = math.cos(math.radians(roll_deg)), math.sin(math.radians(roll_deg))
    # R = Ry * Rz ; columns x, y, z
    xx, xy, xz = cy * cr, sr, -sy * cr
    yx, yy, yz = -cy * sr, cr, sy * sr
    zx, zy, zz = sy, 0.0, cy
    return "Transform3D(%g, %g, %g, %g, %g, %g, %g, %g, %g, %g, %g, %g)" % (
        xx, yx, zx, xy, yy, zy, xz, yz, zz, x, y, z)


def elevator():
    s = '''[gd_scene load_steps=8 format=3]

[ext_resource type="Script" path="res://src/elevator/elevator.gd" id="1"]
[ext_resource type="Script" path="res://src/environment/room.gd" id="2"]
[ext_resource type="PackedScene" path="res://assets/models/elev_shaft.glb" id="3"]
[ext_resource type="PackedScene" path="res://assets/models/elev_car.glb" id="4"]
[ext_resource type="PackedScene" path="res://assets/models/elev_landing.glb" id="5"]
[ext_resource type="Script" path="res://src/elevator/elevator_hands_encounter.gd" id="6"]

[node name="Elevator" type="Node3D"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 6.5, 0, 1.1)
script = ExtResource("1")

[node name="Shaft" type="Node3D" parent="."]
script = ExtResource("2")

[node name="Model" parent="Shaft" instance=ExtResource("3")]

[node name="Car" type="Node3D" parent="."]
script = ExtResource("2")

[node name="Model" parent="Car" instance=ExtResource("4")]

[node name="LandingWard" type="Node3D" parent="."]
script = ExtResource("2")

[node name="Model" parent="LandingWard" instance=ExtResource("5")]

[node name="LandingBasement" type="Node3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, -14.4, 0)
script = ExtResource("2")

[node name="Model" parent="LandingBasement" instance=ExtResource("5")]

[node name="ElevatorHands" type="Node3D" parent="."]
script = ExtResource("6")
'''
    open(os.path.join(ROOT, "src/elevator/elevator.tscn"), "w").write(s)


MODELS = {
    "bed": "res://assets/models/old_bed_frame/old_bed_frame.gltf",
    "wheelchair": "res://assets/models/wheelchair_01/wheelchair_01.gltf",
    "box": "res://assets/models/cardboard_box_01/cardboard_box_01.gltf",
    "trash": "res://assets/models/metal_trash_can/metal_trash_can.gltf",
    "cart": "res://assets/models/industrial_storage_cart/industrial_storage_cart.gltf",
    "rack": "res://assets/models/worn_metal_rack/worn_metal_rack.gltf",
    "stool": "res://assets/models/metal_stool_02/metal_stool_02.gltf",
    "desk": "res://assets/models/metal_office_desk/metal_office_desk.gltf",
    "mattress": "res://assets/models/mattress.glb",
}
ACOUSTIC = {"bed": "metal", "wheelchair": "metal", "box": "fabric", "trash": "metal", "cart": "metal", "rack": "metal",
            "stool": "metal", "desk": "metal", "mattress": "fabric"}
# name, model, x, y, z, yaw, roll
PROPS = [
    # storage: racks along the west wall, beds stacked and leaning, a wheelchair
    ("StoreRack0", "rack", -13.62, 0.0, 1.1, 90, 0), ("StoreRack1", "rack", -13.62, 0.0, 2.25, 90, 0),
    ("StoreRack2", "rack", -13.62, 0.0, 3.4, 88, 0),
    ("StoreBox0", "box", -13.5, 0.62, 1.05, 80, 0), ("StoreBox1", "box", -13.55, 1.32, 2.3, 95, 0),
    ("StoreBox2", "box", -12.6, 0.17, 4.5, 20, 0), ("StoreBox3", "box", -12.2, 0.17, 4.55, -12, 0),
    ("StoreBox4", "box", -12.4, 0.51, 4.5, 8, 0),
    ("StoreBed0", "bed", -9.6, 0.0, 3.6, 12, 0), ("StoreBed1", "bed", -8.0, 0.0, 1.6, 84, 0),
    ("StoreMattress", "mattress", -7.62, 0.95, 3.6, 90, 76),
    ("StoreWheelchair", "wheelchair", -11.6, 0.0, 0.9, 150, 0),
    # laundry
    ("LaundryCart", "cart", -3.3, 0.0, -6.6, 4, 0), ("LaundryTrash", "trash", -8.5, 0.07, -2.95, 0, 0),
    ("LaundryStool", "stool", -4.0, 0.0, -3.0, 30, 0), ("LaundryBox", "box", -8.4, 0.17, -5.3, 40, 0),
    # electrical
    ("ElecDesk", "desk", 2.3, 0.0, -2.95, 180, 0), ("ElecStool", "stool", 1.2, 0.0, -3.7, 70, 0),
    # corridor and lobby
    ("CorrBox0", "box", -6.2, 0.17, -1.9, 15, 0), ("CorrBox1", "box", -12.6, 0.17, -0.55, -30, 0),
    ("CorrTrash", "trash", 2.9, 0.07, -0.5, 0, 0), ("CorrWheelchair", "wheelchair", -9.0, 0.0, -1.75, -70, 0),
    ("LobbyBed", "bed", 4.25, 0.0, -1.0, 90, 0), ("LobbyTrash", "trash", 8.0, 0.07, -2.25, 0, 0),
]


def basement():
    ids = {}
    ext = ['[ext_resource type="Script" path="res://src/basement/basement.gd" id="1"]',
           '[ext_resource type="Script" path="res://src/environment/room.gd" id="2"]',
           '[ext_resource type="PackedScene" path="res://assets/models/basement_shell.glb" id="3"]']
    for i, (k, p) in enumerate(MODELS.items(), 4):
        ids[k] = i
        ext.append('[ext_resource type="PackedScene" path="%s" id="%d"]' % (p, i))
    paths = ", ".join('NodePath("Props/%s")' % p[0] for p in PROPS)
    acoustics = ",\n".join('"%s": "%s"' % (p[0], ACOUSTIC[p[1]]) for p in PROPS)
    s = '[gd_scene load_steps=%d format=3]\n\n' % (len(ext) + 1)
    s += "\n".join(ext) + "\n\n"
    s += '''[node name="Basement" type="Node3D"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, -14.4, 0)
visible = false
script = ExtResource("1")

[node name="Level" type="Node3D" parent="."]
script = ExtResource("2")
extra_acoustics = {
%s
}
collide_props = Array[NodePath]([%s])

[node name="Shell" parent="Level" instance=ExtResource("3")]

[node name="Props" type="Node3D" parent="Level"]
''' % (acoustics, paths)
    for (name, model, x, y, z, yaw, roll) in PROPS:
        s += '\n[node name="%s" parent="Level/Props" instance=ExtResource("%d")]\ntransform = %s\n' % (
            name, ids[model], xform(x, y, z, yaw, roll))
    open(os.path.join(ROOT, "src/basement/basement.tscn"), "w").write(s)


elevator()
basement()
print("scenes written")
