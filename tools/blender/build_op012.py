"""Builds the Operation 012 children's ward with Blender (bpy 5.x).

Run:  <python-with-bpy> tools/blender/build_op012.py <output_dir>

The wing lies west of the Operation 001 ward on the same floor (Godot space, metres;
origin = the ward's origin), entered through the doorway that replaced the corridor's
end window (tools/blender/build_ward.py WEST_DOORWAY). Plan (interior, ceiling 3.0 m):

  corridor      x -24.0..-8.38  z -1.1..1.1   (west end window)
  dormitory     x -16.9..-8.38  z -6.6..-1.25 (eight cots, two north windows)
  observation   x -19.4..-17.05 z -6.6..-1.25 (glazed onto the dormitory, the playroom
                                               and the corridor)
  playroom      x -24.0..-19.55 z -6.6..-1.25
  bathroom      x -12.3..-8.38  z 1.25..4.6
  side room 1   x -15.2..-12.45 z 1.25..4.6
  side room 2   x -18.1..-15.35 z 1.25..4.6
  side room 3   x -21.0..-18.25 z 1.25..4.6   (window boarded)
  store         x -24.0..-21.15 z 1.25..4.6   (no window)

Writes:
  cw_shell.glb          walls, floors, ceiling, windows, door frames, skirting, coves, dado
                        rail, nursery frieze, signage, radiators, pipes, the observation
                        station's glazing and counter, the bathroom's fittings, pinned
                        drawings, bunting and paper chains, boarded window
  cw_door_leaves.glb    the wing's door leaves (Door.leaves_scene)
  cot.glb, cot_bare.glb, child_bed.glb, child_bed_bare.glb, teddy.glb, rocking_horse.glb,
  toy_block.glb, toy_blocks_pile.glb, toy_train.glb, ball.glb, small_chair.glb,
  small_chair_red.glb, small_table.glb, toy_shelf.glb, blackboard.glb, mobile.glb,
  oxygen_tent.glb, child_hand.glb, under_bed_child.glb, pram.glb, toy_box.glb, potty.glb

Objects are named "<acoustic>__<Name>" (src/environment/room.gd). Material slot names map
to res://assets/materials/<name>.tres (tools/patch_imports.py).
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
import build_ward as bw  # noqa: E402
from build_models import G, add_box, add_cyl, add_tube_path, finish, new_obj, reset  # noqa: E402
from build_props import ellipsoid, lathe  # noqa: E402

OUT = sys.argv[1] if len(sys.argv) > 1 else "."
RNG = random.Random(1962)
bw.RNG = random.Random(1963)      # the ward helpers' own randomness (vertex colours)

H = 3.0
SLAB = 0.25
DOOR_H = 2.15
E = -8.38          # the wing's east face (a lining over the old exterior wall)
W = -24.0
OW = -24.35
N, S = -6.6, 4.6
ON, OS = -6.95, 4.95

ROOMS = {
    "corridor": (W, E, -1.1, 1.1),
    "dorm": (-16.9, E, N, -1.25),
    "obs": (-19.4, -17.05, N, -1.25),
    "play": (W, -19.55, N, -1.25),
    "bath": (-12.3, E, 1.25, S),
    "side1": (-15.2, -12.45, 1.25, S),
    "side2": (-18.1, -15.35, 1.25, S),
    "side3": (-21.0, -18.25, 1.25, S),
    "store": (W, -21.15, 1.25, S),
}
DAMP = {"corridor": 0.6, "dorm": 0.85, "obs": 0.5, "play": 0.75, "bath": 1.0, "side1": 0.7, "side2": 0.8,
        "side3": 1.0, "store": 0.95}

# window openings: (wall, centre along the wall, width, sill y, head y)
WINDOWS = {
    "Dorm0": ("north", -14.7, 1.5, 0.9, 2.5),
    "Dorm1": ("north", -10.6, 1.5, 0.9, 2.5),
    "Play": ("north", -21.8, 1.5, 0.9, 2.5),
    "Side1": ("south", -13.82, 1.0, 0.9, 2.4),
    "Side2": ("south", -16.72, 1.0, 0.9, 2.4),
    "Side3": ("south", -19.62, 1.0, 0.9, 2.4),
    "Bath": ("south", -10.35, 0.9, 1.6, 2.45),
    "End": ("west", 0.0, 1.2, 0.9, 2.5),
}
GLASS = {"north": -6.82, "south": 4.82, "west": -24.22}

# corridor doorways: name: (wall "n"/"s", a0, a1, top)
DOORS = {
    "Dorm": ("n", -13.4, -12.0, 2.2),
    "Obs": ("n", -19.25, -18.35, DOOR_H),
    "Play": ("n", -21.2, -20.3, DOOR_H),
    "Bath": ("s", -10.9, -10.0, DOOR_H),
    "Side1": ("s", -14.3, -13.45, DOOR_H),
    "Side2": ("s", -17.2, -16.35, DOOR_H),
    "Side3": ("s", -20.1, -19.25, DOOR_H),
    "Store": ("s", -23.0, -22.15, DOOR_H),
}
OBS_CORR_WINDOW = (-18.15, -17.25, 0.95, 2.05)
OBS_DORM_WINDOW = (-5.6, -2.2, 0.95, 2.1)      # in the partition x -17.05..-16.9 (z0, z1, y0, y1)
OBS_PLAY_WINDOW = (-4.8, -2.2, 0.95, 2.1)      # in the partition x -19.55..-19.4
ENTRY = (-0.75, 0.75, 0.0, 2.3)                # the doorway from the old corridor (z0, z1, y0, y1)
SOUTH_PARTITIONS = [(-12.45, -12.3), (-15.35, -15.2), (-18.25, -18.1), (-21.15, -21.0)]
NORTH_PARTITIONS = [(-17.05, -16.9), (-19.55, -19.4)]
BEAMS = [-11.0, -15.275, -19.4, -22.6]

# pinned drawings: (slot, centre, wall normal, tilt degrees, scale)
DRAW_W, DRAW_H = 0.21, 0.28


def room_at(x, z):
    for name, (x0, x1, z0, z1) in ROOMS.items():
        if x0 - 1e-3 <= x <= x1 + 1e-3 and z0 - 1e-3 <= z <= z1 + 1e-3:
            return name
    return None


def inside(x, z):
    return OW < x < -8.35 and ON < z < OS


def bbox(bm, a, b, mat=0, bevel=0.0):
    add_box(bm, (min(a[0], b[0]), min(a[1], b[1]), min(a[2], b[2])),
            (max(a[0], b[0]), max(a[1], b[1]), max(a[2], b[2])), mat, bevel=bevel)


def assign_by_room(ob):
    me = ob.data
    names = [m.name for m in me.materials]
    for p in me.polygons:
        c, n = p.center, p.normal
        probe = Vector((c.x + n.x * 0.05, c.z + n.z * 0.05, -(c.y + n.y * 0.05)))
        room = room_at(probe.x, probe.z)
        if room is None:
            name = "cw_wall_paint" if inside(probe.x, probe.z) else "wall_exterior"
        else:
            name = "cw_wall_bath" if room == "bath" else "cw_wall_paint"
        p.material_index = names.index(name)


def damp_color(exterior):
    def fn(p, n, c):
        room = room_at(c.x + n.x * 0.05, c.z + n.z * 0.05)
        damp = DAMP.get(room, 0.6) * (1.0 if exterior else 0.65)
        return (0.0, min(1.0, damp), None)
    return fn


def prism(bm, p0, p1, side, pts, mat=0):
    (x0, y0, z0), (x1, y1, z1) = p0, p1
    sx, sz = side
    rings = [[bm.verts.new(G(px + sx * u, py + v, pz + sz * u)) for (u, v) in pts] for (px, py, pz) in (p0, p1)]
    n = len(pts)
    faces = [bm.faces.new((rings[0][i], rings[0][(i + 1) % n], rings[1][(i + 1) % n], rings[1][i])) for i in range(n)]
    faces.append(bm.faces.new(rings[0]))
    faces.append(bm.faces.new(list(reversed(rings[1]))))
    for f in faces:
        f.material_index = mat
    bmesh.ops.recalc_face_normals(bm, faces=faces)


def gaps(a0, a1, holes, pad=0.0):
    out, cur = [], a0
    for (h0, h1) in sorted(holes):
        if h1 + pad <= cur or h0 - pad >= a1:
            continue
        if h0 - pad > cur:
            out.append((cur, h0 - pad))
        cur = max(cur, h1 + pad)
    if cur < a1:
        out.append((cur, a1))
    return out


def orient(f, n):
    """Point face f along the Godot-space normal n."""
    f.normal_update()
    if f.normal.dot(Vector(G(*n))) < 0:
        f.normal_flip()


def two_sided(bm, pts, mat=0, eps=0.0006):
    """A thin card: the polygon twice, back to back (no material needs culling off)."""
    vs = [bm.verts.new(G(*p)) for p in pts]
    f = bm.faces.new(vs)
    f.material_index = mat
    f.normal_update()
    nn = f.normal.copy()
    vs2 = [bm.verts.new(v.co - nn * eps) for v in reversed(vs)]
    f2 = bm.faces.new(vs2)
    f2.material_index = mat
    return f


def quad_uv(bm, uvl, corners, uvs, mat=0):
    vs = [bm.verts.new(G(*p)) for p in corners]
    f = bm.faces.new(vs)
    f.material_index = mat
    for loop, uv in zip(f.loops, uvs):
        loop[uvl].uv = uv
    return f


def wall_quad(bm, uvl, centre, normal, w, h, uv_rect, mat=0, tilt=0.0, lift=0.0):
    """A quad on a wall facing `normal` (axis aligned), mapped to uv_rect (u0, v0, u1, v1)."""
    n = Vector(normal)
    up = Vector((0, 1, 0))
    r = up.cross(n)
    if tilt:
        rot = Matrix.Rotation(math.radians(tilt), 3, n)
        r, up = rot @ r, rot @ up
    c = Vector(centre) + n * lift
    corners = [c - r * w / 2 - up * h / 2, c + r * w / 2 - up * h / 2, c + r * w / 2 + up * h / 2, c - r * w / 2 + up * h / 2]
    u0, v0, u1, v1 = uv_rect
    return quad_uv(bm, uvl, [tuple(p) for p in corners], ((u0, v0), (u1, v0), (u1, v1), (u0, v1)), mat)


def draw_uv(slot):
    col, row = slot % 4, slot // 4
    u0, u1 = col * 256 / 1024, (col + 1) * 256 / 1024
    v1 = 1.0 - row * 341 / 1024
    v0 = 1.0 - (row + 1) * 341 / 1024
    return (u0 + 0.002, v0 + 0.002, u1 - 0.002, v1 - 0.002)


SIGN_SLOTS = ["childrens", "playroom", "observation", "bathroom", "side1", "side2", "side3", "store"]


def sign_uv(name):
    k = SIGN_SLOTS.index(name)
    x, y = (k % 2) * 512, (k // 2) * 128
    return (x / 1024, 1.0 - (y + 128) / 512, (x + 512) / 1024, 1.0 - y / 512)


# ---------------------------------------------------------------- shell

def build_walls():
    objs = []
    mats = ["cw_wall_paint", "cw_wall_bath", "wall_exterior"]
    wo = {"north": [], "south": [], "west": []}
    for name, (wall, c, width, y0, y1) in WINDOWS.items():
        wo[wall].append((c - width / 2, c + width / 2, y0, y1))
    bmx = bmesh.new()
    bw.wall_run(bmx, "x", ON, N, OW, -8.35, wo["north"])
    bw.wall_run(bmx, "x", S, OS, OW, -8.35, wo["south"])
    bw.wall_run(bmx, "z", OW, W, N, S, wo["west"])
    ob = new_obj("concrete__CWExteriorWalls", bmx, mats)
    finish(ob, 1.0, 20)
    assign_by_room(ob)
    bw.set_colors(ob, damp_color(True))
    objs.append(ob)

    bmx = bmesh.new()
    dn = [(a0, a1, 0.0, top) for (wall, a0, a1, top) in DOORS.values() if wall == "n"] + [OBS_CORR_WINDOW]
    ds = [(a0, a1, 0.0, top) for (wall, a0, a1, top) in DOORS.values() if wall == "s"]
    bw.wall_run(bmx, "x", -1.25, -1.1, W, E, dn)
    bw.wall_run(bmx, "x", 1.1, 1.25, W, E, ds)
    # lining over the old building's exterior wall, with the doorway
    bw.wall_run(bmx, "z", E, -8.35, N, S, [ENTRY])
    for (t0, t1) in NORTH_PARTITIONS:
        ops = [OBS_DORM_WINDOW] if t0 == -17.05 else [OBS_PLAY_WINDOW]
        bw.wall_run(bmx, "z", t0, t1, N, -1.25, ops)
    for (t0, t1) in SOUTH_PARTITIONS:
        bw.wall_run(bmx, "z", t0, t1, 1.25, S, [])
    ob = new_obj("plaster__CWPartitions", bmx, mats)
    finish(ob, 1.0, 20)
    assign_by_room(ob)
    bw.set_colors(ob, damp_color(False))
    objs.append(ob)
    return objs


def build_floors():
    objs = []
    zones = {"cw_floor_corr": ["corridor"], "cw_floor": ["dorm", "obs", "side1", "side2", "side3", "store"],
             "cw_floor_wood": ["play"], "cw_floor_mosaic": ["bath"]}
    for mat, rooms in zones.items():
        bmx = bmesh.new()
        for r in rooms:
            x0, x1, z0, z1 = ROOMS[r]
            bw.floor_grid(bmx, x0, x1, z0, z1)
        if mat == "cw_floor_corr":
            for (wall, a0, a1, top) in DOORS.values():
                z0, z1 = (-1.25, -1.1) if wall == "n" else (1.1, 1.25)
                add_box(bmx, (a0, -0.02, z0), (a1, 0.0, z1))
            add_box(bmx, (E, -0.02, ENTRY[0]), (-8.35, 0.0, ENTRY[1]))
        ob = new_obj("tile__CWFloor_" + mat[3:], bmx, [mat])
        finish(ob, 1.0, 10)

        def fn(p, n, c, rooms=rooms):
            room = room_at(p.x, p.z) or rooms[0]
            x0, x1, z0, z1 = ROOMS[room]
            d = min(p.x - x0, x1 - p.x, p.z - z0, z1 - p.z)
            near = math.exp(-max(d, 0.0) / 0.45)
            corner = math.exp(-(min(p.x - x0, x1 - p.x) + min(p.z - z0, z1 - p.z)) / 0.8)
            return (min(1.0, near + corner * 0.5), min(1.0, DAMP.get(room, 0.6)), None)
        bw.set_colors(ob, fn)
        objs.append(ob)
    bmx = bmesh.new()
    add_box(bmx, (OW, -SLAB - 0.05, ON), (-8.35, -0.03, OS))
    objs.append(finish(new_obj("concrete__CWSlab", bmx, ["wall_exterior"]), 1.0))
    bmx = bmesh.new()
    add_box(bmx, (OW, H, ON), (-8.35, H + SLAB, OS))
    ob = finish(new_obj("plaster__CWCeiling", bmx, ["cw_ceiling"]), 1.0)
    bw.set_colors(ob, lambda p, n, c: (0.0, 0.9, None))
    objs.append(ob)
    return objs


def window_frame(name, wall, c, width, y0, y1):
    """Steel window like build_ward.window_frame, on the wing's own glass planes."""
    cols = 2 if width > 1.0 else 1
    rows = 3 if (y1 - y0) > 1.2 else 2
    glass = GLASS[wall]
    inward = -1.0 if wall == "south" else 1.0

    def P(u, v, w):
        if wall in ("north", "south"):
            return (c + u, v, glass + inward * w)
        return (glass + inward * w, v, c + u)

    def box(bmx, u0, u1, v0, v1, w0, w1, bevel=0.003):
        a, b = P(u0, v0, w0), P(u1, v1, w1)
        bbox(bmx, a, b, bevel=bevel)

    hw = width / 2
    fw, bwid, fd = 0.045, 0.022, 0.05
    frame = bmesh.new()
    box(frame, -hw, hw, y0, y0 + fw, -fd / 2, fd / 2)
    box(frame, -hw, hw, y1 - fw, y1, -fd / 2, fd / 2)
    box(frame, -hw, -hw + fw, y0, y1, -fd / 2, fd / 2)
    box(frame, hw - fw, hw, y0, y1, -fd / 2, fd / 2)
    iu0, iu1, iv0, iv1 = -hw + fw, hw - fw, y0 + fw, y1 - fw
    us = [iu0 + (iu1 - iu0) * i / cols for i in range(cols + 1)]
    vs = [iv0 + (iv1 - iv0) * j / rows for j in range(rows + 1)]
    for u in us[1:-1]:
        box(frame, u - bwid / 2, u + bwid / 2, iv0, iv1, -fd / 2 + 0.005, fd / 2 - 0.005, 0.002)
    for v in vs[1:-1]:
        box(frame, iu0, iu1, v - bwid / 2, v + bwid / 2, -fd / 2 + 0.005, fd / 2 - 0.005, 0.002)
    out = [finish(new_obj("metal__CWWindow" + name, frame, ["window_steel"]), 1.0, 30)]
    k = 0
    for i in range(cols):
        for j in range(rows):
            pu0, pu1 = us[i] + (bwid / 2 if i > 0 else 0), us[i + 1] - (bwid / 2 if i < cols - 1 else 0)
            pv0, pv1 = vs[j] + (bwid / 2 if j > 0 else 0), vs[j + 1] - (bwid / 2 if j < rows - 1 else 0)
            bmx = bmesh.new()
            uvl = bmx.loops.layers.uv.verify()
            corners = [P(pu0, pv0, 0.0), P(pu1, pv0, 0.0), P(pu1, pv1, 0.0), P(pu0, pv1, 0.0)]
            # seen from inside, u runs left to right
            flip = wall in ("south", "west")
            uvs = ((1, 0), (0, 0), (0, 1), (1, 1)) if flip else ((0, 0), (1, 0), (1, 1), (0, 1))
            quad_uv(bmx, uvl, corners, uvs)
            bmesh.ops.recalc_face_normals(bmx, faces=list(bmx.faces))
            # a thin pane (both faces), like the ward's
            ret = bmesh.ops.extrude_face_region(bmx, geom=list(bmx.faces))
            off = Vector(G(*(P(0, 0, 0.006)))) - Vector(G(*(P(0, 0, 0.0))))
            bmesh.ops.translate(bmx, vec=off, verts=[v for v in ret["geom"] if isinstance(v, bmesh.types.BMVert)])
            bmesh.ops.translate(bmx, vec=-off / 2, verts=list(bmx.verts))
            bmesh.ops.recalc_face_normals(bmx, faces=list(bmx.faces))
            tag = "Frosted" if name == "Bath" else ""
            out.append(new_obj("glass__%sCW%s_%d" % (tag, name, k), bmx, ["glass_rain"]))
            k += 1
    sill = bmesh.new()
    box(sill, -hw - 0.05, hw + 0.05, y0 - 0.04, y0, fd / 2, 0.31, 0.008)
    ob = finish(new_obj("wood__CWSill" + name, sill, ["sill_paint"]), 1.0)
    bw.set_colors(ob, lambda p, n, c: (0.0, 0.8, None))
    out.append(ob)
    return out


