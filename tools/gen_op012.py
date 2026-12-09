"""Operation 012: generates src/childrens_ward/childrens_ward.tscn (the children's ward:
placement of the props, lights, doors, electrics, sound, probes, decals and the ward's
haunting). Geometry: tools/blender/build_op012.py. World space (the scene sits at the
origin of main.tscn, like the Operation 001 ward)."""
import math
import os

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "src", "childrens_ward", "childrens_ward.tscn")

ext, subs, nodes = [], [], []


def E(t, p):
    for i, (tt, pp) in enumerate(ext):
        if pp == p:
            return 'ExtResource("%d")' % (i + 1)
    ext.append((t, p))
    return 'ExtResource("%d")' % len(ext)


_sid = [0]


def S(kind, body):
    _sid[0] += 1
    sid = "s%d" % _sid[0]
    subs.append('[sub_resource type="%s" id="%s"]\n%s\n' % (kind, sid, body))
    return 'SubResource("%s")' % sid


def mat3_mul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)] for i in range(3)]


def rot_y(deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return [[c, 0, s], [0, 1, 0], [-s, 0, c]]


def rot_x(deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return [[1, 0, 0], [0, c, -s], [0, s, c]]


def rot_z(deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return [[c, -s, 0], [s, c, 0], [0, 0, 1]]


def scale(m, k):
    return [[v * k for v in row] for row in m]


def TR(pos, m=None):
    m = m or [[1, 0, 0], [0, 1, 0], [0, 0, 1]]
    rows = [m[0][0], m[0][1], m[0][2], m[1][0], m[1][1], m[1][2], m[2][0], m[2][1], m[2][2]]
    return "Transform3D(%s)" % ", ".join("%.6g" % v for v in rows + list(pos))


def look_basis(d):
    l = math.sqrt(sum(v * v for v in d))
    zx, zy, zz = (-d[0] / l, -d[1] / l, -d[2] / l)
    xx, xz = zz, -zx
    lx = math.sqrt(xx * xx + xz * xz) or 1.0
    xx, xz = xx / lx, xz / lx
    xy = 0.0
    yx, yy, yz = (zy * xz - zz * xy, zz * xx - zx * xz, zx * xy - zy * xx)
    return [[xx, yx, zx], [xy, yy, zy], [xz, yz, zz]]


def node(name, typ=None, parent=".", inst=None, props=None, script=None):
    head = '[node name="%s"' % name
    if typ:
        head += ' type="%s"' % typ
    if parent is not None:
        head += ' parent="%s"' % parent
    if inst:
        head += " instance=%s" % inst
    head += "]"
    lines = [head]
    if script:
        lines.append("script = %s" % script)
    for k, v in (props or {}).items():
        lines.append("%s = %s" % (k, v))
    nodes.append("\n".join(lines) + "\n")


def col(c):
    return "Color(%g, %g, %g, 1)" % c


def V3(v):
    return "Vector3(%g, %g, %g)" % tuple(v)


def PV3(pts):
    return "PackedVector3Array(%s)" % ", ".join("%g, %g, %g" % tuple(p) for p in pts)


ROOM = E("Script", "res://src/environment/room.gd")
SHELL = E("PackedScene", "res://assets/models/cw_shell.glb")
EMIT = E("Script", "res://src/audio/spatial_emitter.gd")
GLASS_SRC = E("Resource", "res://assets/audio/steam_glass_source.tres")
EXT_SRC = E("Resource", "res://assets/audio/steam_exterior_source.tres")
INT_SRC = E("Resource", "res://assets/audio/steam_interior_source.tres")


def GLB(n):
    return E("PackedScene", "res://assets/models/%s.glb" % n)


def M(n):
    return E("PackedScene", "res://assets/models/%s/%s.gltf" % (n, n))


# ------------------------------------------------------------------ props
props = []        # (name, scene, pos, basis, acoustic, collide, extra props)


def P(name, scene, pos, yaw=0.0, acoustic=None, collide=False, basis=None, k=1.0, extra=None):
    b = basis if basis else rot_y(yaw)
    if k != 1.0:
        b = scale(b, k)
    props.append((name, scene, pos, b, acoustic, collide, extra or {}))


COT, COT_BARE = GLB("cot"), GLB("cot_bare")
BED, BED_BARE = GLB("child_bed"), GLB("child_bed_bare")
NS = M("painted_wooden_nightstand")

# -- the dormitory: eight cots in two rows, heads to the walls; one pushed into the aisle
for i, (x, kind) in enumerate(((-16.0, COT), (-13.9, COT_BARE), (-11.8, COT), (-9.7, COT))):
    P("DormCotN%d" % i, kind, (x, 0, -5.85), -90 + (3 if i == 1 else 0), "metal", True)
for i, (x, kind) in enumerate(((-16.0, COT_BARE), (-10.7, COT), (-9.3, COT))):
    P("DormCotS%d" % i, kind, (x, 0, -2.05), 90 + (-4 if i == 0 else 0), "metal", True)
P("DormCotAskew", COT_BARE, (-14.7, 0, -2.95), 58, "metal", True)
P("DormLocker0", NS, (-15.05, 0, -6.3), 0, "wood", True, k=0.82)
P("DormLocker1", NS, (-10.75, 0, -6.3), 0, "wood", True, k=0.82)
P("DormLocker2", NS, (-9.95, 0, -1.55), 180, "wood", True, k=0.82)
P("DormChair", GLB("chair_wood"), (-16.5, 0, -4.2), 120, "wood", False)
P("DormSlippers0", GLB("shoes"), (-13.85, 0, -4.85), 80, k=0.55)
P("DormSlippers1", GLB("shoes"), (-10.6, 0, -2.95), -100, k=0.5)
P("DormBlocks", GLB("toy_blocks_pile"), (-12.6, 0, -4.6), 30)
P("DormPapers", GLB("papers"), (-15.6, 0, -4.4), 70)
P("DormDoll", GLB("doll"), (-9.55, 0.53, -5.6), 200)
# a mobile over the cot by the second window
node_mobiles = [("DormMobile", (-11.8, 3.0, -5.85)), ("Side1Mobile", (-14.79, 3.0, 2.6))]

# -- the playroom
P("RockingHorse", None, (-23.0, 0, -4.6), 20)        # built below (pivot)
P("PlayTable", GLB("small_table"), (-21.6, 0, -3.4), 0, "wood", True)
P("PlayChair0", GLB("small_chair"), (-22.2, 0, -3.42), 92, "wood")
P("PlayChair1", GLB("small_chair_red"), (-21.0, 0, -2.95), -95, "wood")
P("PlayChair2", GLB("small_chair"), (-21.62, 0, -3.98), 4, "wood")
P("PlayChairFallen", GLB("small_chair_red"), (-21.55, 0.15, -2.62),
  basis=mat3_mul(rot_y(160), rot_x(-88)), acoustic="wood")
P("PlayShelf", GLB("toy_shelf"), (-23.05, 0, -1.42), 180, "wood", True)
P("PlayShelfDoll", GLB("doll"), (-23.3, 0.99, -1.44), 180)
P("PlayShelfBlocks", GLB("toy_block"), (-22.75, 0.38, -1.45), 30)
P("PlayShelfBlocks2", GLB("toy_block"), (-22.68, 0.38, -1.52), 10)
P("PlayShelfTrain", GLB("toy_train"), (-22.9, 0.69, -1.45), 180)
P("Blackboard", GLB("blackboard"), (-20.35, 0, -5.75), -25, "wood", True)
P("ToyBox", GLB("toy_box"), (-23.55, 0, -2.6), 90, "wood", True)
P("PlayBlocks", GLB("toy_blocks_pile"), (-20.6, 0, -2.62), 0)
P("PlayTrain", GLB("toy_train"), (-21.2, 0, -4.9), 40)
P("PlayBlockLoose0", GLB("toy_block"), (-21.75, 0.51, -3.3), 15)
P("PlayBlockLoose1", GLB("toy_block"), (-21.45, 0.51, -3.48), 62)
P("PlayBlockLoose2", GLB("toy_block"), (-20.15, 0, -3.65), 37)

# -- observation station
P("ObsDesk", M("metal_office_desk"), (-18.25, 0, -6.12), 0, "metal", True)
P("ObsStool", M("metal_stool_02"), (-18.0, 0, -5.3), 35, "metal")
P("ObsCabinet", GLB("filing_cabinet"), (-19.12, 0, -4.1), 90, None, True)
P("ObsClipboard", M("clipboard"), (-18.5, 0.788, -6.0), 10)
P("ObsFolders", GLB("folders"), (-17.95, 0.788, -6.2), -20)
P("ObsCounterPapers", GLB("papers"), (-17.7, 0.92, -1.36), 0, k=0.45)
P("ObsFloorPapers", GLB("papers"), (-18.4, 0, -2.6), 120)

# -- side room 1: the crib, the drawings, a chair turned to the crib
P("Side1Crib", GLB("crib"), (-14.79, 0, 2.6), 90, "wood", True)
P("Side1Chair", GLB("chair_wood"), (-13.4, 0, 2.55), -95, "wood")
P("Side1Table", GLB("small_table"), (-13.1, 0, 4.05), 0, "wood", True, k=0.8)
P("Side1Papers", GLB("papers"), (-13.6, 0, 3.5), 200, k=0.7)

# -- side room 2: the bed (the drawing under it: see Haunting/UnderBed)
P("Side2Bed", BED, (-15.85, 0, 3.69), 90, "metal", True)
P("Side2Locker", NS, (-17.75, 0, 4.25), 180, "wood", True, k=0.82)
P("Side2Slippers", GLB("shoes"), (-16.5, 0, 2.75), 15, k=0.5)
P("Side2Suitcase", GLB("suitcase"), (-17.65, 0, 1.6), -10, k=0.7)

# -- side room 3: the oxygen tent, window boarded; dark
P("Side3Bed", BED_BARE, (-20.1, 0, 3.6), 0, "metal", True)
P("Side3Tent", GLB("oxygen_tent"), (-19.8, 0, 3.6), 0, "metal")
P("Side3Chair", GLB("chair_wood"), (-18.75, 0, 2.3), -140, "wood")

# -- the store: racks, boxes, a pram, belongings nobody came back for
RACK = M("worn_metal_rack")
BOX = M("cardboard_box_01")
P("StoreRack0", RACK, (-23.65, 0, 2.4), 90, "metal", True)
P("StoreRack1", RACK, (-23.65, 0, 3.8), 90, "metal", True)
P("StoreBox0", BOX, (-21.5, 0, 4.3), 12, "wood", True)
P("StoreBox1", BOX, (-21.55, 0.335, 4.28), -8, "wood")
P("StoreBox2", BOX, (-22.2, 0, 4.35), 40, "wood", True)
P("StorePram", GLB("pram"), (-22.06, 0, 2.2), 70, "wood", True)
P("StoreToyBox", GLB("toy_box"), (-21.75, 0, 3.4), -90, "wood", True)
P("StoreSuitcase0", GLB("suitcase"), (-23.6, 0.42, 2.3), 90, k=0.8)
P("StoreSuitcase1", GLB("suitcase"), (-23.5, 0, 4.3), 70, k=0.7)
P("StoreShoes0", GLB("shoes"), (-22.9, 0, 4.4), 10, k=0.5)
P("StoreShoes1", GLB("shoes"), (-23.65, 1.02, 3.7), 95, k=0.5)
P("StoreDoll", GLB("doll"), (-23.62, 0.74, 3.95), 90)
for i, (x, y, z, yaw) in enumerate(((-23.7, 0.74, 2.6, 90), (-23.62, 1.3, 3.6, 75), (-21.95, 0.4, 3.32, 180),
                                    (-22.1, 0.0, 4.05, 30), (-23.68, 0.18, 3.95, 110))):
    P("StoreTeddy%d" % i, GLB("teddy"), (x, y, z), yaw, k=0.9 + 0.08 * (i % 3))
P("StoreMattresses", GLB("mattress"), (-21.17, 0.34, 2.23), basis=scale(mat3_mul(rot_y(0), rot_z(90)), 0.8))
P("StoreMattresses2", GLB("mattress"), (-21.36, 0.34, 2.27), basis=scale(mat3_mul(rot_y(2), rot_z(84)), 0.8))
P("StoreCot", COT_BARE, (-22.95, 0.71, 4.45), basis=mat3_mul(rot_y(0), rot_z(90)), acoustic="metal")

# -- the bathroom
for i, (x, z) in enumerate(((-11.5, 4.2), (-11.1, 4.3), (-10.75, 3.95))):
    P("Potty%d" % i, GLB("potty"), (x, 0, z), 40 * i)

# -- corridor
P("CorridorPram", GLB("pram"), (-17.7, 0, 0.6), 185, "wood", True)
P("CorridorWheelchair", M("wheelchair_01"), (-22.6, 0, -0.55), 70, "metal", True)
P("CorridorCart", M("industrial_storage_cart"), (-10.9, 0, -0.75), 0, "metal", True)
P("CorridorBox", BOX, (-23.6, 0, 0.75), 20, "wood", True)
P("CorridorPapers", GLB("papers"), (-15.6, 0, 0.3), 30, k=0.8)
P("CorridorBlock", GLB("toy_block"), (-12.1, 0, -0.35), 25)

# ------------------------------------------------------------------ scene
node("ChildrensWard", "Node3D", None, script=ROOM, props={
    "extra_acoustics": "{\n" + ",\n".join('"%s": "%s"' % (n, a) for (n, _, _, _, a, _, _) in props if a) + "\n}",
    "collide_props": "Array[NodePath]([%s])" % ", ".join('NodePath("Props/%s")' % n for (n, s, _, _, a, c, _) in props
                                                         if c and s is not None),
})
node("Shell", parent=".", inst=SHELL)
node("Props", "Node3D")
for (name, scene, pos, basis, acoustic, collide, extra) in props:
    if scene is None:
        continue
    pr = {"transform": TR(pos, basis)}
    pr.update(extra)
    node(name, parent="Props", inst=scene, props=pr)

# the rocking horse: rocks about its rockers' centre (ROCK_R above the floor)
ROCK_R = 1.3
x, y, z = [p for p in props if p[0] == "RockingHorse"][0][2]
node("RockingHorse", "Node3D", "Props", script=E("Script", "res://src/childrens_ward/rocking_horse.gd"), props={
    "transform": TR((x, y, z), rot_y(20)), "rocker_radius": "%g" % ROCK_R})
node("Pivot", "Node3D", "Props/RockingHorse", props={"transform": TR((0, ROCK_R, 0))})
node("Model", parent="Props/RockingHorse/Pivot", inst=GLB("rocking_horse"), props={"transform": TR((0, -ROCK_R, 0))})
for n, pos in node_mobiles:
    node(n, "Node3D", "Props", script=E("Script", "res://src/childrens_ward/mobile_turn.gd"), props={
        "transform": TR(pos)})
    node("Model", parent="Props/" + n, inst=GLB("mobile"))

# ------------------------------------------------------------------ probes
ROOMS = {"Corridor": (-24.0, -8.38, -1.1, 1.1), "Dorm": (-16.9, -8.38, -6.6, -1.25), "Obs": (-19.4, -17.05, -6.6, -1.25),
         "Play": (-24.0, -19.55, -6.6, -1.25), "Bath": (-12.3, -8.38, 1.25, 4.6), "Side1": (-15.2, -12.45, 1.25, 4.6),
         "Side2": (-18.1, -15.35, 1.25, 4.6), "Side3": (-21.0, -18.25, 1.25, 4.6), "Store": (-24.0, -21.15, 1.25, 4.6)}
node("Probes", "Node3D")
for name, (x0, x1, z0, z1) in ROOMS.items():
    node(name, "ReflectionProbe", "Probes", props={
        "transform": TR(((x0 + x1) / 2, 1.5, (z0 + z1) / 2)), "update_mode": "0",
        "size": "Vector3(%g, 3, %g)" % (x1 - x0, z1 - z0), "box_projection": "true", "interior": "true",
        "enable_shadows": "false", "max_distance": "20.0", "ambient_mode": "0"})

# ------------------------------------------------------------------ light
WINDOWS = {
    "Dorm0": ("north", -14.7, 1.5, 0.9, 2.5), "Dorm1": ("north", -10.6, 1.5, 0.9, 2.5),
    "Play": ("north", -21.8, 1.5, 0.9, 2.5), "Side1": ("south", -13.82, 1.0, 0.9, 2.4),
    "Side2": ("south", -16.72, 1.0, 0.9, 2.4), "Side3": ("south", -19.62, 1.0, 0.9, 2.4),
    "Bath": ("south", -10.35, 0.9, 1.6, 2.45), "End": ("west", 0.0, 1.2, 0.9, 2.5),
}
GLASS = {"north": -6.82, "south": 4.82, "west": -24.22}
FADE = {"distance_fade_enabled": "true", "distance_fade_begin": "15.0", "distance_fade_shadow": "9.0",
        "distance_fade_length": "4.0"}
node("Lights", "Node3D")
MOON_DIR = (0.22, -0.6, 1.0)
for name in ("Dorm0", "Dorm1", "Play"):
    wall, c, width, y0, y1 = WINDOWS[name]
    l = math.sqrt(sum(v * v for v in MOON_DIR))
    d = [v / l for v in MOON_DIR]
    target = (c, (y0 + y1) / 2, -6.82)
    pos = tuple(target[i] - d[i] * 5.0 for i in range(3))
    pr = {"transform": TR(pos, look_basis(d)), "light_color": col((0.55, 0.64, 0.9)),
          "light_energy": "4.6", "light_indirect_energy": "1.0", "light_cull_mask": "1048573",
          "light_volumetric_fog_energy": "%g" % (1.0 if name == "Dorm1" else 0.0), "light_size": "0.06",
          "shadow_enabled": "true", "shadow_blur": "0.8", "shadow_bias": "0.03", "spot_range": "11.0",
          "spot_attenuation": "0.4", "spot_angle": "13.0", "spot_angle_attenuation": "0.6"}
    pr.update(FADE)
    node("Moon" + name, "SpotLight3D", "Lights", props=pr)
# the soft sky through each window (boarded side room 3 gets only slits of it)
SKY = {"Dorm0": 0.85, "Dorm1": 0.85, "Play": 0.9, "Side1": 0.7, "Side2": 0.55, "End": 0.9}
for name, energy in SKY.items():
    wall, c, width, y0, y1 = WINDOWS[name]
    inward = {"north": (0, 0, 1), "south": (0, 0, -1), "west": (1, 0, 0)}[wall]
    g = GLASS[wall]
    base = (c, 0, g) if wall != "west" else (g, 0, c)
    pos = (base[0] + inward[0] * 0.3, (y0 + y1) / 2 + 0.45, base[2] + inward[2] * 0.3)
    d = (inward[0], -0.5, inward[2])
    pr = {"transform": TR(pos, look_basis(d)), "light_color": col((0.56, 0.64, 0.82)),
          "light_energy": "%g" % energy, "light_indirect_energy": "0.8", "light_cull_mask": "1048573",
          "light_volumetric_fog_energy": "0.0", "light_size": "0.9", "shadow_enabled": "true", "shadow_blur": "2.5",
          "spot_range": "8.0", "spot_attenuation": "1.2", "spot_angle": "58.0", "spot_angle_attenuation": "1.2"}
    pr.update(FADE)
    node("SkyGlow" + name, "SpotLight3D", "Lights", props=pr)
# the frosted bathroom pane: a soft shadowed fill
node("BathWindowDiffuse", "OmniLight3D", "Lights", props={
    "transform": TR((-10.35, 2.05, 4.35)), "light_color": col((0.56, 0.64, 0.82)), "light_energy": "0.14",
    "light_indirect_energy": "0.6", "light_cull_mask": "1048573", "light_volumetric_fog_energy": "0.0",
    "light_size": "0.8", "shadow_enabled": "true", "shadow_blur": "3.0", "omni_range": "4.0", "omni_attenuation": "1.4",
    "distance_fade_enabled": "true", "distance_fade_begin": "12.0", "distance_fade_shadow": "7.0",
    "distance_fade_length": "3.0"})
# side room 3: cold light through the gaps between the boards (thin, cheap)
node("Side3BoardGlow", "SpotLight3D", "Lights", props={
    "transform": TR((-19.62, 1.7, 4.5), look_basis((0, -0.35, -1))), "light_color": col((0.56, 0.64, 0.82)),
    "light_energy": "0.35", "light_cull_mask": "1048573", "light_volumetric_fog_energy": "0.6", "shadow_enabled": "true",
    "shadow_blur": "0.5", "spot_range": "5.0", "spot_attenuation": "1.0", "spot_angle": "35.0",
    "spot_angle_attenuation": "1.0", "distance_fade_enabled": "true", "distance_fade_begin": "12.0",
    "distance_fade_shadow": "7.0", "distance_fade_length": "3.0"})
# the warm sodium street light far outside the west window (light only; nothing visible)
node("StreetGlow", "SpotLight3D", "Lights", props={
    "transform": TR((-30.0, 3.15, 0.3), look_basis((1.0, -0.25, 0.0))), "light_color": col((1.0, 0.72, 0.48)),
    "light_energy": "1.1", "light_indirect_energy": "0.8", "light_cull_mask": "1048573",
    "light_volumetric_fog_energy": "0.35", "light_size": "0.6", "shadow_enabled": "true", "shadow_blur": "2.0",
    "spot_range": "18.0", "spot_attenuation": "1.1", "spot_angle": "30.0", "spot_angle_attenuation": "1.4",
    "distance_fade_enabled": "true", "distance_fade_begin": "22.0", "distance_fade_shadow": "14.0",
    "distance_fade_length": "4.0"})
# moonlit rooms carrying out through their doors (no shadows)
for i, (x, z) in enumerate([(-12.7, -0.85), (-20.75, -0.85), (-13.875, 0.85)]):
    node("DoorSpill%d" % i, "OmniLight3D", "Lights", props={
        "transform": TR((x, 1.7, z)), "light_color": col((0.56, 0.64, 0.84)), "light_energy": "0.26",
        "light_indirect_energy": "0.5", "light_specular": "0.3", "light_cull_mask": "1048573",
        "light_volumetric_fog_energy": "0.0", "omni_range": "2.6", "omni_attenuation": "1.6"})

zone = S("BoxShape3D", "size = Vector3(15.7, 3.2, 11.3)")
node("NativeReverbZone", "Area3D", props={
    "transform": TR((-16.2, 1.5, -1.0)), "collision_layer": "524288", "collision_mask": "0", "monitoring": "false",
    "reverb_bus_enabled": "true", "reverb_bus_name": '&"NativeRoom"', "reverb_bus_amount": "0.6",
    "reverb_bus_uniformity": "0.35"})
node("Shape", "CollisionShape3D", "NativeReverbZone", props={"shape": zone})

# ------------------------------------------------------------------ doors
DOOR = E("Script", "res://src/props/door.gd")
LEAVES = GLB("cw_door_leaves")
# name: leaf, hinge (x, z), yaw, opening sign, open angle, initial angle, route waypoint
DOORS = {
    "CWEntryL": ("CWEntryL", (-8.19, -0.745), -90, -1, 95, 88, "KDoor"),
    "CWEntryR": ("CWEntryR", (-8.19, 0.745), -90, 1, 95, 55, "KDoor"),
    "CWDormL": ("CWDormL", (-13.385, -1.28), 0, 1, 92, 70, "DDorm"),
    "CWDormR": ("CWDormR", (-12.015, -1.28), 0, -1, 92, 85, "DDorm"),
    "CWObs": ("CWVision", (-19.235, -1.28), 0, 1, 95, 90, "DObs"),
    "CWPlay": ("CWSingle", (-21.185, -1.28), 0, 1, 95, 75, "DPlay"),
    "CWBath": ("CWSingle", (-10.885, 1.28), 0, -1, 100, 95, "DCBath"),
    "CWSide1": ("CWVision", (-14.285, 1.28), 0, -1, 95, 80, "DSide1"),
    "CWSide2": ("CWVision", (-17.185, 1.28), 0, -1, 95, 72, "DSide2"),
    "CWSide3": ("CWVision", (-20.085, 1.28), 0, -1, 95, 62, "DSide3"),
    "CWStore": ("CWSingle", (-22.985, 1.28), 0, -1, 95, 76, "DStore"),
}
node("Doors", "Node3D")
for n, (leaf, (x, z), yaw, sign, ang, init, wp) in DOORS.items():
    node(n, "Node3D", "Doors", script=DOOR, props={
        "transform": TR((x, 0, z), rot_y(yaw)), "leaf_name": '"%s"' % leaf, "leaves_scene": LEAVES,
        "open_sign": "%g" % sign, "open_angle_deg": "%g" % ang, "initial_angle_deg": "%g" % init,
        "nav_waypoint": '"%s"' % wp})

# ------------------------------------------------------------------ electrics
BULB = E("Script", "res://src/props/hanging_bulb.gd")
node("Electric", "Node3D")
BULBS = {"BulbCWCorridor0": ((-13.1, 0.0), True), "BulbCWCorridor1": ((-17.3, 0.0), True),
         "BulbCWCorridor2": ((-21.0, 0.0), True), "BulbCWDorm0": ((-14.7, -3.9), True),
         "BulbCWDorm1": ((-10.6, -3.9), True), "BulbCWPlay": ((-21.8, -3.9), True),
         "BulbCWObs": ((-18.2, -3.9), False), "BulbCWBath": ((-10.3, 2.9), False),
         "BulbCWSide1": ((-13.8, 2.9), False), "BulbCWSide2": ((-16.7, 2.9), False),
         "BulbCWStore": ((-22.6, 2.9), False)}
for n, ((x, z), shaded) in BULBS.items():
    pr = {"transform": TR((x, 3.0, z))}
    if shaded:
        pr["shade"] = "true"
    node(n, "Node3D", "Electric", script=BULB, props=pr)
node("ObsDeskLamp", "Node3D", "Electric", script=E("Script", "res://src/props/fixture_lamp.gd"), props={
    "transform": TR((-18.85, 0.788, -6.2), rot_y(160)), "model": GLB("desk_lamp"),
    "color": "Color(1, 0.87, 0.72, 1)", "energy": "0.45", "light_range": "4.5", "light_reach": "3.0",
    "flicker_chance": "0.04"})

# ------------------------------------------------------------------ sound
node("Soundscape", "Node3D")
# Steam Audio has a fixed budget of simulated sources (64, shared with the ward, the pool
# and the entities): rain on the glass only at the windows that carry the room's sound
for name, (wall, c, width, y0, y1) in WINDOWS.items():
    if name in ("Side2", "Side3"):
        continue
    inward = {"north": (0, 0, 1), "south": (0, 0, -1), "west": (1, 0, 0)}[wall]
    g = GLASS[wall]
    base = (c, 0, g) if wall != "west" else (g, 0, c)
    pos = (base[0] + inward[0] * 0.04, (y0 + y1) / 2, base[2] + inward[2] * 0.04)
    node("RainOnGlass" + name, "Node3D", "Soundscape", script=EMIT, props={
        "transform": TR(pos), "sounds": 'PackedStringArray("rain_glass")', "looping": "true", "autoplay": "true",
        "volume_db": "%g" % (4.0 if name in ("Bath", "Side3") else 6.0), "steam_config": GLASS_SRC,
        "native_unit_size": "0.8", "native_volume_offset_db": "4.0"})
for name, pos in (("North0", (-17.0, 1.6, -10.5)), ("South0", (-16.0, 1.8, 8.6))):
    node("RainOutside" + name, "Node3D", "Soundscape", script=EMIT, props={
        "transform": TR(pos), "sounds": 'PackedStringArray("rain_outside")', "looping": "true", "autoplay": "true",
        "volume_db": "9.0", "steam_config": EXT_SRC, "native_unit_size": "2.0", "native_volume_offset_db": "-5.6"})
node("WindWest", "Node3D", "Soundscape", script=EMIT, props={
    "transform": TR((-28.0, 2.5, -2.0)), "sounds": 'PackedStringArray("wind")', "looping": "true", "autoplay": "true",
    "volume_db": "12.0", "steam_config": EXT_SRC, "native_unit_size": "3.0", "native_volume_offset_db": "-15.9"})
for name, pos, vol in (("DripBath", (-9.0, 0.02, 2.3), -3.0), ("DripStore", (-22.3, 0.02, 3.6), -6.0),
                       ("DripDorm", (-15.8, 0.02, -4.6), -7.0)):
    node(name, "Node3D", "Soundscape", script=EMIT, props={
        "transform": TR(pos), "sounds": 'PackedStringArray("drip")', "looping": "true", "autoplay": "true",
        "volume_db": "%g" % vol, "random_loop_offset": "true", "native_unit_size": "0.8",
        "native_volume_offset_db": "0.0", "steam_config": INT_SRC})

# ------------------------------------------------------------------ decals
DEC = {k: E("Texture2D", "res://assets/graphics/template_decal_%s.png" % k)
       for k in ("water_stain", "ceiling_leak", "mould", "streaks", "footprints", "drag_marks", "dust", "floor_stain")}
node("Decals", "Node3D")
_dn = [0]


def decal(tex, pos, axes, size, mod=1.0):
    x, y, z = axes
    rows = [[x[0], y[0], z[0]], [x[1], y[1], z[1]], [x[2], y[2], z[2]]]
    _dn[0] += 1
    node("%s%d" % (tex.title().replace("_", ""), _dn[0]), "Decal", "Decals", props={
        "transform": TR(pos, rows), "size": "Vector3(%g, %g, %g)" % size, "texture_albedo": DEC[tex],
        "modulate": "Color(1, 1, 1, %g)" % mod, "normal_fade": "0.45", "upper_fade": "0.2", "lower_fade": "0.2",
        "distance_fade_enabled": "true", "distance_fade_begin": "14.0", "distance_fade_length": "4.0", "cull_mask": "1"})


def floor_decal(tex, x, z, w, l, yaw=0.0, mod=1.0):
    c, s_ = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    decal(tex, (x, 0.05, z), ((c, 0, -s_), (0, 1, 0), (s_, 0, c)), (w, 0.3, l), mod)


def ceiling_decal(tex, x, z, w, l, mod=1.0):
    decal(tex, (x, 2.97, z), ((1, 0, 0), (0, -1, 0), (0, 0, -1)), (w, 0.3, l), mod)


def wall_decal(tex, x, y, z, n, w, h, mod=1.0):
    xa = (n[2], 0, -n[0])
    decal(tex, (x, y, z), (xa, n, (0, -1, 0)), (w, 0.3, h), mod)


floor_decal("dust", -9.0, -0.6, 1.4, 1.2, 0, 0.8)
floor_decal("water_stain", -15.4, 0.2, 1.6, 1.3, 30, 0.8)
ceiling_decal("ceiling_leak", -15.5, 0.0, 1.8, 1.5)
floor_decal("footprints", -11.5, 0.1, 0.5, 1.8, 90, 0.4)
floor_decal("drag_marks", -14.75, -3.25, 1.2, 1.4, 58, 0.7)
ceiling_decal("ceiling_leak", -15.9, -5.6, 1.4, 1.3)
floor_decal("dust", -16.2, -6.1, 1.4, 1.0, 0, 0.9)
wall_decal("streaks", -14.7 + 1.0, 1.75, -6.6, (0, 0, 1), 0.45, 1.5, 0.8)
wall_decal("mould", -16.75, 2.45, -6.6, (0, 0, 1), 0.9, 1.0)
floor_decal("floor_stain", -21.0, -5.2, 0.8, 0.7, 20, 0.7)
ceiling_decal("water_stain", -22.8, -2.4, 1.0, 0.9, 0.7)
wall_decal("mould", -24.0, 2.4, -6.0, (1, 0, 0), 1.0, 1.1)
ceiling_decal("mould", -10.4, 3.9, 1.6, 1.2)
wall_decal("streaks", -10.35, 1.0, 4.6, (0, 0, -1), 0.8, 1.1)
floor_decal("water_stain", -10.0, 3.0, 1.4, 1.2, 70, 0.8)
wall_decal("mould", -21.0 - 0.0, 2.3, 4.0, (1, 0, 0), 1.0, 1.0)
floor_decal("dust", -20.0, 2.4, 1.3, 1.1, 10, 0.9)
ceiling_decal("ceiling_leak", -22.6, 3.5, 1.3, 1.1)
floor_decal("dust", -22.4, 3.4, 1.8, 1.6, 0, 0.95)
floor_decal("floor_stain", -16.3, 3.3, 0.7, 0.6, 0, 0.6)

# ------------------------------------------------------------------ the haunting (src/childrens_ward)
CW = lambda n: E("Script", "res://src/childrens_ward/%s.gd" % n)
TRIG = E("Script", "res://src/events/event_trigger.gd")
PROP = E("Script", "res://src/props/prop_interactable.gd")
node("Haunting", "Node3D")
node("Voices", "Node3D", "Haunting", script=CW("children_ambience"))
node("Toys", "Node3D", "Haunting", script=CW("toy_shuffle"), props={
    "toys": "Array[NodePath]([%s])" % ", ".join('NodePath("../../Props/%s")' % n for n in (
        "PlayChair0", "PlayChair2", "PlayTrain", "PlayBlockLoose2", "DormBlocks", "DormDoll", "CorridorBlock",
        "PlayShelfDoll", "Side1Chair", "DormSlippers0", "StoreDoll")),
    "horse_path": 'NodePath("../../Props/RockingHorse")'})
node("Ball", "Node3D", "Haunting", script=CW("rolling_ball"), props={"transform": TR((-19.45, 0, 3.25))})
node("Spin", "Node3D", "Haunting/Ball", props={"transform": TR((0, 0.09, 0))})
node("Model", parent="Haunting/Ball/Spin", inst=GLB("ball"), props={"transform": TR((0, -0.09, 0))})
# the hand on the playroom's door frame (east jamb, corridor face)
node("Hand", "Node3D", "Haunting", script=CW("doorframe_hand"), props={
    "transform": TR((-20.312, 0.86, -1.087)), "visible": "false"})
node("Model", parent="Haunting/Hand", inst=GLB("child_hand"))
node("Teddy", "Node3D", "Haunting", script=CW("wandering_teddy"), props={
    "transform": TR((-11.85, 0.51, -5.75), rot_y(-150))})
node("Model", parent="Haunting/Teddy", inst=GLB("teddy"))
TEDDY_SPOTS = [  # name, position, yaw (the bear faces +Z)
    ("DormCot", (-11.85, 0.51, -5.75), -150), ("DormFloor", (-13.0, 0.0, -2.6), 160),
    ("PlayChair", (-21.6, 0.31, -3.98), 4), ("PlayShelf", (-22.78, 1.0, -1.42), 180),
    ("ObsDesk", (-17.85, 0.788, -6.05), 200), ("CorridorFloor", (-14.9, 0.0, 0.75), 90),
    ("CorridorEnd", (-23.6, 0.0, 0.0), 90), ("Side1Crib", (-14.75, 0.52, 2.9), 90),
    ("Side2Bed", (-15.9, 0.65, 4.2), 90), ("Side3Bed", (-20.4, 0.65, 3.7), 0),
    ("BathSill", (-9.3, 0.63, 2.4), -90), ("StoreBox", (-21.5, 0.67, 4.25), 160),
    ("DormWindow", (-10.6, 0.9, -6.42), 0), ("WardDoorway", (-7.6, 0.0, 0.45), -90),
]
# spots live outside the bear (it moves): a separate holder
node("TeddySpots", "Node3D", "Haunting")
for n, pos, yaw in TEDDY_SPOTS:
    node(n, "Marker3D", "Haunting/TeddySpots", props={"transform": TR(pos, rot_y(yaw))})
# under the bed in side room 2: a drawing sticking out; what lies there
node("UnderBed", "Node3D", "Haunting", script=CW("under_bed"), props={
    "bed_centre": V3((-15.85, 0.0, 3.69)), "kneel_at": V3((-16.85, 0.0, 3.45))})
node("Figure", parent="Haunting/UnderBed", inst=GLB("under_bed_child"), props={
    "transform": TR((-15.88, 0.0, 3.62), rot_y(90)), "visible": "false"})
node("Drawing", "Node3D", "Haunting/UnderBed", script=PROP, props={
    "transform": TR((-16.33, 0.004, 3.35), rot_y(-75)), "model": E("PackedScene", "res://src/childrens_ward/drawing_sheet.tscn"),
    "sound": '"player_hand_contact"', "zone_size": "Vector3(0.36, 0.12, 0.36)", "zone_centre": "Vector3(0, 0.03, 0)",
    "prompt": '"Pick up"'})
node("OnDrawing", "Node3D", "Haunting/UnderBed", script=TRIG, props={
    "kind": "0", "target": 'NodePath("../Drawing")'})

out = ['[gd_scene load_steps=%d format=3]' % (len(ext) + len(subs) + 1), ""]
for i, (t, p) in enumerate(ext):
    out.append('[ext_resource type="%s" path="%s" id="%d"]' % (t, p, i + 1))
out.append("")
out += subs
out += nodes
os.makedirs(os.path.dirname(OUT), exist_ok=True)
open(OUT, "w").write("\n".join(out))
print("wrote", OUT, len(nodes), "nodes")
