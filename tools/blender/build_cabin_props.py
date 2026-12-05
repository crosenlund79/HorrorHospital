"""Builds the cabin props of Operation 003 (End of Prologue) with Blender (bpy 5.x).

Run:  <python-with-bpy> tools/blender/build_cabin_props.py <output_dir>

Writes (Godot space, metres, origin at the bottom centre):
  typewriter.glb     a 1950s portable typewriter, faded green paint; faces +Z (the typist).
                     "Typebar" is one type bar on its own (origin on its pivot, rests lying
                     back; it strikes by rotating about +X); "Carriage" holds the platen,
                     knobs, paper and bail (it steps along -X by one letter per stroke);
                     "Paper" carries the manuscript page (UV v = distance from the page top
                     / page height, u = across the 8.5 in page).
  whiskey_glass.glb  a heavy rocks glass, two fingers of whiskey, two half-melted ice
                     cubes ("Ice0", "Ice1", own origins) floating in it.
  manuscript.glb     a stack of finished pages, face down, and two loose sheets.

Material names are applied in Godot by src/cabin/cabin.gd.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy  # noqa: E402
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

from build_models import G, add_box, add_cyl, add_tube_path, new_obj, reset, smooth  # noqa: E402

# (build_props.py runs its own build on import: export/lathe are repeated here)


def export(path, objects):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
        o.modifiers.new("tri", "TRIANGULATE")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True,
                              export_yup=True, export_materials="EXPORT", export_image_format="NONE",
                              export_texcoords=True, export_normals=True, export_tangents=True)
    print("exported", path)


def lathe(bm, profile, segs=24, mat=0, cap_top=True, cap_bottom=True):
    """Surface of revolution about Godot +Y. profile: [(radius, y)] bottom -> top."""
    rings = []
    for r, y in profile:
        rings.append([bm.verts.new(G(r * math.cos(2 * math.pi * i / segs), y, r * math.sin(2 * math.pi * i / segs)))
                      for i in range(segs)])
    faces = []
    for a, b in zip(rings[:-1], rings[1:]):
        for i in range(segs):
            faces.append(bm.faces.new((a[i], b[i], b[(i + 1) % segs], a[(i + 1) % segs])))
    if cap_bottom and profile[0][0] > 1e-5:
        faces.append(bm.faces.new(list(reversed(rings[0]))))
    if cap_top and profile[-1][0] > 1e-5:
        faces.append(bm.faces.new(rings[-1]))
    for f in faces:
        f.material_index = mat
    bmesh.ops.recalc_face_normals(bm, faces=faces)

OUT = sys.argv[-1] if len(sys.argv) > 1 and not sys.argv[-1].endswith(".py") else "."
RNG = random.Random(1953)

PAGE_W = 0.2159
PAGE_H = 0.2794


def wedge(bm, x0, x1, front, back, mat=0):
    """Prism across x from a Godot (y, z) cross-section polygon [(y, z), ...]."""
    pts = front if back is None else front
    left = [bm.verts.new(G(x0, y, z)) for y, z in pts]
    right = [bm.verts.new(G(x1, y, z)) for y, z in pts]
    n = len(pts)
    faces = [bm.faces.new(list(reversed(left))), bm.faces.new(right)]
    for i in range(n):
        j = (i + 1) % n
        faces.append(bm.faces.new((left[i], left[j], right[j], right[i])))
    for f in faces:
        f.material_index = mat
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    return left + right


def bevel_all(bm, verts, offset, segs=2):
    edges = list({e for v in verts for e in v.link_edges})
    bmesh.ops.bevel(bm, geom=verts + edges, offset=offset, segments=segs, affect="EDGES", profile=0.5)


# ---------------------------------------------------------------- typewriter

def keyboard_y(z):
    """Height of the sloped keyboard deck at depth z (front z=0.15 low, back z=0.0 high)."""
    return 0.040 + (0.15 - z) * 0.21


def build_typewriter():
    # materials: 0 paint, 1 chrome, 2 rubber, 3 key, 4 keytop, 5 dark metal
    bm = bmesh.new()
    # base frame and feet
    v = add_box(bm, (-0.152, 0.008, -0.145), (0.152, 0.036, 0.152), 0, bevel=0.01, segs=2)
    for x in (-0.13, 0.13):
        for z in (-0.125, 0.13):
            add_cyl(bm, (x, 0.004, z), 0.012, 0.008, "y", 2, segs=14)
    # sloped keyboard deck (side walls follow it), rear body and hood
    v = wedge(bm, -0.152, 0.152, [(0.036, 0.152), (0.046, 0.152), (keyboard_y(0.0), 0.0), (0.036, 0.0)], None, 0)
    bevel_all(bm, v, 0.006)
    v = add_box(bm, (-0.15, 0.036, -0.145), (0.15, 0.092, 0.002), 0, bevel=0.018, segs=3)
    # segment opening (dark well where the type bars lie)
    add_box(bm, (-0.085, 0.0905, -0.058), (0.085, 0.0925, -0.004), 5)
    # ribbon spool covers
    for x in (-0.105, 0.105):
        add_cyl(bm, (x, 0.093, -0.06), 0.03, 0.004, "y", 0, segs=28)
        add_cyl(bm, (x, 0.0955, -0.06), 0.006, 0.002, "y", 1, segs=14)
    # keys: four staggered rows, round caps on stems
    rows = [(11, 0.0), (11, 0.006), (10, 0.012), (10, 0.002)]
    for r, (count, shift) in enumerate(rows):
        z = 0.128 - r * 0.029
        y = keyboard_y(z) + 0.013 + r * 0.004
        for i in range(count):
            x = (i - (count - 1) / 2) * 0.0235 + shift - 0.004
            add_cyl(bm, (x, y - 0.008, z), 0.0018, 0.016, "y", 1, segs=8)
            add_cyl(bm, (x, y, z), 0.0074, 0.004, "y", 3, segs=18)
            add_cyl(bm, (x, y + 0.0021, z), 0.0058, 0.0004, "y", 4, segs=18)
    # space bar
    add_box(bm, (-0.075, keyboard_y(0.152) + 0.006, 0.142), (0.075, keyboard_y(0.152) + 0.012, 0.152), 1, bevel=0.002)
    for x in (-0.06, 0.06):
        add_cyl(bm, (x, keyboard_y(0.15) + 0.002, 0.147), 0.0018, 0.01, "y", 1, segs=8)
    # type bars in the segment: a fan lying back towards the platen
    pivot = Vector((0.0, 0.088, -0.012))
    for i in range(29):
        a = math.radians(18 + i * (144 / 28))
        d = Vector((math.cos(a), 0.0, -math.sin(a)))
        p0 = pivot + d * 0.02
        p1 = pivot + d * 0.07 + Vector((0, 0.004, 0))
        add_tube_path(bm, [tuple(p0), tuple(p1)], 0.0011, 1, segs=6)
    base = new_obj("Typewriter", bm, ["tw_paint", "tw_chrome", "tw_rubber", "tw_key", "tw_keytop", "tw_dark"])
    smooth(base, 40)

    # the striking type bar: origin on its pivot at the front of the segment
    bm = bmesh.new()
    add_box(bm, (-0.0012, -0.0012, -0.072), (0.0012, 0.0012, 0.0), 1)
    add_box(bm, (-0.002, -0.002, -0.078), (0.002, 0.003, -0.07), 5)
    bar = new_obj("Typebar", bm, ["tw_chrome", "tw_dark"])
    bar.location = G(0.0, 0.0905, -0.004)
    # lies back: rotate about X so it points towards the back and slightly up
    bar.rotation_euler = (math.radians(-8), 0, 0)

    # carriage: rail, platen, knobs, paper table, bail, return lever
    bm = bmesh.new()
    add_box(bm, (-0.2, 0.092, -0.118), (0.2, 0.104, -0.052), 0, bevel=0.004)
    add_cyl(bm, (0.0, 0.124, -0.082), 0.0195, 0.31, "x", 2, segs=32)
    for s in (-1, 1):
        add_cyl(bm, (s * 0.166, 0.124, -0.082), 0.008, 0.024, "x", 1, segs=16)
        add_cyl(bm, (s * 0.186, 0.124, -0.082), 0.021, 0.018, "x", 2, segs=28)
        add_cyl(bm, (s * 0.196, 0.124, -0.082), 0.016, 0.004, "x", 1, segs=24)
    # paper table behind the platen
    v = wedge(bm, -0.16, 0.16, [(0.132, -0.102), (0.135, -0.104), (0.192, -0.138), (0.189, -0.136)], None, 0)
    # paper bail with rollers, card holder
    add_cyl(bm, (0.0, 0.142, -0.06), 0.0022, 0.27, "x", 1, segs=10)
    for x in (-0.05, 0.05):
        add_cyl(bm, (x, 0.142, -0.06), 0.0055, 0.012, "x", 2, segs=14)
    for s in (-1, 1):
        add_tube_path(bm, [(s * 0.135, 0.142, -0.06), (s * 0.15, 0.126, -0.066), (s * 0.155, 0.11, -0.075)], 0.0018, 1, segs=8)
    add_box(bm, (-0.02, 0.118, -0.0605), (0.02, 0.134, -0.0595), 1)
    # carriage return lever on the left
    add_tube_path(bm, [(-0.19, 0.118, -0.085), (-0.205, 0.132, -0.06), (-0.208, 0.15, -0.02), (-0.2, 0.155, 0.005)], 0.0028, 1)
    carriage = new_obj("Carriage", bm, ["tw_paint", "tw_chrome", "tw_rubber"])
    smooth(carriage, 40)

    # the page: wrapped round the platen front, rising up past the bail, leaning back
    bm = bmesh.new()
    cy, cz, r = 0.124, -0.082, 0.0201
    path = []
    # straight part above the platen (from the page top down to the platen top)
    top = Vector((0.0, cy + 0.042, cz - 0.006))
    tangent_pt = Vector((0.0, cy + 0.002, cz + r))
    for i in range(9):
        t = i / 8
        path.append(top.lerp(tangent_pt, t))
    # round the front of the platen and under it
    for i in range(1, 12):
        a = math.radians(i * 15)        # 0 = front (+z), positive = downwards
        path.append(Vector((0.0, cy - r * math.sin(a), cz + r * math.cos(a))))
    dist = [0.0]
    for a, b in zip(path[:-1], path[1:]):
        dist.append(dist[-1] + (b - a).length)
    hw = PAGE_W / 2
    rows = []
    for p in path:
        rows.append((bm.verts.new(G(-hw, p.y, p.z)), bm.verts.new(G(hw, p.y, p.z))))
    uv = bm.loops.layers.uv.new("UVMap")
    for i in range(len(rows) - 1):
        a, b = rows[i], rows[i + 1]
        f = bm.faces.new((a[0], b[0], b[1], a[1]))
        v0 = 1.0 - dist[i] / PAGE_H
        v1 = 1.0 - dist[i + 1] / PAGE_H
        for loop, (u, vv) in zip(f.loops, ((0, v0), (0, v1), (1, v1), (1, v0))):
            loop[uv].uv = (u, vv)
    paper = new_obj("Paper", bm, ["manuscript"])
    print("typed line at %.3f m from the page top; paper above the platen %.3f m" % (1.45 * 0.0254, dist[8]))
    bar.parent = None
    return [base, bar, carriage, paper]


# ---------------------------------------------------------------- whiskey glass

def rounded_cube(bm, centre, size, melt, mat, rot):
    v = add_box(bm, tuple(-s / 2 for s in size), tuple(s / 2 for s in size), mat, bevel=melt, segs=3)
    # melting: soften and slump a little
    for vert in v:
        vert.co += Vector((RNG.uniform(-1, 1), RNG.uniform(-1, 1), RNG.uniform(-1, 1))) * 0.0006
        if vert.co.z > 0:
            vert.co.z *= 0.88
    bmesh.ops.rotate(bm, verts=v, cent=(0, 0, 0), matrix=rot)
    bmesh.ops.translate(bm, vec=G(*centre), verts=v)
    return v


def build_glass():
    bm = bmesh.new()
    prof = [(0.0, 0.0), (0.0395, 0.0), (0.0418, 0.0025), (0.0425, 0.012), (0.0432, 0.0895), (0.0428, 0.0905),
            (0.0402, 0.0905), (0.0396, 0.088), (0.0388, 0.016), (0.034, 0.0135), (0.0, 0.0128)]
    lathe(bm, prof, segs=48, mat=0, cap_top=False, cap_bottom=False)
    glass = new_obj("Glass", bm, ["glass"])
    smooth(glass, 50)
    bm = bmesh.new()
    lathe(bm, [(0.0, 0.0132), (0.0335, 0.0137), (0.0384, 0.0165), (0.0386, 0.038), (0.0, 0.038)], segs=48, mat=0,
          cap_top=True, cap_bottom=False)
    liquid = new_obj("Whiskey", bm, ["whiskey"])
    smooth(liquid, 50)
    ices = []
    for i, (c, s, m) in enumerate((((-0.009, 0.034, 0.004), (0.026, 0.023, 0.025), 0.0065),
                                   ((0.013, 0.032, -0.008), (0.021, 0.019, 0.02), 0.0072))):
        bm = bmesh.new()
        rot = (Matrix.Rotation(RNG.uniform(-0.4, 0.4), 3, "X") @ Matrix.Rotation(RNG.uniform(0, 1.5), 3, "Z")
               @ Matrix.Rotation(RNG.uniform(-0.3, 0.3), 3, "Y"))
        rounded_cube(bm, (0, 0, 0), s, m, 0, rot)
        ice = new_obj("Ice%d" % i, bm, ["ice"])
        ice.location = G(*c)
        smooth(ice, 60)
        ices.append(ice)
    return [glass, liquid] + ices


# ---------------------------------------------------------------- manuscript stack

def build_stack():
    bm = bmesh.new()
    hw, hh = PAGE_W / 2, PAGE_H / 2
    # a stack of ~180 pages, edges a little uneven
    for k in range(6):
        y0 = k * 0.0034
        dx, dz, a = RNG.uniform(-0.002, 0.002), RNG.uniform(-0.002, 0.002), RNG.uniform(-0.015, 0.015)
        v = add_box(bm, (-hw, y0, -hh), (hw, y0 + 0.0034, hh), 0)
        bmesh.ops.rotate(bm, verts=v, cent=(0, 0, 0), matrix=Matrix.Rotation(a, 3, "Z"))
        bmesh.ops.translate(bm, vec=G(dx, 0, dz), verts=v)
    # two loose sheets on top, skewed
    for k, (dx, dz, a) in enumerate(((0.012, -0.006, 0.05), (-0.006, 0.01, -0.035))):
        y0 = 0.0204 + k * 0.0004
        v = add_box(bm, (-hw, y0, -hh), (hw, y0 + 0.0002, hh), 0)
        bmesh.ops.rotate(bm, verts=v, cent=(0, 0, 0), matrix=Matrix.Rotation(a, 3, "Z"))
        bmesh.ops.translate(bm, vec=G(dx, 0, dz), verts=v)
    ob = new_obj("Manuscript", bm, ["paper"])
    # planar UVs over the page (top view)
    me = ob.data
    uvl = me.uv_layers.new(name="UVMap")
    for poly in me.polygons:
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            uvl.data[li].uv = ((co.x + hw) / PAGE_W, (co.y + hh) / PAGE_H)
    return [ob]


def main():
    os.makedirs(OUT, exist_ok=True)
    reset()
    export(os.path.join(OUT, "typewriter.glb"), build_typewriter())
    reset()
    export(os.path.join(OUT, "whiskey_glass.glb"), build_glass())
    reset()
    export(os.path.join(OUT, "manuscript.glb"), build_stack())


if __name__ == "__main__":
    main()