def door_frame(bm, wall_axis, t0, t1, a0, a1, top, faces=(True, True)):
    """Pressed-steel frame round an opening in a wall (along x: faces at z t0/t1)."""
    fw = 0.055

    def B(u0, u1, v0, v1, w0, w1):
        if wall_axis == "x":
            bbox(bm, (u0, v0, w0), (u1, v1, w1), bevel=0.004)
        else:
            bbox(bm, (w0, v0, u0), (w1, v1, u1), bevel=0.004)
    for k, (ww0, ww1) in enumerate(((t0 - 0.012, t0), (t1, t1 + 0.012))):
        if not faces[k]:
            continue
        B(a0 - fw, a0, 0, top + fw, ww0, ww1)
        B(a1, a1 + fw, 0, top + fw, ww0, ww1)
        B(a0, a1, top, top + fw, ww0, ww1)
    B(a0, a0 + 0.012, 0, top, t0, t1)
    B(a1 - 0.012, a1, 0, top, t0, t1)
    B(a0, a1, top - 0.012, top, t0, t1)


def build_details():
    objs = []
    frames = bmesh.new()
    for name, (wall, a0, a1, top) in DOORS.items():
        t0, t1 = (-1.25, -1.1) if wall == "n" else (1.1, 1.25)
        door_frame(frames, "x", t0, t1, a0, a1, top)
    door_frame(frames, "z", E, -8.35, ENTRY[0], ENTRY[1], ENTRY[3], faces=(True, False))
    objs.append(finish(new_obj("metal__CWDoorFrames", frames, ["frame_steel"]), 1.0, 30))

    # observation glazing: steel frames and clear wired glass (interior, no rain)
    gl = bmesh.new()
    gf = bmesh.new()
    for (axis, t0, t1, a0, a1, y0, y1) in (("x", -1.25, -1.1) + OBS_CORR_WINDOW,
                                           ("z", -17.05, -16.9) + OBS_DORM_WINDOW,
                                           ("z", -19.55, -19.4) + OBS_PLAY_WINDOW):
        tm = (t0 + t1) / 2
        n = max(1, int(round((a1 - a0) / 0.6)))
        for i in range(n + 1):
            u = a0 + (a1 - a0) * i / n
            u0, u1 = max(a0, u - 0.02), min(a1, u + 0.02)
            if axis == "x":
                bbox(gf, (u0, y0, t0 - 0.005), (u1, y1, t1 + 0.005), bevel=0.003)
            else:
                bbox(gf, (t0 - 0.005, y0, u0), (t1 + 0.005, y1, u1), bevel=0.003)
        for v in (y0, y1, (y0 + y1) / 2 + 0.25):
            v0, v1 = max(y0, v - 0.02), min(y1, v + 0.02)
            if axis == "x":
                bbox(gf, (a0, v0, t0 - 0.005), (a1, v1, t1 + 0.005), bevel=0.003)
            else:
                bbox(gf, (t0 - 0.005, v0, a0), (t1 + 0.005, v1, a1), bevel=0.003)
        if axis == "x":
            bbox(gl, (a0, y0, tm - 0.003), (a1, y1, tm + 0.003))
        else:
            bbox(gl, (tm - 0.003, y0, a0), (tm + 0.003, y1, a1))
    objs.append(finish(new_obj("metal__CWObsFrames", gf, ["frame_steel"]), 1.0, 30))
    objs.append(finish(new_obj("none__CWObsGlass", gl, ["cw_glass_clear"]), 1.0))

    # observation counter under the corridor window (station side) and a sill on the corridor
    wood = bmesh.new()
    a0, a1, y0, _ = OBS_CORR_WINDOW
    bbox(wood, (a0 - 0.08, y0 - 0.045, -1.62), (a1 + 0.08, y0, -1.1), bevel=0.006)
    bbox(wood, (a0 - 0.04, 0.0, -1.58), (a0, y0 - 0.045, -1.25), bevel=0.004)
    bbox(wood, (a1, 0.0, -1.58), (a1 + 0.04, y0 - 0.045, -1.25), bevel=0.004)
    bbox(wood, (a0 - 0.06, y0 - 0.04, -1.1), (a1 + 0.06, y0, -0.98), bevel=0.006)
    for (t0, t1, (z0, z1, yy0, _)) in ((-17.05, -16.9, OBS_DORM_WINDOW), (-19.55, -19.4, OBS_PLAY_WINDOW)):
        bbox(wood, (t0 - 0.12, yy0 - 0.04, z0 - 0.05), (t1 + 0.12, yy0, z1 + 0.05), bevel=0.006)
    ob = finish(new_obj("wood__CWObsCounter", wood, ["door_paint"]), 1.0, 30)
    bw.set_colors(ob, lambda p, n, c: (0.0, 0.5, None))
    objs.append(ob)

    # skirting
    sk = bmesh.new()
    hk, t = 0.16, 0.022
    holes_n = [(a0, a1) for (w_, a0, a1, top) in DOORS.values() if w_ == "n"]
    holes_s = [(a0, a1) for (w_, a0, a1, top) in DOORS.values() if w_ == "s"]
    for name, (x0, x1, z0, z1) in ROOMS.items():
        if name == "bath":
            continue
        sides = [("x", z0, z0 + t, x0, x1), ("x", z1 - t, z1, x0, x1), ("z", x0, x0 + t, z0, z1), ("z", x1 - t, x1, z0, z1)]
        for axis, t0_, t1_, a0_, a1_ in sides:
            cuts = []
            if axis == "x" and (abs(t0_ + 1.1) < 0.05 or abs(t1_ + 1.25) < 0.05):
                cuts = holes_n
            if axis == "x" and (abs(t1_ - 1.1) < 0.05 or abs(t0_ - 1.25) < 0.05):
                cuts = holes_s
            if axis == "z" and name == "corridor" and abs(t1_ - E) < 0.05:
                cuts = [(ENTRY[0], ENTRY[1])]
            for (u0, u1) in gaps(a0_, a1_, cuts):
                if axis == "x":
                    add_box(sk, (u0, 0.0, t0_), (u1, hk, t1_))
                else:
                    add_box(sk, (t0_, 0.0, u0), (t1_, hk, u1))
    objs.append(finish(new_obj("wood__CWSkirting", sk, ["skirting_paint"]), 1.0))

    # coves, beams and pilasters in the corridor
    cove = bmesh.new()
    sec = [(0.0, 0.0), (0.0, -0.11), (0.03, -0.07), (0.07, -0.03), (0.11, 0.0)]
    for name, (x0, x1, z0, z1) in ROOMS.items():
        for (p0, p1, side) in (((x0, H, z0), (x1, H, z0), (0, 1)), ((x0, H, z1), (x1, H, z1), (0, -1)),
                               ((x0, H, z0), (x0, H, z1), (1, 0)), ((x1, H, z0), (x1, H, z1), (-1, 0))):
            prism(cove, p0, p1, side, sec)
    objs.append(finish(new_obj("CWCoves", cove, ["cw_ceiling"]), 1.0, 60))
    walls = bmesh.new()
    for bx in BEAMS:
        add_box(walls, (bx - 0.16, H - 0.27, -1.1), (bx + 0.16, H, 1.1), bevel=0.012)
        for zf, s in ((-1.1, 1), (1.1, -1)):
            if any(a0 - 0.2 < bx < a1 + 0.2 for (w_, a0, a1, top) in DOORS.values()
                   if (w_ == "n") == (zf < 0)):
                continue
            bbox(walls, (bx - 0.15, 0.0, zf), (bx + 0.15, H - 0.27, zf + s * 0.07), bevel=0.008)
            bbox(walls, (bx - 0.185, H - 0.38, zf), (bx + 0.185, H - 0.27, zf + s * 0.1), bevel=0.01)
            bbox(walls, (bx - 0.17, 0.0, zf), (bx + 0.17, 0.16, zf + s * 0.085), bevel=0.006)
    objs.append(finish(new_obj("CWPilasters", walls, ["cw_wall_paint"]), 1.0, 30))

    # dado rail in the corridor
    rail = bmesh.new()
    rsec = [(0.0, -0.035), (0.018, -0.03), (0.024, 0.0), (0.016, 0.02), (0.0, 0.025)]
    hn = [(a0 - 0.16, a1 + 0.16) for (a0, a1) in holes_n] + [(OBS_CORR_WINDOW[0] - 0.1, OBS_CORR_WINDOW[1] + 0.1)]
    hs = [(a0 - 0.16, a1 + 0.16) for (a0, a1) in holes_s]
    for zf, side, holes in ((-1.1, (0, 1), hn), (1.1, (0, -1), hs)):
        for (a, b) in gaps(W, E, holes):
            prism(rail, (a, 1.2, zf), (b, 1.2, zf), side, rsec)
    objs.append(finish(new_obj("CWDadoRail", rail, ["skirting_paint"]), 1.0, 50))

    # architraves round the corridor doorways (corridor face)
    arch = bmesh.new()
    for (wall, a0, a1, top) in DOORS.values():
        zf, s = (-1.1, 1) if wall == "n" else (1.1, -1)
        off, ow = 0.055, 0.1
        for (u0, u1) in ((a0 - off - ow, a0 - off), (a1 + off, a1 + off + ow)):
            bbox(arch, (u0, 0.0, zf), (u1, top + off + ow, zf + s * 0.018), bevel=0.004)
            bbox(arch, (u0 - 0.01, 0.0, zf), (u1 + 0.01, 0.2, zf + s * 0.036), bevel=0.004)
        bbox(arch, (a0 - off, top + off, zf), (a1 + off, top + off + ow, zf + s * 0.018), bevel=0.004)
    # the entry doorway, wing face
    for (u0, u1) in ((ENTRY[0] - 0.165, ENTRY[0] - 0.065), (ENTRY[1] + 0.065, ENTRY[1] + 0.165)):
        bbox(arch, (E - 0.018, 0.0, u0), (E, 2.46, u1), bevel=0.004)
    bbox(arch, (E - 0.018, 2.36, ENTRY[0] - 0.165), (E, 2.46, ENTRY[1] + 0.165), bevel=0.004)
    ob = finish(new_obj("CWArchitraves", arch, ["door_paint"]), 1.0, 30)
    objs.append(ob)

    # window surrounds
    wb = bmesh.new()
    for name, (wall, c, width, y0, y1) in WINDOWS.items():
        hw = width / 2
        face, s = {"north": (N, 1), "south": (S, -1), "west": (W, 1)}[wall]

        def B(u0, u1, v0, v1, d0, d1):
            if wall in ("north", "south"):
                bbox(wb, (c + u0, v0, face + s * d0), (c + u1, v1, face + s * d1), bevel=0.004)
            else:
                bbox(wb, (face + s * d0, v0, c + u0), (face + s * d1, v1, c + u1), bevel=0.004)
        ow = 0.11
        B(-hw - ow, -hw, y0 - 0.04, y1 + ow, 0.0, 0.02)
        B(hw, hw + ow, y0 - 0.04, y1 + ow, 0.0, 0.02)
        B(-hw - ow, hw + ow, y1, y1 + ow, 0.0, 0.02)
        if name != "Bath":
            B(-hw - 0.08, hw + 0.08, y0 - 0.24, y0 - 0.04, 0.0, 0.022)
    objs.append(finish(new_obj("CWWindowSurrounds", wb, ["sill_paint"]), 1.0, 30))

    # radiators under the north windows and in the side rooms
    rad = bmesh.new()
    for name, (wall, c, width, y0, y1) in WINDOWS.items():
        if wall == "north":
            bw.radiator(rad, c - 0.55, c + 0.55, N, 1.0)
        elif name.startswith("Side"):
            bw.radiator(rad, c - 0.35, c + 0.35, S, -1.0)
    bw.radiator(rad, -11.8, -11.2, 1.25, 1.0, 0.12, 0.85)
    objs.append(finish(new_obj("metal__CWRadiators", rad, ["iron_paint"]), 1.0, 40))

    # heating mains along the corridor's north wall; conduit to the bulbs
    pipes = bmesh.new()
    for k, (y, r) in enumerate(((2.78, 0.032), (2.64, 0.026))):
        z = -1.1 + 0.09 + k * 0.02
        add_tube_path(pipes, [(W, y, z), (E, y, z)], r, segs=14)
        for x in [-23.5 + 1.5 * i for i in range(11)]:
            add_box(pipes, (x - 0.015, y - r - 0.01, -1.1), (x + 0.015, y + r + 0.01, z + r + 0.01))
    for (x, z) in ((-23.93, -6.53), (-8.45, 4.52), (-23.93, 4.52), (-16.98, -6.52)):
        add_tube_path(pipes, [(x, 0.0, z), (x, H, z)], 0.028, segs=12)
    objs.append(finish(new_obj("metal__CWPipes", pipes, ["iron_paint"]), 2.0, 40))

    # vents
    grille = bmesh.new()
    for (cx, cy, cz, nz) in ((-14.0, 2.45, -1.1, 1), (-20.0, 2.45, 1.1, -1), (-11.2, 2.62, S, -1), (-22.0, 2.62, N, 1)):
        w, h = 0.34, 0.22
        bbox(grille, (cx - w / 2, cy - h / 2, cz), (cx + w / 2, cy + h / 2, cz + nz * 0.004))
        for k in range(7):
            v = cy - h / 2 + 0.035 + k * (h - 0.07) / 6
            bbox(grille, (cx - w / 2 + 0.02, v - 0.006, cz), (cx + w / 2 - 0.02, v + 0.006, cz + nz * 0.012))
    objs.append(finish(new_obj("CWVents", grille, ["iron_paint"]), 2.0, 40))
    return objs


