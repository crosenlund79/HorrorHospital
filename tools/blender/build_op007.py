"""Builds the Operation 007 (visual fidelity) models with Blender (bpy 5.x).

Run:  <python-with-bpy> tools/blender/build_op007.py <output_dir>

Writes (Godot space, metres):
  ward_details.glb     architectural detail placed in ward space (origin = ward origin):
                       corridor beams and pilasters, ceiling coves, the corridor's dado rail,
                       door architraves, window architraves and aprons, cast-iron ventilation
                       grilles, conduit and junction boxes, heating risers, enamel signage
                       (sign atlas: tools/gen_signs.py) and the wall clock.
  ceiling_collapse.glb the shared ward's fallen ceiling (ward space): joists and lath in the
                       hole, hanging lath and plaster, rubble on the floor and the bed.
  enamel_shade.glb     a 1950s enamel pendant shade (origin at its top; hangs along -Y).
  desk_lamp.glb        a gooseneck enamel desk lamp; origin at the base, shade towards -Z.
                       "BulbCentre" marks where its light belongs.
  iv_stand.glb         a drip stand (upright; origin at the floor).
  suitcase.glb, shoes.glb, extinguisher.glb, filing_cabinet.glb (top drawer open),
  chair_wood.glb, bedside_items.glb (book, spectacles, photograph, cup),
  papers.glb (a scatter of loose records), folders.glb (a pile of case-note folders),
  curtain_screen.glb   a ceiling-hung curtain track with torn, half-detached curtains
                       (ward space, round the shared ward's second bed).

Material slot names map to res://assets/materials/<name>.tres (tools/patch_imports.py).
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
from build_props import export, lathe  # noqa: E402

OUT = sys.argv[-1] if len(sys.argv) > 1 and not sys.argv[-1].endswith(".py") else "."
RNG = random.Random(1961)
H = 3.0
ATLAS = 1024.0
# sign atlas rectangles (pixels): must match tools/gen_signs.py SLOTS
SLOTS = {"ward3": (0, 0, 512, 128), "room31": (512, 0, 512, 128), "bathroom": (0, 128, 512, 128),
         "nurses": (512, 128, 512, 128), "staff": (0, 256, 512, 128), "silence": (512, 256, 512, 128),
         "nosmoking": (0, 384, 512, 128), "linen": (512, 384, 512, 128), "fireexit": (0, 512, 512, 128),
         "clock": (0, 768, 256, 256), "calendar": (256, 768, 256, 256), "visiting": (512, 640, 512, 384)}

ROOMS = {"corridor": (-8.0, 8.0, -1.1, 1.1), "ward": (-8.0, -0.075, -6.6, -1.25), "room_a": (0.075, 4.0, -6.6, -1.25),
         "room_b": (4.15, 8.0, -6.6, -1.25), "nurses": (-4.0, -0.075, 1.25, 4.6), "bathroom": (0.075, 4.0, 1.25, 4.6),
         "staff": (-8.0, -4.15, 1.25, 4.6)}
WINDOWS = {"Ward0": ("north", -5.9, 1.5, 0.9, 2.5), "Ward1": ("north", -2.2, 1.5, 0.9, 2.5),
           "RoomA": ("north", 2.05, 1.5, 0.9, 2.5), "RoomB": ("north", 6.1, 1.5, 0.9, 2.5),
           "Nurses": ("south", -2.0, 1.5, 0.9, 2.5), "Bath": ("south", 2.8, 0.9, 1.6, 2.45),
           "CorridorEnd": ("west", 0.0, 1.2, 0.9, 2.5)}
# corridor door openings (a0, a1, top, steel frame?)
DOORS_N = [(-4.6, -3.2, 2.2, True), (0.6, 1.7, 2.15, True), (4.7, 5.8, 2.15, True)]
DOORS_S = [(-6.5, -5.6, 2.15, True), (-1.25, -0.35, 2.15, False), (0.6, 1.5, 2.15, True)]
LIFT_S = (5.6, 7.4)
COUNTER_S = (-3.6, -1.6)
BEAMS = [-5.3, -2.8, 0.0, 4.075, 7.4]
COLLAPSE = (-7.7, -6.4, -6.3, -5.1)  # x0, x1, z0, z1 (also cut by build_ward.py)


def bbox(bm, a, b, mat=0, bevel=0.0):
    add_box(bm, (min(a[0], b[0]), min(a[1], b[1]), min(a[2], b[2])),
            (max(a[0], b[0]), max(a[1], b[1]), max(a[2], b[2])), mat, bevel=bevel)


def prism(bm, p0, p1, section, mat=0):
    """Extrude a 2D cross-section (list of (u, v) offsets: u along `side`, v up) from p0 to
    p1 (axis-aligned run). side is the horizontal normal of the run (into the room)."""
    (x0, y0, z0), (x1, y1, z1), side = p0, p1, section[0]
    pts = section[1]
    sx, sz = side
    rings = []
    for (px, py, pz) in ((x0, y0, z0), (x1, y1, z1)):
        rings.append([bm.verts.new(G(px + sx * u, py + v, pz + sz * u)) for (u, v) in pts])
    faces = []
    n = len(pts)
    for i in range(n):
        faces.append(bm.faces.new((rings[0][i], rings[0][(i + 1) % n], rings[1][(i + 1) % n], rings[1][i])))
    faces.append(bm.faces.new(rings[0]))
    faces.append(bm.faces.new(list(reversed(rings[1]))))
    for f in faces:
        f.material_index = mat
    bmesh.ops.recalc_face_normals(bm, faces=faces)


def gaps(a0, a1, holes, pad=0.0):
    """Split a0..a1 around holes [(h0, h1)]."""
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


def sign_quad(bm, uvl, centre, normal, w, h, slot, mat):
    """A sign face mapped onto the atlas slot, plus nothing else (the plate is separate)."""
    up = Vector((0, 1, 0))
    n = Vector(normal)
    r = up.cross(n)
    c = Vector(centre)
    corners = [c - r * w / 2 - up * h / 2, c + r * w / 2 - up * h / 2, c + r * w / 2 + up * h / 2, c - r * w / 2 + up * h / 2]
    vs = [bm.verts.new(G(*p)) for p in corners]
    f = bm.faces.new(vs)
    f.material_index = mat
    x, y, sw, sh = SLOTS[slot]
    u0, u1 = x / ATLAS, (x + sw) / ATLAS
    v0, v1 = 1.0 - (y + sh) / ATLAS, 1.0 - y / ATLAS
    for loop, uv in zip(f.loops, ((u0, v0), (u1, v0), (u1, v1), (u0, v1))):
        loop[uvl].uv = uv
    return f


# ---------------------------------------------------------------- architecture

def build_details():
    objs = []
    # -- corridor beams and pilasters: the corridor's structural bays
    walls = bmesh.new()
    for bx in BEAMS:
        add_box(walls, (bx - 0.16, H - 0.27, -1.1), (bx + 0.16, H, 1.1), bevel=0.012)
        for zf, s in ((-1.1, 1), (1.1, -1)):
            if bx == 7.4 and s == -1 and False:
                continue
            bbox(walls, (bx - 0.15, 0.0, zf), (bx + 0.15, H - 0.27, zf + s * 0.07), bevel=0.008)
            bbox(walls, (bx - 0.185, H - 0.38, zf), (bx + 0.185, H - 0.27, zf + s * 0.1), bevel=0.01)
            bbox(walls, (bx - 0.17, 0.0, zf), (bx + 0.17, 0.16, zf + s * 0.085), bevel=0.006)   # plinth
    ob = finish(new_obj("Pilasters", walls, ["wall_paint"]), 1.0, 30)
    objs.append(ob)

    # -- ceiling coves round every room (a quarter-hollow under the ceiling)
    cove = bmesh.new()
    sec = [(0.0, 0.0), (0.0, -0.11), (0.03, -0.07), (0.07, -0.03), (0.11, 0.0)]
    for name, (x0, x1, z0, z1) in ROOMS.items():
        e = 0.0
        runs = [((x0, H, z0 + e), (x1, H, z0 + e), (0, 1)), ((x0, H, z1 - e), (x1, H, z1 - e), (0, -1)),
                ((x0 + e, H, z0), (x0 + e, H, z1), (1, 0)), ((x1 - e, H, z0), (x1 - e, H, z1), (-1, 0))]
        for (p0, p1, side) in runs:
            prism(cove, p0, p1, (side, sec))
    objs.append(finish(new_obj("Coves", cove, ["ceiling_plaster"]), 1.0, 60))

    # -- dado (chair) rail along both corridor walls, broken by the openings
    rail = bmesh.new()
    rsec = [(0.0, -0.035), (0.018, -0.03), (0.024, 0.0), (0.016, 0.02), (0.0, 0.025)]
    holes_n = [(a0 - 0.16, a1 + 0.16) for (a0, a1, _, _) in DOORS_N]
    holes_s = [(a0 - 0.16, a1 + 0.16) for (a0, a1, _, _) in DOORS_S] + [LIFT_S, COUNTER_S]
    for zf, side, holes in ((-1.1, (0, 1), holes_n), (1.1, (0, -1), holes_s)):
        for (a, b) in gaps(-8.0, 8.0, holes):
            prism(rail, (a, 1.35, zf), (b, 1.35, zf), (side, rsec))
    objs.append(finish(new_obj("DadoRail", rail, ["skirting_paint"]), 1.0, 50))

    # -- moulded architraves round the corridor doorways (corridor face)
    arch = bmesh.new()
    for zf, s, doors in ((-1.1, 1, DOORS_N), (1.1, -1, DOORS_S)):
        for (a0, a1, top, steel) in doors:
            off = 0.055 if steel else 0.0
            ow = 0.1
            for (u0, u1) in ((a0 - off - ow, a0 - off), (a1 + off, a1 + off + ow)):
                bbox(arch, (u0, 0.0, zf), (u1, top + off + ow, zf + s * 0.018), bevel=0.004)
                bbox(arch, (u0 + 0.02, 0.0, zf), (u1 - 0.05, top + off + ow - 0.02, zf + s * 0.03), bevel=0.006)
            bbox(arch, (a0 - off, top + off, zf), (a1 + off, top + off + ow, zf + s * 0.018), bevel=0.004)
            bbox(arch, (a0 - off - 0.08, top + off + 0.05, zf), (a1 + off + 0.08, top + off + ow - 0.02, zf + s * 0.03), bevel=0.006)
            # plinth blocks at the foot of each architrave
            for (u0, u1) in ((a0 - off - ow - 0.01, a0 - off), (a1 + off, a1 + off + ow + 0.01)):
                bbox(arch, (u0, 0.0, zf), (u1, 0.2, zf + s * 0.036), bevel=0.004)
    # the staff quarters' doorway, nurses' side (partition face x = -4.0)
    s0, s1 = 3.5, 4.4
    for (u0, u1) in ((s0 - 0.055 - 0.1, s0 - 0.055), (s1 + 0.055, s1 + 0.155)):
        bbox(arch, (-4.0, 0.0, u0), (-3.982, 2.31, u1), bevel=0.004)
    bbox(arch, (-4.0, 2.205, s0 - 0.155), (-3.982, 2.31, s1 + 0.155), bevel=0.004)
    # Operation 012: the children's ward doorway in the corridor's west wall (corridor face)
    for (u0, u1) in ((-0.81 - 0.1, -0.81), (0.81, 0.81 + 0.1)):
        bbox(arch, (-8.0, 0.0, u0), (-7.982, 2.46, u1), bevel=0.004)
        bbox(arch, (-8.0, 0.0, u0 - 0.01), (-7.964, 0.2, u1 + 0.01), bevel=0.004)
    bbox(arch, (-8.0, 2.36, -0.91), (-7.982, 2.46, 0.91), bevel=0.004)
    ob = finish(new_obj("Architraves", arch, ["door_paint"]), 1.0, 30)
    objs.append(ob)

    # -- windows: architraves and aprons on the room face, deepening the recess visually
    wb = bmesh.new()
    for name, (wall, c, width, y0, y1) in WINDOWS.items():
        if name == "CorridorEnd":     # Operation 012: now the doorway into the children's ward
            continue
        hw = width / 2
        if wall == "north":
            face, s = -6.6, 1
        elif wall == "south":
            face, s = 4.6, -1
        else:
            face, s = -8.0, 1

        def B(u0, u1, v0, v1, d0, d1, bevel=0.004):
            if wall in ("north", "south"):
                bbox(wb, (c + u0, v0, face + s * d0), (c + u1, v1, face + s * d1), bevel=bevel)
            else:
                bbox(wb, (face + s * d0, v0, c + u0), (face + s * d1, v1, c + u1), bevel=bevel)
        ow = 0.11
        B(-hw - ow, -hw, y0 - 0.04, y1 + ow, 0.0, 0.02)
        B(hw, hw + ow, y0 - 0.04, y1 + ow, 0.0, 0.02)
        B(-hw - ow, hw + ow, y1, y1 + ow, 0.0, 0.02)
        B(-hw - ow + 0.025, hw + ow - 0.025, y1 + ow - 0.03, y1 + ow - 0.005, 0.0, 0.035)
        if name != "Bath":
            B(-hw - 0.08, hw + 0.08, y0 - 0.24, y0 - 0.04, 0.0, 0.022)    # apron under the sill
    objs.append(finish(new_obj("WindowSurrounds", wb, ["sill_paint"]), 1.0, 30))

    # -- cast-iron ventilation grilles high on the walls
    grille = bmesh.new()
    back = bmesh.new()
    vents = [((-3.5, 2.45, 1.1), (0, 0, -1)), ((2.95, 2.45, 1.1), (0, 0, -1)), ((-6.9, 2.45, -1.1), (0, 0, 1)),
             ((-4.05, 2.62, -6.6), (0, 0, 1)), ((1.0, 2.62, 4.6), (0, 0, -1)), ((-3.45, 2.62, 4.6), (0, 0, -1)),
             ((-6.0, 2.62, 4.6), (0, 0, -1)), ((7.92, 2.6, -3.2), (-1, 0, 0))]
    for (cx, cy, cz), n in vents:
        w, h = 0.34, 0.22
        if n[2] != 0:
            s = n[2]

            def V(u0, u1, v0, v1, d0, d1, m=grille):
                bbox(m, (cx + u0, cy + v0, cz + s * d0), (cx + u1, cy + v1, cz + s * d1), bevel=0.002)
        else:
            s = n[0]

            def V(u0, u1, v0, v1, d0, d1, m=grille):
                bbox(m, (cx + s * d0, cy + v0, cz + u0), (cx + s * d1, cy + v1, cz + u1), bevel=0.002)
        V(-w / 2, w / 2, -h / 2, h / 2, -0.004, 0.0, back)
        V(-w / 2, w / 2, h / 2 - 0.025, h / 2, 0.0, 0.012)
        V(-w / 2, w / 2, -h / 2, -h / 2 + 0.025, 0.0, 0.012)
        V(-w / 2, -w / 2 + 0.025, -h / 2, h / 2, 0.0, 0.012)
        V(w / 2 - 0.025, w / 2, -h / 2, h / 2, 0.0, 0.012)
        for k in range(7):
            v = -h / 2 + 0.035 + k * (h - 0.07) / 6
            V(-w / 2 + 0.02, w / 2 - 0.02, v - 0.006, v + 0.006, 0.002, 0.01)
    objs.append(finish(new_obj("Vents", grille, ["iron_paint"]), 2.0, 40))
    objs.append(finish(new_obj("VentBacks", back, ["void_black"]), 1.0))

    # -- conduit: from each corridor ceiling rose to the south wall and down to a box
    cond = bmesh.new()
    for x in (-6.0, -2.0, 2.0, 6.0):
        xs = x + 0.35
        add_tube_path(cond, [(x, H - 0.012, 0.0), (x, H - 0.012, 0.6), (xs, H - 0.012, 0.9), (xs, H - 0.012, 1.085),
                             (xs, 2.3, 1.085)], 0.011, segs=8)
        bbox(cond, (xs - 0.05, 2.22, 1.1), (xs + 0.05, 2.32, 1.06), bevel=0.006)
    # risers: rusting heating and soil pipes in the corners of the worst rooms
    for (x, z) in ((-7.93, -6.53), (-0.16, -6.52), (7.92, -6.52), (3.92, 4.52), (-7.92, 4.52)):
        add_tube_path(cond, [(x, 0.0, z), (x, H, z)], 0.028, segs=12)
        for y in (0.6, 1.9):
            add_cyl(cond, (x, y, z), 0.036, 0.04, axis="y", segs=12)
    # staff quarters: a pair of overhead mains along the south wall
    for k, y in enumerate((2.78, 2.66)):
        add_tube_path(cond, [(-8.0, y, 4.5 - k * 0.02), (-4.15, y, 4.5 - k * 0.02)], 0.03 - k * 0.006, segs=12)
    objs.append(finish(new_obj("Conduit", cond, ["iron_paint"]), 2.0, 40))

    # -- signage (enamel plates) and the stopped wall clock
    signs = bmesh.new()
    uvl = signs.loops.layers.uv.verify()
    plates = bmesh.new()
    items = [
        ("ward3", (-3.9, 2.52, -1.1 + 0.0065), (0, 0, 1), 0.6, 0.15),
        ("room31", (1.15, 2.43, -1.1 + 0.0065), (0, 0, 1), 0.6, 0.15),
        ("bathroom", (1.05, 2.43, 1.1 - 0.0065), (0, 0, -1), 0.6, 0.15),
        ("nurses", (-0.8, 2.43, 1.1 - 0.0065), (0, 0, -1), 0.6, 0.15),
        ("linen", (-6.05, 2.43, 1.1 - 0.0065), (0, 0, -1), 0.5, 0.125),
        ("fireexit", (8.0 - 0.0065, 2.55, 0.0), (-1, 0, 0), 0.6, 0.15),
        ("silence", (3.0, 1.75, -1.1 + 0.0065), (0, 0, 1), 0.48, 0.12),
        ("nosmoking", (3.4, 1.65, 1.1 - 0.0065), (0, 0, -1), 0.48, 0.12),
        ("staff", (-4.0 + 0.0065, 2.43, 3.95), (1, 0, 0), 0.56, 0.14),
        ("visiting", (-3.6, 1.55, 1.1 - 0.004), (0, 0, -1), 0.5, 0.375),
        ("calendar", (-6.9, 1.5, 4.6 - 0.003), (0, 0, -1), 0.3, 0.3),
    ]
    for slot, c, n, w, h in items:
        sign_quad(signs, uvl, c, n, w, h, slot, 0)
        if slot in ("visiting", "calendar"):
            continue
        cc = Vector(c) - Vector(n) * 0.0035
        r = Vector((0, 1, 0)).cross(Vector(n))
        a = cc - r * (w / 2) - Vector((0, h / 2, 0)) - Vector(n) * 0.003
        b = cc + r * (w / 2) + Vector((0, h / 2, 0)) + Vector(n) * 0.003
        bbox(plates, tuple(a), tuple(b))
    # wall clock (nurses' station, west partition): a turned wooden rim round the dial
    ck = (-4.0 + 0.045, 2.25, 2.3)
    sign_quad(signs, uvl, (ck[0] + 0.019, ck[1], ck[2]), (1, 0, 0), 0.3, 0.3, "clock", 0)   # proud of the rim's cap
    rim = bmesh.new()
    add_cyl(rim, (ck[0] - 0.012, ck[1], ck[2]), 0.17, 0.05, axis="x", segs=40)
    objs.append(finish(new_obj("ClockRim", rim, ["wood_varnish"]), 1.0, 40))
    ob = new_obj("Signs", signs, ["sign_enamel"])
    for p in ob.data.polygons:
        p.use_smooth = False
    objs.append(ob)
    objs.append(finish(new_obj("SignPlates", plates, ["iron_paint"]), 2.0))
    return objs


# ---------------------------------------------------------------- ceiling collapse

def jitter_chunk(bm, centre, size, mat=0, flat=True):
    res = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1.0)
    sx, sy, sz = size
    for v in res["verts"]:
        v.co = Vector((v.co.x * sx * RNG.uniform(0.75, 1.25), v.co.y * sz * RNG.uniform(0.75, 1.25),
                       v.co.z * sy * RNG.uniform(0.6, 1.2)))
        if flat and v.co.z < 0.0:
            v.co.z *= 0.15
    rot = Matrix.Rotation(RNG.uniform(0, math.tau), 3, "Z") @ Matrix.Rotation(RNG.uniform(-0.3, 0.3), 3, "X")
    bmesh.ops.rotate(bm, verts=res["verts"], cent=(0, 0, 0), matrix=rot)
    bmesh.ops.translate(bm, vec=G(*centre), verts=res["verts"])
    for f in {f for v in res["verts"] for f in v.link_faces}:
        f.material_index = mat


def slat(bm, p0, p1, w=0.035, t=0.008, mat=0):
    """A thin board from p0 to p1 (Godot space), flat side roughly up."""
    a, b = G(*p0), G(*p1)
    d = b - a
    L = d.length
    res = bmesh.ops.create_cube(bm, size=1.0)
    vs = res["verts"]
    bmesh.ops.scale(bm, vec=Vector((L, w, t)), verts=vs)
    rot = Vector((1, 0, 0)).rotation_difference(d.normalized()).to_matrix()
    bmesh.ops.rotate(bm, verts=vs, cent=(0, 0, 0), matrix=rot)
    bmesh.ops.translate(bm, vec=(a + b) * 0.5, verts=vs)
    for f in {f for v in vs for f in v.link_faces}:
        f.material_index = mat


def build_collapse():
    x0, x1, z0, z1 = COLLAPSE
    wood = bmesh.new()
    plaster = bmesh.new()
    void = bmesh.new()
    # the cavity above the ceiling: joists (along z), the boards of the floor above, closed in
    for x in [x0 + 0.08 + i * 0.4 for i in range(4)]:
        add_box(wood, (x - 0.025, H + 0.02, z0 - 0.3), (x + 0.025, H + 0.24, z1 + 0.3), bevel=0.004)
    add_box(void, (x0 - 0.3, H + 0.24, z0 - 0.3), (x1 + 0.3, H + 0.27, z1 + 0.3))
    for (a, b, c, d) in ((x0 - 0.3, x1 + 0.3, z0 - 0.32, z0 - 0.3), (x0 - 0.3, x1 + 0.3, z1 + 0.3, z1 + 0.32),
                         (x0 - 0.32, x0 - 0.3, z0 - 0.3, z1 + 0.3), (x1 + 0.3, x1 + 0.32, z0 - 0.3, z1 + 0.3)):
        add_box(void, (a, H, c), (b, H + 0.27, d))
    # lath still nailed across the joists in places (strips along x), some broken off short
    z = z0 + 0.02
    while z < z1:
        if RNG.random() < 0.45:
            a = x0 + RNG.uniform(-0.05, 0.4)
            b = min(x1, a + RNG.uniform(0.3, 1.2))
            slat(wood, (a, H + 0.012, z), (b, H + 0.012, z + RNG.uniform(-0.01, 0.01)))
        z += 0.06
    # broken lath hanging from the edges, with plaster still keyed to it
    for i in range(16):
        side = RNG.choice(["x0", "x1", "z0", "z1"])
        if side in ("x0", "x1"):
            px = x0 if side == "x0" else x1
            pz = RNG.uniform(z0 + 0.1, z1 - 0.1)
            inward = 1 if side == "x0" else -1
            tip = (px + inward * RNG.uniform(0.1, 0.4), H - RNG.uniform(0.25, 0.9), pz + RNG.uniform(-0.15, 0.15))
        else:
            pz = z0 if side == "z0" else z1
            px = RNG.uniform(x0 + 0.1, x1 - 0.1)
            inward = 1 if side == "z0" else -1
            tip = (px + RNG.uniform(-0.15, 0.15), H - RNG.uniform(0.25, 0.9), pz + inward * RNG.uniform(0.1, 0.4))
        root = (px, H + 0.005, pz)
        slat(wood, root, tip, w=RNG.uniform(0.025, 0.04))
        if RNG.random() < 0.6:
            m = (root[0] * 0.6 + tip[0] * 0.4, root[1] * 0.6 + tip[1] * 0.4 - 0.02, root[2] * 0.6 + tip[2] * 0.4)
            jitter_chunk(plaster, m, (RNG.uniform(0.05, 0.12), 0.015, RNG.uniform(0.04, 0.1)), flat=False)
    # ragged plaster slabs hanging at the hole's edge
    for i in range(10):
        if RNG.random() < 0.5:
            px, pz = RNG.choice([x0, x1]), RNG.uniform(z0, z1)
        else:
            px, pz = RNG.uniform(x0, x1), RNG.choice([z0, z1])
        jitter_chunk(plaster, (px, H - 0.03, pz), (RNG.uniform(0.08, 0.18), 0.02, RNG.uniform(0.06, 0.14)), flat=False)
    # rubble: plaster slabs, lumps and dust on the floor under the hole and over the bed
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    for i in range(70):
        r = RNG.uniform(0.02, 0.07) if i > 12 else RNG.uniform(0.1, 0.2)
        x = cx + RNG.gauss(0, 0.55)
        zz = cz + RNG.gauss(0, 0.5)
        on_bed = -7.95 < x < -6.95 and -6.5 < zz < -4.65
        y = 0.6 if on_bed else 0.0
        jitter_chunk(plaster, (x, y, zz), (r, r * RNG.uniform(0.15, 0.35), r * RNG.uniform(0.6, 1.2)))
    for i in range(14):
        x = cx + RNG.gauss(0, 0.6)
        zz = cz + RNG.gauss(0, 0.6)
        on_bed = -7.95 < x < -6.95 and -6.5 < zz < -4.65
        y = 0.6 if on_bed else 0.012
        a = RNG.uniform(0, math.tau)
        L = RNG.uniform(0.3, 0.9)
        slat(wood, (x, y, zz), (x + math.cos(a) * L, y + RNG.uniform(0.0, 0.06), zz + math.sin(a) * L))
    obs = [finish(new_obj("CollapseWood", wood, ["wood_raw"]), 1.0, 30),
           finish(new_obj("CollapsePlaster", plaster, ["ceiling_plaster"]), 1.0, 25),
           finish(new_obj("CollapseVoid", void, ["void_black"]), 1.0)]
    return obs


# ---------------------------------------------------------------- fittings

def build_shade():
    bm = bmesh.new()
    # outer green enamel, inner white enamel (two shells), a gallery and a lamp holder
    lathe(bm, [(0.215, -0.135), (0.19, -0.105), (0.12, -0.05), (0.06, -0.018), (0.035, -0.006), (0.034, 0.0)], mat=0,
          segs=40, cap_top=False, cap_bottom=False)
    lathe(bm, [(0.21, -0.133), (0.185, -0.105), (0.116, -0.052), (0.057, -0.021), (0.032, -0.009)], mat=1, segs=40,
          cap_top=True, cap_bottom=False)
    lathe(bm, [(0.217, -0.139), (0.217, -0.131)], mat=2, segs=40, cap_top=False, cap_bottom=False)
    add_cyl(bm, (0, 0.012, 0), 0.026, 0.035, mat=2, segs=20)
    ob = new_obj("EnamelShade", bm, ["enamel_green", "enamel_white", "chrome_tarnished"])
    # inner shell faces must look inwards (downwards)
    me = ob.data
    b2 = bmesh.new()
    b2.from_mesh(me)
    for f in b2.faces:
        if f.material_index == 1:
            c = f.calc_center_median()
            out = Vector((c.x, c.y, 0)).normalized() * 0.3 + Vector((0, 0, 1))
            if f.normal.dot(out) > 0:
                f.normal_flip()
    b2.to_mesh(me)
    b2.free()
    return [finish(ob, 4.0, 40)]


def build_desk_lamp():
    bm = bmesh.new()
    lathe(bm, [(0.0, 0.0), (0.085, 0.0), (0.085, 0.015), (0.07, 0.03), (0.02, 0.04)], mat=0, segs=32)
    add_tube_path(bm, [(0.0, 0.035, 0.03), (0.0, 0.22, 0.02), (0.0, 0.36, -0.06), (0.0, 0.40, -0.17)], 0.008, mat=1, segs=10)
    # shade: a small enamel cone pointing down and forward
    sh = bmesh.new()
    lathe(sh, [(0.09, -0.1), (0.07, -0.07), (0.035, -0.02), (0.02, 0.0)], mat=0, segs=28, cap_top=True, cap_bottom=False)
    for v in sh.verts:
        v.co = Matrix.Rotation(math.radians(-35), 3, "X") @ v.co
        v.co += G(0.0, 0.43, -0.2)
    me = bpy.data.meshes.new("tmp")
    sh.to_mesh(me)
    sh.free()
    bm.from_mesh(me)
    add_cyl(bm, (0.04, 0.045, 0.04), 0.008, 0.02, mat=1, segs=10)       # switch
    ob = finish(new_obj("DeskLamp", bm, ["enamel_green", "chrome_tarnished"]), 4.0, 40)
    marker = bpy.data.objects.new("BulbCentre", None)
    marker.location = G(0.0, 0.37, -0.23)
    bpy.context.scene.collection.objects.link(marker)
    marker.select_set(True)
    return [ob, marker]


# ---------------------------------------------------------------- props

def build_iv_stand():
    bm = bmesh.new()
    add_tube_path(bm, [(0, 0.08, 0), (0, 1.85, 0)], 0.011, segs=12)
    for k in range(4):
        a = k * math.pi / 2 + 0.4
        add_tube_path(bm, [(0, 0.1, 0), (math.cos(a) * 0.3, 0.035, math.sin(a) * 0.3)], 0.01, segs=10)
        add_cyl(bm, (math.cos(a) * 0.3, 0.02, math.sin(a) * 0.3), 0.022, 0.03, segs=12)
    for a in (0.0, math.pi):
        add_tube_path(bm, [(0, 1.8, 0), (math.cos(a) * 0.12, 1.86, math.sin(a) * 0.12),
                           (math.cos(a) * 0.14, 1.82, math.sin(a) * 0.14)], 0.006, segs=8)
    return [finish(new_obj("IVStand", bm, ["chrome_tarnished"]), 3.0, 40)]


def build_suitcase():
    bm = bmesh.new()
    add_box(bm, (-0.33, 0.0, -0.1), (0.33, 0.44, 0.1), 0, bevel=0.03, segs=3)
    for x in (-0.31, 0.31):
        add_box(bm, (x - 0.02, 0.0, -0.105), (x + 0.02, 0.44, 0.105), 1, bevel=0.008)
    add_box(bm, (-0.33, 0.2, -0.104), (0.33, 0.215, 0.104), 1)
    add_tube_path(bm, [(-0.07, 0.44, 0), (-0.06, 0.5, 0), (0.06, 0.5, 0), (0.07, 0.44, 0)], 0.012, 0, segs=10)
    for x in (-0.18, 0.18):
        add_box(bm, (x - 0.025, 0.4, -0.106), (x + 0.025, 0.43, -0.1), 2, bevel=0.002)
    return [finish(new_obj("Suitcase", bm, ["leather_brown", "leather_black", "brass"]), 3.0, 35)]


def build_shoes():
    bm = bmesh.new()
    for (x, z, a) in ((-0.07, 0.0, 6), (0.08, 0.04, -14)):
        before = set(bm.verts)
        lathe(bm, [(0.0, 0.0), (0.045, 0.0), (0.048, 0.03), (0.04, 0.06), (0.0, 0.065)], mat=0, segs=20)
        new = [v for v in bm.verts if v not in before]
        for v in new:
            v.co.x *= 1.0
            v.co.y *= 2.6        # Blender Y == Godot -Z: elongate into a shoe
        add_box(bm, (-0.045, 0.0, -0.13), (0.045, 0.012, 0.13), 1, bevel=0.006)
        new = [v for v in bm.verts if v not in before]
        bmesh.ops.rotate(bm, verts=new, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(a), 3, "Z"))
        bmesh.ops.translate(bm, vec=G(x, 0, z), verts=new)
    return [finish(new_obj("Shoes", bm, ["leather_black", "void_black"]), 3.0, 40)]


def build_extinguisher():
    bm = bmesh.new()
    lathe(bm, [(0.0, 0.0), (0.085, 0.0), (0.09, 0.02), (0.09, 0.52), (0.07, 0.57), (0.03, 0.6), (0.0, 0.6)], mat=0, segs=28)
    add_cyl(bm, (0, 0.62, 0), 0.025, 0.05, mat=1, segs=16)
    add_tube_path(bm, [(0.0, 0.62, 0.02), (0.0, 0.6, 0.12), (0.03, 0.3, 0.12), (0.05, 0.1, 0.11)], 0.009, mat=2, segs=10)
    add_box(bm, (-0.02, 0.62, -0.06), (0.02, 0.64, 0.0), 1, bevel=0.003)
    add_box(bm, (-0.06, 0.25, 0.089), (0.06, 0.4, 0.093), 3)
    return [finish(new_obj("Extinguisher", bm, ["extinguisher_red", "brass", "void_black", "paper_old"]), 3.0, 40)]


def build_filing_cabinet():
    bm = bmesh.new()
    w, d, h = 0.46, 0.62, 1.32
    add_box(bm, (-w / 2, 0.0, -d / 2), (w / 2, h, d / 2), 0, bevel=0.01)
    for k in range(4):
        y0 = 0.05 + k * 0.315
        if k == 3:
            # top drawer pulled out, folders standing in it
            z0 = d / 2 + 0.38
            add_box(bm, (-w / 2 + 0.02, y0, d / 2 - 0.05), (w / 2 - 0.02, y0 + 0.29, z0), 0, bevel=0.006)
            add_box(bm, (-w / 2 + 0.04, y0 + 0.28, d / 2), (w / 2 - 0.04, y0 + 0.3, z0 - 0.02), 3)
            for j in range(14):
                zz = d / 2 - 0.02 + j * 0.026 + RNG.uniform(-0.004, 0.004)
                tilt = RNG.uniform(-0.03, 0.03)
                add_box(bm, (-w / 2 + 0.05, y0 + 0.03, zz), (w / 2 - 0.05, y0 + 0.27 + RNG.uniform(0, 0.03), zz + 0.004), 2)
            fz = z0
        else:
            fz = d / 2 + 0.006
        add_box(bm, (-w / 2 + 0.015, y0, fz - 0.012), (w / 2 - 0.015, y0 + 0.29, fz), 0, bevel=0.004)
        add_box(bm, (-0.07, y0 + 0.2, fz), (0.07, y0 + 0.22, fz + 0.02), 1, bevel=0.003)
        add_box(bm, (-0.04, y0 + 0.235, fz), (0.04, y0 + 0.265, fz + 0.003), 2)
    return [finish(new_obj("FilingCabinet", bm, ["frame_steel", "chrome_tarnished", "manila", "void_black"]), 2.0, 35)]


def build_chair():
    bm = bmesh.new()
    s = 0.44
    add_box(bm, (-0.21, 0.42, -0.2), (0.21, 0.45, 0.21), 0, bevel=0.008)
    for (x, z) in ((-0.18, -0.17), (0.18, -0.17), (-0.18, 0.18), (0.18, 0.18)):
        add_box(bm, (x - 0.018, 0.0, z - 0.018), (x + 0.018, 0.42, z + 0.018), 0, bevel=0.004)
    for x in (-0.18, 0.18):
        add_box(bm, (x - 0.016, 0.45, -0.19), (x + 0.016, 0.9, -0.16), 0, bevel=0.004)
    add_box(bm, (-0.19, 0.68, -0.19), (0.19, 0.86, -0.17), 0, bevel=0.006)
    for (a, b) in (((-0.18, 0.15, -0.17), (0.18, 0.15, -0.17)), ((-0.18, 0.15, 0.18), (0.18, 0.15, 0.18))):
        add_box(bm, (a[0], a[1] - 0.012, a[2] - 0.01), (b[0], b[1] + 0.012, b[2] + 0.01), 0)
    return [finish(new_obj("Chair", bm, ["wood_varnish"]), 2.0, 35)]


def build_bedside_items():
    bm = bmesh.new()
    # a closed book, a pair of spectacles folded on it, a photograph in a frame, a cup
    add_box(bm, (-0.13, 0.0, -0.09), (0.03, 0.03, 0.12), 0, bevel=0.003)
    add_box(bm, (-0.127, 0.003, -0.088), (0.029, 0.027, 0.118), 1)
    for x in (-0.08, -0.025):
        lathe(bm, [(0.0, 0.0), (0.022, 0.0), (0.022, 0.003), (0.0, 0.003)], centre=(x, 0.031, 0.02), mat=2, segs=16)
    add_tube_path(bm, [(-0.105, 0.035, 0.02), (-0.103, 0.035, 0.06)], 0.002, 3, segs=6)
    add_tube_path(bm, [(-0.058, 0.034, 0.02), (-0.047, 0.036, 0.02)], 0.0018, 3, segs=6)
    # photo frame, tilted back on its strut
    fr = bmesh.new()
    add_box(fr, (-0.065, 0.0, -0.008), (0.065, 0.17, 0.0), 3, bevel=0.003)
    add_box(fr, (-0.05, 0.015, 0.0), (0.05, 0.155, 0.002), 4)
    for v in fr.verts:
        v.co = Matrix.Rotation(math.radians(-12), 3, "X") @ v.co
        v.co += G(0.13, 0.0, -0.02)
    me = bpy.data.meshes.new("tmpf")
    fr.to_mesh(me)
    fr.free()
    bm.from_mesh(me)
    lathe(bm, [(0.0, 0.0), (0.03, 0.0), (0.04, 0.07), (0.036, 0.07), (0.026, 0.004), (0.0, 0.004)],
          centre=(0.14, 0.0, 0.12), mat=5, segs=20)
    return [finish(new_obj("BedsideItems", bm, ["leather_brown", "paper_old", "crt_glass", "chrome_tarnished",
                                                "void_black", "enamel_white"]), 4.0, 40)]


def paper_sheet(bm, cx, cy, cz, yaw, w=0.21, l=0.297, curl=1.0, mat=0):
    before = set(bm.verts)
    nseg = 4
    verts = []
    for i in range(nseg + 1):
        row = []
        for j in range(2):
            x = -w / 2 + w * j
            z = -l / 2 + l * i / nseg
            y = 0.002 + 0.012 * curl * math.sin(i / nseg * math.pi) * RNG.uniform(0.2, 1.4) + 0.006 * curl * (i == 0)
            row.append(bm.verts.new(G(x, y, z)))
        verts.append(row)
    fs = []
    for i in range(nseg):
        f = bm.faces.new((verts[i][0], verts[i][1], verts[i + 1][1], verts[i + 1][0]))
        f.material_index = mat
        fs.append(f)
    new = [v for v in bm.verts if v not in before]
    bmesh.ops.rotate(bm, verts=new, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(yaw), 3, "Z"))
    bmesh.ops.translate(bm, vec=G(cx, cy, cz), verts=new)
    return fs


def build_papers():
    bm = bmesh.new()
    for i in range(14):
        r = RNG.uniform(0.0, 0.9) ** 1.3
        a = RNG.uniform(0, math.tau)
        paper_sheet(bm, math.cos(a) * r, 0.0, math.sin(a) * r, RNG.uniform(0, 360), mat=0 if i % 3 else 1)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    for f in bm.faces:
        if f.normal.z < 0:
            f.normal_flip()
    return [finish_uv_paper(new_obj("Papers", bm, ["record_paper", "paper_old"]))]


def finish_uv_paper(ob):
    """Each sheet's UVs span the paper texture (planar from above, per face strip)."""
    me = ob.data
    b = bmesh.new()
    b.from_mesh(me)
    uv = b.loops.layers.uv.verify()
    for f in b.faces:
        for l in f.loops:
            co = l.vert.co
            l[uv].uv = (co.x / 0.21 + 0.5, -co.y / 0.297 + 0.5)
    b.to_mesh(me)
    b.free()
    for p in me.polygons:
        p.use_smooth = True
    return ob


