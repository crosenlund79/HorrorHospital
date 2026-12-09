"""Generates src/environment/ward.tscn (placement data for the Operation 001 ward)."""
import math
import os
import sys

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "src", "environment", "ward.tscn")

ext = []          # (type, path)
subs = []         # text blocks
nodes = []        # text blocks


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
    return [[sum(a[i][k] * b[k][j] for k in range(len(b))) for j in range(len(b[0]))] for i in range(len(a))]


def rot_y(deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return [[c, 0, s], [0, 1, 0], [-s, 0, c]]


def rot_x(deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return [[1, 0, 0], [0, c, -s], [0, s, c]]


def rot_z(deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return [[c, -s, 0], [s, c, 0], [0, 0, 1]]


def T(pos, m=None):
    # NOTE: writes the TRANSPOSE of m (Godot's text format lists basis rows), so the
    # rotation applied in Godot is the inverse of m. The props and lights placed with T
    # were tuned visually with this behaviour and are left as they are; new placements
    # whose facing matters (mirrors, mannequin anchors) use TR.
    m = m or [[1, 0, 0], [0, 1, 0], [0, 0, 1]]
    cols = [m[0][0], m[1][0], m[2][0], m[0][1], m[1][1], m[2][1], m[0][2], m[1][2], m[2][2]]
    return "Transform3D(%s)" % ", ".join("%.6g" % v for v in cols + list(pos))


def TR(pos, m):
    """Transform with basis m (rows), exactly as given."""
    rows = [m[0][0], m[0][1], m[0][2], m[1][0], m[1][1], m[1][2], m[2][0], m[2][1], m[2][2]]
    return "Transform3D(%s)" % ", ".join("%.6g" % v for v in rows + list(pos))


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


ROOM = E("Script", "res://src/environment/room.gd")
SHELL = E("PackedScene", "res://assets/models/ward_shell.glb")
EMIT = E("Script", "res://src/audio/spatial_emitter.gd")
SCR = E("Script", "res://src/audio/glass_scratches.gd")
STORM = E("Script", "res://src/weather/storm.gd")
GLASS_SRC = E("Resource", "res://assets/audio/steam_glass_source.tres")
EXT_SRC = E("Resource", "res://assets/audio/steam_exterior_source.tres")
THUNDER_SRC = E("Resource", "res://assets/audio/steam_thunder_source.tres")
INT_SRC = E("Resource", "res://assets/audio/steam_interior_source.tres")


def M(name):
    return E("PackedScene", "res://assets/models/%s/%s.gltf" % (name, name))


MATTRESS = E("PackedScene", "res://assets/models/mattress.glb")

# ------------------------------------------------------------------ props
props = []        # (name, scene, pos, basis, acoustic or None, collide)


def P(name, scene, pos, yaw=0.0, acoustic=None, collide=True, basis=None):
    props.append((name, scene, pos, basis if basis else rot_y(yaw), acoustic, collide))


BED = M("old_bed_frame")
beds = [("WardBed0", (-7.45, -5.57), 0), ("WardBed1", (-4.05, -5.57), 0), ("WardBed2", (-0.95, -5.57), 0),
        ("WardBed3", (-6.8, -2.27), 180), ("WardBed4", (-1.9, -2.27), 180),
        ("RoomABed", (2.98, -4.7), -90), ("RoomBBed", (5.17, -4.4), 90)]
for name, (x, z), yaw in beds:
    P(name, BED, (x, 0, z), yaw, "metal")
# mattresses: some beds are bare springs; the rest slightly askew
for bed, dx, dz, dyaw in (("WardBed0", 0.02, 0.05, 2.5), ("WardBed1", -0.03, 0.12, -4.0), ("WardBed3", 0.04, -0.06, 3.0),
                          ("RoomABed", 0.0, 0.02, 1.5), ("RoomBBed", 0.05, -0.1, -6.0)):
    _, (x, z), yaw = [b for b in beds if b[0] == bed][0]
    P(bed + "Mattress", MATTRESS, (x + dx, 0.475, z + dz), yaw + dyaw, "fabric", False)
# a mattress leaning against Room B's east wall
lean = mat3_mul(rot_z(-14), mat3_mul([[0, 1, 0], [0, 0, 1], [1, 0, 0]], [[1, 0, 0], [0, 1, 0], [0, 0, 1]]))
# local X (width) -> world Z, local Y (thickness) -> world X, local Z (length) -> world Y; then lean
P("LeaningMattress", MATTRESS, (7.68, 0.95, -5.6), basis=lean, acoustic="fabric")

NS = M("painted_wooden_nightstand")
P("WardNightstand0", NS, (-6.72, 0, -6.3), 4, "wood")
P("WardNightstand1", NS, (-3.3, 0, -6.3), -3, "wood")
P("WardNightstand3", NS, (-6.0, 0, -1.55), 183, "wood")
P("RoomANightstand", NS, (3.7, 0, -5.62), -92, "wood")
P("RoomBNightstand", NS, (4.47, 0, -3.42), 87, "wood")
P("RoomBCabinet", M("painted_wooden_cabinet"), (6.95, 0, -1.6), 180, "wood")
P("RoomAWheelchair", M("wheelchair_01"), (0.75, 0, -6.0), 152, "metal")
P("RoomAStool", M("metal_stool_02"), (2.35, 0, -3.75), 23, "metal")
P("RoomBBox0", M("cardboard_box_01"), (7.55, 0, -2.0), 12, "wood")
P("RoomBBox1", M("cardboard_box_01"), (7.5, 0.335, -2.02), -8, "wood", False)
P("RoomBTrash", M("metal_trash_can"), (6.8, 0, -6.0), 40, "metal")
# Operation 006: the desk moved under the window (south wall) to free the staff quarters' doorway
P("NurseDesk", M("metal_office_desk"), (-2.2, 0, 4.12), 180, "metal")
P("NurseStool", M("metal_stool_02"), (-2.35, 0, 3.35), 60, "metal")
P("NurseCart", M("industrial_storage_cart"), (-0.64, 0, 3.6), -90, "metal")
P("NurseRack", M("worn_metal_rack"), (-3.69, 0, 2.05), 90, "metal")
P("NurseClipboard", M("clipboard"), (-2.42, 0.788, 3.95), 160, None, False)
P("NurseStapler", M("vintage_stapler"), (-2.02, 0.801, 3.92), 200, None, False)
P("NurseMedicalBox", M("medical_box"), (-2.3, 0.788, 4.36), 175, None, False)
# Operation 006: a dead valve radio and an old television on the nurses' desk (props only)
OP6 = lambda n: E("PackedScene", "res://assets/models/%s.glb" % n)
P("NurseTelevision", OP6("television"), (-2.88, 0.788, 4.3), 174, "wood")
P("NurseRadio", OP6("radio"), (-1.55, 0.788, 4.34), 193, "wood", False)
P("CounterJug", M("metal_jug"), (-2.1, 1.095, 1.2), 0, None, False)
# Operation 006: the staff quarters (through the nurses' station): a cot, the projector's
# table (the projector itself is the ProjectorRoom encounter, src/projector), a stool, a box
P("StaffBed", BED, (-6.62, 0, 4.0), 90, "metal")
P("StaffBedMattress", MATTRESS, (-6.6, 0.475, 3.97), 93, "fabric", False)
P("StaffProjectorTable", NS, (-5.25, 0, 2.85), 90, "wood")
P("StaffStool", M("metal_stool_02"), (-6.05, 0, 1.85), 17, "metal")
P("StaffBox", M("cardboard_box_01"), (-7.55, 0, 1.62), -24, "wood")
P("CorridorWheelchair", M("wheelchair_01"), (-6.2, 0, 0.55), 205, "metal")
P("CorridorTrash", M("metal_trash_can"), (3.4, 0, 0.88), 0, "metal")   # Op014: along the wall, not in it
P("CorridorBox", M("cardboard_box_01"), (-7.55, 0, -0.75), 30, "wood")
P("BathJug", M("metal_jug"), (2.95, 0, 4.25), 0, None, False)

# ---- Operation 007: environmental storytelling. The shared ward was left in a hurry and
# has since partly fallen in; room A is still as its patient left it; the burn ward shows
# the fire and the attempt to fight it; the nurses' station and the staff quarters were
# abandoned mid-shift (records, a stopped clock, a calendar crossed off up to a date).
OP7 = lambda n: E("PackedScene", "res://assets/models/%s.glb" % n)
P("WardFloorMattress", MATTRESS, (-5.95, 0.0, -4.95), 72, None, False)
P("WardNightstandFallen", NS, (-5.35, 0.25, -6.05), basis=mat3_mul(rot_y(25), rot_z(90)), collide=False)
P("WardChairFallen", OP7("chair_wood"), (-7.3, 0.2, -3.55), basis=mat3_mul(rot_y(-35), rot_x(-78)), collide=False)
P("WardIVStand", OP7("iv_stand"), (-1.25, 0, -1.65), basis=mat3_mul(rot_y(20), rot_z(4)), collide=False)
P("WardPapers", OP7("papers"), (-3.0, 0, -4.95), 15, None, False)
P("WardFolders", OP7("folders"), (-1.55, 0, -2.85), 40, None, False)
P("RoomABedside", OP7("bedside_items"), (3.7, 0.616, -5.6), -88, None, False)
P("RoomASuitcase", OP7("suitcase"), (3.62, 0, -3.62), 8, None, False)
P("RoomAShoes", OP7("shoes"), (3.15, 0, -3.95), 95, None, False)
P("RoomBExtinguisher", OP7("extinguisher"), (6.55, 0.09, -2.45), basis=mat3_mul(rot_y(-30), rot_z(90)), collide=False)
P("RoomBChairFallen", OP7("chair_wood"), (4.85, 0.2, -5.85), basis=mat3_mul(rot_y(120), rot_x(-80)), collide=False)
P("NursePapers", OP7("papers"), (-2.85, 0, 3.05), 140, None, False)
P("NurseFolders", OP7("folders"), (-2.95, 1.095, 1.24), 12, None, False)
P("StaffFilingCabinet", OP7("filing_cabinet"), (-4.75, 0, 1.58), 0, None)
P("StaffChair", OP7("chair_wood"), (-6.55, 0, 2.15), -55, None, False)
P("StaffShoes", OP7("shoes"), (-6.95, 0, 3.4), 20, None, False)
P("StaffPapers", OP7("papers"), (-4.85, 0, 2.45), 60, None, False)
# ceiling bulbs: see the "Electric" section (Operation 002)

# ------------------------------------------------------------------ windows (mirror of build_ward.py)
WINDOWS = {
    "Ward0": ("north", -5.9, 1.5, 0.9, 2.5),
    "Ward1": ("north", -2.2, 1.5, 0.9, 2.5),
    "RoomA": ("north", 2.05, 1.5, 0.9, 2.5),
    "RoomB": ("north", 6.1, 1.5, 0.9, 2.5),
    "Nurses": ("south", -2.0, 1.5, 0.9, 2.5),
    "Bath": ("south", 2.8, 0.9, 1.6, 2.45),
    # Operation 012: the corridor's end window is now the doorway into the children's ward
}
GLASS = {"north": -6.82, "south": 4.82, "west": -8.22}
WALL_YAW = {"north": 0.0, "south": 180.0, "west": 90.0}   # rotates local -z (into the building) ...


def pane_rects(width, y0, y1):
    cols = 2 if width > 1.0 else 1
    rows = 3 if (y1 - y0) > 1.2 else 2
    hw, fw, bw = width / 2, 0.045, 0.022
    iu0, iu1, iv0, iv1 = -hw + fw, hw - fw, y0 + fw, y1 - fw
    us = [iu0 + (iu1 - iu0) * i / cols for i in range(cols + 1)]
    vs = [iv0 + (iv1 - iv0) * j / rows for j in range(rows + 1)]
    out = []
    for i in range(cols):
        for j in range(rows):
            pu0, pu1 = us[i] + (bw / 2 if i > 0 else 0), us[i + 1] - (bw / 2 if i < cols - 1 else 0)
            pv0, pv1 = vs[j] + (bw / 2 if j > 0 else 0), vs[j + 1] - (bw / 2 if j < rows - 1 else 0)
            out.append((pu0, pv0, pu1 - pu0, pv1 - pv0))
    return out


def window_frame_basis(wall):
    """Local frame at a window: +x along the wall (left->right seen from inside), +y up,
    +z into the building."""
    if wall == "north":
        return rot_y(0)
    if wall == "south":
        return rot_y(180)
    return rot_y(90)     # west wall: +z local -> +x world


def window_origin(wall, c):
    g = GLASS[wall]
    if wall in ("north", "south"):
        return (c, 0.0, g)
    return (g, 0.0, c)


# ------------------------------------------------------------------ scene
node("Ward", "Node3D", None, script=ROOM, props={
    "extra_acoustics": "{\n" + ",\n".join('"%s": "%s"' % (n, a) for (n, _, _, _, a, _) in props if a) + "\n}",
    "collide_props": "Array[NodePath]([%s])" % ", ".join('NodePath("Props/%s")' % n for (n, _, _, _, a, c) in props if c),
    "walk_over": 'Array[NodePath]([NodePath("Props/WardFloorMattress")])',   # Op014
})
node("Shell", parent=".", inst=SHELL)
node("Props", "Node3D")
for (name, scene, pos, basis, acoustic, collide) in props:
    node(name, parent="Props", inst=scene, props={"transform": T(pos, basis)})

env = S("Environment", "\n".join([
    "background_mode = 1", "background_color = Color(0, 0, 0, 1)", "ambient_light_source = 2",
    "ambient_light_color = Color(0.34, 0.4, 0.52, 1)", "ambient_light_energy = 0.15",
    "reflected_light_source = 1", "tonemap_mode = 4", "tonemap_exposure = 1.0",
    "ssr_enabled = true", "ssr_max_steps = 48", "ssr_fade_in = 0.2", "ssr_fade_out = 2.5",
    "ssao_enabled = true", "ssao_radius = 0.9", "ssao_intensity = 1.6", "ssao_power = 1.3", "ssao_light_affect = 0.15",
    "ssil_enabled = true", "ssil_radius = 2.5", "ssil_intensity = 0.9",
    "sdfgi_enabled = true", "sdfgi_use_occlusion = true", "sdfgi_bounce_feedback = 0.6", "sdfgi_cascades = 3",
    "sdfgi_min_cell_size = 0.08", "sdfgi_energy = 1.0",
    "glow_enabled = true", "glow_intensity = 0.35", "glow_strength = 0.9", "glow_bloom = 0.015",
    "glow_blend_mode = 1", "glow_hdr_threshold = 0.9",
    "volumetric_fog_enabled = true", "volumetric_fog_density = 0.009", "volumetric_fog_albedo = Color(0.9, 0.9, 0.88, 1)",
    "volumetric_fog_gi_inject = 0.4", "volumetric_fog_anisotropy = 0.45", "volumetric_fog_length = 16.0",
    # Operation 007: grading: a little more contrast, less saturation (the warm sources no
    # longer read as orange), applied to the clean and the found-footage view alike
    "adjustment_enabled = true", "adjustment_brightness = 1.0", "adjustment_contrast = 1.1",
    "adjustment_saturation = 0.8",
]))
cam_attr = S("CameraAttributesPractical", "exposure_multiplier = 3.0")
node("Environment", "WorldEnvironment", props={"environment": env, "camera_attributes": cam_attr})

ROOMS = {"Corridor": (-8, 8, -1.1, 1.1), "Ward": (-8, -0.075, -6.6, -1.25), "RoomA": (0.075, 4, -6.6, -1.25),
         "RoomB": (4.15, 8, -6.6, -1.25), "Nurses": (-4, -0.075, 1.25, 4.6), "Bathroom": (0.075, 4, 1.25, 4.6),
         "Staff": (-8, -4.15, 1.25, 4.6)}
node("Probes", "Node3D")
for name, (x0, x1, z0, z1) in ROOMS.items():
    node(name, "ReflectionProbe", "Probes", props={
        "transform": T(((x0 + x1) / 2, 1.5, (z0 + z1) / 2)), "update_mode": "0",
        "size": "Vector3(%g, 3, %g)" % (x1 - x0, z1 - z0), "box_projection": "true", "interior": "true",
        "enable_shadows": "true", "max_distance": "20.0", "ambient_mode": "0"})

node("Lights", "Node3D")
# columns of the Op000 SkyGlow basis: X=(-1,0,0) Y=(0,0.892,0.451) Z=(0,0.451,-0.892)
NG = [[-1, 0, 0], [0, 0.892, 0.451], [0, 0.451, -0.892]]
NG_ROWS = [[NG[0][0], NG[1][0], NG[2][0]], [NG[0][1], NG[1][1], NG[2][1]], [NG[0][2], NG[1][2], NG[2][2]]]
# Operation 007: the soft sky through each window (the moon's beams are separate, below);
# stronger than before so no room is a black box, but the basement keeps its darkness
SKY_ENERGY = {"Ward0": 0.9, "Ward1": 0.9, "RoomA": 0.8, "RoomB": 0.95, "Nurses": 1.1, "Bath": 1.2}
def look_basis(d):
    """Rows of a basis whose -Z points along d (for TR)."""
    l = math.sqrt(sum(v * v for v in d))
    zx, zy, zz = (-d[0] / l, -d[1] / l, -d[2] / l)
    xx, xy, xz = (zz, 0.0, -zx)            # up x z
    lx = math.sqrt(xx * xx + xz * xz)
    xx, xz = xx / lx, xz / lx
    yx, yy, yz = (zy * xz - zz * xy, zz * xx - zx * xz, zx * xy - zy * xx)
    return [[xx, yx, zx], [xy, yy, zy], [xz, yz, zz]]


# Operation 007: the moon stands to the north-north-west. Its light falls through the four
# north windows as distinct beams that print the glazing bars on the floor (a distant,
# near-parallel spot per window); only the shared ward's east window and room A's carry
# them through the air (volumetric fog), so the beams stay selective.
MOON_DIR = (0.22, -0.6, 1.0)
MOON_FOG = {"Ward1": 1.1, "RoomA": 0.9}
for name, (wall, c, width, y0, y1) in WINDOWS.items():
    if wall != "north":
        continue
    l = math.sqrt(sum(v * v for v in MOON_DIR))
    d = [v / l for v in MOON_DIR]
    target = (c, (y0 + y1) / 2, -6.82)
    pos = tuple(target[i] - d[i] * 5.0 for i in range(3))
    node("Moon" + name, "SpotLight3D", "Lights", props={
        "transform": TR(pos, look_basis(d)), "light_color": col((0.55, 0.64, 0.9)),
        "light_energy": "%g" % (5.0 if name != "RoomB" else 4.6), "light_indirect_energy": "1.0",
        "light_cull_mask": "1048573", "light_volumetric_fog_energy": "%g" % MOON_FOG.get(name, 0.0),
        "light_size": "0.06", "shadow_enabled": "true", "shadow_blur": "0.8", "shadow_bias": "0.03",
        "spot_range": "11.0", "spot_attenuation": "0.4", "spot_angle": "13.0", "spot_angle_attenuation": "0.6",
        # performance: the beam's shadow is only drawn near it; far away the light fades out
        "distance_fade_enabled": "true", "distance_fade_begin": "16.0", "distance_fade_shadow": "9.0",
        "distance_fade_length": "4.0"})
for name, (wall, c, width, y0, y1) in WINDOWS.items():
    basis = mat3_mul(window_frame_basis(wall), NG_ROWS)
    ox, oy, oz = window_origin(wall, c)
    off = mat3_mul(window_frame_basis(wall), [[0], [0], [-0.28]])
    pos = (ox + off[0][0], (y0 + y1) / 2 + 0.45, oz + off[2][0])
    node("SkyGlow" + name, "SpotLight3D", "Lights", props={
        "transform": T(pos, basis), "light_color": col((0.56, 0.64, 0.82)),
        "light_energy": "%g" % SKY_ENERGY.get(name, 0.3), "light_indirect_energy": "0.8",
        "light_cull_mask": "1048573", "light_volumetric_fog_energy": "0.0", "light_size": "0.9",
        "shadow_enabled": "true", "shadow_blur": "2.5", "spot_range": "9.0", "spot_attenuation": "1.2",
        "spot_angle": "%g" % (72.0 if name == "Bath" else 58.0), "spot_angle_attenuation": "1.2"})
# the bathroom's frosted pane scatters the sky light over the whole small room, not only
# in the spot's cone: a soft, shadowed fill just inside the window (shadows keep it in)
node("BathWindowDiffuse", "OmniLight3D", "Lights", props={
    "transform": TR((2.8, 2.05, 4.35), [[1, 0, 0], [0, 1, 0], [0, 0, 1]]),
    "light_color": col((0.56, 0.64, 0.82)), "light_energy": "0.16", "light_indirect_energy": "0.6",
    "light_cull_mask": "1048573", "light_volumetric_fog_energy": "0.0", "light_size": "0.8",
    "shadow_enabled": "true", "shadow_blur": "3.0", "omni_range": "4.5", "omni_attenuation": "1.4"})
# (Operation 012: the sodium glow outside the corridor's end window moved to the children's
# ward's west window, src/childrens_ward/childrens_ward.tscn)
# overcast night sky seen through the corridor's end window: a cool, low light that
# carries down the corridor (TR: exact basis; -Z of the light points along +X). Operation
# 012: kept, now the night light of the children's ward's corridor falling through its doorway
node("CorridorSkyGlow", "SpotLight3D", "Lights", props={
    "transform": TR((-9.6, 2.1, 0.0), mat3_mul(rot_y(-90), rot_x(-5))), "light_color": col((0.56, 0.64, 0.82)),
    "light_energy": "1.9", "light_indirect_energy": "0.8", "light_cull_mask": "1048573",
    "light_volumetric_fog_energy": "0.3", "light_size": "1.0", "shadow_enabled": "true", "shadow_blur": "2.5",
    "spot_range": "22.0", "spot_attenuation": "0.8", "spot_angle": "40.0", "spot_angle_attenuation": "1.3"})
# Operation 007: the moonlit rooms' light carrying out through their open doors into the
# corridor (cheap: no shadows, short range), so the corridor reads without its bulbs
for i, (x, z) in enumerate([(5.25, -0.85), (1.15, -0.85), (-3.9, -0.85), (1.05, 0.85)]):
    node("DoorSpill%d" % i, "OmniLight3D", "Lights", props={
        "transform": TR((x, 1.7, z), [[1, 0, 0], [0, 1, 0], [0, 0, 1]]), "light_color": col((0.56, 0.64, 0.84)),
        "light_energy": "0.32", "light_indirect_energy": "0.5", "light_specular": "0.3",
        "light_cull_mask": "1048573", "light_volumetric_fog_energy": "0.0", "omni_range": "2.8",
        "omni_attenuation": "1.6"})
node("Lightning", "DirectionalLight3D", "Lights", props={
    "transform": "Transform3D(-0.997199, 0.0246452, -0.0706127, 0, 0.944147, 0.329526, 0.0747899, 0.328603, -0.941502, 0, 2, -4)",
    "visible": "false", "light_color": col((0.78, 0.84, 1.0)), "light_energy": "0.0",
    "light_angular_distance": "7.0", "light_volumetric_fog_energy": "2.0", "shadow_enabled": "true",
    "shadow_blur": "2.0", "directional_shadow_mode": "0", "directional_shadow_max_distance": "24.0"})
# faint cool light from the stairwell (its own windows) under the closed east doors
gap_b = mat3_mul(rot_y(90), rot_x(5))
node("StairGapLight", "SpotLight3D", "Lights", props={
    "transform": T((8.06, 0.012, 0.0), gap_b), "light_color": col((0.72, 0.8, 1.0)), "light_energy": "0.9",
    "light_indirect_energy": "0.8", "light_volumetric_fog_energy": "0.3", "light_size": "0.6",
    "shadow_enabled": "true", "shadow_bias": "0.02", "shadow_normal_bias": "0.6", "spot_range": "4.5",
    "spot_attenuation": "1.8", "spot_angle": "80.0", "spot_angle_attenuation": "0.6"})
gap_mat = S("StandardMaterial3D", "shading_mode = 0\nalbedo_color = Color(0.62, 0.7, 0.85, 1)")
gap_mesh = S("QuadMesh", "size = Vector2(1.46, 0.01)")
node("StairGapGlow", "MeshInstance3D", "Lights", props={
    "transform": T((8.075, 0.006, 0.0), mat3_mul(rot_y(-90), [[1, 0, 0], [0, 1, 0], [0, 0, 1]])), "cast_shadow": "0",
    "mesh": gap_mesh, "surface_material_override/0": gap_mat})
flash_mat = S("StandardMaterial3D", "albedo_color = Color(0, 0, 0, 1)\nemission_enabled = true\n"
              "emission = Color(0.62, 0.68, 0.85, 1)\nemission_energy_multiplier = 0.0\ndisable_receive_shadows = true")
flash_mesh = S("QuadMesh", "size = Vector2(120, 50)")
node("SkyFlash", "MeshInstance3D", "Lights", props={
    "transform": T((0, 6, -38)), "cast_shadow": "0", "mesh": flash_mesh, "surface_material_override/0": flash_mat})

zone = S("BoxShape3D", "size = Vector3(16.7, 3.2, 11.9)")
node("NativeReverbZone", "Area3D", props={
    "transform": T((0, 1.5, -1.0)), "collision_layer": "524288", "collision_mask": "0", "monitoring": "false",
    "reverb_bus_enabled": "true", "reverb_bus_name": '&"NativeRoom"', "reverb_bus_amount": "0.6",
    "reverb_bus_uniformity": "0.35"})
node("Shape", "CollisionShape3D", "NativeReverbZone", props={"shape": zone})

# ------------------------------------------------------------------ soundscape
node("Soundscape", "Node3D")
for name, (wall, c, width, y0, y1) in WINDOWS.items():
    ox, oy, oz = window_origin(wall, c)
    inward = mat3_mul(window_frame_basis(wall), [[0], [0], [0.04]])
    pos = (ox + inward[0][0], (y0 + y1) / 2, oz + inward[2][0])
    node("RainOnGlass" + name, "Node3D", "Soundscape", script=EMIT, props={
        "transform": T(pos), "sounds": 'PackedStringArray("rain_glass")', "looping": "true", "autoplay": "true",
        "volume_db": "%g" % (4.0 if name == "Bath" else 7.0), "steam_config": GLASS_SRC,
        "native_unit_size": "0.8", "native_volume_offset_db": "4.0"})
outside = [("North0", (-6.0, 0.6, -10.0)), ("North1", (-1.8, 2.6, -11.0)), ("North2", (2.2, 1.0, -9.5)),
           ("North3", (6.4, 1.8, -10.5)), ("South0", (-2.5, 1.2, 8.3)), ("South1", (3.0, 2.2, 8.8)),
           ("West0", (-27.5, 1.4, 0.4))]
for name, pos in outside:
    node("RainOutside" + name, "Node3D", "Soundscape", script=EMIT, props={
        "transform": T(pos), "sounds": 'PackedStringArray("rain_outside")', "looping": "true", "autoplay": "true",
        "volume_db": "9.0", "steam_config": EXT_SRC, "native_unit_size": "2.0", "native_volume_offset_db": "-5.6"})
for name, pos in (("Wind0", (-4.5, 3.5, -12.0)), ("Wind1", (5.0, 2.0, -11.0)), ("Wind2", (0.0, 3.0, 9.5))):
    node(name, "Node3D", "Soundscape", script=EMIT, props={
        "transform": T(pos), "sounds": 'PackedStringArray("wind")', "looping": "true", "autoplay": "true",
        "volume_db": "13.0", "steam_config": EXT_SRC, "native_unit_size": "3.0", "native_volume_offset_db": "-15.9"})
for name, pos, vol in (("DripBathroom", (1.05, 0.02, 3.05), -2.0), ("DripWard", (-5.25, 0.02, -3.85), -4.0)):
    node(name, "Node3D", "Soundscape", script=EMIT, props={
        "transform": T(pos), "sounds": 'PackedStringArray("drip")', "looping": "true", "autoplay": "true",
        "volume_db": "%g" % vol, "random_loop_offset": "true", "steam_config": INT_SRC,
        "native_unit_size": "0.8", "native_volume_offset_db": "0.0"})
for name in ("RoomA", "RoomB", "Ward0", "Ward1"):
    wall, c, width, y0, y1 = WINDOWS[name]
    rects = ", ".join("Rect2(%g, %g, %g, %g)" % r for r in pane_rects(width, y0, y1))
    node("GlassScratches" + name, "Node3D", "Soundscape", script=SCR, props={
        "transform": T(window_origin(wall, c), window_frame_basis(wall)),
        "panes": "Array[Rect2]([%s])" % rects, "surface_z": "0.04", "first_delay_range": "Vector2(8.0, 60.0)",
        "gap_range": "Vector2(35.0, 120.0)", "emitter_path": 'NodePath("ScratchEmitter")'})
    node("ScratchEmitter", "Node3D", "Soundscape/GlassScratches" + name, script=EMIT, props={
        "transform": T((0, 1.6, 0.04)), "volume_db": "0.0", "volume_variation_db": "3.0", "pitch_variation": "0.06",
        "steam_config": GLASS_SRC, "native_unit_size": "0.8", "native_volume_offset_db": "3.1"})

# ---- real-time mirrors on the west walls (glass 16 mm in front of the wall, see build_ward.mirror_frame)
MIRROR = E("Script", "res://src/mirror/planar_mirror.gd")
node("Mirrors", "Node3D")
node("BathroomMirror", "Node3D", "Mirrors", script=MIRROR, props={
    "transform": TR((0.091, 1.55, 3.05), rot_y(90)), "size": "Vector2(1.5, 0.66)", "desilvering": "0.55", "grime": "0.4"})
node("RoomAMirror", "Node3D", "Mirrors", script=MIRROR, props={
    "transform": TR((0.091, 1.5, -3.75), rot_y(90)), "size": "Vector2(0.5, 0.6)", "desilvering": "0.45", "grime": "0.3"})

# ---- mannequin routes and resting places (src/entity/mannequin_nav.gd)
NAV = E("Script", "res://src/entity/mannequin_nav.gd")
WAYPOINTS = {
    "C0": ((-7.0, -0.55), ["C1"]), "C1": ((-5.0, -0.5), ["C0", "C2"]), "C2": ((-3.9, -0.3), ["C1", "C3", "DWard"]),
    "C3": ((-0.8, 0.1), ["C2", "C4", "DNurse"]), "C4": ((1.1, 0.0), ["C3", "C5", "DRoomA", "DBath"]),
    "C5": ((3.0, -0.3), ["C4", "C6"]), "C6": ((5.25, -0.2), ["C5", "C7", "DRoomB"]), "C7": ((7.2, 0.0), ["C6"]),
    "DWard": ((-3.9, -1.85), ["C2", "W1"]), "W0": ((-6.5, -3.9), ["W1"]), "W1": ((-3.9, -3.9), ["DWard", "W0", "W2", "WB"]), "WB": ((-3.3, -4.4), ["W1"]),
    "W2": ((-1.9, -3.9), ["W1"]),
    "DRoomA": ((1.15, -1.85), ["C4", "A0"]), "A0": ((1.3, -3.0), ["DRoomA", "A1"]), "A1": ((1.45, -5.4), ["A0"]),
    "DRoomB": ((5.25, -1.85), ["C6", "B0"]), "B0": ((5.25, -2.8), ["DRoomB", "B1"]),
    "B1": ((5.55, -3.2), ["B0"]),
    "DNurse": ((-0.8, 1.85), ["C3", "N0"]), "N0": ((-0.8, 2.5), ["DNurse", "N1"]), "N1": ((-2.3, 2.6), ["N0"]),
    "DBath": ((1.05, 1.85), ["C4", "Ba0"]), "Ba0": ((1.05, 2.4), ["DBath", "Ba1", "Ba2"]),
    "Ba1": ((1.0, 3.05), ["Ba0"]), "Ba2": ((1.95, 3.0), ["Ba0"]),
}
# Operation 012: the children's ward beyond the corridor's west doorway (KDoor). Room
# waypoints avoid the letter D (D* are doorways: the Temptation leaves no objects there).
WAYPOINTS["C0"][1].append("KDoor")
WAYPOINTS.update({
    "KDoor": ((-8.19, 0.0), ["C0", "K0"]), "K0": ((-9.3, 0.1), ["KDoor", "K1"]),
    "K1": ((-10.45, 0.3), ["K0", "K2", "DCBath"]), "K2": ((-12.7, 0.2), ["K1", "K3", "DDorm"]),
    "K3": ((-13.9, 0.1), ["K2", "K4", "DSide1"]), "K4": ((-16.8, -0.1), ["K3", "K5", "DSide2"]),
    "K5": ((-18.8, 0.1), ["K4", "K6", "DObs"]), "K6": ((-19.7, -0.1), ["K5", "K7", "DSide3"]),
    "K7": ((-20.75, 0.0), ["K6", "K8", "DPlay"]), "K8": ((-22.6, 0.1), ["K7", "K9", "DStore"]),
    "K9": ((-23.4, 0.0), ["K8"]),
    "DDorm": ((-12.7, -1.85), ["K2", "Sl0"]), "Sl0": ((-12.7, -3.95), ["DDorm", "Sl1", "Sl2"]),
    "Sl1": ((-15.3, -3.95), ["Sl0"]), "Sl2": ((-9.6, -3.95), ["Sl0"]),
    "DObs": ((-18.8, -1.85), ["K5", "Ob0"]), "Ob0": ((-18.2, -3.2), ["DObs"]),
    "DPlay": ((-20.75, -1.85), ["K7", "Pl0"]), "Pl0": ((-20.6, -3.0), ["DPlay", "Pl1"]),
    "Pl1": ((-22.2, -5.7), ["Pl0"]),
    "DCBath": ((-10.45, 1.85), ["K1", "CB0"]), "CB0": ((-10.45, 2.6), ["DCBath", "CB1"]),
    "CB1": ((-11.2, 3.4), ["CB0"]),
    "DSide1": ((-13.875, 1.85), ["K3", "S1"]), "S1": ((-13.6, 2.7), ["DSide1"]),
    "DSide2": ((-16.775, 1.85), ["K4", "S2"]), "S2": ((-16.85, 2.4), ["DSide2"]),
    "DSide3": ((-19.675, 1.85), ["K6", "S3"]), "S3": ((-19.3, 2.4), ["DSide3"]),
    "DStore": ((-22.575, 1.85), ["K8", "St0"]), "St0": ((-22.7, 2.5), ["DStore"]),
})
# name: (x, z), facing yaw in degrees (0 = +Z, 90 = +X), pose, via
ANCHORS = {
    "CorridorWest": ((-7.5, 0.3), 95, "stand_head_down", "C0"),
    "CorridorMid": ((2.2, 0.75), 180, "stand_head_tilt", "C5"),
    "CorridorEast": ((7.35, -0.6), -90, "stand", "C7"),   # Op014: clear of the lift's call button
    "WardAisle": ((-5.2, -3.75), 90, "stand_arms_out", "W0"),
    "WardBedSit": ((-3.72, -5.4), 90, "sit", "WB"),
    "WardWindow": ((-2.2, -6.2), 180, "stand_head_down", "W2"),
    "RoomASink": ((0.98, -3.75), -90, "stand_head_down", "A0"),
    "RoomACorner": ((1.4, -6.15), 10, "stand", "A1"),
    "RoomBWatcher": ((5.85, -3.45), 100, "stand_head_down", "B1"),
    "NurseCounter": ((-3.0, 1.8), 180, "stand", "N1"),
    "NurseBack": ((-1.6, 3.25), 180, "stand_head_down", "N1"),
    "BathMirror": ((0.85, 3.05), -90, "stand", "Ba1"),
    "BathCubicle": ((1.95, 3.55), 180, "stand_reach", "Ba2"),
    # Operation 012: the children's ward
    "DormAisle": ((-11.0, -3.6), 0, "stand_head_down", "Sl2"),
    "DormCots": ((-14.95, -4.9), 0, "stand_head_tilt", "Sl1"),
    "PlayCorner": ((-23.5, -6.1), 45, "stand", "Pl1"),
    "ObsWindow": ((-17.5, -3.6), 90, "stand", "Ob0"),
    "CWCorridorEnd": ((-23.5, 0.5), 90, "stand_head_down", "K9"),
    "Side1Crib": ((-13.4, 3.9), -45, "stand_head_down", "S1"),
    "StoreBack": ((-22.95, 3.75), 135, "stand", "St0"),
    "CWBasins": ((-11.6, 2.75), -90, "stand_head_down", "CB1"),
}
node("MannequinNav", "Node3D", script=NAV)
for n, ((x, z), links) in WAYPOINTS.items():
    node(n, "Marker3D", "MannequinNav", props={
        "transform": T((x, 0, z)), "metadata/links": "PackedStringArray(%s)" % ", ".join('"%s"' % l for l in links)})
for n, ((x, z), yaw, pose, via) in ANCHORS.items():
    node(n, "Marker3D", "MannequinNav", props={
        "transform": TR((x, 0, z), rot_y(yaw)), "metadata/pose": '"%s"' % pose, "metadata/via": '"%s"' % via})

# ---- Operation 002: functional doors, locked doors, electricity, props
DOOR = E("Script", "res://src/props/door.gd")
LOCKED = E("Script", "res://src/props/locked_door.gd")
# name: hinge (x, z), opening sign, open angle, initial angle, route waypoint
DOORS_FUNCTIONAL = {
    "RoomA": ((0.615, -1.28), 1, 96, 96, "DRoomA"),
    "RoomB": ((4.715, -1.28), 1, 82, 78, "DRoomB"),
    "Bath": ((0.615, 1.28), -1, 101, 101, "DBath"),
    "WardL": ((-4.59, -1.28), 1, 92, 92, "DWard"),
    "WardR": ((-3.21, -1.28), -1, 92, 27, "DWard"),
    # Operation 006: the staff quarters, in the nurses' station's west partition (the
    # bathroom's leaf; hinged at the north jamb, opening west into the dark room, ajar)
    "Staff": ((-4.18, 3.515), -1, 95, 34, ""),
}
DOOR_LEAF = {"Staff": "Bath"}
DOOR_YAW = {"Staff": -90}
node("Doors", "Node3D")
for n, ((x, z), sign, ang, init, wp) in DOORS_FUNCTIONAL.items():
    node(n, "Node3D", "Doors", script=DOOR, props={
        "transform": TR((x, 0, z), rot_y(DOOR_YAW.get(n, 0))), "leaf_name": '"%s"' % DOOR_LEAF.get(n, n), "open_sign": "%g" % sign,
        "open_angle_deg": "%g" % ang, "initial_angle_deg": "%g" % init, "nav_waypoint": '"%s"' % wp})
for n, pos, yaw, size in (("StoreDoor", (-6.05, 0, 1.175), 0, (0.9, 2.1, 0.2)),
                          ("ExitDoor", (8.08, 0, 0.0), 90, (1.5, 2.3, 0.16))):
    node(n, "Node3D", "Doors", script=LOCKED, props={"transform": TR(pos, rot_y(yaw)), "size": "Vector3(%g, %g, %g)" % size})

GRID = E("Script", "res://src/props/power_grid.gd")
BULB = E("Script", "res://src/props/hanging_bulb.gd")
FUSE = E("Script", "res://src/props/fuse_box.gd")
node("Electric", "Node3D")
node("PowerGrid", "Node", "Electric", script=GRID)
node("FuseBox", "Node3D", "Electric", script=FUSE, props={"transform": TR((-4.0, 1.55, 3.0), rot_y(90))})
BULBS = {"BulbCorridor0": (-6.0, 0.0), "BulbCorridor1": (-2.0, 0.0), "BulbCorridor2": (2.0, 0.0), "BulbCorridor3": (6.0, 0.0),
         "BulbWard0": (-6.0, -4.0), "BulbWard1": (-2.4, -4.0), "BulbRoomA": (2.05, -4.0), "BulbRoomB": (6.1, -4.0),
         "BulbNurses": (-2.0, 3.0), "BulbBathroom": (2.0, 3.0), "BulbStaff": (-5.6, 3.1)}
# Operation 007: enamel pendant shades in the corridor, the shared ward and the staff
# rooms; the side rooms and the bathroom keep bare bulbs
SHADED = {"BulbCorridor0", "BulbCorridor1", "BulbCorridor2", "BulbCorridor3", "BulbWard0", "BulbWard1",
          "BulbNurses", "BulbStaff"}
for n, (x, z) in BULBS.items():
    props = {"transform": TR((x, 3.0, z), rot_y(0))}
    if n in SHADED:
        props["shade"] = "true"
    node(n, "Node3D", "Electric", script=BULB, props=props)
# the nurses' desk lamp on the station's counter: on whenever there is power (FixtureLamp)
node("NurseDeskLamp", "Node3D", "Electric", script=E("Script", "res://src/props/fixture_lamp.gd"), props={
    "transform": TR((-3.32, 1.095, 1.3), rot_y(200)), "model": E("PackedScene", "res://assets/models/desk_lamp.glb"),
    "color": "Color(1, 0.87, 0.72, 1)", "energy": "0.5", "light_range": "5.0", "light_reach": "3.2"})

PROP = E("Script", "res://src/props/prop_interactable.gd")
node("Interactables", "Node3D")
node("Doll", "Node3D", "Interactables", script=PROP, props={
    "transform": TR((-6.73, 0.69, -1.53), rot_y(164)), "model": E("PackedScene", "res://assets/models/doll.glb"),
    "sound": '"doll_interact"', "zone_size": "Vector3(0.3, 0.36, 0.34)", "zone_centre": "Vector3(0, 0.16, 0.06)"})
node("Crib", "Node3D", "Interactables", script=PROP, props={
    "transform": TR((-0.72, 0, -3.92), rot_y(0)), "model": E("PackedScene", "res://assets/models/crib.glb"),
    "sound": '"crib_interact"', "zone_size": "Vector3(1.3, 1.1, 0.75)", "zone_centre": "Vector3(0, 0.55, 0)",
    "solid_size": "Vector3(1.26, 1.08, 0.72)", "solid_centre": "Vector3(0, 0.54, 0)"})
# Operation 006: the folding camera on a nightstand in the shared ward
node("Camera", "Node3D", "Interactables", script=E("Script", "res://src/camera/camera_pickup.gd"), props={
    "transform": TR((-3.28, 0.616, -6.24), rot_y(-20))})
node("Cane", "Node3D", "Interactables", script=PROP, props={
    "transform": TR((-0.3, 0, 1.75), mat3_mul(rot_z(-12.5), rot_y(90))), "model": E("PackedScene", "res://assets/models/cane.glb"),
    "sound": '"cane_interact"', "zone_size": "Vector3(0.2, 0.95, 0.2)", "zone_centre": "Vector3(0.03, 0.47, 0)"})

# the burn ward: sign above room B's door (corridor side) and the covered figure inside
sign_mesh = S("QuadMesh", "size = Vector2(0.72, 0.18)")
sign_back = S("BoxMesh", "size = Vector3(0.72, 0.18, 0.006)")
SIGN_MAT = E("Material", "res://assets/materials/burn_sign.tres")
IRON_MAT = E("Material", "res://assets/materials/iron_paint.tres")
node("BurnWardSign", "Node3D", props={"transform": TR((5.25, 2.43, -1.094), rot_y(0))})
node("Face", "MeshInstance3D", "BurnWardSign", props={"transform": TR((0, 0, 0.0065), rot_y(0)), "mesh": sign_mesh,
                                                     "surface_material_override/0": SIGN_MAT})
node("Plate", "MeshInstance3D", "BurnWardSign", props={"transform": TR((0, 0, 0.003), rot_y(0)), "mesh": sign_back,
                                                      "surface_material_override/0": IRON_MAT})
node("BlanketFigure", parent=".", inst=E("PackedScene", "res://assets/models/blanket_figure.glb"), props={
    "transform": TR((7.05, 0, -4.2), rot_y(-90))})
fig_box = S("BoxShape3D", "size = Vector3(2.0, 0.3, 0.85)")
node("FigureCollision", "StaticBody3D", "BlanketFigure", props={"collision_layer": "1", "collision_mask": "0"})
node("Shape", "CollisionShape3D", "BlanketFigure/FigureCollision", props={"transform": TR((-0.25, 0.15, 0.06), rot_y(0)), "shape": fig_box})

# ---- Operation 007: architectural detail (beams, pilasters, coves, rails, architraves,
# window surrounds, grilles, conduit, signage, clock) and the shared ward's fallen ceiling
node("Details", parent=".", inst=E("PackedScene", "res://assets/models/ward_details.glb"))
node("CeilingCollapse", parent=".", inst=E("PackedScene", "res://assets/models/ceiling_collapse.glb"))
node("WardCurtain", parent=".", inst=E("PackedScene", "res://assets/models/curtain_screen.glb"))

# ---- Operation 007: decals: wear that a texture cannot place (stains where water ran,
# soot above the fire, footprints and drag marks, exposed brick where plaster fell)
DEC = {k: E("Texture2D", "res://assets/graphics/template_decal_%s.png" % k)
       for k in ("water_stain", "ceiling_leak", "mould", "soot", "streaks", "footprints", "drag_marks", "dust",
                 "floor_stain", "brick")}
BRICK_N = E("Texture2D", "res://assets/graphics/template_decal_brick_normal.png")
node("Decals", "Node3D")
_dn = [0]


def decal(tex, pos, axes, size, mod=1.0, normal=None):
    """axes: (x, y, z) world axes; the decal projects along -y."""
    x, y, z = axes
    rows = [[x[0], y[0], z[0]], [x[1], y[1], z[1]], [x[2], y[2], z[2]]]
    _dn[0] += 1
    props = {"transform": TR(pos, rows), "size": "Vector3(%g, %g, %g)" % size, "texture_albedo": DEC[tex],
             "modulate": "Color(1, 1, 1, %g)" % mod, "normal_fade": "0.45", "upper_fade": "0.2", "lower_fade": "0.2",
             "distance_fade_enabled": "true", "distance_fade_begin": "16.0", "distance_fade_length": "4.0",
             "cull_mask": "1"}
    if normal:
        props["texture_normal"] = normal
    node("%s%d" % (tex.title().replace("_", ""), _dn[0]), "Decal", "Decals", props=props)


def floor_decal(tex, x, z, w, l, yaw=0.0, mod=1.0):
    c, s_ = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    decal(tex, (x, 0.05, z), ((c, 0, -s_), (0, 1, 0), (s_, 0, c)), (w, 0.3, l), mod)


def ceiling_decal(tex, x, z, w, l, mod=1.0):
    decal(tex, (x, 2.97, z), ((1, 0, 0), (0, -1, 0), (0, 0, -1)), (w, 0.3, l), mod)


def wall_decal(tex, x, y, z, n, w, h, mod=1.0, normal=None):
    """n: the wall's outward normal (into the room), axis aligned."""
    xa = (n[2], 0, -n[0])                      # up x n
    za = (0, -1, 0)
    decal(tex, (x, y, z), (xa, n, za), (w, 0.3, h), mod, normal)


# corridor: a leak by the ward doors, rust runs from the pipes, soot over the burn ward's
# door, a walked trail through the dust and the scrape of a bed dragged out of the ward
ceiling_decal("ceiling_leak", -5.3, 0.2, 1.7, 1.5)
floor_decal("water_stain", -5.2, 0.3, 1.5, 1.3, 20, 0.8)
wall_decal("streaks", 2.65, 2.0, -1.1, (0, 0, 1), 0.9, 1.4, 0.8)
wall_decal("soot", 5.25, 2.62, -1.1, (0, 0, 1), 1.7, 0.75, 0.85)
for i, (x, z, yaw) in enumerate(((-6.6, 0.05, 90), (-4.7, -0.05, 92), (-2.8, 0.05, 88), (-1.4, 0.45, 125))):
    floor_decal("footprints", x, z, 0.5, 1.8, yaw, 0.55)
floor_decal("drag_marks", -3.9, -0.45, 1.3, 1.5, 0, 0.8)
floor_decal("dust", 7.4, -0.7, 1.4, 1.2, 0, 0.8)
floor_decal("dust", -7.5, 0.7, 1.3, 1.3, 30, 0.8)
# shared ward: under the fallen ceiling, water round the windows, mould in the worst
# corner, plaster gone from the brick between the windows and by the west wall
floor_decal("dust", -7.05, -5.7, 2.7, 2.5, 10, 0.95)
ceiling_decal("ceiling_leak", -5.9, -5.9, 1.6, 1.5)
ceiling_decal("ceiling_leak", -7.3, -4.5, 1.2, 1.1, 0.8)
wall_decal("streaks", -6.95, 1.75, -6.6, (0, 0, 1), 0.5, 1.6)
wall_decal("streaks", -1.3, 1.75, -6.6, (0, 0, 1), 0.45, 1.5, 0.8)
wall_decal("mould", -7.55, 2.45, -6.6, (0, 0, 1), 1.0, 1.0)
wall_decal("mould", -8.0, 2.4, -6.1, (1, 0, 0), 1.0, 1.1)
wall_decal("brick", -4.05, 1.25, -6.6, (0, 0, 1), 1.0, 0.8, 1.0, BRICK_N)
wall_decal("brick", -8.0, 1.6, -3.1, (1, 0, 0), 1.1, 0.9, 1.0, BRICK_N)
floor_decal("floor_stain", -6.3, -3.0, 0.9, 0.8, 40)
floor_decal("drag_marks", -3.9, -2.1, 1.2, 1.3, 0, 0.7)
# room A: hardly touched: dust settled round the edges, one old stain in the corner
floor_decal("dust", 0.7, -6.1, 1.2, 1.0, 0, 0.7)
floor_decal("dust", 3.4, -2.0, 1.2, 1.0, 50, 0.6)
ceiling_decal("water_stain", 3.55, -6.15, 0.8, 0.7, 0.6)
# room B (burn ward): soot climbing the walls behind the figure and by the window
wall_decal("soot", 8.0, 1.3, -4.2, (-1, 0, 0), 2.4, 2.6)
wall_decal("soot", 6.95, 1.45, -6.6, (0, 0, 1), 1.4, 2.5, 0.8)
floor_decal("floor_stain", 7.05, -4.2, 2.4, 1.5, 90, 0.9)
ceiling_decal("ceiling_leak", 6.1, -5.9, 1.2, 1.1, 0.8)
# nurses' station: a spill by the desk, a trail from the door to the counter
floor_decal("floor_stain", -2.55, 3.55, 0.6, 0.5, 10, 0.7)
floor_decal("footprints", -1.6, 2.35, 0.5, 1.8, 120, 0.5)
# bathroom: mould on the ceiling and in the corner, rust runs under the window, a wet floor
ceiling_decal("mould", 2.1, 4.1, 1.5, 1.2)
ceiling_decal("mould", 0.6, 1.7, 1.0, 0.9, 0.8)
wall_decal("mould", 4.0, 2.4, 4.25, (-1, 0, 0), 1.0, 1.1)
wall_decal("streaks", 2.8, 1.0, 4.6, (0, 0, -1), 0.9, 1.1)
floor_decal("water_stain", 2.3, 3.3, 1.4, 1.2, 70, 0.8)
# staff quarters: barely lived out of: a ring on the ceiling, a spill by the cot
ceiling_decal("water_stain", -6.4, 1.9, 0.9, 0.8, 0.6)
floor_decal("floor_stain", -5.95, 3.7, 0.5, 0.45, 0, 0.6)

node("Storm", "Node3D", script=STORM, props={
    "lightning_light_path": 'NodePath("../Lights/Lightning")', "sky_flash_path": 'NodePath("../Lights/SkyFlash")',
    "thunder_emitter_path": 'NodePath("Thunder")'})
node("Thunder", "Node3D", "Storm", script=EMIT, props={
    "transform": T((0, 6, -28)), "volume_db": "0.0", "steam_config": THUNDER_SRC, "native_unit_size": "12.0",
    "native_volume_offset_db": "-12.4"})

out = ['[gd_scene load_steps=%d format=3]' % (len(ext) + len(subs) + 1), ""]
for i, (t, p) in enumerate(ext):
    out.append('[ext_resource type="%s" path="%s" id="%d"]' % (t, p, i + 1))
out.append("")
out += subs
out += nodes
open(OUT, "w").write("\n".join(out))
print("wrote", OUT, len(nodes), "nodes")
