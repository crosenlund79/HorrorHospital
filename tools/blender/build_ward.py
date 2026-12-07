"""Builds the abandoned ward for Operation 001 with Blender (bpy 5.x).

Run:  <python-with-bpy> tools/blender/build_ward.py <output_dir>

Coordinates are Godot space (X right, Y up, Z toward the viewer, metres); the
helpers from build_models.py convert to Blender space. Objects are named
"<acoustic>__<Name>" (acoustic = Steam Audio material in assets/acoustics/).
UVs are world-scale (1 unit == 1 m). Vertex colours feed the decay shader:
R = closeness to walls (floor dirt), G = damp factor, B = per-object random.

Plan (interior rectangles, ceiling 3.0 m; windows face north = -Z):
  corridor     x -8..8      z -1.1..1.1
  ward         x -8..-0.075 z -6.6..-1.25   (6 beds, 2 windows)
  room A       x 0.075..4   z -6.6..-1.25   (spawn; sink + mirror)
  room B       x 4.15..8    z -6.6..-1.25
  nurses       x -4..-0.075 z 1.25..4.6     (counter onto the corridor)
  bathroom     x 0.075..4   z 1.25..4.6     (basins + mirror, bath, WC)
  staff        x -8..-4.15  z 1.25..4.6     (Operation 006: staff quarters behind the
                                            store door, entered from the nurses' station)
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy  # noqa: E402
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import build_models as bm_util  # noqa: E402
from build_models import G, add_box, add_cyl, add_tube_path, finish, new_obj, reset  # noqa: E402

OUT = sys.argv[-1] if len(sys.argv) > 1 and not sys.argv[-1].endswith(".py") else "."
RNG = random.Random(1957)

H = 3.0
SLAB = 0.25
DOOR_H = 2.15

CORR = (-8.0, 8.0, -1.1, 1.1)
WARD = (-8.0, -0.075, -6.6, -1.25)
ROOMA = (0.075, 4.0, -6.6, -1.25)
ROOMB = (4.15, 8.0, -6.6, -1.25)
NURSE = (-4.0, -0.075, 1.25, 4.6)
BATH = (0.075, 4.0, 1.25, 4.6)
STAFF = (-8.0, -4.15, 1.25, 4.6)
ROOMS = {"corridor": CORR, "ward": WARD, "room_a": ROOMA, "room_b": ROOMB, "nurses": NURSE, "bathroom": BATH,
         "staff": STAFF}
DAMP = {"corridor": 0.55, "ward": 1.0, "room_a": 0.8, "room_b": 1.0, "nurses": 0.65, "bathroom": 1.0, "staff": 0.85}
# Operation 006: the doorway from the nurses' station into the staff quarters, in the
# partition at x -4.15..-4.0 (z0, z1); its leaf is a functional Door in Godot.
STAFF_DOOR = (3.5, 4.4)
OUTER = (-8.35, 8.35, -6.95, 4.95)

# Window openings: (wall, centre along wall, width, sill y, head y)
WINDOWS = {
    "Ward0": ("north", -5.9, 1.5, 0.9, 2.5),
    "Ward1": ("north", -2.2, 1.5, 0.9, 2.5),
    "RoomA": ("north", 2.05, 1.5, 0.9, 2.5),
    "RoomB": ("north", 6.1, 1.5, 0.9, 2.5),
    "Nurses": ("south", -2.0, 1.5, 0.9, 2.5),
    "Bath": ("south", 2.8, 0.9, 1.6, 2.45),
    "CorridorEnd": ("west", 0.0, 1.2, 0.9, 2.5),
}
# Door openings in the corridor walls: (wall, a0, a1, kind) kind: open / closed / counter / none
DOORS = {
    "Ward": ("corr_n", -4.6, -3.2, "open2"),
    "RoomA": ("corr_n", 0.6, 1.7, "open"),
    "RoomB": ("corr_n", 4.7, 5.8, "open"),
    "Store": ("corr_s", -6.5, -5.6, "closed"),
    "NurseDoor": ("corr_s", -1.25, -0.35, "none"),
    "Bath": ("corr_s", 0.6, 1.5, "open"),
    # Operation 005: the old linen-room door is now the elevator's landing (portal, doors
    # and shaft come from tools/blender/build_op005.py; nothing is built here)
    "Lift": ("corr_s", 5.85, 7.15, "lift"),
}
# Operation 005: the elevator shaft passes through the floor slab here (x0, x1, z0, z1)
SHAFT_HOLE = (5.0, 8.0, 1.25, 4.45)
COUNTER = (-3.6, -1.6, 1.05, 2.3)
COLLAPSE = (-7.7, -6.4, -6.3, -5.1)   # Operation 007: fallen ceiling over the shared ward's first bed
# Operation 012: the corridor's end window gave way to a doorway (z0, z1, y0, y1) into the
# children's ward beyond the west wall; its leaves are functional doors in Godot
WEST_DOORWAY = (-0.75, 0.75, 0.0, 2.3)
WEST_DOORWAY_REPLACES = ("CorridorEnd",)


def room_at(x, z):
    for name, (x0, x1, z0, z1) in ROOMS.items():
        if x0 - 1e-3 <= x <= x1 + 1e-3 and z0 - 1e-3 <= z <= z1 + 1e-3:
            return name
    return None


def inside_building(x, z):
    return OUTER[0] < x < OUTER[1] and OUTER[2] < z < OUTER[3]


# ---------------------------------------------------------------- mesh helpers

def export(path, objects):
    """glTF export like build_models.export, plus the active colour attribute."""
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
        o.modifiers.new("tri", "TRIANGULATE")  # n-gon caps would otherwise get no tangents
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
                              export_apply=True, export_yup=True, export_materials="EXPORT", export_image_format="NONE",
                              export_texcoords=True, export_normals=True, export_tangents=True,
                              export_vertex_color="ACTIVE")
    print("exported", path)


def set_colors(ob, fn):
    """Per-corner colours from fn(godot_pos, godot_normal, face_centre) -> (r, g, b)."""
    me = ob.data
    attr = me.color_attributes.new(name="Col", type="BYTE_COLOR", domain="CORNER")
    me.color_attributes.active_color = attr
    rnd = RNG.random()
    for poly in me.polygons:
        c = poly.center
        gc = Vector((c.x, c.z, -c.y))
        n = poly.normal
        gn = Vector((n.x, n.z, -n.y))
        for li in poly.loop_indices:
            v = me.vertices[me.loops[li].vertex_index].co
            r, g, b = fn(Vector((v.x, v.z, -v.y)), gn, gc)
            attr.data[li].color = (r, g, b if b is not None else rnd, 1.0)
    return ob


def assign_by_room(ob, mats, default_mat):
    """Material slot per face from the room the face looks into."""
    me = ob.data
    names = [m.name for m in me.materials]
    for p in me.polygons:
        c = p.center
        n = p.normal
        probe = Vector((c.x + n.x * 0.05, c.z + n.z * 0.05, -(c.y + n.y * 0.05)))
        room = room_at(probe.x, probe.z)
        if room is None:
            name = default_mat if inside_building(probe.x, probe.z) else "wall_exterior"
        else:
            name = mats.get(room, default_mat)
        p.material_index = names.index(name)


def wall_run(bmx, axis, t0, t1, a0, a1, openings, y_bottom=-SLAB, y_top=H + SLAB):
    """Wall along `axis` ('x' or 'z'), thickness t0..t1 across it, spanning a0..a1,
    with openings (o0, o1, y0, y1) along the run."""
    def box(u0, u1, y0, y1):
        if u1 - u0 < 1e-4 or y1 - y0 < 1e-4:
            return
        if axis == "x":
            add_box(bmx, (u0, y0, t0), (u1, y1, t1))
        else:
            add_box(bmx, (t0, y0, u0), (t1, y1, u1))
    cur = a0
    for (o0, o1, y0, y1) in sorted(openings):
        box(cur, o0, y_bottom, y_top)
        box(o0, o1, y_bottom, y0)
        box(o0, o1, y1, y_top)
        cur = o1
    box(cur, a1, y_bottom, y_top)


def loft(bmx, rings, mat=0, close_bottom=True, close_top=False):
    """Quad strips between rings of equal length (lists of Godot points)."""
    vs = [[bmx.verts.new(G(*p)) for p in ring] for ring in rings]
    n = len(rings[0])
    for a, b in zip(vs[:-1], vs[1:]):
        for i in range(n):
            f = bmx.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
            f.material_index = mat
    if close_bottom:
        f = bmx.faces.new(list(reversed(vs[0])))
        f.material_index = mat
    if close_top:
        f = bmx.faces.new(vs[-1])
        f.material_index = mat
    bmesh.ops.recalc_face_normals(bmx, faces=list(bmx.faces))
    return vs


def rrect(cx, cz, hw, hl, r, y, seg=6):
    """Rounded rectangle (half-width hw along x, half-length hl along z) at height y."""
    r = min(r, hw * 0.999, hl * 0.999)
    pts = []
    for (sx, sz, a0) in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        ccx, ccz = cx + sx * (hw - r), cz + sz * (hl - r)
        for i in range(seg + 1):
            a = math.radians(a0 + 90.0 * i / seg)
            pts.append((ccx + r * math.cos(a), y, ccz + r * math.sin(a)))
    return pts


def subsurf(ob, levels=1):
    m = ob.modifiers.new("sub", "SUBSURF")
    m.levels = levels
    m.render_levels = levels
    return ob


def floor_grid(bmx, x0, x1, z0, z1, step=0.25, y=0.0):
    nx = max(1, int(round((x1 - x0) / step)))
    nz = max(1, int(round((z1 - z0) / step)))
    grid = [[bmx.verts.new(G(x0 + (x1 - x0) * i / nx, y, z0 + (z1 - z0) * j / nz)) for j in range(nz + 1)]
            for i in range(nx + 1)]
    for i in range(nx):
        for j in range(nz):
            # Godot +Y up: counter-clockwise seen from above in Blender (x, -z)
            bmx.faces.new((grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]))
    bmesh.ops.recalc_face_normals(bmx, faces=list(bmx.faces))
    for f in bmx.faces:
        if f.normal.z < 0:
            f.normal_flip()


def jitter_chunk(bmx, centre, size, mat=0):
    res = bmesh.ops.create_icosphere(bmx, subdivisions=1, radius=1.0)
    sx, sy, sz = size
    for v in res["verts"]:
        v.co = Vector((v.co.x * sx * RNG.uniform(0.75, 1.25), v.co.y * sz * RNG.uniform(0.75, 1.25),
                       v.co.z * sy * RNG.uniform(0.6, 1.2)))
        if v.co.z < 0.0:
            v.co.z *= 0.15
    rot = Matrix.Rotation(RNG.uniform(0, math.tau), 3, "Z")
    bmesh.ops.rotate(bmx, verts=res["verts"], cent=(0, 0, 0), matrix=rot)
    bmesh.ops.translate(bmx, vec=G(*centre), verts=res["verts"])
    for f in {f for v in res["verts"] for f in v.link_faces}:
        f.material_index = mat


# ---------------------------------------------------------------- shell

def wall_openings():
    w = {"north": [], "south": [], "west": [], "east": []}
    for name, (wall, c, width, y0, y1) in WINDOWS.items():
        if name in WEST_DOORWAY_REPLACES:
            continue
        w[wall].append((c - width / 2, c + width / 2, y0, y1))
    w["east"].append((-0.75, 0.75, 0.0, 2.3))
    # Operation 012: the doorway into the children's ward (tools/blender/build_op012.py)
    w["west"].append(WEST_DOORWAY)
    return w


def door_openings():
    d = {"corr_n": [], "corr_s": []}
    for name, (wall, a0, a1, kind) in DOORS.items():
        d[wall].append((a0, a1, 0.0, DOOR_H if kind not in ("open2", "lift") else 2.2))
    d["corr_s"].append((COUNTER[0], COUNTER[1], COUNTER[2], COUNTER[3]))
    return d


def damp_color(exterior):
    def fn(p, n, c):
        room = room_at(c.x + n.x * 0.05, c.z + n.z * 0.05)
        damp = DAMP.get(room, 0.6)
        if not exterior:
            damp *= 0.65
        return (0.0, min(1.0, damp), None)
    return fn


def build_shell():
    objs = []
    wo = wall_openings()
    mats = ["wall_paint", "wall_bath", "wall_exterior"]
    room_mats = {"bathroom": "wall_bath"}

    bmx = bmesh.new()
    wall_run(bmx, "x", OUTER[2], -6.6, OUTER[0], OUTER[1], wo["north"])
    wall_run(bmx, "x", 4.6, OUTER[3], OUTER[0], OUTER[1], wo["south"])
    wall_run(bmx, "z", OUTER[0], -8.0, -6.6, 4.6, [(a, b, y0, y1) for (a, b, y0, y1) in wo["west"]])
    wall_run(bmx, "z", 8.0, OUTER[1], -6.6, 4.6, wo["east"])
    ob = new_obj("concrete__ExteriorWalls", bmx, mats)
    finish(ob, 1.0, 20)
    assign_by_room(ob, room_mats, "wall_paint")
    set_colors(ob, damp_color(True))
    objs.append(ob)

    do = door_openings()
    bmx = bmesh.new()
    wall_run(bmx, "x", -1.25, -1.1, -8.0, 8.0, do["corr_n"])
    wall_run(bmx, "x", 1.1, 1.25, -8.0, 8.0, do["corr_s"])
    for x in (-0.075, 4.0):
        wall_run(bmx, "z", x, x + 0.15 if x == 4.0 else 0.075, -6.6, -1.25, [])
    for (t0, t1) in ((-4.15, -4.0), (-0.075, 0.075), (4.0, 4.15)):
        ops = [(STAFF_DOOR[0], STAFF_DOOR[1], 0.0, DOOR_H)] if t0 == -4.15 else []
        wall_run(bmx, "z", t0, t1, 1.25, 4.6, ops)
    ob = new_obj("plaster__Partitions", bmx, mats)
    finish(ob, 1.0, 20)
    assign_by_room(ob, room_mats, "wall_paint")
    set_colors(ob, damp_color(False))
    objs.append(ob)

    # Floors: one grid per finish; R = closeness to the room's walls, G = damp.
    zones = {
        "floor_terrazzo": ["corridor", "nurses"],
        "floor_ward": ["ward", "room_a", "room_b", "staff"],
        "floor_mosaic": ["bathroom"],
    }
    for mat, rooms in zones.items():
        bmx = bmesh.new()
        for r in rooms:
            x0, x1, z0, z1 = ROOMS[r]
            floor_grid(bmx, x0, x1, z0, z1)
        if mat == "floor_terrazzo":
            # thresholds under the corridor doorways
            for name, (wall, a0, a1, kind) in DOORS.items():
                z0, z1 = (-1.25, -1.1) if wall == "corr_n" else (1.1, 1.25)
                if kind not in ("closed", "lift"):
                    add_box(bmx, (a0, -0.02, z0), (a1, 0.0, z1))
            add_box(bmx, (-4.15, -0.02, STAFF_DOOR[0]), (-4.0, 0.0, STAFF_DOOR[1]))
            add_box(bmx, (OUTER[0], -0.02, WEST_DOORWAY[0]), (-8.0, 0.0, WEST_DOORWAY[1]))
        ob = new_obj("tile__Floor_" + mat.split("_")[1].capitalize(), bmx, [mat])
        finish(ob, 1.0, 10)

        def fn(p, n, c, rooms=rooms):
            room = room_at(p.x, p.z) or rooms[0]
            x0, x1, z0, z1 = ROOMS[room]
            d = min(p.x - x0, x1 - p.x, p.z - z0, z1 - p.z)
            near = math.exp(-max(d, 0.0) / 0.45)
            corner = math.exp(-(min(p.x - x0, x1 - p.x) + min(p.z - z0, z1 - p.z)) / 0.8)
            damp = DAMP.get(room, 0.6)
            # wetter under the windows (north/south exterior walls)
            if room in ("ward", "room_a", "room_b"):
                damp *= 0.6 + 0.4 * math.exp(-(p.z - z0) / 1.5)
            return (min(1.0, near + corner * 0.5), min(1.0, damp), None)
        set_colors(ob, fn)
        objs.append(ob)

    bmx = bmesh.new()
    hx0, hx1, hz0, hz1 = SHAFT_HOLE
    y0, y1 = -SLAB - 0.05, -0.03
    add_box(bmx, (OUTER[0], y0, OUTER[2]), (OUTER[1], y1, hz0))
    add_box(bmx, (OUTER[0], y0, hz1), (OUTER[1], y1, OUTER[3]))
    add_box(bmx, (OUTER[0], y0, hz0), (hx0, y1, hz1))
    add_box(bmx, (hx1, y0, hz0), (OUTER[1], y1, hz1))
    ob = finish(new_obj("concrete__Slab", bmx, ["wall_exterior"]), 1.0)
    objs.append(ob)

    bmx = bmesh.new()
    # Operation 007: the shared ward's ceiling has partly fallen in (COLLAPSE); the joists,
    # lath and rubble come from tools/blender/build_op007.py (ceiling_collapse.glb)
    cx0, cx1, cz0, cz1 = COLLAPSE
    add_box(bmx, (OUTER[0], H, OUTER[2]), (OUTER[1], H + SLAB, cz0))
    add_box(bmx, (OUTER[0], H, cz1), (OUTER[1], H + SLAB, OUTER[3]))
    add_box(bmx, (OUTER[0], H, cz0), (cx0, H + SLAB, cz1))
    add_box(bmx, (cx1, H, cz0), (OUTER[1], H + SLAB, cz1))
    ob = finish(new_obj("plaster__Ceiling", bmx, ["ceiling_plaster"]), 1.0)
    set_colors(ob, lambda p, n, c: (0.0, 1.0, None))
    objs.append(ob)

    objs += build_skirting()
    objs += build_windows()
    objs += build_doors()
    objs += build_radiators()
    objs += build_counter()
    objs += build_pipes()
    return objs


def build_skirting():
    bmx = bmesh.new()
    hk, t = 0.16, 0.022
    gaps = {"corr_n": [], "corr_s": []}
    for name, (wall, a0, a1, kind) in DOORS.items():
        gaps[wall].append((a0, a1))
    gaps["corr_s"].append((COUNTER[0], COUNTER[1]))
    for name, (x0, x1, z0, z1) in ROOMS.items():
        if name == "bathroom":
            continue
        sides = [("x", z0, z0 + t, x0, x1), ("x", z1 - t, z1, x0, x1), ("z", x0, x0 + t, z0, z1), ("z", x1 - t, x1, z0, z1)]
        for axis, t0, t1, a0, a1 in sides:
            cuts = []
            if axis == "x":
                if abs(t0 + 1.1) < 0.2 or abs(t1 + 1.25) < 0.2 or abs(t0 + 1.25) < 0.05:
                    cuts = gaps["corr_n"]
                if abs(t1 - 1.1) < 0.2 or abs(t0 - 1.25) < 0.05 or abs(t1 - 1.25) < 0.05:
                    cuts = gaps["corr_s"]
            elif name == "corridor" and abs(t1 - 8.0) < 0.05:
                cuts = [(-0.75, 0.75)]
            elif name == "corridor" and abs(t0 + 8.0) < 0.05:
                cuts = [(WEST_DOORWAY[0], WEST_DOORWAY[1])]
            elif axis == "z" and (abs(t0 + 4.0) < 0.05 or abs(t1 + 4.15) < 0.05):
                cuts = [STAFF_DOOR]
            cur = a0
            for (c0, c1) in sorted(cuts):
                if c1 <= a0 or c0 >= a1:
                    continue
                if c0 - cur > 0.02:
                    wall_run(bmx, axis, t0, t1, cur, c0, [], 0.0, hk)
                cur = max(cur, c1)
            if a1 - cur > 0.02:
                wall_run(bmx, axis, t0, t1, cur, a1, [], 0.0, hk)
    ob = finish(new_obj("wood__Skirting", bmx, ["skirting_paint"]), 1.0)
    return [ob]


def window_frame(name, wall, c, width, y0, y1):
    """Steel (Crittall-type) window: outer frame, glazing bars, putty panes.
    Returns (frame_bm_parts, panes) built in a local frame mapped onto the wall."""
    cols = 2 if width > 1.0 else 1
    rows = 3 if (y1 - y0) > 1.2 else 2
    if wall == "north":
        glass, inward = -6.82, 1.0
    elif wall == "south":
        glass, inward = 4.82, -1.0
    else:
        glass, inward = -8.22, 1.0

    def P(u, v, w):
        """u along the wall, v up, w = offset into the room from the glass plane."""
        if wall in ("north", "south"):
            return (c + u, v, glass + inward * w)
        return (glass + inward * w, v, c + u)

    def box(bmx, u0, u1, v0, v1, w0, w1, bevel=0.003):
        a = P(u0, v0, w0)
        b = P(u1, v1, w1)
        add_box(bmx, (min(a[0], b[0]), min(a[1], b[1]), min(a[2], b[2])),
                (max(a[0], b[0]), max(a[1], b[1]), max(a[2], b[2])), bevel=bevel)

    hw = width / 2
    fw, bw, fd = 0.045, 0.022, 0.05
    frame = bmesh.new()
    box(frame, -hw, hw, y0, y0 + fw, -fd / 2, fd / 2)
    box(frame, -hw, hw, y1 - fw, y1, -fd / 2, fd / 2)
    box(frame, -hw, -hw + fw, y0, y1, -fd / 2, fd / 2)
    box(frame, hw - fw, hw, y0, y1, -fd / 2, fd / 2)
    iu0, iu1, iv0, iv1 = -hw + fw, hw - fw, y0 + fw, y1 - fw
    us = [iu0 + (iu1 - iu0) * i / cols for i in range(cols + 1)]
    vs = [iv0 + (iv1 - iv0) * j / rows for j in range(rows + 1)]
    for u in us[1:-1]:
        box(frame, u - bw / 2, u + bw / 2, iv0, iv1, -fd / 2 + 0.005, fd / 2 - 0.005, 0.002)
    for v in vs[1:-1]:
        box(frame, iu0, iu1, v - bw / 2, v + bw / 2, -fd / 2 + 0.005, fd / 2 - 0.005, 0.002)
    # opening-light handle (cockspur) on the lower middle bar
    box(frame, us[1] - 0.02 if cols > 1 else 0.02, us[1] + 0.06 if cols > 1 else 0.1, vs[1] - 0.06, vs[1] - 0.035,
        fd / 2, fd / 2 + 0.03, 0.004)
    frame_ob = new_obj("metal__Window" + name, frame, ["window_steel"])
    finish(frame_ob, 1.0, 30)
    panes = []
    k = 0
    for i in range(cols):
        for j in range(rows):
            pu0, pu1 = us[i] + (bw / 2 if i > 0 else 0), us[i + 1] - (bw / 2 if i < cols - 1 else 0)
            pv0, pv1 = vs[j] + (bw / 2 if j > 0 else 0), vs[j + 1] - (bw / 2 if j < rows - 1 else 0)
            bmx = bmesh.new()
            box(bmx, pu0, pu1, pv0, pv1, -0.003, 0.003, 0.0)
            tag = "Frosted" if name == "Bath" else ""
            ob = new_obj("glass__%s%s_%d" % (tag, name, k), bmx, ["glass_rain"])
            me = ob.data
            b2 = bmesh.new()
            b2.from_mesh(me)
            uv = b2.loops.layers.uv.verify()
            for f in b2.faces:
                for loop in f.loops:
                    co = loop.vert.co
                    gx, gy, gz = co.x, co.z, -co.y
                    along = (gx - c) if wall in ("north", "south") else (gz - c)
                    if wall == "south":
                        along = -along  # seen from inside, u runs left to right
                    if wall == "west":
                        along = -along
                    lo, hi = (pu0, pu1) if wall == "north" else (-pu1, -pu0)
                    loop[uv].uv = ((along - lo) / (hi - lo), (gy - pv0) / (pv1 - pv0))
            b2.to_mesh(me)
            b2.free()
            panes.append(ob)
            k += 1
    # interior sill: painted timber board
    sill = bmesh.new()
    box(sill, -hw - 0.05, hw + 0.05, y0 - 0.04, y0, fd / 2, 0.31, 0.008)
    sill_ob = finish(new_obj("wood__Sill" + name, sill, ["sill_paint"]), 1.0)
    set_colors(sill_ob, lambda p, n, c: (0.0, 0.8, None))
    return [frame_ob, sill_ob] + panes


def build_windows():
    objs = []
    for name, (wall, c, width, y0, y1) in WINDOWS.items():
        if name in WEST_DOORWAY_REPLACES:
            RNG.random()      # keeps the random sequence (and so the rest of the ward) unchanged
            continue
        objs += window_frame(name, wall, c, width, y0, y1)
    return objs


def door_leaf(bmx, hinge, width, angle_deg, inward, axis="x", mat=0, thick=0.045, height=DOOR_H - 0.01):
    """Leaf hinged at `hinge` (Godot x, z), closed along +axis, rotated by angle about Y."""
    hx, hz = hinge
    before = set(bmx.verts)
    if axis == "x":
        add_box(bmx, (hx, 0.012, hz - thick / 2), (hx + width, height, hz + thick / 2), mat=mat, bevel=0.004)
    else:
        add_box(bmx, (hx - thick / 2, 0.012, hz), (hx + thick / 2, height, hz + width), mat=mat, bevel=0.004)
    new = [v for v in bmx.verts if v not in before]
    # panel mouldings (two recessed panels read as raised strips)
    rot = Matrix.Rotation(math.radians(angle_deg) * inward, 3, "Z")
    bmesh.ops.rotate(bmx, verts=new, cent=G(hx, 0, hz), matrix=rot)
    return new


# Functional door leaves (Operation 002), Godot space: hinge (x, z) on the leaf's centre
# line, width, extension along +X (+1) or -X (-1), leaf height. The opening sign and the
# initial angle live in tools/gen_ward.py (DOORS_FUNCTIONAL).
DOOR_LEAVES = {
    "RoomA": ((0.615, -1.28), 1.07, 1, DOOR_H - 0.01),
    "RoomB": ((4.715, -1.28), 1.07, 1, DOOR_H - 0.01),
    "Bath": ((0.615, 1.28), 0.87, 1, DOOR_H - 0.01),
    "WardL": ((-4.59, -1.28), 0.69, 1, 2.19),
    "WardR": ((-3.21, -1.28), 0.69, -1, 2.19),
}


def build_door_leaves():
    """One closed leaf per functional door, modelled around its hinge (local origin):
    flush timber leaf, chrome kick plates and lever handles on both faces."""
    objs = []
    t = 0.045
    for name, ((hx, hz), w, ext, h) in DOOR_LEAVES.items():
        wood = bmesh.new()
        metal = bmesh.new()
        x0, x1 = (0.0, w) if ext > 0 else (-w, 0.0)
        add_box(wood, (x0, 0.012, -t / 2), (x1, h, t / 2), bevel=0.004)
        # kick plates and finger plates on both faces
        for s_ in (-1, 1):
            zf = s_ * (t / 2 + 0.0015)
            add_box(metal, (x0 + 0.03, 0.03, min(zf, zf + s_ * 0.002)), (x1 - 0.03, 0.26, max(zf, zf + s_ * 0.002)), bevel=0.001)
            hx_ = (x1 - 0.075) if ext > 0 else (x0 + 0.075)
            add_box(metal, (hx_ - 0.025, 0.93, min(zf, zf + s_ * 0.006)), (hx_ + 0.025, 1.13, max(zf, zf + s_ * 0.006)), bevel=0.002)
            lever_end = hx_ - 0.12 * ext
            add_tube_path(metal, [(hx_, 1.05, zf + s_ * 0.006), (hx_, 1.05, zf + s_ * 0.05),
                                  (lever_end, 1.05, zf + s_ * 0.05)], 0.009, segs=10)
        ob = finish(new_obj("Leaf_" + name, wood, ["door_paint"]), 1.0, 30)
        set_colors(ob, lambda p, n, c: (0.0, 0.7, None))
        objs.append(ob)
        objs.append(finish(new_obj("LeafHardware_" + name, metal, ["chrome_tarnished"]), 1.0, 60))
    return objs


def build_doors():
    objs = []
    leaves = bmesh.new()
    frames = bmesh.new()
    plates = bmesh.new()
    fw = 0.055
    for name, (wall, a0, a1, kind) in DOORS.items():
        z0, z1 = (-1.25, -1.1) if wall == "corr_n" else (1.1, 1.25)
        top = 2.2 if kind == "open2" else DOOR_H
        if kind not in ("none", "lift"):
            # pressed-steel frame around the opening, both faces
            for (zz0, zz1) in ((z0 - 0.012, z0), (z1, z1 + 0.012)):
                add_box(frames, (a0 - fw, 0, zz0), (a0, top + fw, zz1), bevel=0.004)
                add_box(frames, (a1, 0, zz0), (a1 + fw, top + fw, zz1), bevel=0.004)
                add_box(frames, (a0, top, zz0), (a1, top + fw, zz1), bevel=0.004)
            add_box(frames, (a0, 0, z0), (a0 + 0.012, top, z1))
            add_box(frames, (a1 - 0.012, 0, z0), (a1, top, z1))
            add_box(frames, (a0, top - 0.012, z0), (a1, top, z1))
        zc = (z0 + z1) / 2
        # "open"/"open2" doors are functional in Operation 002: their leaves are built
        # separately (build_door_leaves) and hinged in Godot (src/props/door.gd).
        if kind == "closed":
            add_box(leaves, (a0 + 0.01, 0.012, zc - 0.022), (a1 - 0.01, top - 0.006, zc + 0.022), bevel=0.004)
            hx = a1 - 0.1
            for s in (-1, 1):
                add_box(plates, (hx - 0.022, 0.96, zc + s * 0.022), (hx + 0.022, 1.14, zc + s * 0.03), bevel=0.003)
                add_tube_path(plates, [(hx, 1.05, zc + s * 0.03), (hx, 1.05, zc + s * 0.07),
                                       (hx - 0.12, 1.05, zc + s * 0.07)], 0.009, segs=10)
    # Operation 006: pressed-steel frame round the staff quarters' doorway (both faces)
    s0, s1 = STAFF_DOOR
    for (xx0, xx1) in ((-4.15 - 0.012, -4.15), (-4.0, -4.0 + 0.012)):
        add_box(frames, (xx0, 0, s0 - fw), (xx1, DOOR_H + fw, s0), bevel=0.004)
        add_box(frames, (xx0, 0, s1), (xx1, DOOR_H + fw, s1 + fw), bevel=0.004)
        add_box(frames, (xx0, DOOR_H, s0), (xx1, DOOR_H + fw, s1), bevel=0.004)
    add_box(frames, (-4.15, 0, s0), (-4.0, DOOR_H, s0 + 0.012))
    add_box(frames, (-4.15, 0, s1 - 0.012), (-4.0, DOOR_H, s1))
    add_box(frames, (-4.15, DOOR_H - 0.012, s0), (-4.0, DOOR_H, s1))
    # stairwell double doors in the east wall (closed, chained handles)
    for (zz0, zz1) in ((-0.75, -0.005), (0.005, 0.75)):
        add_box(leaves, (8.1 - 0.022, 0.012, zz0), (8.1 + 0.022, 2.29, zz1), bevel=0.004)
    for s in (-1, 1):
        add_tube_path(plates, [(8.05, 1.0, s * 0.12), (7.99, 1.0, s * 0.12), (7.99, 1.0, s * 0.36),
                               (8.05, 1.0, s * 0.36)], 0.012, segs=10)
    add_box(frames, (8.0 - 0.012, 0, -0.81), (8.0, 2.36, -0.75), bevel=0.004)
    add_box(frames, (8.0 - 0.012, 0, 0.75), (8.0, 2.36, 0.81), bevel=0.004)
    add_box(frames, (8.0 - 0.012, 2.3, -0.81), (8.0, 2.36, 0.81), bevel=0.004)
    # Operation 012: the same pressed-steel frame round the west doorway (corridor face)
    add_box(frames, (-8.0, 0, -0.81), (-8.0 + 0.012, 2.36, -0.75), bevel=0.004)
    add_box(frames, (-8.0, 0, 0.75), (-8.0 + 0.012, 2.36, 0.81), bevel=0.004)
    add_box(frames, (-8.0, 2.3, -0.81), (-8.0 + 0.012, 2.36, 0.81), bevel=0.004)
    ob = finish(new_obj("wood__DoorLeaves", leaves, ["door_paint"]), 1.0, 30)
    set_colors(ob, lambda p, n, c: (0.0, 0.7, None))
    objs.append(ob)
    objs.append(finish(new_obj("metal__DoorFrames", frames, ["frame_steel"]), 1.0, 30))
    objs.append(finish(new_obj("metal__DoorHardware", plates, ["chrome_tarnished"]), 1.0, 60))
    return objs


def radiator(bmx, x0, x1, z_wall, inward, y0=0.12, y1=0.72, depth=0.17):
    n = int((x1 - x0) / 0.065)
    zc = z_wall + inward * (0.06 + depth / 2)
    for i in range(n):
        x = x0 + 0.0325 + i * 0.065
        add_box(bmx, (x - 0.026, y0 + 0.04, zc - depth / 2), (x + 0.026, y1 - 0.04, zc + depth / 2), bevel=0.02, segs=3)
    for yy in (y0 + 0.04, y1 - 0.04):
        add_cyl(bmx, ((x0 + x1) / 2, yy, zc), 0.03, x1 - x0, axis="x", segs=12)
    for x in (x0 + 0.1, x1 - 0.1):
        add_box(bmx, (x - 0.03, 0.0, zc - depth / 2 - 0.02), (x + 0.03, y0 + 0.02, zc + depth / 2 + 0.02), bevel=0.01)
    # flow and return pipes into the floor
    add_tube_path(bmx, [(x1 + 0.05, -0.05, zc), (x1 + 0.05, y0 + 0.03, zc), (x1 - 0.02, y0 + 0.03, zc)], 0.015, segs=10)
    add_cyl(bmx, (x1 + 0.05, y0 + 0.03, zc), 0.024, 0.06, axis="y", segs=12)


def build_radiators():
    bmx = bmesh.new()
    for name, (wall, c, width, y0, y1) in WINDOWS.items():
        if wall == "north":
            radiator(bmx, c - 0.55, c + 0.55, -6.6, 1.0)
        elif name == "Nurses":
            radiator(bmx, c - 0.5, c + 0.5, 4.6, -1.0)
    # bathroom: tall radiator by the door
    radiator(bmx, 2.0, 2.65, 1.25, 1.0, 0.12, 1.0)
    ob = finish(new_obj("metal__Radiators", bmx, ["iron_paint"]), 1.0, 40)
    return [ob]


def build_counter():
    bmx = bmesh.new()
    x0, x1, y0, _ = COUNTER
    add_box(bmx, (x0 - 0.06, y0, 0.98), (x1 + 0.06, y0 + 0.045, 1.42), bevel=0.008, segs=2)
    # shelf under the counter on the station side
    add_box(bmx, (x0, 0.72, 1.25), (x1, 0.745, 1.6), bevel=0.004)
    for x in (x0 + 0.05, (x0 + x1) / 2, x1 - 0.05):
        add_box(bmx, (x - 0.012, 0.745, 1.25), (x + 0.012, y0, 1.28), bevel=0.003)
    ob = finish(new_obj("wood__Counter", bmx, ["door_paint"]), 1.0, 30)
    set_colors(ob, lambda p, n, c: (0.0, 0.5, None))
    return [ob]


def build_pipes():
    bmx = bmesh.new()
    # two heating mains along the corridor's north wall, under the ceiling
    for k, (y, r) in enumerate(((2.78, 0.032), (2.64, 0.026))):
        z = -1.1 + 0.09 + k * 0.02
        add_tube_path(bmx, [(-8.0, y, z), (8.0, y, z)], r, segs=14)
        for x in [-7.5 + 1.5 * i for i in range(11)]:
            add_box(bmx, (x - 0.015, y - r - 0.01, -1.1), (x + 0.015, y + r + 0.01, z + r + 0.01))
    # riser in the bathroom corner to the high-level cistern
    add_tube_path(bmx, [(0.13, 3.0, 4.52), (0.13, 2.25, 4.52), (1.75, 2.25, 4.52)], 0.012, segs=10)
    ob = finish(new_obj("metal__Pipes", bmx, ["iron_paint"]), 1.0, 40)
    return [ob]


# ---------------------------------------------------------------- fixtures

def basin(bmx, cx, cz, wall_x, top=0.84, hw=0.27, hl=0.21):
    """Wall-hung fireclay basin against a wall at x=wall_x (projects +x)."""
    bx = wall_x + hl
    outer = [rrect(bx, cz, hl * 0.78, hw * 0.75, 0.08, top - 0.2),
             rrect(bx, cz, hl * 0.95, hw * 0.95, 0.09, top - 0.06),
             rrect(bx, cz, hl, hw, 0.1, top)]
    inner = [rrect(bx, cz, hl - 0.03, hw - 0.03, 0.08, top + 0.008),
             rrect(bx + 0.01, cz, hl - 0.07, hw - 0.08, 0.07, top - 0.08),
             rrect(bx + 0.01, cz, hl - 0.12, hw - 0.14, 0.05, top - 0.14)]
    rings = outer + [[(p[0], top + 0.012, p[2]) for p in rrect(bx, cz, hl - 0.012, hw - 0.012, 0.09, 0)]] + inner
    loft(bmx, rings, 0, close_bottom=True, close_top=True)
    # splash-back block against the wall
    add_box(bmx, (wall_x, top - 0.02, cz - hw), (wall_x + 0.06, top + 0.08, cz + hw), mat=0, bevel=0.015)


def taps(bmx, cx, cz, wall_x, top=0.84, mat=0):
    for dz in (-0.09, 0.09):
        x = wall_x + 0.035
        add_cyl(bmx, (x, top + 0.13, cz + dz), 0.016, 0.1, axis="y", mat=mat, segs=14)
        add_tube_path(bmx, [(x, top + 0.17, cz + dz), (x + 0.06, top + 0.17, cz + dz), (x + 0.075, top + 0.12, cz + dz)],
                      0.008, mat=mat, segs=10)
        for a in (0, 90):
            ra = math.radians(a)
            add_tube_path(bmx, [(x - 0.03 * math.cos(ra), top + 0.19, cz + dz - 0.03 * math.sin(ra)),
                                (x + 0.03 * math.cos(ra), top + 0.19, cz + dz + 0.03 * math.sin(ra))], 0.006, mat=mat,
                          segs=8)
    # trap and waste pipe into the wall
    add_tube_path(bmx, [(wall_x + 0.21, top - 0.15, cz), (wall_x + 0.21, top - 0.32, cz), (wall_x + 0.12, top - 0.38, cz),
                        (wall_x, top - 0.38, cz)], 0.018, mat=mat, segs=12)


def mirror_frame(bmx, wall_x, z0, z1, y0, y1, mat_frame=0, mat_back=1):
    """Frame and backing board for a mirror on a wall at x=wall_x facing +x.
    The reflective surface itself is a PlanarMirror node added in Godot at x=wall_x+0.016."""
    add_box(bmx, (wall_x, y0 - 0.02, z0 - 0.02), (wall_x + 0.012, y1 + 0.02, z1 + 0.02), mat=mat_back)
    t, d = 0.018, 0.022
    add_box(bmx, (wall_x, y0 - t, z0 - t), (wall_x + d, y0, z1 + t), mat=mat_frame, bevel=0.004)
    add_box(bmx, (wall_x, y1, z0 - t), (wall_x + d, y1 + t, z1 + t), mat=mat_frame, bevel=0.004)
    add_box(bmx, (wall_x, y0, z0 - t), (wall_x + d, y1, z0), mat=mat_frame, bevel=0.004)
    add_box(bmx, (wall_x, y0, z1), (wall_x + d, y1, z1 + t), mat=mat_frame, bevel=0.004)
    # glass shelf brackets under the mirror
    for z in (z0 + 0.05, z1 - 0.05):
        add_box(bmx, (wall_x, y0 - 0.12, z - 0.008), (wall_x + 0.12, y0 - 0.1, z + 0.008), mat=mat_frame, bevel=0.003)


def bathtub(bmx, x0, x1, z0, z1, top=0.62):
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    hw, hl = (x1 - x0) / 2, (z1 - z0) / 2
    outer = [rrect(cx, cz, hw * 0.78, hl * 0.85, 0.22, 0.17),
             rrect(cx, cz, hw * 0.9, hl * 0.93, 0.28, 0.3),
             rrect(cx, cz, hw * 0.97, hl * 0.985, 0.32, 0.52),
             rrect(cx, cz, hw, hl, 0.34, top - 0.03),
             rrect(cx, cz, hw + 0.02, hl + 0.02, 0.35, top)]
    lip = [rrect(cx, cz, hw + 0.012, hl + 0.012, 0.35, top + 0.025)]
    inner = [rrect(cx, cz, hw - 0.04, hl - 0.04, 0.3, top + 0.01),
             rrect(cx, cz, hw - 0.07, hl - 0.08, 0.27, top - 0.15),
             rrect(cx + 0.0, cz + 0.03, hw - 0.12, hl - 0.16, 0.2, 0.26),
             rrect(cx, cz + 0.05, hw - 0.18, hl - 0.25, 0.15, 0.23)]
    loft(bmx, outer + lip + inner, 0, close_bottom=True, close_top=True)


def claw_feet(bmx, x0, x1, z0, z1, mat=0):
    for x in (x0 + 0.12, x1 - 0.12):
        for z in (z0 + 0.22, z1 - 0.22):
            add_tube_path(bmx, [(x, 0.2, z), (x + (0.03 if x > (x0 + x1) / 2 else -0.03), 0.09,
                                               z + (0.03 if z > (z0 + z1) / 2 else -0.03)),
                                (x + (0.05 if x > (x0 + x1) / 2 else -0.05), 0.03,
                                 z + (0.05 if z > (z0 + z1) / 2 else -0.05))], 0.035, mat=mat, segs=12)
            add_cyl(bmx, (x + (0.055 if x > (x0 + x1) / 2 else -0.055), 0.02,
                          z + (0.055 if z > (z0 + z1) / 2 else -0.055)), 0.04, 0.04, mat=mat, segs=12)


def toilet(bmx, cx, cz, wall_z, mat=0):
    """Pedestal WC facing -z (back against a wall at wall_z), fireclay."""
    bowl_c = wall_z - 0.36

    def ell(cz2, hw, hl, y, n=24):
        return [(cx + hw * math.cos(2 * math.pi * i / n), y, cz2 + hl * math.sin(2 * math.pi * i / n)) for i in range(n)]
    rings = [ell(bowl_c + 0.02, 0.12, 0.14, 0.0), ell(bowl_c + 0.03, 0.11, 0.13, 0.15), ell(bowl_c, 0.14, 0.2, 0.3),
             ell(bowl_c - 0.01, 0.18, 0.25, 0.39), ell(bowl_c - 0.01, 0.185, 0.255, 0.405),
             ell(bowl_c - 0.01, 0.15, 0.21, 0.41), ell(bowl_c + 0.02, 0.09, 0.12, 0.28),
             ell(bowl_c + 0.04, 0.06, 0.07, 0.2)]
    loft(bmx, rings, mat, close_bottom=True, close_top=True)
    add_box(bmx, (cx - 0.1, 0.25, bowl_c + 0.12), (cx + 0.1, 0.4, wall_z), mat=mat, bevel=0.03)


def build_bathroom():
    fire = bmesh.new()      # fireclay / enamel
    metal = bmesh.new()     # tarnished chrome
    iron = bmesh.new()      # painted cast iron
    wood = bmesh.new()      # painted timber
    wx = 0.075
    for cz in (2.65, 3.45):
        basin(fire, wx + 0.2, cz, wx)
        taps(metal, wx + 0.2, cz, wx)
        for dz in (-0.17, 0.17):
            add_tube_path(iron, [(wx, 0.68, cz + dz), (wx + 0.3, 0.68, cz + dz), (wx + 0.3, 0.75, cz + dz)], 0.012, segs=8)
    mirror_frame(metal, wx, 2.3, 3.8, 1.22, 1.88)
    bathtub(fire, 3.2, 3.95, 2.65, 4.5)
    claw_feet(iron, 3.2, 3.95, 2.65, 4.5)
    add_tube_path(metal, [(3.85, 0.62, 4.5), (3.85, 0.85, 4.58), (3.85, 0.85, 4.6)], 0.012, segs=10)
    add_cyl(metal, (3.85, 0.98, 4.56), 0.03, 0.08, axis="z", segs=16)
    toilet(fire, 1.95, 4.3, 4.6)
    # high-level cistern, flush pipe and pull chain
    add_box(iron, (1.75, 2.12, 4.38), (2.15, 2.38, 4.6), bevel=0.02)
    add_tube_path(iron, [(1.95, 2.12, 4.52), (1.95, 0.46, 4.52), (1.95, 0.4, 4.42)], 0.016, segs=10)
    for i in range(30):
        y = 2.1 - i * 0.03
        add_cyl(metal, (2.1, y, 4.36), 0.006, 0.02, axis="y", segs=6)
    add_cyl(metal, (2.1, 1.18, 4.36), 0.018, 0.08, axis="y", segs=12)
    # WC cubicle: two painted timber partitions, door removed (hinges left)
    for x in (1.45, 2.5):
        add_box(wood, (x - 0.02, 0.15, 3.35), (x + 0.02, 2.05, 4.6), bevel=0.006)
        add_box(wood, (x - 0.03, 0.0, 3.35), (x + 0.03, 0.15, 3.42), bevel=0.005)
    add_box(wood, (1.45, 1.98, 3.33), (2.5, 2.05, 3.37), bevel=0.006)
    for y in (0.4, 1.7):
        add_box(metal, (2.47, y, 3.33), (2.53, y + 0.1, 3.36), bevel=0.003)
    objs = [
        finish(new_obj("tile__BathFireclay", fire, ["ceramic_aged"]), 1.0, 50),
        finish(new_obj("metal__BathChrome", metal, ["chrome_tarnished"]), 1.0, 60),
        finish(new_obj("metal__BathIron", iron, ["iron_paint"]), 1.0, 50),
        finish(new_obj("wood__BathCubicle", wood, ["door_paint"]), 1.0, 30),
    ]
    set_colors(objs[3], lambda p, n, c: (0.0, 1.0, None))
    return objs


def build_room_a_sink():
    fire = bmesh.new()
    metal = bmesh.new()
    wx = 0.075
    basin(fire, wx + 0.2, -3.75, wx, hw=0.24, hl=0.19)
    taps(metal, wx + 0.2, -3.75, wx)
    mirror_frame(metal, wx, -4.0, -3.5, 1.2, 1.8)
    return [finish(new_obj("tile__RoomASink", fire, ["ceramic_aged"]), 1.0, 50),
            finish(new_obj("metal__RoomAChrome", metal, ["chrome_tarnished"]), 1.0, 60)]


def build_debris():
    chunks = bmesh.new()
    paper = bmesh.new()
    # Operation 007: rubble where the building decayed (none in the intact room A)
    piles = [((0.4, 0.75), 10, 0.45), ((-5.4, 0.3), 12, 0.5), ((-5.3, -3.9), 10, 0.6), ((7.2, -6.1), 10, 0.4),
             ((-2.6, 0.9), 6, 0.3), ((3.2, 3.0), 8, 0.3), ((-7.6, -2.2), 12, 0.4), ((5.6, -2.2), 6, 0.3),
             ((-1.2, -6.2), 8, 0.35)]
    for (cx, cz), n, spread in piles:
        for i in range(n):
            r = RNG.uniform(0.015, 0.06) if i > 2 else RNG.uniform(0.06, 0.11)
            x = cx + RNG.gauss(0, spread * 0.45)
            z = cz + RNG.gauss(0, spread * 0.45)
            jitter_chunk(chunks, (x, 0.0, z), (r, r * RNG.uniform(0.25, 0.5), r * RNG.uniform(0.6, 1.2)))
    for (cx, cz, a) in ((-3.0, 2.1, 20), (-2.2, 2.9, 75), (-1.0, 0.3, 140), (-3.5, 3.9, 10), (-1.4, 3.3, 35),
                        (-6.4, -0.4, 200), (-0.7, 2.2, 300), (6.9, -3.0, 50), (-4.4, -2.7, 120)):
        w, l = 0.21, 0.297
        before = set(paper.verts)
        nseg = 4
        verts = []
        for i in range(nseg + 1):
            row = []
            for j in range(2):
                x = -w / 2 + w * j
                z = -l / 2 + l * i / nseg
                y = 0.002 + 0.01 * math.sin(i / nseg * math.pi) * RNG.uniform(0.3, 1.5) + 0.004 * (i == 0)
                row.append(paper.verts.new(G(x, y, z)))
            verts.append(row)
        for i in range(nseg):
            paper.faces.new((verts[i][0], verts[i][1], verts[i + 1][1], verts[i + 1][0]))
        new = [v for v in paper.verts if v not in before]
        bmesh.ops.rotate(paper, verts=new, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(a), 3, "Z"))
        bmesh.ops.translate(paper, vec=G(cx, 0, cz), verts=new)
    bmesh.ops.recalc_face_normals(paper, faces=list(paper.faces))
    for f in paper.faces:
        if f.normal.z < 0:
            f.normal_flip()
    ob1 = finish(new_obj("none__PlasterChunks", chunks, ["ceiling_plaster"]), 1.0, 25)
    set_colors(ob1, lambda p, n, c: (0.0, 0.3, None))
    ob2 = finish(new_obj("none__Papers", paper, ["paper_old"]), 1.0, 80)
    return [ob1, ob2]


def build_mattress():
    bmx = bmesh.new()
    add_box(bmx, (-0.42, 0.0, -0.95), (0.42, 0.14, 0.95), bevel=0.045, segs=3)
    ob = new_obj("fabric__Mattress", bmx, ["mattress_ticking"])
    finish(ob, 1.0, 50)
    bm_util.subdivide_displace(ob, levels=2, strength=0.025, size=0.35)
    # sag in the middle where it was slept on
    sag = ob.modifiers.new("sag", "SIMPLE_DEFORM")
    sag.deform_method = "BEND"
    sag.angle = math.radians(-6)
    sag.deform_axis = "X"
    return [ob]


def main():
    reset()
    objs = build_shell() + build_bathroom() + build_room_a_sink() + build_debris()
    export(OUT + "/ward_shell.glb", objs)
    reset()
    export(OUT + "/mattress.glb", build_mattress())
    reset()
    export(OUT + "/door_leaves.glb", build_door_leaves())


if __name__ == "__main__":
    main()