def build_folders():
    bm = bmesh.new()
    y = 0.0
    for i in range(7):
        a = RNG.uniform(-14, 14)
        dx, dz = RNG.uniform(-0.03, 0.03), RNG.uniform(-0.03, 0.03)
        before = set(bm.verts)
        add_box(bm, (-0.12, y, -0.165), (0.12, y + 0.012, 0.165), 0, bevel=0.002)
        add_box(bm, (-0.115, y + 0.003, -0.16), (0.118, y + 0.01, 0.168), 1)
        new = [v for v in bm.verts if v not in before]
        bmesh.ops.rotate(bm, verts=new, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(a), 3, "Z"))
        bmesh.ops.translate(bm, vec=G(dx, 0, dz), verts=new)
        y += 0.014
    return [finish(new_obj("Folders", bm, ["manila", "paper_old"]), 2.0, 30)]


def build_curtain():
    """Curtain track round the shared ward's second bed (ward space) with two drapes:
    one along the bed's west side, half torn down at one end, one bunched at the corner."""
    track = bmesh.new()
    xw, zn, zs, xe = -4.8, -6.5, -4.45, -3.25
    ty = 2.42
    add_tube_path(track, [(xw, ty, zn), (xw, ty, zs - 0.08), (xw + 0.08, ty, zs), (xe, ty, zs)], 0.012, segs=10)
    for (x, z) in ((xw, zn + 0.05), (xw, -5.5), (xw + 0.05, zs), (xe - 0.05, zs)):
        add_tube_path(track, [(x, ty, z), (x, H, z)], 0.006, segs=8)
    cloth = bmesh.new()

    def drape(points, top, bottom, folds, tear_seed, droop=None):
        rng = random.Random(tear_seed)
        n = len(points)
        rows = 16
        grid = []
        for i, (x, z, nx, nz) in enumerate(points):
            col = []
            t = i / (n - 1)
            fold = math.sin(t * folds * math.tau) * 0.055
            hem = bottom + rng.uniform(-0.04, 0.04)
            tp = top
            if droop and t > droop[0]:
                tp = top - (t - droop[0]) / (1 - droop[0]) * droop[1]
            for j in range(rows + 1):
                v = j / rows
                y = tp + (hem - tp) * v
                sway = fold * (0.7 + 0.5 * v)
                col.append(cloth.verts.new(G(x + nx * sway, y, z + nz * sway)))
            grid.append(col)
        for i in range(n - 1):
            for j in range(rows):
                # tears: ragged holes and a torn hem
                cx, cy = i / (n - 1), j / rows
                hole = (cx - 0.62) ** 2 / 0.006 + (cy - 0.55) ** 2 / 0.05 < 1.0 + rng.uniform(-0.4, 0.4)
                rag = cy > 0.86 and rng.random() < 0.35
                if hole or rag:
                    continue
                cloth.faces.new((grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]))

    pts = [(xw + 0.01, zn + 0.05 + k * (zs - 0.1 - zn) / 30, 1, 0) for k in range(31)]
    drape(pts, ty - 0.03, 0.42, 9, 3, droop=(0.7, 0.75))
    pts = [(xw + 0.06 + k * 0.012, zs + 0.01, 0, 1) for k in range(16)]
    drape(pts, ty - 0.03, 0.4, 7, 5)
    ob_c = new_obj("Curtains", cloth, ["curtain_cloth"])
    finish(ob_c, 1.5, 80)
    return [finish(new_obj("CurtainTrack", track, ["chrome_tarnished"]), 2.0, 40), ob_c]


def main():
    reset()
    export(OUT + "/ward_details.glb", build_details())
    reset()
    export(OUT + "/ceiling_collapse.glb", build_collapse())
    reset()
    export(OUT + "/enamel_shade.glb", build_shade())
    reset()
    export(OUT + "/desk_lamp.glb", build_desk_lamp())
    for name, fn in (("iv_stand", build_iv_stand), ("suitcase", build_suitcase), ("shoes", build_shoes),
                     ("extinguisher", build_extinguisher), ("filing_cabinet", build_filing_cabinet),
                     ("chair_wood", build_chair), ("bedside_items", build_bedside_items), ("papers", build_papers),
                     ("folders", build_folders), ("curtain_screen", build_curtain)):
        reset()
        export(OUT + "/%s.glb" % name, fn())


if __name__ == "__main__":
    main()
