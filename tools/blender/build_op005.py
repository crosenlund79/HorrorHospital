"""Builds the Operation 005 geometry with Blender (bpy 5.x): the elevator and the basement.

Run:  <python-with-bpy> tools/blender/build_op005.py <output_dir>

Writes elev_car.glb, elev_landing.glb, elev_shaft.glb and basement_shell.glb.
Coordinates are Godot space (X right, Y up, Z toward the viewer, metres). Objects are
named "<acoustic>__<Name>" like the ward (see src/environment/room.gd); "none__" parts
are not acoustic (the car moves, Steam Audio geometry stays put). Objects that the game
animates (doors, needles, buttons) keep their pivot as their origin.

Elevator (local to the Elevator node, at world (6.5, 0, 1.1); +Z points into the shaft):
  corridor wall opening x -0.65..0.65, y 0..2.2 (the wall spans z 0..0.15)
  landing doors z 0.16..0.20 (two leaves 0.67 wide), car doors z 0.24..0.28
  car outside x -1..1, z 0.30..3.10; inside 1.84 x 2.66 m, 2.35 m high
  shaft inside x -1.4..1.4, z 0.15..3.25, y -15.6..3.0 (basement floor y -14.4)
Basement (local floor y 0; the node sits at world y -14.4; x/z equal world x/z):
  lobby x 3.6..8.4 z -2.6..1.1, corridor x -14..3.4 z -2.2..-0.2,
  boiler room x -7..0 z 0..6.5, storage x -14..-7.2 z 0..5, laundry x -9..-1 z -7.5..-2.4,
  electrical x -0.8..3.4 z -6..-2.4, locked mortuary doors at the corridor's west end.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy  # noqa: E402
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

from build_models import G, add_box, add_cyl, add_tube_path, finish, new_obj, reset  # noqa: E402

OUT = sys.argv[-1] if len(sys.argv) > 1 and not sys.argv[-1].endswith(".py") else "."
RNG = random.Random(1961)

# ---------------------------------------------------------------- helpers


def export(path, objects):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
        o.modifiers.new("tri", "TRIANGULATE")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
                              export_apply=True, export_yup=True, export_materials="EXPORT", export_image_format="NONE",
                              export_texcoords=True, export_normals=True, export_tangents=True,
                              export_vertex_color="ACTIVE")
    print("exported", path)


def set_colors(ob, fn):
    """Per-corner colours from fn(godot_pos, godot_normal, face_centre) -> (r, g, b|None)."""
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


def wall_run(bmx, axis, t0, t1, a0, a1, openings, y_bottom, y_top, mat=0):
    """Wall along axis ('x' or 'z'), thickness t0..t1, spanning a0..a1, with openings
    (o0, o1, y0, y1)."""
    def box(u0, u1, y0, y1):
        if u1 - u0 < 1e-4 or y1 - y0 < 1e-4:
            return
        if axis == "x":
            add_box(bmx, (u0, y0, t0), (u1, y1, t1), mat)
        else:
            add_box(bmx, (t0, y0, u0), (t1, y1, u1), mat)
    cur = a0
    for (o0, o1, y0, y1) in sorted(openings):
        box(cur, o0, y_bottom, y_top)
        box(o0, o1, y_bottom, y0)
        box(o0, o1, y1, y_top)
        cur = o1
    box(cur, a1, y_bottom, y_top)


def floor_grid(bmx, x0, x1, z0, z1, step=0.25, y=0.0, mat=0):
    nx = max(1, int(round((x1 - x0) / step)))
    nz = max(1, int(round((z1 - z0) / step)))
    grid = [[bmx.verts.new(G(x0 + (x1 - x0) * i / nx, y, z0 + (z1 - z0) * j / nz)) for j in range(nz + 1)]
            for i in range(nx + 1)]
    for i in range(nx):
        for j in range(nz):
            f = bmx.faces.new((grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]))
            f.material_index = mat
    bmx.normal_update()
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


def quad_uv(bmx, corners, uvs, facing, mat=0):
    """One quad from four Godot points with explicit UVs (for dials, plates, signs),
    its front facing the Godot direction `facing`."""
    vs = [bmx.verts.new(G(*p)) for p in corners]
    f = bmx.faces.new(vs)
    f.material_index = mat
    f.normal_update()
    if f.normal.dot(G(*facing)) < 0:
        f.normal_flip()
    uv = bmx.loops.layers.uv.verify()
    for loop in f.loops:
        loop[uv].uv = uvs[vs.index(loop.vert)]
    return f


def part(name, mats, build, origin=(0.0, 0.0, 0.0), uv_scale=1.0, keep_uv=False, angle=35.0):
    """An object whose geometry is built around `origin` (Godot space) and whose origin
    is placed there, so the game can rotate or slide it about that pivot."""
    bmx = bmesh.new()
    build(bmx)
    o = G(*origin)
    bmesh.ops.translate(bmx, vec=-o, verts=list(bmx.verts))
    ob = new_obj(name, bmx, mats)
    if keep_uv:
        from build_models import smooth
        smooth(ob, angle)
    else:
        finish(ob, uv_scale, angle)
    ob.location = o
    return ob


def flat_color(g, r=0.0):
    return lambda p, n, c: (r, g, None)


# ---------------------------------------------------------------- elevator

CAR_H = 2.35
DIAL_PIVOT_FRAC = 40.0 / 512.0      # needle pivot above the dial texture's bottom edge
PANEL = (0.45, 0.75, 0.95, 1.65)    # z0, z1, y0, y1 of the car's button plate
BUTTONS = [("4", 0.12), ("3", 0.225), ("2", 0.33), ("1", 0.435), ("0", 0.54), ("m1", 0.645),
           ("Alarm", 0.80), ("Stop", 0.90)]


def needle(bmx, length, width, depth_sign):
    """Tapered needle pointing up (+Y) from the origin, thin along Z."""
    w = width
    pts = [(-w, -length * 0.18), (w, -length * 0.18), (w * 0.35, length), (-w * 0.35, length)]
    vs = [bmx.verts.new(G(x, y, 0.0)) for x, y in pts]
    bmx.faces.new(vs if depth_sign < 0 else list(reversed(vs)))
    res = bmesh.ops.create_circle(bmx, cap_ends=True, segments=12, radius=w * 1.8)
    bmesh.ops.rotate(bmx, verts=res["verts"], cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, "X"))
    bmesh.ops.translate(bmx, vec=G(0, 0, 0.001 * depth_sign), verts=res["verts"])
    bmx.normal_update()
    for f in bmx.faces:
        want = G(0, 0, depth_sign)
        if f.normal.dot(want) < 0:
            f.normal_flip()


def build_car():
    objs = []
    x0, x1, z0, z1 = -1.0, 1.0, 0.30, 3.10
    ix0, ix1, iz0, iz1 = -0.92, 0.92, 0.38, 3.04

    def shell(b):
        add_box(b, (ix0, -0.12, iz0), (ix1, 0.0, iz1), 1)                    # floor plate
        add_box(b, (x0, -0.32, z0), (x1, -0.12, z1), 2)                       # platform
        add_box(b, (x0, 0.0, z0), (ix0, CAR_H, z1))                           # left
        add_box(b, (ix1, 0.0, z0), (x1, CAR_H, z1))                           # right
        add_box(b, (ix0, 0.0, iz1), (ix1, CAR_H, z1))                         # back
        add_box(b, (ix0, 0.0, z0), (-0.6, CAR_H, iz0))                        # front, beside the doors
        add_box(b, (0.6, 0.0, z0), (ix1, CAR_H, iz0))
        add_box(b, (-0.6, 2.15, z0), (0.6, CAR_H, iz0))
        add_box(b, (x0, CAR_H, z0), (x1, CAR_H + 0.1, z1))                    # roof
        # kick plates and a dado rail of the darker door metal
        for (a, bb) in (((ix0, 0.0, iz0), (ix0 + 0.012, 0.26, iz1)), ((ix1 - 0.012, 0.0, iz0), (ix1, 0.26, iz1)),
                        ((ix0, 0.0, iz1 - 0.012), (ix1, 0.26, iz1))):
            add_box(b, a, bb, 2)
        for (a, bb) in (((ix0, 1.28, iz0), (ix0 + 0.01, 1.32, iz1)), ((ix1 - 0.01, 1.28, iz0), (ix1, 1.32, PANEL[0] - 0.03)),
                        ((ix1 - 0.01, 1.28, PANEL[1] + 0.03), (ix1, 1.32, iz1)), ((ix0, 1.28, iz1 - 0.01), (ix1, 1.32, iz1))):
            add_box(b, a, bb, 2)
        # ceiling: recessed panel ribs
        for k in range(5):
            z = iz0 + 0.1 + k * (iz1 - iz0 - 0.2) / 4
            add_box(b, (ix0, CAR_H - 0.05, z - 0.02), (ix1, CAR_H, z + 0.02), 2)
        # door jamb returns and sill
        add_box(b, (-0.62, 0.0, iz0), (-0.6, 2.15, iz0 + 0.04), 2)
        add_box(b, (0.6, 0.0, iz0), (0.62, 2.15, iz0 + 0.04), 2)
        add_box(b, (-0.62, -0.012, 0.22), (0.62, 0.004, iz0), 2)
        # crosshead and sheave on the roof (seen only in the shaft)
        add_box(b, (-1.12, CAR_H + 0.1, 1.62), (1.12, CAR_H + 0.3, 1.78), 3)
        add_cyl(b, (0.0, CAR_H + 0.42, 1.7), 0.14, 0.12, axis="z", mat=3, segs=20)
    ob = part("none__CarShell", ["elev_wall", "elev_floor", "elev_door", "frame_steel"], shell, uv_scale=1.0, angle=20)
    objs.append(ob)

    def rails(b):
        y = 0.95
        add_tube_path(b, [(ix0 + 0.07, y, 0.75), (ix0 + 0.07, y, 2.85)], 0.018, segs=12)
        add_tube_path(b, [(ix1 - 0.07, y, 1.0), (ix1 - 0.07, y, 2.85)], 0.018, segs=12)
        add_tube_path(b, [(-0.7, y, iz1 - 0.07), (0.7, y, iz1 - 0.07)], 0.018, segs=12)
        for (x, z) in ((ix0 + 0.035, 0.8), (ix0 + 0.035, 2.8), (ix1 - 0.035, 1.05), (ix1 - 0.035, 2.8)):
            add_box(b, (x - 0.035, y - 0.012, z - 0.012), (x + 0.035, y + 0.012, z + 0.012))
        for x in (-0.65, 0.65):
            add_box(b, (x - 0.012, y - 0.012, iz1 - 0.07), (x + 0.012, y + 0.012, iz1))
    objs.append(part("none__CarRails", ["chrome_tarnished"], rails, angle=50))

    def lamp_fitting(b):
        add_cyl(b, (0.0, CAR_H - 0.03, 1.7), 0.17, 0.05, mat=0, segs=24)
        for k in range(6):   # wire cage
            a = k * math.tau / 6
            add_tube_path(b, [(math.cos(a) * 0.15, CAR_H - 0.05, 1.7 + math.sin(a) * 0.15),
                              (math.cos(a) * 0.11, CAR_H - 0.2, 1.7 + math.sin(a) * 0.11),
                              (0.0, CAR_H - 0.24, 1.7)], 0.004, segs=6)
    objs.append(part("none__CarLampFitting", ["brass"], lamp_fitting, angle=50))

    def lamp_glass(b):
        res = bmesh.ops.create_uvsphere(b, u_segments=16, v_segments=10, radius=0.1)
        bmesh.ops.scale(b, vec=(1.0, 1.0, 0.8), verts=res["verts"])
        bmesh.ops.translate(b, vec=G(0.0, CAR_H - 0.13, 1.7), verts=res["verts"])
    objs.append(part("none__CarLampGlass", ["bulb_glass"], lamp_glass, origin=(0.0, CAR_H - 0.13, 1.7), angle=80))

    # doors: two leaves, pivots at their closed centres
    for side, sx in (("L", -1), ("R", 1)):
        cx = sx * 0.305

        def leaf(b, cx=cx, sx=sx):
            add_box(b, (cx - 0.305, 0.0, 0.24), (cx + 0.305, 2.15, 0.28))
            for y in (0.35, 0.9, 1.45, 1.95):
                add_box(b, (cx - 0.27, y, 0.28), (cx + 0.27, y + 0.05, 0.288), 1)
            # handle cup on the leading edge, inside
            add_box(b, (sx * 0.02 - 0.012, 0.95, 0.28), (sx * 0.02 + sx * 0.06 + 0.012, 1.15, 0.292), 1)
        objs.append(part("none__CarDoor" + side, ["elev_door", "iron_paint"], leaf, origin=(cx, 1.075, 0.26)))

    # button plate (explicit UVs), buttons
    pz0, pz1, py0, py1 = PANEL
    xs = ix1 - 0.012

    def plate(b):
        quad_uv(b, [(xs, py0, pz0), (xs, py0, pz1), (xs, py1, pz1), (xs, py1, pz0)],
                [(0, 0), (1, 0), (1, 1), (0, 1)], (-1, 0, 0))
        add_box(b, (xs, py0 - 0.01, pz0 - 0.01), (ix1, py1 + 0.01, pz1 + 0.01), 1)
    objs.append(part("none__CarPanel", ["elev_panel", "brass"], plate, keep_uv=True))
    for label, v in BUTTONS:
        y = py1 - v * (py1 - py0)
        z = pz0 + 0.68 * (pz1 - pz0)
        r = 0.016 if label not in ("Alarm", "Stop") else 0.02

        def btn(b, y=y, z=z, r=r):
            add_cyl(b, (xs - 0.006, y, z), r, 0.014, axis="x", segs=20)
            add_cyl(b, (xs - 0.001, y, z), r + 0.006, 0.004, axis="x", mat=1, segs=20)
        mat = "bakelite" if label not in ("Alarm", "Stop") else ("door_paint" if label == "Alarm" else "bakelite")
        objs.append(part("none__Btn_" + label, [mat, "brass"], btn, origin=(xs - 0.006, y, z), angle=50))

    # floor indicator above the doors, inside the car (faces +Z)
    dw, dh = 0.36, 0.18
    dy0 = 2.165
    zf = iz0 + 0.002

    def dial(b):
        quad_uv(b, [(dw / 2, dy0, zf), (-dw / 2, dy0, zf), (-dw / 2, dy0 + dh, zf), (dw / 2, dy0 + dh, zf)],
                [(1, 0), (0, 0), (0, 1), (1, 1)], (0, 0, 1))
    # (UV u grows toward +X: seen from inside, looking -Z, +X is to the right)
    ob = part("none__CarDial", ["elev_dial"], dial, keep_uv=True)
    objs.append(ob)
    pivot = (0.0, dy0 + dh * DIAL_PIVOT_FRAC, zf + 0.003)
    objs.append(part("none__CarNeedle", ["iron_paint"], lambda b: needle(b, dh * 0.8, 0.006, 1), origin=(0, 0, 0)))
    objs[-1].location = G(*pivot)
    return objs


def build_landing():
    objs = []

    def frame(b):
        add_box(b, (-0.77, 0.0, -0.035), (-0.65, 2.22, 0.0))
        add_box(b, (0.65, 0.0, -0.035), (0.77, 2.22, 0.0))
        add_box(b, (-0.77, 2.2, -0.035), (0.77, 2.32, 0.0))
        add_box(b, (-0.665, 0.0, -0.035), (-0.65, 2.2, 0.155))      # reveal linings
        add_box(b, (0.65, 0.0, -0.035), (0.665, 2.2, 0.155))
        add_box(b, (-0.665, 2.185, -0.035), (0.665, 2.2, 0.155))
        add_box(b, (-0.32, 2.34, -0.025), (0.32, 2.66, 0.0), 0)       # indicator housing
        add_box(b, (0.87, 1.04, -0.012), (1.03, 1.31, 0.0), 1)        # call plate
    objs.append(part("metal__LandingFrame", ["elev_door", "brass"], frame, angle=30))

    def sill(b):
        add_box(b, (-0.7, -0.012, -0.05), (0.7, 0.004, 0.22))
    objs.append(part("metal__LandingSill", ["frame_steel"], sill))

    dw, dh, dy0 = 0.5, 0.25, 2.37
    zf = -0.027

    def dial(b):
        # seen from the corridor (looking +Z) the right-hand side is -X
        quad_uv(b, [(dw / 2, dy0, zf), (-dw / 2, dy0, zf), (-dw / 2, dy0 + dh, zf), (dw / 2, dy0 + dh, zf)],
                [(0, 0), (1, 0), (1, 1), (0, 1)], (0, 0, -1))
    objs.append(part("none__LandingDial", ["elev_dial"], dial, keep_uv=True))
    objs.append(part("none__LandingNeedle", ["iron_paint"], lambda b: needle(b, dh * 0.8, 0.008, -1)))
    objs[-1].location = G(0.0, dy0 + dh * DIAL_PIVOT_FRAC, zf - 0.003)

    def call(b):
        add_cyl(b, (0.95, 1.175, -0.018), 0.022, 0.014, axis="z", segs=20)
        add_cyl(b, (0.95, 1.175, -0.013), 0.03, 0.004, axis="z", mat=1, segs=20)
    objs.append(part("none__CallButton", ["bakelite", "brass"], call, origin=(0.95, 1.175, -0.018), angle=50))

    for side, sx in (("L", -1), ("R", 1)):
        cx = sx * 0.335

        def leaf(b, cx=cx):
            add_box(b, (cx - 0.335, 0.0, 0.16), (cx + 0.335, 2.2, 0.2))
            add_box(b, (cx - 0.3, 0.12, 0.155), (cx + 0.3, 0.2, 0.16), 1)
            add_box(b, (cx - 0.3, 1.9, 0.155), (cx + 0.3, 1.98, 0.16), 1)
        objs.append(part("metal__LandingDoor" + side, ["elev_door", "frame_steel"], leaf, origin=(cx, 1.1, 0.18)))
    return objs


SHAFT_BOTTOM = -15.6
SHAFT_TOP = 3.0
BSM_Y = -14.4
VOID_Y = -7.2


def build_shaft():
    objs = []

    def walls(b):
        add_box(b, (-1.6, SHAFT_BOTTOM, 0.0), (-1.4, SHAFT_TOP, 3.45))
        add_box(b, (1.4, SHAFT_BOTTOM, 0.0), (1.6, SHAFT_TOP, 3.45))
        add_box(b, (-1.4, SHAFT_BOTTOM, 3.25), (1.4, SHAFT_TOP, 3.45))
        add_box(b, (-1.6, SHAFT_BOTTOM - 0.2, 0.0), (1.6, SHAFT_BOTTOM, 3.45))
        # two height bands: wall_run fills an opening's whole column above and below it,
        # so openings stacked in one column each get their own band
        mid = (BSM_Y + 2.2 + VOID_Y) / 2
        wall_run(b, "x", 0.0, 0.15, -1.4, 1.4, [(-0.65, 0.65, BSM_Y, BSM_Y + 2.2)], SHAFT_BOTTOM, mid)
        wall_run(b, "x", 0.0, 0.15, -1.4, 1.4, [(-0.65, 0.65, VOID_Y, VOID_Y + 2.2)], mid, -0.3)
        # floor-level ledges (each storey's slab edge) and buffers in the pit
        for k in range(1, 5):
            y = -3.6 * k
            add_box(b, (-1.4, y - 0.3, 0.15), (1.4, y, 0.24))
        for x in (-0.5, 0.5):
            add_cyl(b, (x, SHAFT_BOTTOM + 0.35, 1.7), 0.09, 0.7, segs=14)
    ob = part("concrete__ShaftWalls", ["bsm_wall"], walls, angle=20)
    set_colors(ob, lambda p, n, c: (math.exp(-max(p.y - SHAFT_BOTTOM, 0.0) / 0.6), 0.55, None))
    objs.append(ob)

    def rails(b):
        for sx in (-1, 1):
            x = sx * 1.22
            add_box(b, (x - 0.008, SHAFT_BOTTOM, 1.65), (x + 0.008, SHAFT_TOP, 1.75))
            add_box(b, (x + sx * 0.008, SHAFT_BOTTOM, 1.69), (x + sx * 0.07, SHAFT_TOP, 1.71))
            y = SHAFT_BOTTOM + 0.6
            while y < SHAFT_TOP:
                add_box(b, (x + sx * 0.07, y, 1.6), (sx * 1.4, y + 0.08, 1.8))
                y += 2.2
        # counterweight rails and a hanging cable bundle against the back wall
        for x in (-0.35, 0.35):
            add_box(b, (x - 0.03, SHAFT_BOTTOM, 3.12), (x + 0.03, SHAFT_TOP, 3.25))
    objs.append(part("metal__ShaftRails", ["frame_steel"], rails, angle=30))

    def void(b):
        # recessed pitch-black space behind the mid-shaft opening: nothing to see
        add_box(b, (-0.9, VOID_Y - 0.4, -1.6), (0.9, VOID_Y + 2.6, -1.5))
        add_box(b, (-0.9, VOID_Y - 0.4, -1.6), (-0.8, VOID_Y + 2.6, 0.0))
        add_box(b, (0.8, VOID_Y - 0.4, -1.6), (0.9, VOID_Y + 2.6, 0.0))
        add_box(b, (-0.9, VOID_Y - 0.5, -1.6), (0.9, VOID_Y - 0.4, 0.0))
        add_box(b, (-0.9, VOID_Y + 2.6, -1.6), (0.9, VOID_Y + 2.7, 0.0))
    objs.append(part("none__ShaftVoid", ["void_black"], void))
    return objs


# ---------------------------------------------------------------- basement

CEIL = 2.9
DOOR_H = 2.1
BROOMS = {
    "lobby": (3.6, 8.4, -2.6, 1.1),
    "corridor": (-14.0, 3.6, -2.2, -0.2),
    "boiler": (-7.0, 0.0, 0.0, 6.5),
    "storage": (-14.0, -7.2, 0.0, 5.0),
    "laundry": (-9.0, -1.0, -7.5, -2.4),
    "electrical": (-0.8, 3.4, -6.0, -2.4),
}
BDAMP = {"lobby": 0.55, "corridor": 0.75, "boiler": 0.5, "storage": 0.9, "laundry": 1.0, "electrical": 0.45}
BDOORS = {   # wall, a0, a1
    "boiler": ("corr_s", -2.2, -1.0),
    "storage": ("corr_s", -10.8, -9.8),
    "laundry": ("corr_n", -5.0, -3.8),
    "electrical": ("corr_n", 1.0, 1.9),
}
LIGHTWELL = (-4.2, -3.0, 2.05, 2.6)


def broom_at(x, z):
    for name, (x0, x1, z0, z1) in BROOMS.items():
        if x0 - 1e-3 <= x <= x1 + 1e-3 and z0 - 1e-3 <= z <= z1 + 1e-3:
            return name
    return None


def wall_color(p, n, c):
    room = broom_at(c.x + n.x * 0.1, c.z + n.z * 0.1) or "corridor"
    return (math.exp(-max(p.y, 0.0) / 0.5), BDAMP[room], None)


def build_basement():
    objs = []
    yb, yt = -0.2, CEIL + 0.2
    dn = [(a0, a1, 0.0, DOOR_H) for (w, a0, a1) in BDOORS.values() if w == "corr_n"]
    ds = [(a0, a1, 0.0, DOOR_H) for (w, a0, a1) in BDOORS.values() if w == "corr_s"]

    def walls(b):
        # corridor
        wall_run(b, "x", -2.4, -2.2, -14.2, 3.4, dn, yb, yt)
        wall_run(b, "x", -0.2, 0.0, -14.2, 3.4, ds, yb, yt)
        wall_run(b, "z", -14.2, -14.0, -2.4, 5.2, [], yb, yt)                         # west end + storage west
        # lobby
        wall_run(b, "x", -2.8, -2.6, 3.4, 8.6, [], yb, yt)
        wall_run(b, "z", 8.4, 8.6, -2.8, 1.3, [], yb, yt)
        wall_run(b, "x", 1.1, 1.3, 3.4, 4.9, [], yb, yt)       # the shaft's own walls fill x 4.9..8.1
        wall_run(b, "x", 1.1, 1.3, 8.1, 8.6, [], yb, yt)
        wall_run(b, "z", 3.4, 3.6, -2.8, 1.3, [(-2.2, -0.2, 0.0, CEIL - 0.25)], yb, yt)
        # laundry and electrical
        wall_run(b, "z", -9.2, -9.0, -7.7, -2.4, [], yb, yt)
        wall_run(b, "x", -7.7, -7.5, -9.2, -0.8, [], yb, yt)
        wall_run(b, "z", -1.0, -0.8, -7.7, -2.4, [], yb, yt)
        wall_run(b, "x", -6.2, -6.0, -0.8, 3.6, [], yb, yt)
        wall_run(b, "z", 3.4, 3.6, -6.2, -2.8, [], yb, yt)
        # storage and boiler room
        wall_run(b, "x", 5.0, 5.2, -14.2, -7.2, [], yb, yt)
        wall_run(b, "z", -7.2, -7.0, 0.0, 6.7, [], yb, yt)
        wall_run(b, "x", 6.5, 6.7, -7.2, 0.2, [LIGHTWELL], yb, yt)
        wall_run(b, "z", 0.0, 0.2, -0.2, 6.7, [], yb, yt)
    ob = part("concrete__BsmWalls", ["bsm_wall", "bsm_wall_paint"], walls, angle=20)
    # painted (once) in the lobby and corridor, raw concrete elsewhere
    for p in ob.data.polygons:
        c, n = p.center, p.normal
        room = broom_at(c.x + n.x * 0.1, -(c.y + n.y * 0.1))
        p.material_index = 1 if room in ("lobby", "corridor") else 0
    set_colors(ob, wall_color)
    objs.append(ob)

    def floors(b):
        for name, (x0, x1, z0, z1) in BROOMS.items():
            floor_grid(b, x0, x1, z0, z1, step=0.5)
        for (w, a0, a1) in BDOORS.values():
            z0, z1 = (-2.4, -2.2) if w == "corr_n" else (-0.2, 0.0)
            add_box(b, (a0, -0.03, z0), (a1, 0.0, z1))

    def floor_fn(p, n, c):
        room = broom_at(p.x, p.z) or "corridor"
        x0, x1, z0, z1 = BROOMS[room]
        d = min(p.x - x0, x1 - p.x, p.z - z0, z1 - p.z)
        return (min(1.0, math.exp(-max(d, 0.0) / 0.5)), BDAMP[room], None)
    ob = part("concrete__BsmFloor", ["bsm_floor"], floors, angle=10)
    set_colors(ob, floor_fn)
    objs.append(ob)

    def ceilings(b):
        # (no slab over the shaft: x 4.9..8.1, z > 1.1)
        add_box(b, (-14.2, CEIL, -7.7), (8.6, CEIL + 0.25, 1.1))
        add_box(b, (-14.2, CEIL, 1.1), (4.9, CEIL + 0.25, 6.7))
        # concrete beams across the corridor and rooms
        for x in [-12.5 + 3.0 * i for i in range(6)]:
            add_box(b, (x - 0.15, CEIL - 0.3, -7.5), (x + 0.15, CEIL, 6.5))
    ob = part("concrete__BsmCeiling", ["bsm_ceiling"], ceilings, angle=10)
    set_colors(ob, flat_color(0.7))
    objs.append(ob)

    objs += build_pipes()
    objs += build_boilers()
    objs += build_laundry()
    objs += build_switchboard()
    objs += build_basement_doors()
    objs += build_rubble()
    objs += build_lightwell()
    return objs


def build_pipes():
    def pipes(b):
        # corridor mains under the ceiling, both walls; lobby continuation
        runs = [((-14.0, 2.62, -2.05), (3.5, 2.62, -2.05), 0.075), ((-14.0, 2.42, -2.08), (3.5, 2.42, -2.08), 0.05),
                ((-14.0, 2.7, -0.4), (3.5, 2.7, -0.4), 0.11), ((-14.0, 2.38, -0.33), (8.3, 2.38, -0.33), 0.035),
                ((3.5, 2.62, -2.05), (8.3, 2.62, -2.05), 0.075)]
        for (a, c, r) in runs:
            add_tube_path(b, [a, c], r, segs=14)
            x = a[0] + 1.3
            while x < c[0]:
                add_cyl(b, (x, a[1], a[2]), r * 1.45, 0.05, axis="x", mat=0, segs=14)     # flanges
                add_box(b, (x + 0.2, a[1], a[2] - 0.02), (x + 0.24, CEIL - 0.3, a[2] + 0.02))  # hangers
                x += 2.4
        # boiler room: risers from the boilers, a header along the north wall
        for x in (-5.4, -2.9):
            add_tube_path(b, [(x, 1.95, 2.0), (x, 2.55, 2.0), (x, 2.55, 0.4), (x, 2.72, 0.2)], 0.07, segs=12)
        add_tube_path(b, [(-6.8, 2.2, 0.35), (-0.2, 2.2, 0.35)], 0.09, segs=14)
        for x in (-6.0, -4.2, -2.4, -0.6):
            add_cyl(b, (x, 2.2, 0.35), 0.13, 0.05, axis="x", segs=14)
            add_cyl(b, (x + 0.25, 2.2, 0.48), 0.06, 0.1, axis="z", segs=12)   # valve body
            add_cyl(b, (x + 0.25, 2.2, 0.57), 0.08, 0.015, axis="z", segs=16)  # hand wheel
        # laundry drop to the machines, electrical conduits into the switchboard
        add_tube_path(b, [(-6.5, CEIL - 0.3, -2.6), (-6.5, 1.6, -2.6), (-6.5, 1.6, -6.9)], 0.04, segs=10)
        for k in range(5):
            x = -0.2 + k * 0.18
            add_tube_path(b, [(x + 0.4, CEIL - 0.3, -5.9), (x + 0.4, 2.1, -5.9)], 0.018, segs=8)
    ob = part("metal__Pipes_Basement", ["bsm_pipe"], pipes, angle=40)
    return [ob]


def build_boilers():
    def boilers(b):
        for x in (-5.4, -2.9):
            add_box(b, (x - 0.95, 0.0, 1.2), (x + 0.95, 0.28, 5.0), 1)                      # brick plinth
            add_cyl(b, (x, 1.12, 3.1), 0.82, 3.6, axis="z", segs=28)                        # shell
            add_cyl(b, (x, 1.12, 1.27), 0.86, 0.06, axis="z", segs=28)                      # front ring
            add_cyl(b, (x, 1.12, 4.93), 0.86, 0.06, axis="z", segs=28)
            add_box(b, (x - 0.3, 0.55, 1.2), (x + 0.3, 1.0, 1.24), 0)                       # fire door
            add_cyl(b, (x + 0.38, 1.5, 1.24), 0.1, 0.03, axis="z", segs=18)                 # gauge
            add_cyl(b, (x, 2.0, 4.3), 0.2, 1.0, segs=18)                                    # flue
            for z in (1.9, 2.6, 3.3, 4.0):                                                  # straps
                add_cyl(b, (x, 1.12, z), 0.845, 0.05, axis="z", segs=28)
    ob = part("metal__Boilers", ["bsm_pipe", "bsm_wall"], boilers, angle=30)
    return [ob]


def build_laundry():
    def machines(b):
        for k, x in enumerate((-8.2, -6.9, -5.6)):
            z = -6.85
            add_box(b, (x - 0.55, 0.0, z - 0.55), (x + 0.55, 1.35, z + 0.55), bevel=0.03)
            add_cyl(b, (x, 0.75, z + 0.56), 0.33, 0.04, axis="z", mat=1, segs=24)          # door ring
            add_cyl(b, (x, 0.75, z + 0.58), 0.27, 0.02, axis="z", mat=2, segs=24)          # glass (dull)
            add_box(b, (x - 0.5, 1.15, z + 0.55), (x + 0.5, 1.3, z + 0.6), 1)              # control strip
        # folding table and a sink trough
        add_box(b, (-4.6, 0.85, -4.2), (-2.2, 0.9, -3.3), 3)
        for (x, z) in ((-4.5, -4.1), (-2.3, -4.1), (-4.5, -3.4), (-2.3, -3.4)):
            add_box(b, (x - 0.025, 0.0, z - 0.025), (x + 0.025, 0.85, z + 0.025), 1)
        add_box(b, (-2.4, 0.6, -7.5), (-1.2, 0.95, -6.9), 4, bevel=0.02)
    ob = part("metal__LaundryMachines", ["iron_paint", "frame_steel", "chrome_tarnished", "wood_varnish", "ceramic_aged"],
              machines, angle=30)
    return [ob]


def build_switchboard():
    def board(b):
        add_box(b, (0.2, 0.3, -5.98), (2.6, 2.1, -5.92), 0)
        for row in range(3):
            for k in range(6):
                x = 0.45 + k * 0.38
                y = 0.75 + row * 0.5
                add_box(b, (x - 0.06, y - 0.12, -5.92), (x + 0.06, y + 0.12, -5.9), 1)      # switch base
                add_box(b, (x - 0.012, y, -5.9), (x + 0.012, y + 0.02, -5.76), 1)          # knife handle
        for k in range(3):
            add_cyl(b, (0.7 + k * 0.7, 1.9, -5.9), 0.09, 0.04, axis="z", mat=1, segs=20)   # meters
        add_box(b, (2.9, 0.6, -5.98), (3.3, 1.5, -5.75), 2)                                 # main breaker box
    ob = part("metal__Switchboard", ["slate", "brass", "iron_paint"], board, angle=40)
    return [ob]


def build_basement_doors():
    objs = []

    def mortuary(b):
        for k, (z0, z1) in enumerate(((-1.95, -1.2), (-1.2, -0.45))):
            add_box(b, (-14.0, 0.0, z0), (-13.94, DOOR_H, z1), 0)
            add_box(b, (-13.94, 0.95, z0 + 0.08), (-13.93, 1.05, z1 - 0.08), 1)         # push plates
        add_box(b, (-13.98, DOOR_H, -2.02), (-13.94, DOOR_H + 0.08, -0.38), 1)
        add_box(b, (-13.98, 0.0, -2.02), (-13.94, DOOR_H, -1.95), 1)
        add_box(b, (-13.98, 0.0, -0.45), (-13.94, DOOR_H, -0.38), 1)
        # chain and padlock across the push plates
        add_tube_path(b, [(-13.92, 1.0, -1.6), (-13.9, 0.93, -1.2), (-13.92, 1.0, -0.8)], 0.012, mat=2, segs=6)
        add_box(b, (-13.92, 0.82, -1.25), (-13.88, 0.92, -1.15), 2)
    objs.append(part("wood__MortuaryDoors", ["door_paint", "frame_steel", "iron_paint"], mortuary, angle=30))

    def sign(b):
        x = -13.995
        quad_uv(b, [(x + 0.06, 2.25, -0.55), (x + 0.06, 2.25, -1.85), (x + 0.06, 2.58, -1.85), (x + 0.06, 2.58, -0.55)],
                [(0, 0), (1, 0), (1, 1), (0, 1)], (1, 0, 0))
    # seen from the corridor (looking -X), the right-hand side is -Z
    objs.append(part("none__MortuarySign", ["bsm_sign"], sign, keep_uv=True))

    def leaves(b):
        # boiler-room door hanging open into the room; electrical door ajar
        hinge = Vector((-1.0, 0.0, 0.0))
        w = 1.15
        a = math.radians(100)
        p0 = (hinge.x, 0.02, hinge.z)
        p1 = (hinge.x - math.cos(a) * w, 0.02, hinge.z + math.sin(a) * w)
        _slab(b, p0, p1, DOOR_H - 0.03, 0.05, 0)
        a = math.radians(35)
        p0 = (1.9, 0.02, -2.4)
        p1 = (1.9 - math.cos(a) * 0.88, 0.02, -2.4 - math.sin(a) * 0.88)
        _slab(b, p0, p1, DOOR_H - 0.03, 0.045, 0)
    objs.append(part("metal__BsmDoorLeaves", ["iron_paint"], leaves, angle=30))
    return objs


def _slab(b, p0, p1, h, t, mat):
    d = Vector((p1[0] - p0[0], 0.0, p1[2] - p0[2]))
    n = Vector((-d.z, 0.0, d.x)).normalized() * (t / 2)
    pts = [Vector(p0) - n, Vector(p1) - n, Vector(p1) + n, Vector(p0) + n]
    lo = [b.verts.new(G(p.x, p0[1], p.z)) for p in pts]
    hi = [b.verts.new(G(p.x, p0[1] + h, p.z)) for p in pts]
    for i in range(4):
        b.faces.new((lo[i], lo[(i + 1) % 4], hi[(i + 1) % 4], hi[i])).material_index = mat
    b.faces.new(list(reversed(lo))).material_index = mat
    b.faces.new(hi).material_index = mat
    bmesh.ops.recalc_face_normals(b, faces=list(b.faces))


def build_rubble():
    def rubble(b):
        for _ in range(26):
            x = RNG.uniform(-6.8, -6.0)
            z = RNG.uniform(0.3, 6.2)
            s = RNG.uniform(0.05, 0.22)
            jitter_chunk(b, (x, 0.0, z), (s, s * 0.8, s))
        for _ in range(22):
            x = RNG.uniform(-13.6, 3.0)
            z = RNG.choice((RNG.uniform(-2.15, -1.9), RNG.uniform(-0.5, -0.25)))
            s = RNG.uniform(0.03, 0.12)
            jitter_chunk(b, (x, 0.0, z), (s, s * 0.7, s))
        for _ in range(14):
            x = RNG.uniform(-13.6, -7.6)
            z = RNG.uniform(0.3, 4.6)
            s = RNG.uniform(0.04, 0.16)
            jitter_chunk(b, (x, 0.0, z), (s, s * 0.7, s))
    ob = part("none__Rubble", ["bsm_wall"], rubble, angle=60)
    set_colors(ob, flat_color(0.8, 0.6))
    return [ob]


def build_lightwell():
    x0, x1, y0, y1 = LIGHTWELL

    def well(b):
        add_box(b, (x0 - 0.2, y0 - 0.2, 6.7), (x1 + 0.2, y0, 7.6))
        add_box(b, (x0 - 0.2, y0, 7.5), (x1 + 0.2, y1 + 3.0, 7.7))
        add_box(b, (x0 - 0.4, y0, 6.7), (x0 - 0.2, y1 + 3.0, 7.6))
        add_box(b, (x1 + 0.2, y0, 6.7), (x1 + 0.4, y1 + 3.0, 7.6))
    ob = part("concrete__LightWell", ["bsm_wall"], well, angle=20)
    set_colors(ob, flat_color(1.0, 0.3))

    def bars(b):
        for k in range(7):
            x = x0 + 0.1 + k * (x1 - x0 - 0.2) / 6
            add_cyl(b, (x, (y0 + y1) / 2, 6.6), 0.012, y1 - y0, segs=8)
        add_box(b, (x0, y0, 6.56), (x1, y0 + 0.04, 6.64))
        add_box(b, (x0, y1 - 0.04, 6.56), (x1, y1, 6.64))
    return [ob, part("metal__LightWellBars", ["window_steel"], bars, angle=40)]


def main():
    reset()
    export(OUT + "/elev_car.glb", build_car())
    reset()
    export(OUT + "/elev_landing.glb", build_landing())
    reset()
    export(OUT + "/elev_shaft.glb", build_shaft())
    reset()
    export(OUT + "/basement_shell.glb", build_basement())


main()