def build_decor():
    """Signs, the nursery frieze, pinned drawings, bunting and paper chains, the boarded
    window of side room 3."""
    objs = []
    # -- signs above the corridor doorways
    sg = bmesh.new()
    uvl = sg.loops.layers.uv.verify()
    plates = bmesh.new()
    items = [("childrens", (E - 0.0065, 2.62, 0.0), (-1, 0, 0), 0.72, 0.18)]
    for name, slot in (("Dorm", "childrens"), ("Obs", "observation"), ("Play", "playroom"), ("Bath", "bathroom"),
                       ("Side1", "side1"), ("Side2", "side2"), ("Side3", "side3"), ("Store", "store")):
        wall, a0, a1, top = DOORS[name]
        zf, n = (-1.1 + 0.0065, (0, 0, 1)) if wall == "n" else (1.1 - 0.0065, (0, 0, -1))
        items.append((slot, ((a0 + a1) / 2, top + 0.3, zf), n, 0.6, 0.15))
    for slot, c, n, w, h in items:
        wall_quad(sg, uvl, c, n, w, h, sign_uv(slot))
        cc = Vector(c) - Vector(n) * 0.0035
        r = Vector((0, 1, 0)).cross(Vector(n))
        a = cc - r * (w / 2) - Vector((0, h / 2, 0)) - Vector(n) * 0.003
        b = cc + r * (w / 2) + Vector((0, h / 2, 0)) + Vector(n) * 0.003
        bbox(plates, tuple(a), tuple(b))
    objs.append(new_obj("none__CWSigns", sg, ["cw_signs"]))
    objs.append(finish(new_obj("none__CWSignPlates", plates, ["iron_paint"]), 1.0))

    # -- nursery frieze (dormitory and playroom; a strip of paper at 1.35..1.6 m)
    fr = bmesh.new()
    uvl = fr.loops.layers.uv.verify()
    y0, y1 = 1.38, 1.6
    for room in ("dorm", "play", "side1"):
        x0, x1, z0, z1 = ROOMS[room]
        runs = [("x", z0, x0, x1, (0, 0, 1)), ("x", z1, x0, x1, (0, 0, -1)), ("z", x0, z0, z1, (1, 0, 0)),
                ("z", x1, z0, z1, (-1, 0, 0))]
        for axis, t, a0, a1, n in runs:
            holes = []
            for name, (wall, c, width, wy0, wy1) in WINDOWS.items():
                if wy0 < y1 and wy1 > y0:
                    if axis == "x" and ((wall == "north" and abs(t - N) < 0.01) or (wall == "south" and abs(t - S) < 0.01)):
                        holes.append((c - width / 2 - 0.12, c + width / 2 + 0.12))
            if axis == "x" and abs(t + 1.25) < 0.01:
                holes += [(a0_ - 0.06, a1_ + 0.06) for (w_, a0_, a1_, top) in DOORS.values() if w_ == "n"]
            if axis == "x" and abs(t - 1.25) < 0.01:
                holes += [(a0_ - 0.06, a1_ + 0.06) for (w_, a0_, a1_, top) in DOORS.values() if w_ == "s"]
            if axis == "z" and abs(t + 16.9) < 0.01:
                holes.append((OBS_DORM_WINDOW[0] - 0.06, OBS_DORM_WINDOW[1] + 0.06))
            if axis == "z" and abs(t + 19.55) < 0.01:
                holes.append((OBS_PLAY_WINDOW[0] - 0.06, OBS_PLAY_WINDOW[1] + 0.06))
            # torn away in places
            for k in range(int((a1 - a0) / 2.5)):
                if RNG.random() < 0.5:
                    u = RNG.uniform(a0, a1)
                    holes.append((u, u + RNG.uniform(0.2, 0.9)))
            for (u0, u1) in gaps(a0 + 0.02, a1 - 0.02, holes):
                lift = 0.004
                if axis == "x":
                    p = [(u0, y0, t + n[2] * lift), (u1, y0, t + n[2] * lift), (u1, y1, t + n[2] * lift), (u0, y1, t + n[2] * lift)]
                else:
                    p = [(t + n[0] * lift, y0, u0), (t + n[0] * lift, y0, u1), (t + n[0] * lift, y1, u1), (t + n[0] * lift, y1, u0)]
                uvs = ((u0 / 2.4, 0), (u1 / 2.4, 0), (u1 / 2.4, 1), (u0 / 2.4, 1))
                orient(quad_uv(fr, uvl, p, uvs), n)
    ob = new_obj("none__CWFrieze", fr, ["cw_frieze"])
    objs.append(ob)

    # -- drawings pinned to the walls (crayon atlas); many in side room 1 and the playroom
    dr = bmesh.new()
    uvl = dr.loops.layers.uv.verify()
    pins = bmesh.new()
    spots = []
    # playroom west wall and north wall
    for i in range(7):
        spots.append(((W + 0.003, 1.15 + (i % 2) * 0.36, -5.6 + i * 0.5), (1, 0, 0)))
    for i in range(3):
        spots.append(((-23.75 + i * 0.3, 1.3 + (i % 2) * 0.33, N + 0.003), (0, 0, 1)))
    # side room 1: covering a wall, as if someone kept drawing
    for r in range(3):
        for i in range(6):
            if RNG.random() < 0.85:
                spots.append(((-12.453, 0.75 + r * 0.38 + RNG.uniform(-0.04, 0.04), 1.65 + i * 0.4 + RNG.uniform(-0.05, 0.05)),
                              (-1, 0, 0)))
    for i, x in enumerate((-15.0, -14.65, -13.25, -12.95, -12.65)):
        spots.append(((x, 1.2 + (i % 2) * 0.3, 1.253), (0, 0, 1)))
    # corridor by the dormitory door, dormitory above two cots
    for i in range(4):
        spots.append(((-14.9 + i * 0.34, 1.45 + (i % 2) * 0.08, -1.1 + 0.003), (0, 0, 1)))
    for (x, y) in ((-9.6, 1.25), (-9.25, 1.32), (-15.7, 1.2)):
        spots.append(((x, y, -1.25 - 0.003), (0, 0, -1)))
    for k, (c, n) in enumerate(spots):
        slot = RNG.randrange(11) if k % 5 else (k // 5) % 12
        tilt = RNG.uniform(-7, 7)
        wall_quad(dr, uvl, c, n, DRAW_W, DRAW_H, draw_uv(slot), tilt=tilt, lift=0.0015)
        # drawing pin top centre
        nn = Vector(n)
        up = Vector((0, 1, 0))
        pc = Vector(c) + up * (DRAW_H / 2 - 0.02) + nn * 0.004
        add_cyl(pins, tuple(pc), 0.005, 0.006, axis="x" if n[0] else "z", segs=8)
    objs.append(new_obj("none__CWDrawings", dr, ["cw_drawings"]))
    objs.append(finish(new_obj("none__CWPins", pins, ["cw_toy_red"]), 1.0))

    # -- bunting: triangular flags on a sagging string across the dormitory and the playroom,
    # broken and hanging in places; paper chains looped from the corners
    bun = bmesh.new()
    string = bmesh.new()
    lines = [((-16.7, 2.55, -6.4), (-8.6, 2.55, -1.5), True), ((-16.7, 2.55, -1.5), (-8.6, 2.55, -6.4), False),
             ((-23.8, 2.6, -6.4), (-19.8, 2.6, -1.5), False)]
    for (a, b, broken) in lines:
        a, b = Vector(a), Vector(b)
        npts = 24
        cut = int(npts * 0.55) if broken else None
        pts = []
        for i in range(npts + 1):
            t = i / npts
            p = a.lerp(b, t)
            p.y -= 0.45 * math.sin(math.pi * t)
            pts.append(p)
        if cut:
            # the string has snapped: the far part hangs down from the far end
            hang = [pts[i].copy() for i in range(cut, npts + 1)]
            for k, p in enumerate(hang):
                d = (len(hang) - 1 - k) / len(hang)
                p.y = b.y - 0.1 - d * 1.5
                p.x = b.x + (p.x - b.x) * 0.15
                p.z = b.z + (p.z - b.z) * 0.15
            seg1, seg2 = pts[:cut], hang
        else:
            seg1, seg2 = pts, []
        for seg in (seg1, seg2):
            if len(seg) < 2:
                continue
            add_tube_path(string, [tuple(p) for p in seg], 0.002, segs=5)
            for i in range(len(seg) - 1):
                if RNG.random() < 0.18:
                    continue      # flags missing
                p0, p1 = seg[i], seg[i + 1]
                m = (p0 + p1) / 2
                tip = m + Vector((RNG.uniform(-0.02, 0.02), -0.17, RNG.uniform(-0.02, 0.02)))
                two_sided(bun, [tuple(p0), tuple(p1), tuple(tip)], i % 4)
    objs.append(finish(new_obj("none__CWBunting", bun, ["cw_toy_red", "cw_toy_blue", "cw_toy_yellow", "cw_toy_green"]), 1.0))
    objs.append(finish(new_obj("none__CWBuntingString", string, ["paper_old"]), 1.0))

    # -- side room 3: window boarded from inside
    brd = bmesh.new()
    wall, c, width, y0, y1 = WINDOWS["Side3"]
    for k in range(5):
        yy = y0 + 0.08 + k * (y1 - y0 - 0.16) / 4
        tilt = RNG.uniform(-0.06, 0.06)
        a = (c - width / 2 - 0.14, yy - 0.07 + tilt, S - 0.04)
        b = (c + width / 2 + 0.14, yy + 0.07 - tilt, S - 0.015)
        bbox(brd, a, b, bevel=0.004)
    ob = finish(new_obj("wood__CWBoards", brd, ["wood_raw"]), 1.0, 30)
    objs.append(ob)
    return objs


def build_bathroom():
    fire = bmesh.new()
    metal = bmesh.new()
    iron = bmesh.new()
    wood = bmesh.new()
    wx = -12.3
    for cz in (2.0, 2.75, 3.5):
        bw.basin(fire, wx + 0.2, cz, wx, top=0.6, hw=0.22, hl=0.18)
        bw.taps(metal, wx + 0.2, cz, wx, top=0.6)
    # a long low mirror strip, long since gone dark (no reflection: a silvered back board)
    bbox(metal, (wx, 0.95, 1.75), (wx + 0.02, 1.25, 3.75), bevel=0.004)
    # bath against the east wall, on claw feet
    bw.bathtub(fire, -9.18, -8.45, 1.45, 3.05)
    bw.claw_feet(iron, -9.18, -8.45, 1.45, 3.05)
    # two low WCs against the south wall with low timber partitions
    for x in (-9.0, -9.85):
        bw.toilet(fire, x, 4.3, S)
        bbox(iron, (x - 0.15, 1.35, 4.38), (x + 0.15, 1.6, 4.6), bevel=0.02)
        add_tube_path(iron, [(x, 1.35, 4.5), (x, 0.42, 4.5), (x, 0.36, 4.42)], 0.014, segs=10)
    for x in (-9.42, -10.28):
        bbox(wood, (x - 0.02, 0.1, 3.7), (x + 0.02, 1.4, S), bevel=0.006)
    # coat hooks with small towels along the north wall, west of the doorway (Operation 014:
    # they ran on across the door opening, x -10.89 .. -10.02)
    for i in range(6):
        x = -12.15 + i * 0.2
        add_tube_path(metal, [(x, 1.32, 1.25), (x, 1.32, 1.3), (x, 1.36, 1.31)], 0.006, segs=6)
    objs = [finish(new_obj("tile__CWBathFireclay", fire, ["ceramic_aged"]), 1.0, 50),
            finish(new_obj("metal__CWBathChrome", metal, ["chrome_tarnished"]), 1.0, 60),
            finish(new_obj("metal__CWBathIron", iron, ["iron_paint"]), 1.0, 50),
            finish(new_obj("wood__CWBathPartitions", wood, ["door_paint"]), 1.0, 30)]
    tw = bmesh.new()
    for i in (0, 1, 3, 5):
        x = -12.15 + i * 0.2
        bbox(tw, (x - 0.1, 0.92 + RNG.uniform(0, 0.08), 1.27), (x + 0.1, 1.33, 1.31), bevel=0.01)
    ob = new_obj("fabric__CWTowels", tw, ["cw_linen"])
    finish(ob, 2.0, 40)
    objs.append(ob)
    return objs


def build_shell():
    objs = build_walls() + build_floors()
    for name, (wall, c, width, y0, y1) in WINDOWS.items():
        objs += window_frame(name, wall, c, width, y0, y1)
    objs += build_details() + build_decor() + build_bathroom()
    return objs


# ---------------------------------------------------------------- door leaves

# name: (width, extension along local +X (+1) or -X (-1), height, glazed)
LEAVES = {
    "CWEntryL": (0.735, 1, 2.27, True),
    "CWEntryR": (0.735, -1, 2.27, True),
    "CWDormL": (0.69, 1, 2.19, True),
    "CWDormR": (0.69, -1, 2.19, True),
    "CWSingle": (0.87, 1, DOOR_H - 0.01, False),
    "CWVision": (0.87, 1, DOOR_H - 0.01, True),
}


def build_door_leaves():
    objs = []
    t = 0.045
    for name, (w, ext, h, glazed) in LEAVES.items():
        wood = bmesh.new()
        metal = bmesh.new()
        x0, x1 = (0.0, w) if ext > 0 else (-w, 0.0)
        if glazed:
            # glazed upper panel: rails and stiles round an opening
            if name.startswith("CWVision"):
                g0, g1, gy0, gy1 = x0 + w * 0.35, x1 - w * 0.35, 1.25, 1.75
            else:
                g0, g1, gy0, gy1 = x0 + 0.12, x1 - 0.12, 1.15, h - 0.2
            add_box(wood, (x0, 0.012, -t / 2), (x1, gy0, t / 2), bevel=0.004)
            add_box(wood, (x0, gy1, -t / 2), (x1, h, t / 2), bevel=0.004)
            add_box(wood, (x0, gy0, -t / 2), (g0, gy1, t / 2), bevel=0.004)
            add_box(wood, (g1, gy0, -t / 2), (x1, gy1, t / 2), bevel=0.004)
            add_box(metal, (g0, gy0, -0.003), (g1, gy1, 0.003), mat=1)
            for s_ in (-1, 1):
                for (a, b, c_, d) in ((g0 - 0.015, g0, gy0 - 0.015, gy1 + 0.015), (g1, g1 + 0.015, gy0 - 0.015, gy1 + 0.015),
                                      (g0, g1, gy0 - 0.015, gy0), (g0, g1, gy1, gy1 + 0.015)):
                    add_box(wood, (a, c_, min(s_ * t / 2, s_ * (t / 2 + 0.008))), (b, d, max(s_ * t / 2, s_ * (t / 2 + 0.008))),
                            bevel=0.002)
        else:
            add_box(wood, (x0, 0.012, -t / 2), (x1, h, t / 2), bevel=0.004)
        for s_ in (-1, 1):
            zf = s_ * (t / 2 + 0.0015)
            add_box(metal, (x0 + 0.03, 0.03, min(zf, zf + s_ * 0.002)), (x1 - 0.03, 0.26, max(zf, zf + s_ * 0.002)), bevel=0.001)
            hx_ = (x1 - 0.075) if ext > 0 else (x0 + 0.075)
            if name.startswith("CWEntry") or name.startswith("CWDorm"):
                # push plates on swing doors
                add_box(metal, (hx_ - 0.04, 0.95, min(zf, zf + s_ * 0.004)), (hx_ + 0.04, 1.35, max(zf, zf + s_ * 0.004)),
                        bevel=0.002)
            else:
                add_box(metal, (hx_ - 0.025, 0.93, min(zf, zf + s_ * 0.006)), (hx_ + 0.025, 1.13, max(zf, zf + s_ * 0.006)),
                        bevel=0.002)
                lever_end = hx_ - 0.12 * ext
                add_tube_path(metal, [(hx_, 1.05, zf + s_ * 0.006), (hx_, 1.05, zf + s_ * 0.05),
                                      (lever_end, 1.05, zf + s_ * 0.05)], 0.009, segs=10)
        ob = finish(new_obj("Leaf_" + name, wood, ["door_paint"]), 1.0, 30)
        bw.set_colors(ob, lambda p, n, c: (0.0, 0.7, None))
        objs.append(ob)
        objs.append(finish(new_obj("LeafHardware_" + name, metal, ["chrome_tarnished", "cw_glass_clear"]), 1.0, 60))
    return objs


# ---------------------------------------------------------------- furniture and toys

def cot(bedding=True, drop=False):
    """A child's hospital cot: enamelled tube frame, barred sides, castors; length along X."""
    fr = bmesh.new()      # 0 paint, 1 chrome
    L, Wd = 0.7, 0.36
    top = 1.02
    base = 0.4
    for x in (-L, L):
        for z in (-Wd, Wd):
            add_cyl(fr, (x, (top + 0.1) / 2 + 0.03, z), 0.02, top - 0.04, axis="y", segs=12)
            add_cyl(fr, (x, top + 0.015, z), 0.026, 0.03, axis="y", segs=12)
            add_cyl(fr, (x, 0.055, z), 0.045, 0.03, axis="z", mat=1, segs=14)        # castor wheel
            add_box(fr, (x - 0.015, 0.08, z - 0.02), (x + 0.015, 0.12, z + 0.02), mat=1)
    # rails
    for y in (base, top):
        for z in (-Wd, Wd):
            yy = y if not (drop and z > 0 and y == top) else 0.68
            add_tube_path(fr, [(-L, yy, z), (L, yy, z)], 0.013, segs=10)
        for x in (-L, L):
            add_tube_path(fr, [(x, y, -Wd), (x, y, Wd)], 0.013, segs=10)
    # bars
    n = 17
    for i in range(1, n):
        x = -L + 2 * L * i / n
        for z in (-Wd, Wd):
            t_ = 0.68 if (drop and z > 0) else top
            add_cyl(fr, (x, (base + t_) / 2, z), 0.007, t_ - base, axis="y", segs=6)
    for i in range(1, 7):
        z = -Wd + 2 * Wd * i / 7
        for x in (-L, L):
            add_cyl(fr, (x, (base + top) / 2, z), 0.007, top - base, axis="y", segs=6)
    if drop:
        # drop-side catch and the side's own top rail hanging down
        add_tube_path(fr, [(-L, 0.68, Wd + 0.025), (L, 0.68, Wd + 0.025)], 0.01, mat=1, segs=8)
    # spring base: a chrome mesh
    for i in range(12):
        x = -L + 0.06 + i * (2 * L - 0.12) / 11
        add_tube_path(fr, [(x, base + 0.005, -Wd + 0.02), (x, base + 0.005, Wd - 0.02)], 0.003, mat=1, segs=5)
    for k in range(5):
        z = -Wd + 0.05 + k * (2 * Wd - 0.1) / 4
        add_tube_path(fr, [(-L + 0.02, base + 0.008, z), (L - 0.02, base + 0.008, z)], 0.003, mat=1, segs=5)
    objs = [finish(new_obj("metal__CotFrame", fr, ["cw_cot_paint", "chrome_tarnished"]), 1.0, 40)]
    mt = bmesh.new()
    add_box(mt, (-L + 0.03, base + 0.012, -Wd + 0.03), (L - 0.03, base + 0.11, Wd - 0.03), bevel=0.035, segs=3)
    ob = new_obj("fabric__CotMattress", mt, ["mattress_ticking"])
    finish(ob, 1.0, 50)
    bm_util.subdivide_displace(ob, levels=2, strength=0.012, size=0.25)
    objs.append(ob)
    if bedding:
        bd = bmesh.new()
        # pillow at the head (-X), blanket folded back at the foot
        add_box(bd, (-L + 0.06, base + 0.11, -0.2), (-L + 0.34, base + 0.19, 0.2), bevel=0.04, segs=3)
        add_box(bd, (-0.15, base + 0.11, -Wd + 0.035), (L - 0.04, base + 0.15, Wd - 0.035), mat=1, bevel=0.02, segs=2)
        add_box(bd, (0.3, base + 0.15, -Wd + 0.04), (L - 0.06, base + 0.2, Wd - 0.04), mat=1, bevel=0.025, segs=2)
        ob = new_obj("fabric__CotBedding", bd, ["cw_linen", "cw_blanket"])
        finish(ob, 1.0, 50)
        bm_util.subdivide_displace(ob, levels=2, strength=0.015, size=0.2)
        objs.append(ob)
    return objs


def child_bed(bedding=True):
    """A small iron hospital bedstead for the side rooms: length along X (head at -X)."""
    fr = bmesh.new()
    L, Wd = 0.82, 0.42
    base = 0.5
    for (x, hgt) in ((-L, 1.12), (L, 0.92)):
        for z in (-Wd, Wd):
            add_cyl(fr, (x, hgt / 2, z), 0.022, hgt, axis="y", segs=12)
            add_cyl(fr, (x, hgt + 0.02, z), 0.03, 0.04, axis="y", segs=12)
            add_cyl(fr, (x, 0.05, z), 0.05, 0.03, axis="z", mat=1, segs=14)
        for y in (hgt - 0.05, base + 0.08):
            add_tube_path(fr, [(x, y, -Wd), (x, y, Wd)], 0.014, segs=10)
        for i in range(1, 7):
            z = -Wd + 2 * Wd * i / 7
            add_cyl(fr, (x, (base + 0.08 + hgt - 0.05) / 2, z), 0.008, hgt - 0.13 - base, axis="y", segs=6)
        # a rounded top hoop
        pts = [(x, hgt - 0.05 + 0.12 * math.sin(math.pi * k / 10), -Wd + 2 * Wd * k / 10) for k in range(11)]
        add_tube_path(fr, pts, 0.012, segs=8)
    for z in (-Wd, Wd):
        add_box(fr, (-L, base - 0.03, z - 0.02), (L, base + 0.03, z + 0.02), bevel=0.004)
    for i in range(14):
        x = -L + 0.06 + i * (2 * L - 0.12) / 13
        add_tube_path(fr, [(x, base + 0.02, -Wd + 0.02), (x, base + 0.02, Wd - 0.02)], 0.003, mat=1, segs=5)
    objs = [finish(new_obj("metal__BedFrame", fr, ["cw_cot_paint", "chrome_tarnished"]), 1.0, 40)]
    mt = bmesh.new()
    add_box(mt, (-L + 0.03, base + 0.03, -Wd + 0.02), (L - 0.03, base + 0.15, Wd - 0.02), bevel=0.04, segs=3)
    ob = new_obj("fabric__BedMattress", mt, ["mattress_ticking"])
    finish(ob, 1.0, 50)
    bm_util.subdivide_displace(ob, levels=2, strength=0.015, size=0.3)
    objs.append(ob)
    if bedding:
        bd = bmesh.new()
        add_box(bd, (-L + 0.06, base + 0.15, -0.24), (-L + 0.4, base + 0.25, 0.24), bevel=0.05, segs=3)
        # blanket draped over the sides
        add_box(bd, (-0.35, base + 0.15, -Wd - 0.03), (L + 0.02, base + 0.19, Wd + 0.03), mat=1, bevel=0.02, segs=2)
        for z in (-Wd - 0.03, Wd + 0.01):
            add_box(bd, (-0.35, base - 0.12, z), (L + 0.02, base + 0.19, z + 0.02), mat=1, bevel=0.008)
        ob = new_obj("fabric__BedBedding", bd, ["cw_linen", "cw_blanket"])
        finish(ob, 1.0, 50)
        bm_util.subdivide_displace(ob, levels=2, strength=0.02, size=0.2)
        objs.append(ob)
    return objs


def R(axis, deg):
    """Rotation matrix in Blender space about a Godot axis."""
    ax = {"x": (1, 0, 0), "y": (0, 0, 1), "z": (0, -1, 0)}[axis]
    return Matrix.Rotation(math.radians(deg), 3, ax)


def teddy():
    """A seated, worn teddy bear (~0.33 m): one button eye, the other gone (a loose thread),
    a faded ribbon. Origin at its seat, facing +Z."""
    fur = bmesh.new()
    pale = bmesh.new()
    dark = bmesh.new()
    rib = bmesh.new()
    ellipsoid(fur, (0, 0.115, 0), (0.085, 0.1, 0.07), segs=18)
    ellipsoid(fur, (0, 0.25, 0.008), (0.068, 0.064, 0.062), segs=18)
    for s in (-1, 1):
        ellipsoid(fur, (s * 0.052, 0.305, -0.002), (0.026, 0.026, 0.012), segs=12)
        ellipsoid(pale, (s * 0.052, 0.303, 0.006), (0.016, 0.016, 0.006), segs=10)
        ellipsoid(fur, (s * 0.088, 0.135, 0.02), (0.026, 0.058, 0.028), segs=12, rot=R("z", s * 28) @ R("x", -20))
        ellipsoid(fur, (s * 0.046, 0.04, 0.065), (0.032, 0.03, 0.062), segs=12)
        ellipsoid(pale, (s * 0.046, 0.04, 0.125), (0.024, 0.026, 0.006), segs=10)
    ellipsoid(pale, (0, 0.232, 0.058), (0.034, 0.026, 0.03), segs=14)
    ellipsoid(dark, (0, 0.243, 0.085), (0.011, 0.008, 0.006), segs=10)
    add_cyl(dark, (-0.024, 0.267, 0.064), 0.008, 0.005, axis="z", segs=12)
    # the missing eye: a stub of thread
    add_tube_path(dark, [(0.024, 0.268, 0.062), (0.027, 0.262, 0.07), (0.025, 0.252, 0.072)], 0.0012, segs=4)
    add_tube_path(dark, [(-0.01, 0.22, 0.08), (0.0, 0.214, 0.082), (0.01, 0.22, 0.08)], 0.0015, segs=4)
    pts = [(0.072 * math.cos(2 * math.pi * k / 20), 0.19, 0.008 + 0.064 * math.sin(2 * math.pi * k / 20)) for k in range(21)]
    add_tube_path(rib, pts, 0.008, segs=6)
    ellipsoid(rib, (0.02, 0.188, 0.07), (0.022, 0.014, 0.008), segs=10)
    add_tube_path(rib, [(0.02, 0.186, 0.072), (0.03, 0.15, 0.076)], 0.005, segs=5)
    o1 = new_obj("fabric__TeddyFur", fur, ["cw_teddy"])
    finish(o1, 4.0, 80)
    bm_util.subdivide_displace(o1, levels=1, strength=0.006, size=0.05)
    o2 = finish(new_obj("fabric__TeddyPads", pale, ["cw_teddy_pale"]), 4.0, 80)
    o3 = finish(new_obj("none__TeddyEyes", dark, ["doll_paint"]), 1.0, 60)
    o4 = finish(new_obj("none__TeddyRibbon", rib, ["cw_ribbon"]), 2.0, 60)
    return [o1, o2, o3, o4]


def rocking_horse():
    """Painted wooden rocking horse on bow rockers, facing +X. The rockers are arcs about
    (0, ROCK_R, 0) so it rocks by turning about that point (ROCK_R in the Godot scene)."""
    Rr = 1.3
    wood = bmesh.new()
    paint = bmesh.new()
    dark = bmesh.new()
    red = bmesh.new()
    for z in (-0.15, 0.15):
        pts = []
        for k in range(13):
            a = math.radians(-30 + 60 * k / 12)
            pts.append((Rr * math.sin(a), Rr - Rr * math.cos(a) + 0.02, z))
        add_tube_path(wood, pts, 0.022, segs=8)
    for x in (-0.5, 0.0, 0.5):
        a = math.asin(x / Rr)
        y = Rr - Rr * math.cos(a) + 0.03
        add_box(wood, (x - 0.025, y - 0.012, -0.16), (x + 0.025, y + 0.012, 0.16), bevel=0.004)
    for (xb, xr) in ((-0.2, -0.42), (0.2, 0.42)):
        for z in (-0.06, 0.06):
            zr = z * 2.4
            a = math.asin(xr / Rr)
            yr = Rr - Rr * math.cos(a) + 0.04
            add_tube_path(paint, [(xb, 0.5, z), (xb + (xr - xb) * 0.5, 0.3, (z + zr) / 2), (xr, yr, zr)], 0.022, segs=8)
            add_cyl(dark, (xr, yr + 0.02, zr), 0.026, 0.04, axis="y", segs=10)
    ellipsoid(paint, (0.0, 0.57, 0), (0.3, 0.12, 0.11), segs=20)
    for (x, y, r) in ((0.23, 0.66, 0.08), (0.28, 0.74, 0.075), (0.32, 0.82, 0.068)):
        ellipsoid(paint, (x, y, 0), (r, r * 1.1, r * 0.85), segs=14)
    ellipsoid(paint, (0.42, 0.85, 0), (0.12, 0.06, 0.055), segs=16, rot=R("z", -18))
    for s in (-1, 1):
        ellipsoid(paint, (0.33, 0.92, s * 0.03), (0.012, 0.035, 0.008), segs=8)
        ellipsoid(dark, (0.42, 0.88, s * 0.048), (0.012, 0.012, 0.006), segs=8)
        ellipsoid(dark, (0.53, 0.83, s * 0.022), (0.008, 0.008, 0.004), segs=6)
    for k in range(9):
        x = 0.36 - k * 0.04
        y = 0.9 - k * 0.035
        add_box(dark, (x - 0.014, y - 0.05, -0.012), (x + 0.014, y + 0.025, 0.012), bevel=0.004)
    add_tube_path(dark, [(-0.29, 0.6, 0), (-0.36, 0.52, 0), (-0.38, 0.38, 0.01)], 0.018, segs=8)
    add_box(red, (-0.12, 0.66, -0.115), (0.12, 0.7, 0.115), bevel=0.02, segs=2)
    for s in (-1, 1):
        add_box(red, (-0.06, 0.48, s * 0.112), (0.06, 0.68, s * 0.118), bevel=0.003)
        add_tube_path(dark, [(0.0, 0.48, s * 0.12), (0.0, 0.42, s * 0.12)], 0.003, segs=4)
    add_tube_path(red, [(0.5, 0.82, -0.055), (0.32, 0.72, -0.1), (0.25, 0.7, 0.0), (0.32, 0.72, 0.1), (0.5, 0.82, 0.055)],
                  0.005, segs=5)
    o = [finish(new_obj("wood__HorseRockers", wood, ["wood_varnish"]), 1.0, 40)]
    o.append(finish(new_obj("wood__HorseBody", paint, ["cw_toy_white"]), 2.0, 50))
    o.append(finish(new_obj("none__HorseDark", dark, ["doll_paint"]), 1.0, 40))
    o.append(finish(new_obj("none__HorseSaddle", red, ["cw_toy_red"]), 1.0, 40))
    return o


def block_uv_box(bm, uvl, c, s, rnd):
    h = s / 2
    x, y, z = c
    faces = [((x - h, y - h, z + h), (x + h, y - h, z + h), (x + h, y + h, z + h), (x - h, y + h, z + h)),
             ((x + h, y - h, z - h), (x - h, y - h, z - h), (x - h, y + h, z - h), (x + h, y + h, z - h)),
             ((x + h, y - h, z + h), (x + h, y - h, z - h), (x + h, y + h, z - h), (x + h, y + h, z + h)),
             ((x - h, y - h, z - h), (x - h, y - h, z + h), (x - h, y + h, z + h), (x - h, y + h, z - h)),
             ((x - h, y + h, z + h), (x + h, y + h, z + h), (x + h, y + h, z - h), (x - h, y + h, z - h)),
             ((x - h, y - h, z - h), (x + h, y - h, z - h), (x + h, y - h, z + h), (x - h, y - h, z + h))]
    for corners in faces:
        k = rnd.randrange(16)
        u0, v1 = (k % 4) / 4, 1 - (k // 4) / 4
        u1, v0 = u0 + 0.25, v1 - 0.25
        quad_uv(bm, uvl, corners, ((u0, v0), (u1, v0), (u1, v1), (u0, v1)))


def toy_block():
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.verify()
    block_uv_box(bm, uvl, (0, 0.03, 0), 0.06, random.Random(5))
    return [new_obj("wood__Block", bm, ["cw_blocks"])]


def toy_blocks_pile():
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.verify()
    rnd = random.Random(9)
    for k in range(3):
        for j in range(3 - k):
            block_uv_box(bm, uvl, (-0.07 + j * 0.065 + k * 0.032, 0.03 + k * 0.061, 0.0), 0.06, rnd)
    for k in range(9):
        a = rnd.uniform(0, math.tau)
        r = rnd.uniform(0.15, 0.45)
        before = set(bm.verts)
        block_uv_box(bm, uvl, (math.cos(a) * r, 0.03, math.sin(a) * r), 0.06, rnd)
        new = [v for v in bm.verts if v not in before]
        bmesh.ops.rotate(bm, verts=new, cent=G(math.cos(a) * r, 0.03, math.sin(a) * r),
                         matrix=Matrix.Rotation(rnd.uniform(0, math.tau), 3, "Z"))
    return [new_obj("wood__BlocksPile", bm, ["cw_blocks"])]


def toy_train():
    """Wooden pull-along train (engine + two wagons) along +X; string trailing ahead."""
    body = bmesh.new()   # 0 red 1 blue 2 yellow
    dark = bmesh.new()
    wood = bmesh.new()
    x = 0.0
    for k, (ln, mat) in enumerate(((0.2, 0), (0.15, 1), (0.15, 2))):
        x0, x1 = x - ln, x
        add_box(wood, (x0, 0.035, -0.045), (x1, 0.055, 0.045), bevel=0.004)
        if k == 0:
            add_cyl(body, (x0 + 0.13, 0.095, 0), 0.04, 0.13, axis="x", mat=0, segs=16)
            add_box(body, (x0 + 0.005, 0.055, -0.045), (x0 + 0.07, 0.16, 0.045), mat=1, bevel=0.006)
            add_box(body, (x0, 0.16, -0.05), (x0 + 0.075, 0.172, 0.05), mat=0, bevel=0.003)
            add_cyl(dark, (x0 + 0.16, 0.15, 0), 0.016, 0.05, axis="y", segs=10)
            add_cyl(body, (x0 + 0.16, 0.18, 0), 0.022, 0.012, axis="y", mat=2, segs=10)
        else:
            add_box(body, (x0 + 0.005, 0.055, -0.045), (x1 - 0.005, 0.11, 0.045), mat=mat, bevel=0.006)
            for j in range(2):
                add_box(wood, (x0 + 0.02 + j * 0.06, 0.11, -0.025), (x0 + 0.06 + j * 0.06, 0.15, 0.015), bevel=0.004)
        for xx in (x0 + 0.035, x1 - 0.035):
            for z in (-0.05, 0.05):
                add_cyl(body, (xx, 0.03, z), 0.03, 0.012, axis="z", mat=(k + 1) % 3, segs=14)
        add_cyl(dark, (x0 - 0.012, 0.045, 0), 0.005, 0.025, axis="x", segs=6)
        x = x0 - 0.025
    add_tube_path(dark, [(0.0, 0.045, 0), (0.08, 0.01, 0.02), (0.25, 0.003, 0.1), (0.4, 0.003, 0.05)], 0.0025, segs=4)
    return [finish(new_obj("wood__TrainBody", body, ["cw_toy_red", "cw_toy_blue", "cw_toy_yellow"]), 2.0, 40),
            finish(new_obj("none__TrainDark", dark, ["doll_paint"]), 1.0, 40),
            finish(new_obj("wood__TrainChassis", wood, ["wood_raw"]), 2.0, 40)]


def ball():
    bm = bmesh.new()
    res = bmesh.ops.create_uvsphere(bm, u_segments=28, v_segments=16, radius=0.09)
    bmesh.ops.translate(bm, vec=G(0, 0.09, 0), verts=res["verts"])
    for f in bm.faces:
        c = f.calc_center_median()
        f.material_index = 1 if abs(c.z - 0.09) < 0.028 else 0
        f.smooth = True
    return [finish(new_obj("rubber__Ball", bm, ["cw_rubber", "cw_toy_yellow"]), 1.0, 80)]


def small_chair(mat="cw_toy_green"):
    bm = bmesh.new()
    s = 0.15
    for x in (-s + 0.02, s - 0.02):
        for z in (-s + 0.02, s - 0.02):
            top = 0.62 if z < 0 else 0.3
            add_box(bm, (x - 0.017, 0.0, z - 0.017), (x + 0.017, top, z + 0.017), bevel=0.004)
    add_box(bm, (-s, 0.28, -s), (s, 0.31, s), bevel=0.006)
    for y in (0.45, 0.57):
        add_box(bm, (-s + 0.02, y, -s + 0.005), (s - 0.02, y + 0.05, -s + 0.03), bevel=0.005)
    for y in (0.1,):
        add_box(bm, (-s + 0.02, y, -s + 0.01), (s - 0.02, y + 0.02, -s + 0.03), bevel=0.003)
        add_box(bm, (-s + 0.01, y, -s + 0.02), (-s + 0.03, y + 0.02, s - 0.02), bevel=0.003)
        add_box(bm, (s - 0.03, y, -s + 0.02), (s - 0.01, y + 0.02, s - 0.02), bevel=0.003)
    return [finish(new_obj("wood__SmallChair", bm, [mat]), 2.0, 40)]


def small_table():
    bm = bmesh.new()
    add_box(bm, (-0.45, 0.48, -0.3), (0.45, 0.51, 0.3), bevel=0.01)
    for x in (-0.4, 0.4):
        for z in (-0.25, 0.25):
            add_box(bm, (x - 0.022, 0.0, z - 0.022), (x + 0.022, 0.48, z + 0.022), bevel=0.004)
    add_box(bm, (-0.4, 0.4, -0.25), (0.4, 0.44, -0.23), bevel=0.003)
    add_box(bm, (-0.4, 0.4, 0.23), (0.4, 0.44, 0.25), bevel=0.003)
    return [finish(new_obj("wood__SmallTable", bm, ["wood_varnish"]), 2.0, 40)]


def toy_shelf():
    """Open shelving (1.2 x 1.0 x 0.3), back to -Z."""
    bm = bmesh.new()
    add_box(bm, (-0.6, 0.0, -0.15), (-0.58, 1.0, 0.15), bevel=0.003)
    add_box(bm, (0.58, 0.0, -0.15), (0.6, 1.0, 0.15), bevel=0.003)
    add_box(bm, (-0.58, 0.05, -0.15), (0.58, 1.0, -0.14))
    for y in (0.05, 0.36, 0.67, 0.98):
        add_box(bm, (-0.58, y, -0.14), (0.58, y + 0.02, 0.15), bevel=0.003)
    add_box(bm, (-0.58, 0.0, 0.13), (0.58, 0.05, 0.15), bevel=0.003)
    return [finish(new_obj("wood__ToyShelf", bm, ["cw_toy_cream"]), 2.0, 40)]


def blackboard():
    """An easel blackboard facing +Z (board 0.8 x 0.6)."""
    wood = bmesh.new()
    board = bmesh.new()
    uvl = board.loops.layers.uv.verify()
    for x in (-0.38, 0.38):
        add_tube_path(wood, [(x, 0.0, 0.12), (x * 0.95, 1.45, -0.02)], 0.018, segs=6)
    add_tube_path(wood, [(0.0, 0.0, -0.45), (0.0, 1.42, -0.04)], 0.016, segs=6)
    y0, y1 = 0.62, 1.22

    def zt(y):
        return 0.12 - (y / 1.45) * 0.14 + 0.025
    quad_uv(board, uvl, [(-0.4, y0, zt(y0)), (0.4, y0, zt(y0)), (0.4, y1, zt(y1)), (-0.4, y1, zt(y1))],
            ((0, 0), (1, 0), (1, 1), (0, 1)))
    add_box(wood, (-0.42, y0 - 0.06, zt(y0) - 0.02), (0.42, y0 - 0.03, zt(y0) + 0.06), bevel=0.004)
    for (a, b) in (((-0.43, y0 - 0.03), (-0.4, y1 + 0.03)), ((0.4, y0 - 0.03), (0.43, y1 + 0.03))):
        add_box(wood, (a[0], a[1], zt(y1) - 0.02), (b[0], b[1], zt(y0) + 0.01), bevel=0.003)
    add_box(wood, (-0.43, y1, zt(y1) - 0.02), (0.43, y1 + 0.03, zt(y1) + 0.01), bevel=0.003)
    chalk = bmesh.new()
    for x in (-0.2, 0.05):
        add_cyl(chalk, (x, y0 - 0.025, zt(y0) + 0.03), 0.005, 0.05, axis="x", segs=6)
    return [finish(new_obj("wood__EaselFrame", wood, ["wood_varnish"]), 2.0, 40),
            new_obj("wood__EaselBoard", board, ["cw_chalk"]),
            finish(new_obj("none__Chalk", chalk, ["cw_linen"]), 1.0)]


def mobile():
    """A cot mobile hung from the ceiling hook (origin): stars and birds on two cross bars."""
    wire = bmesh.new()
    shapes = bmesh.new()
    add_tube_path(wire, [(0, 0, 0), (0, -1.1, 0)], 0.0015, segs=4)
    for (y, ln, rot) in ((-1.1, 0.34, 0.0), (-1.28, 0.22, 45.0)):
        a = math.radians(rot)
        dx, dz = math.cos(a) * ln / 2, math.sin(a) * ln / 2
        add_tube_path(wire, [(-dx, y, -dz), (0, y + 0.012, 0), (dx, y, dz)], 0.0018, segs=4)
        for k, (px, pz) in enumerate(((-dx, -dz), (dx, dz))):
            add_tube_path(wire, [(px, y, pz), (px, y - 0.12, pz)], 0.001, segs=3)
            cy = y - 0.15
            mat = (k + (1 if rot else 0)) % 3
            if (k + int(rot)) % 2 == 0:       # a five-point star (flat card)
                pts = []
                for i in range(10):
                    r = 0.045 if i % 2 == 0 else 0.019
                    t = math.pi / 2 + i * math.pi / 5
                    pts.append((px + r * math.cos(t), cy + r * math.sin(t), pz))
                for i in range(10):
                    two_sided(shapes, [(px, cy, pz), pts[i], pts[(i + 1) % 10]], mat)
            else:                             # a bird
                ellipsoid(shapes, (px, cy, pz), (0.04, 0.016, 0.012), mat=mat, segs=10)
                for s in (-1, 1):
                    two_sided(shapes, [(px - 0.01, cy + 0.008, pz), (px + 0.015, cy + 0.008, pz),
                                       (px, cy + 0.03, pz + s * 0.05)], mat)
    add_tube_path(wire, [(0, -1.28 + 0.012, 0), (0, -1.1, 0)], 0.0012, segs=3)
    return [finish(new_obj("none__MobileWire", wire, ["chrome_tarnished"]), 1.0),
            finish(new_obj("none__MobileShapes", shapes, ["cw_toy_yellow", "cw_toy_blue", "cw_toy_red"]), 1.0, 20)]


def oxygen_tent():
    """An oxygen tent over a child's bed (length along X, head at -X): a stand at the head
    with a canopy of yellowed clear plastic, a cylinder on a trolley and a hose."""
    frame = bmesh.new()
    tank = bmesh.new()
    tent = bmesh.new()
    add_tube_path(frame, [(-1.0, 0.0, -0.5), (-1.0, 1.75, -0.5), (-0.15, 1.75, 0.0)], 0.018, segs=10)
    add_box(frame, (-1.15, 0.0, -0.65), (-0.85, 0.04, -0.35), bevel=0.006)
    # canopy: hoops hanging from the arm, a lofted sheet over them
    rings = []
    for i in range(7):
        x = -0.85 + i * 0.13
        ring = []
        for k in range(13):
            a = math.pi * k / 12
            ring.append((x, 0.62 + 0.62 * math.sin(a) * (0.9 + 0.1 * math.cos(i)), 0.5 * math.cos(a) * 1.02))
        rings.append(ring)
    vs = [[tent.verts.new(G(*p)) for p in r] for r in rings]
    for a, b in zip(vs[:-1], vs[1:]):
        for k in range(12):
            tent.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
    tent.faces.new(vs[-1])
    for v in tent.verts:
        v.co.z += RNG.uniform(-0.012, 0.012)
    add_tube_path(frame, [(-0.15, 1.75, 0.0), (-0.15, 1.25, 0.0)], 0.006, segs=6)
    add_cyl(tank, (-1.05, 0.62, 0.62), 0.11, 1.15, axis="y", segs=20)
    add_cyl(tank, (-1.05, 1.22, 0.62), 0.05, 0.06, axis="y", mat=1, segs=12)
    add_tube_path(tank, [(-1.05, 1.26, 0.62), (-0.95, 1.3, 0.55), (-0.85, 1.0, 0.45), (-0.8, 0.8, 0.4)], 0.012, mat=2, segs=8)
    add_box(tank, (-1.2, 0.0, 0.47), (-0.9, 0.05, 0.77), mat=1, bevel=0.01)
    return [finish(new_obj("metal__TentFrame", frame, ["chrome_tarnished"]), 1.0, 40),
            finish(new_obj("metal__TentCylinder", tank, ["enamel_green", "chrome_tarnished", "leather_black"]), 1.0, 40),
            finish(new_obj("none__TentCanopy", tent, ["cw_tent"]), 1.0, 60)]


def finger(bm, pts, r, mat=0):
    add_tube_path(bm, pts, r, mat=mat, segs=10)
    ellipsoid(bm, pts[-1], (r * 1.02, r * 1.02, r * 1.02), mat=mat, segs=10)


def child_hand():
    """A small hand gripping a doorframe's edge from inside the room. Origin = the edge of
    the jamb on the corridor face; the corridor face is z = 0 (facing +Z), the opening is
    at x < 0. Fingers lie over the corridor face (x > 0), the palm and the wrist reach out of
    the opening from the room (z < 0)."""
    sk = bmesh.new()
    # palm in the opening, against the jamb's reveal (plane x = 0, facing -X)
    ellipsoid(sk, (-0.016, 0.03, -0.022), (0.014, 0.04, 0.03), segs=14)
    # wrist and forearm back into the room
    add_tube_path(sk, [(-0.018, 0.03, -0.04), (-0.05, 0.02, -0.1), (-0.11, 0.0, -0.22)], 0.019, segs=12)
    # four fingers curled round the edge onto the corridor face
    for k, (dy, ln) in enumerate(((0.058, 0.04), (0.038, 0.046), (0.018, 0.044), (-0.002, 0.036))):
        y = dy + 0.0
        r = 0.0072 if k < 3 else 0.0062
        finger(sk, [(-0.012, y, -0.006), (-0.002, y, 0.008), (0.012, y, 0.011), (0.012 + ln * 0.55, y - 0.002, 0.01),
                    (0.012 + ln, y - 0.004, 0.006)], r)
    # thumb on the reveal
    finger(sk, [(-0.024, 0.0, -0.03), (-0.01, -0.012, -0.024), (-0.004, -0.018, -0.008)], 0.0075)
    ob = new_obj("none__ChildHand", sk, ["cw_child_skin"])
    finish(ob, 1.0, 60)
    nails = bmesh.new()
    for k, (dy, ln) in enumerate(((0.058, 0.04), (0.038, 0.046), (0.018, 0.044), (-0.002, 0.036))):
        ellipsoid(nails, (0.012 + ln - 0.002, dy - 0.004, 0.0115), (0.005, 0.0045, 0.0015), segs=8)
    return [ob, finish(new_obj("none__ChildNails", nails, ["cw_nail"]), 1.0, 60)]


def under_bed_child():
    """What lies under the bed in side room 2: a pale child on its side along the bed (head
    at +X... the face turned to the viewer at -Z), one arm reaching out across the floor
    towards the viewer, fingers spread. Origin on the floor under the bed's middle."""
    sk = bmesh.new()
    cl = bmesh.new()
    hair = bmesh.new()
    eye = bmesh.new()
    # head lying on its side, cheek to the floor, face towards -Z
    hx, hy, hz = 0.45, 0.075, -0.12
    ellipsoid(sk, (hx, hy, hz), (0.085, 0.072, 0.078), segs=20)
    ellipsoid(sk, (hx, hy - 0.01, hz - 0.072), (0.016, 0.012, 0.012), segs=10)
    for s in (-1, 1):
        ellipsoid(eye, (hx + s * 0.03, hy + 0.012, hz - 0.068), (0.013, 0.011, 0.007), segs=12)
        ellipsoid(cl, (hx + s * 0.03, hy + 0.012, hz - 0.074), (0.005, 0.005, 0.002), mat=1, segs=8)
    # long dark hair: a mass over the back of the head, spilled flat across the boards
    # behind it, a few strands fallen over the face (across one eye)
    ellipsoid(hair, (hx + 0.012, hy + 0.006, hz + 0.022), (0.094, 0.079, 0.074), segs=18)
    for k in range(240):
        a = RNG.uniform(-0.4, math.pi + 0.4)
        p0 = (hx + math.cos(a) * 0.085, hy + math.sin(a) * 0.05 + 0.02, hz + RNG.uniform(0.0, 0.06))
        reach = RNG.uniform(0.12, 0.34)
        ang = RNG.uniform(-0.9, 0.9)
        p1 = (p0[0] + math.sin(ang) * reach * 0.8 + 0.05, 0.003, p0[2] + math.cos(ang) * reach)
        mid = ((p0[0] + p1[0]) / 2, max(0.006, p0[1] * 0.35), (p0[2] + p1[2]) / 2)
        add_tube_path(hair, [p0, mid, p1], RNG.uniform(0.0022, 0.0035), segs=3)
    for k in range(110):
        x0 = hx + RNG.uniform(-0.075, 0.075)
        if -0.045 < x0 - hx < -0.018 and RNG.random() < 0.7:
            continue   # a gap: one eye looks out between the strands
        p0 = (x0, hy + 0.07, hz + RNG.uniform(-0.02, 0.03))
        p1 = (x0 + RNG.uniform(-0.03, 0.01), hy + RNG.uniform(-0.03, 0.02), hz - 0.081)
        p2 = (p1[0] + RNG.uniform(-0.02, 0.02), 0.004, hz - RNG.uniform(0.1, 0.16))
        add_tube_path(hair, [p0, p1, p2], RNG.uniform(0.0016, 0.0026), segs=3)
    # body in a nightdress, curled along the bed, fading back into the dark
    ellipsoid(cl, (0.22, 0.08, -0.04), (0.17, 0.075, 0.09), segs=16)
    ellipsoid(cl, (-0.06, 0.07, 0.0), (0.16, 0.065, 0.1), segs=16)
    ellipsoid(cl, (-0.25, 0.055, -0.06), (0.14, 0.05, 0.08), segs=14)
    # the arm reaching out across the floor
    add_tube_path(sk, [(0.3, 0.05, -0.1), (0.28, 0.025, -0.24), (0.22, 0.018, -0.38)], 0.022, segs=12)
    ellipsoid(sk, (0.21, 0.016, -0.42), (0.03, 0.012, 0.035), segs=12)
    for k in range(4):
        a = math.radians(-35 + k * 22)
        base = (0.21 + math.sin(a) * 0.022, 0.016, -0.445)
        tip = (base[0] + math.sin(a) * 0.05, 0.008, base[2] - math.cos(a) * 0.05)
        finger(sk, [base, ((base[0] + tip[0]) / 2, 0.016, (base[2] + tip[2]) / 2), tip], 0.0065)
    finger(sk, [(0.235, 0.016, -0.41), (0.26, 0.012, -0.43), (0.275, 0.008, -0.455)], 0.007)
    o1 = new_obj("none__UnderSkin", sk, ["cw_child_skin"])
    finish(o1, 1.0, 60)
    bm_util.subdivide_displace(o1, levels=1, strength=0.002, size=0.04)
    return [o1, finish(new_obj("none__UnderCloth", cl, ["cw_nightdress", "doll_paint"]), 1.0, 60),
            finish(new_obj("none__UnderHair", hair, ["doll_hair"]), 1.0),
            finish(new_obj("none__UnderEyes", eye, ["cw_eye"]), 1.0, 60)]


def pram():
    """A 1950s coach-built pram: deep body, folding hood, big spoked wheels, along X."""
    body = bmesh.new()
    metal = bmesh.new()
    hood = bmesh.new()
    rings = [bw.rrect(0, 0, 0.34 - 0.04 * (1 - t), 0.2 - 0.02 * (1 - t), 0.08, 0.42 + t * 0.32) for t in (0.0, 0.2, 0.6, 1.0)]
    bw.loft(body, rings, 0, close_bottom=True, close_top=False)
    add_box(body, (-0.3, 0.7, -0.18), (0.3, 0.72, 0.18), mat=1, bevel=0.01)
    for i in range(6):
        a = math.radians(10 + i * 16)
        ring = []
        for k in range(9):
            b = math.pi * k / 8
            ring.append((-0.34 + 0.32 * (1 - math.cos(a)) * 0.6 * 0 - 0.02 * i, 0.74 + 0.32 * math.sin(a) * math.sin(b),
                         0.2 * math.cos(b)))
        add_tube_path(hood, ring, 0.006, segs=4)
    hv = []
    for i in range(6):
        a = math.radians(10 + i * 16)
        hv.append([(-0.34 - 0.28 * math.sin(a) * 0.5 + 0.28 * (1 - math.cos(a)) * 0.4, 0.74 + 0.3 * math.sin(a) * math.sin(math.pi * k / 8),
                    0.2 * math.cos(math.pi * k / 8)) for k in range(9)])
    vs = [[hood.verts.new(G(*p)) for p in r] for r in hv]
    for a, b in zip(vs[:-1], vs[1:]):
        for k in range(8):
            f = hood.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
            f.material_index = 0
    for (x, r) in ((-0.25, 0.2), (0.25, 0.2)):
        for z in (-0.27, 0.27):
            pts = [(x + r * math.cos(2 * math.pi * k / 24), r + 0.01 + r * math.sin(2 * math.pi * k / 24), z) for k in range(25)]
            add_tube_path(metal, pts, 0.012, mat=1, segs=6)
            for k in range(12):
                a = 2 * math.pi * k / 12
                add_tube_path(metal, [(x, r + 0.01, z), (x + r * math.cos(a), r + 0.01 + r * math.sin(a), z)], 0.0025, segs=4)
            add_cyl(metal, (x, r + 0.01, z), 0.02, 0.03, axis="z", segs=10)
        add_tube_path(metal, [(x, 0.21, -0.27), (x, 0.21, 0.27)], 0.008, segs=6)
    for z in (-0.16, 0.16):
        add_tube_path(metal, [(-0.25, 0.21, z), (-0.1, 0.38, z), (0.1, 0.38, z), (0.25, 0.21, z)], 0.01, segs=6)
        add_tube_path(metal, [(0.25, 0.4, z), (0.5, 0.9, z), (0.58, 1.02, z)], 0.011, segs=6)
    add_tube_path(metal, [(0.58, 1.02, -0.18), (0.58, 1.02, 0.18)], 0.016, mat=2, segs=8)
    return [finish(new_obj("wood__PramBody", body, ["cw_pram", "leather_black"]), 1.0, 50),
            finish(new_obj("fabric__PramHood", hood, ["leather_black"]), 1.0, 50),
            finish(new_obj("metal__PramChassis", metal, ["chrome_tarnished", "doll_paint", "leather_black"]), 1.0, 40)]


def toy_box():
    bm = bmesh.new()
    add_box(bm, (-0.36, 0.0, -0.21), (0.36, 0.04, 0.21), bevel=0.004)
    for (a, b) in (((-0.36, -0.21), (0.36, -0.19)), ((-0.36, 0.19), (0.36, 0.21)), ((-0.36, -0.21), (-0.34, 0.21)),
                   ((0.34, -0.21), (0.36, 0.21))):
        add_box(bm, (a[0], 0.0, a[1]), (b[0], 0.4, b[1]), bevel=0.004)
    lid = bmesh.new()
    add_box(lid, (-0.37, 0.0, 0.0), (0.37, 0.025, 0.44), bevel=0.006)
    bmesh.ops.rotate(lid, verts=list(lid.verts), cent=(0, 0, 0), matrix=R("x", -105))
    bmesh.ops.translate(lid, vec=G(0, 0.4, -0.21), verts=list(lid.verts))
    stuff = bmesh.new()
    for k in range(8):
        ellipsoid(stuff, (RNG.uniform(-0.25, 0.25), 0.33 + RNG.uniform(0, 0.05), RNG.uniform(-0.12, 0.12)),
                  (RNG.uniform(0.04, 0.08), RNG.uniform(0.03, 0.05), RNG.uniform(0.04, 0.08)), mat=k % 3, segs=10)
    return [finish(new_obj("wood__ToyBox", bm, ["cw_toy_blue"]), 2.0, 40),
            finish(new_obj("wood__ToyBoxLid", lid, ["cw_toy_blue"]), 2.0, 40),
            finish(new_obj("fabric__ToyBoxStuff", stuff, ["cw_blanket", "cw_teddy", "cw_toy_red"]), 1.0, 40)]


def potty():
    bm = bmesh.new()
    lathe(bm, [(0.07, 0.0), (0.085, 0.02), (0.1, 0.1), (0.115, 0.13), (0.118, 0.14), (0.105, 0.138), (0.09, 0.11),
               (0.07, 0.03), (0.0, 0.03)], segs=24)
    add_tube_path(bm, [(0.11, 0.12, 0), (0.15, 0.1, 0), (0.15, 0.05, 0), (0.1, 0.04, 0)], 0.008, segs=6)
    return [finish(new_obj("metal__Potty", bm, ["enamel_white"]), 1.0, 50)]


def main():
    only = sys.argv[2:]            # optional: build only these props
    if not only:
        reset()
        bw.export(OUT + "/cw_shell.glb", build_shell())
        reset()
        bw.export(OUT + "/cw_door_leaves.glb", build_door_leaves())
    for name, fn in (("cot", lambda: cot(True)), ("cot_bare", lambda: cot(False, drop=True)),
                     ("child_bed", lambda: child_bed(True)), ("child_bed_bare", lambda: child_bed(False)),
                     ("teddy", teddy), ("rocking_horse", rocking_horse), ("toy_block", toy_block),
                     ("toy_blocks_pile", toy_blocks_pile), ("toy_train", toy_train), ("ball", ball),
                     ("small_chair", small_chair), ("small_chair_red", lambda: small_chair("cw_toy_red")),
                     ("small_table", small_table), ("toy_shelf", toy_shelf), ("blackboard", blackboard),
                     ("mobile", mobile), ("oxygen_tent", oxygen_tent), ("child_hand", child_hand),
                     ("under_bed_child", under_bed_child), ("pram", pram), ("toy_box", toy_box), ("potty", potty)):
        if only and name not in only:
            continue
        reset()
        bw.export(OUT + "/%s.glb" % name, fn())


if __name__ == "__main__":
    main()
