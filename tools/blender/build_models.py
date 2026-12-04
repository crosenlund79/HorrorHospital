"""Builds the hospital-room meshes for Operation 000 with Blender (bpy 5.x).

Run:  <python-with-bpy> tools/blender/build_models.py <output_dir>

All coordinates below are written in Godot space (X right, Y up, Z toward the
viewer, metres). Helper G() converts to Blender space (Z up) so the glTF
exporter's +Y-up conversion lands every object exactly where it is authored.

Each exported object is named "<acoustic>__<Name>" where <acoustic> selects
the Steam Audio material in Godot (see src/environment/room.gd). Materials are
only named slots; the PBR materials are assigned in Godot.
"""
import math
import sys

import bpy  # noqa: I001  (bpy must be imported before bmesh)
import bmesh
from mathutils import Matrix, Vector

OUT = sys.argv[-1] if len(sys.argv) > 1 and not sys.argv[-1].endswith(".py") else "."

# ---------------------------------------------------------------- utilities


def G(x, y, z):
    """Godot (x, y, z) -> Blender (x, -z, y)."""
    return Vector((x, -z, y))


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name):
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name)
    return m


def new_obj(name, bm, mat_names):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for n in mat_names:
        me.materials.append(material(n))
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def add_box(bm, gmin, gmax, mat=0, bevel=0.0, segs=2):
    """Axis-aligned box from Godot-space min/max corners."""
    before = set(bm.verts)
    a = G(*gmin)
    b = G(*gmax)
    lo = Vector((min(a.x, b.x), min(a.y, b.y), min(a.z, b.z)))
    hi = Vector((max(a.x, b.x), max(a.y, b.y), max(a.z, b.z)))
    res = bmesh.ops.create_cube(bm, size=1.0)
    verts = res["verts"]
    size = hi - lo
    centre = (hi + lo) * 0.5
    bmesh.ops.scale(bm, vec=size, verts=verts)
    bmesh.ops.translate(bm, vec=centre, verts=verts)
    faces = list({f for v in verts for f in v.link_faces})
    for f in faces:
        f.material_index = mat
    if bevel > 0:
        edges = list({e for v in verts for e in v.link_edges})
        bmesh.ops.bevel(bm, geom=verts + edges, offset=min(bevel, min(size) * 0.45),
                        segments=segs, affect="EDGES", profile=0.5)
        verts = [v for v in bm.verts if v not in before]
        for f in {f for v in verts for f in v.link_faces}:
            f.material_index = mat
    return verts


def add_cyl(bm, gcentre, radius, length, axis="y", mat=0, segs=24, cap=True):
    res = bmesh.ops.create_cone(bm, cap_ends=cap, cap_tris=False, segments=segs,
                                radius1=radius, radius2=radius, depth=length)
    verts = res["verts"]
    # create_cone is along Blender Z (= Godot Y).
    if axis == "x":
        bmesh.ops.rotate(bm, verts=verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, "Y"))
    elif axis == "z":  # Godot Z == Blender -Y
        bmesh.ops.rotate(bm, verts=verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, "X"))
    bmesh.ops.translate(bm, vec=G(*gcentre), verts=verts)
    for f in {f for v in verts for f in v.link_faces}:
        f.material_index = mat
    return verts


def add_tube_path(bm, gpoints, radius, mat=0, segs=16):
    """Round tube through Godot-space points (cylinders + sphere joints)."""
    for i in range(len(gpoints) - 1):
        p0 = G(*gpoints[i])
        p1 = G(*gpoints[i + 1])
        d = p1 - p0
        L = d.length
        res = bmesh.ops.create_cone(bm, cap_ends=False, cap_tris=False, segments=segs,
                                    radius1=radius, radius2=radius, depth=L)
        verts = res["verts"]
        rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix()
        bmesh.ops.rotate(bm, verts=verts, cent=(0, 0, 0), matrix=rot)
        bmesh.ops.translate(bm, vec=(p0 + p1) * 0.5, verts=verts)
        for f in {f for v in verts for f in v.link_faces}:
            f.material_index = mat
    for gp in gpoints:
        res = bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=max(6, segs // 2), radius=radius)
        bmesh.ops.translate(bm, vec=G(*gp), verts=res["verts"])
        for f in {f for v in res["verts"] for f in v.link_faces}:
            f.material_index = mat


def box_uv(ob, scale=1.0):
    """World-scale box projection: 1 UV unit == 1 metre (times scale)."""
    me = ob.data
    bm = bmesh.new()
    bm.from_mesh(me)
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        for l in f.loops:
            co = l.vert.co
            if ax == 0:
                u, v = (co.y if n.x > 0 else -co.y), co.z
            elif ax == 1:
                u, v = (-co.x if n.y > 0 else co.x), co.z
            else:
                u, v = co.x, (co.y if n.z > 0 else -co.y)
            l[uv].uv = (u * scale, v * scale)
    bm.to_mesh(me)
    bm.free()


def smooth(ob, angle=35.0):
    me = ob.data
    for p in me.polygons:
        p.use_smooth = True
    try:
        me.set_sharp_from_angle(angle=math.radians(angle))
    except AttributeError:
        pass


def finish(ob, uv_scale=1.0, angle=35.0):
    box_uv(ob, uv_scale)
    smooth(ob, angle)
    return ob


def subdivide_displace(ob, levels=2, strength=0.004, size=0.12, seed=0):
    sub = ob.modifiers.new("sub", "SUBSURF")
    sub.levels = levels
    sub.render_levels = levels
    tex = bpy.data.textures.new(ob.name + "_noise", "CLOUDS")
    tex.noise_scale = size
    tex.noise_depth = 2
    disp = ob.modifiers.new("disp", "DISPLACE")
    disp.texture = tex
    disp.strength = strength
    disp.mid_level = 0.5
    disp.texture_coords = "OBJECT"
    return ob


def export(path, objects):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
                              export_apply=True, export_yup=True, export_materials="EXPORT", export_image_format="NONE",
                              export_texcoords=True, export_normals=True, export_tangents=True)
    print("exported", path)


# ---------------------------------------------------------------- room shell
# Interior: x[-1.9,1.9]  z[-2.5,2.5]  floor y=0  ceiling y=2.7
X0, X1, Z0, Z1, H = -1.9, 1.9, -2.5, 2.5, 2.7
WIN_X0, WIN_X1, WIN_Y0, WIN_Y1 = -0.75, 1.05, 0.88, 2.22  # window opening
EXT_T = 0.30   # exterior wall thickness
INT_T = 0.15   # partitions
DOOR_X0, DOOR_X1, DOOR_H = 0.55, 1.6, 2.1
GLASS_Z = Z0 - 0.12  # glass plane (inside the reveal)


def build_room():
    objs = []
    # Floor slab (vinyl) incl. coved skirting
    bm = bmesh.new()
    add_box(bm, (X0 - 0.2, -0.25, Z0 - 0.35), (X1 + 0.2, 0.0, Z1 + 0.2))
    objs.append(finish(new_obj("floor__Floor", bm, ["floor_vinyl"]), 1.0))

    bm = bmesh.new()
    sk = 0.012
    hk = 0.10
    add_box(bm, (X0, 0, Z0), (X0 + sk, hk, Z1), bevel=0.004)
    add_box(bm, (X1 - sk, 0, Z0), (X1, hk, Z1), bevel=0.004)
    add_box(bm, (X0, 0, Z0), (X1, hk, Z0 + sk), bevel=0.004)
    add_box(bm, (X0, 0, Z1 - sk), (DOOR_X0 - 0.06, hk, Z1), bevel=0.004)
    add_box(bm, (DOOR_X1 + 0.06, 0, Z1 - sk), (X1, hk, Z1), bevel=0.004)
    objs.append(finish(new_obj("floor__Skirting", bm, ["skirting_vinyl"]), 1.0))

    # Ceiling slab (acoustic tile soffit)
    bm = bmesh.new()
    add_box(bm, (X0 - 0.2, H, Z0 - 0.35), (X1 + 0.2, H + 0.12, Z1 + 0.2))
    objs.append(finish(new_obj("ceiling__Ceiling", bm, ["ceiling_tile"]), 1.0))

    # Exterior (window) wall, built around the opening
    bm = bmesh.new()
    za, zb = Z0 - EXT_T, Z0
    add_box(bm, (X0 - INT_T, -0.25, za), (WIN_X0, H + 0.12, zb))
    add_box(bm, (WIN_X1, -0.25, za), (X1 + INT_T, H + 0.12, zb))
    add_box(bm, (WIN_X0, -0.25, za), (WIN_X1, WIN_Y0, zb))
    add_box(bm, (WIN_X0, WIN_Y1, za), (WIN_X1, H + 0.12, zb))
    objs.append(finish(new_obj("concrete__ExteriorWall", bm, ["wall_paint"]), 1.0))

    # Partitions
    bm = bmesh.new()
    add_box(bm, (X0 - INT_T, -0.25, Z0), (X0, H + 0.12, Z1 + INT_T))
    add_box(bm, (X1, -0.25, Z0), (X1 + INT_T, H + 0.12, Z1 + INT_T))
    add_box(bm, (X0, -0.25, Z1), (DOOR_X0, H + 0.12, Z1 + INT_T))
    add_box(bm, (DOOR_X1, -0.25, Z1), (X1, H + 0.12, Z1 + INT_T))
    add_box(bm, (DOOR_X0, DOOR_H, Z1), (DOOR_X1, H + 0.12, Z1 + INT_T))
    objs.append(finish(new_obj("drywall__Partitions", bm, ["wall_paint"]), 1.0))

    # Window: aluminium frame + mullion + transom vent frame
    bm = bmesh.new()
    fw, fd = 0.065, 0.075
    zf0, zf1 = GLASS_Z - fd * 0.5, GLASS_Z + fd * 0.5
    add_box(bm, (WIN_X0, WIN_Y0, zf0), (WIN_X1, WIN_Y0 + fw, zf1), bevel=0.004)
    add_box(bm, (WIN_X0, WIN_Y1 - fw, zf0), (WIN_X1, WIN_Y1, zf1), bevel=0.004)
    add_box(bm, (WIN_X0, WIN_Y0, zf0), (WIN_X0 + fw, WIN_Y1, zf1), bevel=0.004)
    add_box(bm, (WIN_X1 - fw, WIN_Y0, zf0), (WIN_X1, WIN_Y1, zf1), bevel=0.004)
    mx = (WIN_X0 + WIN_X1) * 0.5
    add_box(bm, (mx - 0.04, WIN_Y0, zf0 - 0.005), (mx + 0.04, WIN_Y1, zf1 + 0.005), bevel=0.005)
    # inner glazing beads (thin profile on the room side)
    for (x0, x1) in ((WIN_X0 + fw, mx - 0.04), (mx + 0.04, WIN_X1 - fw)):
        add_box(bm, (x0, WIN_Y0 + fw, zf1), (x1, WIN_Y0 + fw + 0.018, zf1 + 0.012), bevel=0.003)
        add_box(bm, (x0, WIN_Y1 - fw - 0.018, zf1), (x1, WIN_Y1 - fw, zf1 + 0.012), bevel=0.003)
        add_box(bm, (x0, WIN_Y0 + fw, zf1), (x0 + 0.018, WIN_Y1 - fw, zf1 + 0.012), bevel=0.003)
        add_box(bm, (x1 - 0.018, WIN_Y0 + fw, zf1), (x1, WIN_Y1 - fw, zf1 + 0.012), bevel=0.003)
    # lever handle on the right sash
    add_box(bm, (mx + 0.06, 1.48, zf1 + 0.012), (mx + 0.09, 1.60, zf1 + 0.03), bevel=0.006)
    add_box(bm, (mx + 0.065, 1.52, zf1 + 0.03), (mx + 0.085, 1.54, zf1 + 0.06), bevel=0.004)
    add_box(bm, (mx + 0.065, 1.40, zf1 + 0.05), (mx + 0.085, 1.54, zf1 + 0.068), bevel=0.006)
    objs.append(finish(new_obj("metal__WindowFrame", bm, ["aluminium"]), 1.0))

    # Glass panes (one object per pane: Godot rain shader + Steam glass)
    for i, (x0, x1) in enumerate(((WIN_X0 + fw, mx - 0.04), (mx + 0.04, WIN_X1 - fw))):
        bm = bmesh.new()
        add_box(bm, (x0, WIN_Y0 + fw, GLASS_Z - 0.003), (x1, WIN_Y1 - fw, GLASS_Z + 0.003))
        ob = new_obj("glass__Pane%d" % i, bm, ["glass_rain"])
        # planar UV over the pane, 0..1 across the visible area
        me = ob.data
        bm = bmesh.new()
        bm.from_mesh(me)
        uv = bm.loops.layers.uv.verify()
        for f in bm.faces:
            for l in f.loops:
                g = Vector((l.vert.co.x, l.vert.co.z, -l.vert.co.y))
                l[uv].uv = ((g.x - x0) / (x1 - x0), (g.y - (WIN_Y0 + fw)) / ((WIN_Y1 - fw) - (WIN_Y0 + fw)))
        bm.to_mesh(me)
        bm.free()
        objs.append(ob)

    # Reveal lining + interior window sill
    bm = bmesh.new()
    add_box(bm, (WIN_X0 - 0.03, WIN_Y0 - 0.03, Z0 - 0.06), (WIN_X1 + 0.03, WIN_Y0, Z0 + 0.22), bevel=0.012, segs=3)
    objs.append(finish(new_obj("plastic__WindowSill", bm, ["sill_white"]), 1.0))

    # Radiator under the window: twin panel with vertical channels
    bm = bmesh.new()
    rx0, rx1, ry0, ry1 = WIN_X0 + 0.15, WIN_X1 - 0.15, 0.15, 0.70
    rz = Z0 + 0.05
    for k in range(2):
        z0 = rz + k * 0.055
        add_box(bm, (rx0, ry0, z0), (rx1, ry1, z0 + 0.022), bevel=0.006)
    n = int((rx1 - rx0) / 0.05)
    for i in range(n):
        x = rx0 + 0.025 + i * 0.05
        add_box(bm, (x - 0.012, ry0 + 0.02, rz + 0.054 + 0.022), (x + 0.012, ry1 - 0.02, rz + 0.054 + 0.03), bevel=0.006)
    add_box(bm, (rx0 + 0.02, ry1, rz + 0.01), (rx1 - 0.02, ry1 + 0.012, rz + 0.07), bevel=0.003)  # top grille
    for x in (rx0 + 0.12, rx1 - 0.12):
        add_box(bm, (x - 0.02, 0.0, rz + 0.02), (x + 0.02, ry0, rz + 0.06), bevel=0.004)   # floor stands
    add_cyl(bm, (rx1 + 0.02, ry0 + 0.04, rz + 0.07), 0.011, 0.06, axis="x", segs=16)        # valve
    add_cyl(bm, (rx1 + 0.06, ry0 + 0.07, rz + 0.07), 0.016, 0.06, axis="y", segs=16)        # TRV head
    objs.append(finish(new_obj("metal__Radiator", bm, ["radiator_paint"]), 1.0))

    # Door: leaf (slightly ajar = closed), frame, kick plate, lever, light gap under it
    bm = bmesh.new()
    dz0 = Z1 + 0.02
    add_box(bm, (DOOR_X0 + 0.01, 0.012, dz0), (DOOR_X1 - 0.01, DOOR_H - 0.004, dz0 + 0.045), bevel=0.004)
    objs.append(finish(new_obj("wood__DoorLeaf", bm, ["door_laminate"]), 1.0))
    bm = bmesh.new()
    fw2 = 0.05
    add_box(bm, (DOOR_X0 - fw2, 0, Z1 - 0.012), (DOOR_X0, DOOR_H + fw2, Z1 + INT_T + 0.012), bevel=0.004)
    add_box(bm, (DOOR_X1, 0, Z1 - 0.012), (DOOR_X1 + fw2, DOOR_H + fw2, Z1 + INT_T + 0.012), bevel=0.004)
    add_box(bm, (DOOR_X0, DOOR_H, Z1 - 0.012), (DOOR_X1, DOOR_H + fw2, Z1 + INT_T + 0.012), bevel=0.004)
    # stops
    add_box(bm, (DOOR_X0, 0, dz0 - 0.002), (DOOR_X0 + 0.012, DOOR_H, dz0 + 0.0)),
    objs.append(finish(new_obj("metal__DoorFrame", bm, ["frame_paint"]), 1.0))
    bm = bmesh.new()
    add_box(bm, (DOOR_X0 + 0.04, 0.03, dz0 - 0.0015), (DOOR_X1 - 0.04, 0.28, dz0), bevel=0.0007, segs=1)
    hx = DOOR_X0 + 0.09
    add_box(bm, (hx - 0.025, 0.95, dz0 - 0.01), (hx + 0.025, 1.13, dz0), bevel=0.004)         # rose plate
    add_cyl(bm, (hx, 1.06, dz0 - 0.03), 0.011, 0.05, axis="z", segs=16)
    add_tube_path(bm, [(hx, 1.06, dz0 - 0.055), (hx + 0.13, 1.06, dz0 - 0.055)], 0.011)
    objs.append(finish(new_obj("metal__DoorHardware", bm, ["steel_brushed"]), 1.0))

    # Bed-head service panel (horizontal trunking) above the bed on the west wall
    bm = bmesh.new()
    bz0, bz1 = -1.55, 0.05
    add_box(bm, (X0, 1.38, bz0), (X0 + 0.075, 1.62, bz1), bevel=0.01, segs=3)
    objs.append(finish(new_obj("metal__BedheadUnit", bm, ["aluminium"]), 1.0))
    bm = bmesh.new()
    for i, zc in enumerate((-1.35, -1.18, 0.0 - 0.2, -0.03)):
        add_box(bm, (X0 + 0.075, 1.45, zc - 0.05), (X0 + 0.085, 1.55, zc + 0.05), bevel=0.003)   # outlet plates
        add_cyl(bm, (X0 + 0.095, 1.50, zc), 0.016, 0.02, axis="x", segs=20)
    add_box(bm, (X0 + 0.075, 1.40, -0.75), (X0 + 0.083, 1.56, -0.62), bevel=0.003)              # switch plate
    objs.append(finish(new_obj("plastic__BedheadDetails", bm, ["plastic_white"]), 1.0))
    bm = bmesh.new()
    add_box(bm, (X0 + 0.02, 1.372, -1.05), (X0 + 0.065, 1.382, -0.45))                          # night light lens
    objs.append(finish(new_obj("plastic__NightLightLens", bm, ["nightlight_lens"]), 1.0))

    # Recessed 600x600 ceiling luminaire (switched off)
    bm = bmesh.new()
    lx, lz = 0.0, 0.6
    add_box(bm, (lx - 0.3, H - 0.012, lz - 0.3), (lx + 0.3, H, lz + 0.3), bevel=0.003)
    objs.append(finish(new_obj("metal__CeilingLuminaire", bm, ["luminaire_frame"]), 1.0))
    bm = bmesh.new()
    add_box(bm, (lx - 0.27, H - 0.016, lz - 0.27), (lx + 0.27, H - 0.011, lz + 0.27))
    objs.append(finish(new_obj("plastic__LuminaireDiffuser", bm, ["luminaire_diffuser"]), 1.0))

    # Light switch + socket by the door
    bm = bmesh.new()
    add_box(bm, (DOOR_X0 - 0.22, 1.02, Z1 - 0.012), (DOOR_X0 - 0.14, 1.10, Z1), bevel=0.004)
    add_box(bm, (DOOR_X0 - 0.205, 1.035, Z1 - 0.016), (DOOR_X0 - 0.155, 1.085, Z1 - 0.012), bevel=0.003)
    add_box(bm, (X1 - 0.012, 0.25, -0.4), (X1, 0.33, -0.25), bevel=0.004)
    objs.append(finish(new_obj("plastic__SwitchPlates", bm, ["plastic_white"]), 1.0))

    # Privacy curtain: ceiling track and pleated curtain gathered at the window end
    bm = bmesh.new()
    tr = 0.018
    track = [(X0 + 0.02, H - 0.03, 0.55), (0.25, H - 0.03, 0.55), (0.55, H - 0.03, 0.25),
             (0.55, H - 0.03, -1.75), (0.40, H - 0.03, -2.05), (-0.1, H - 0.03, -2.05)]
    add_tube_path(bm, track, tr, segs=12)
    objs.append(finish(new_obj("metal__CurtainTrack", bm, ["aluminium"]), 1.0))
    objs.append(build_curtain())
    return objs


def build_curtain():
    """Gathered privacy curtain, pushed back to the head-end corner of its track."""
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.verify()
    z = 0.55                            # track segment along the head-end corner
    x_start, x_end = X0 + 0.06, X0 + 0.80  # bunched 0.74 m stack against the west wall
    top, bottom = H - 0.06, 0.42
    nu, nv = 90, 24
    pleats = 11
    grid = []
    for j in range(nv + 1):
        t = j / nv
        y = top - (top - bottom) * t
        row = []
        for i in range(nu + 1):
            s = i / nu
            x = x_start + (x_end - x_start) * s
            amp = 0.07 + 0.03 * t                       # pleats open up toward the hem
            dx = amp * math.sin(s * pleats * 2 * math.pi) + 0.01 * math.sin(s * 37.0 + t * 5.0)
            sway = 0.025 * t * t * math.sin(s * 3.1)
            row.append(bm.verts.new(G(x, y, z + dx + sway)))
        grid.append(row)
    for j in range(nv):
        for i in range(nu):
            f = bm.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
            for l, (u, v) in zip(f.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))):
                l[uvl].uv = (u / nu * 2.6, -v / nv * (top - bottom))
    # give the cloth a thickness so it renders/blocks from both sides
    ob = new_obj("fabric__PrivacyCurtain", bm, ["curtain_fabric"])
    sol = ob.modifiers.new("thick", "SOLIDIFY")
    sol.thickness = 0.004
    smooth(ob, 80)
    # hooks/gliders on the track
    return ob


# ---------------------------------------------------------------- hospital bed
def build_bed():
    """Electric hospital bed, head end at -X (against the west wall), back rest raised."""
    objs = []
    L, W = 2.18, 1.0
    hx0 = X0 + 0.06           # head board position
    fx1 = hx0 + L
    zc = -0.75                # bed centre line (z)
    zl, zr = zc - W / 2, zc + W / 2
    deck_y = 0.52

    # chassis (painted steel)
    bm = bmesh.new()
    for z in (zl + 0.10, zr - 0.10):
        add_box(bm, (hx0 + 0.08, deck_y - 0.10, z - 0.025), (fx1 - 0.08, deck_y - 0.05, z + 0.025), bevel=0.006)
    for x in (hx0 + 0.15, fx1 - 0.15, hx0 + L * 0.42):
        add_box(bm, (x - 0.025, deck_y - 0.10, zl + 0.10), (x + 0.025, deck_y - 0.05, zr - 0.10), bevel=0.006)
    # base frame + lifting columns
    for z in (zl + 0.16, zr - 0.16):
        add_box(bm, (hx0 + 0.12, 0.14, z - 0.03), (fx1 - 0.12, 0.20, z + 0.03), bevel=0.008)
    for x in (hx0 + 0.45, fx1 - 0.45):
        add_box(bm, (x - 0.07, 0.20, zc - 0.10), (x + 0.07, deck_y - 0.10, zc + 0.10), bevel=0.012, segs=3)
        add_box(bm, (x - 0.06, 0.14, zl + 0.16), (x + 0.06, 0.20, zr - 0.16), bevel=0.008)
    ob = finish(new_obj("metal__BedChassis", bm, ["bed_frame_paint"]), 1.0)
    objs.append(ob)

    # castors
    bm = bmesh.new()
    for x in (hx0 + 0.16, fx1 - 0.16):
        for z in (zl + 0.16, zr - 0.16):
            add_cyl(bm, (x, 0.135, z), 0.022, 0.03, segs=16)                       # swivel
            add_box(bm, (x - 0.05, 0.075, z - 0.03), (x + 0.03, 0.13, z + 0.03), bevel=0.008)
            add_cyl(bm, (x - 0.01, 0.062, z), 0.062, 0.04, axis="z", segs=28)        # wheel
    objs.append(finish(new_obj("rubber__BedCastors", bm, ["castor_rubber"]), 1.0))

    # deck platform sections: back rest raised 35 degrees
    ang = math.radians(35)
    back_len = 0.72
    pivot_x = hx0 + 0.10 + back_len
    bm = bmesh.new()
    add_box(bm, (pivot_x, deck_y - 0.05, zl + 0.06), (fx1 - 0.10, deck_y - 0.03, zr - 0.06), bevel=0.006)
    v = add_box(bm, (pivot_x - back_len, deck_y - 0.05, zl + 0.06), (pivot_x, deck_y - 0.03, zr - 0.06), bevel=0.006)
    rot = Matrix.Rotation(ang, 3, "Y")    # Blender Y axis == Godot -Z; raises the head end
    bmesh.ops.rotate(bm, verts=v, cent=G(pivot_x, deck_y - 0.04, 0), matrix=rot)
    objs.append(finish(new_obj("metal__BedDeck", bm, ["steel_brushed"]), 1.0))

    # mattress (vinyl cover) in two parts following the deck
    mt = 0.15
    bm = bmesh.new()
    add_box(bm, (pivot_x + 0.01, deck_y - 0.03, zl + 0.07), (fx1 - 0.11, deck_y - 0.03 + mt, zr - 0.07), bevel=0.05, segs=4)
    v = add_box(bm, (pivot_x - back_len + 0.02, deck_y - 0.03, zl + 0.07), (pivot_x - 0.01, deck_y - 0.03 + mt, zr - 0.07), bevel=0.05, segs=4)
    bmesh.ops.rotate(bm, verts=v, cent=G(pivot_x, deck_y - 0.03, 0), matrix=rot)
    ob = new_obj("fabric__Mattress", bm, ["mattress_vinyl"])
    finish(ob, 1.0, 50)
    objs.append(ob)

    # fitted sheet draped over the flat part + folded blanket + pillow
    bm = bmesh.new()
    add_box(bm, (pivot_x - 0.005, deck_y - 0.03 + mt - 0.02, zl + 0.055), (fx1 - 0.095, deck_y - 0.03 + mt + 0.012, zr - 0.055), bevel=0.04, segs=4)
    v = add_box(bm, (pivot_x - back_len + 0.005, deck_y - 0.03 + mt - 0.02, zl + 0.055), (pivot_x + 0.01, deck_y - 0.03 + mt + 0.012, zr - 0.055), bevel=0.04, segs=4)
    bmesh.ops.rotate(bm, verts=v, cent=G(pivot_x, deck_y - 0.03, 0), matrix=rot)
    ob = new_obj("fabric__Sheet", bm, ["linen_white"])
    finish(ob, 1.0, 60)
    subdivide_displace(ob, 2, 0.006, 0.09)
    objs.append(ob)

    bm = bmesh.new()
    top = deck_y - 0.03 + mt + 0.012
    add_box(bm, (fx1 - 0.62, top, zl + 0.04), (fx1 - 0.14, top + 0.07, zr - 0.04), bevel=0.03, segs=3)
    ob = new_obj("fabric__Blanket", bm, ["blanket_wool"])
    finish(ob, 1.0, 60)
    subdivide_displace(ob, 2, 0.012, 0.12, 1)
    objs.append(ob)

    # pillow resting on the raised back rest
    bm = bmesh.new()
    v = add_box(bm, (-0.24, -0.06, -0.33), (0.24, 0.06, 0.33), bevel=0.055, segs=4)
    m = Matrix.Rotation(ang, 3, "Y")
    bmesh.ops.rotate(bm, verts=v, cent=(0, 0, 0), matrix=m)
    px = pivot_x - 0.40
    py = deck_y - 0.03 + mt + 0.04 + math.sin(ang) * 0.40
    bmesh.ops.translate(bm, vec=G(px + 0.02, py, zc), verts=v)
    ob = new_obj("fabric__Pillow", bm, ["linen_white"])
    finish(ob, 1.0, 70)
    subdivide_displace(ob, 2, 0.014, 0.10, 2)
    objs.append(ob)

    # head / foot boards (moulded plastic panels with grab cut-outs)
    bm = bmesh.new()
    for (x0, x1, h) in ((hx0, hx0 + 0.04, 0.98), (fx1 - 0.04, fx1, 0.88)):
        add_box(bm, (x0, deck_y - 0.12, zl - 0.005), (x1, h, zl + 0.12), bevel=0.018, segs=3)
        add_box(bm, (x0, deck_y - 0.12, zr - 0.12), (x1, h, zr + 0.005), bevel=0.018, segs=3)
        add_box(bm, (x0, h - 0.10, zl + 0.12), (x1, h, zr - 0.12), bevel=0.018, segs=3)
        add_box(bm, (x0 + 0.006, deck_y + 0.02, zl + 0.12), (x1 - 0.006, h - 0.22, zr - 0.12), bevel=0.01, segs=2)
    objs.append(finish(new_obj("plastic__BedBoards", bm, ["bed_board"]), 1.0, 40))

    # split side rails along the back rest (both sides)
    bm = bmesh.new()
    for z in (zl - 0.012, zr + 0.012):
        x0, x1 = hx0 + 0.18, hx0 + 0.95
        for y in (deck_y + 0.22, deck_y + 0.36):
            add_tube_path(bm, [(x0, y, z), (x1, y, z)], 0.014)
        for x in (x0, x0 + 0.38, x1):
            add_tube_path(bm, [(x, deck_y - 0.02, z), (x, deck_y + 0.36, z)], 0.012)
    objs.append(finish(new_obj("metal__BedRails", bm, ["steel_brushed"]), 1.0, 60))

    # handset cable + control on the rail
    bm = bmesh.new()
    add_box(bm, (hx0 + 0.55, deck_y + 0.15, zr + 0.030), (hx0 + 0.63, deck_y + 0.32, zr + 0.055), bevel=0.012, segs=3)
    add_tube_path(bm, [(hx0 + 0.59, deck_y + 0.15, zr + 0.04), (hx0 + 0.60, deck_y - 0.02, zr + 0.05),
                       (hx0 + 0.45, deck_y - 0.12, zr - 0.05)], 0.004, segs=8)
    objs.append(finish(new_obj("plastic__BedHandset", bm, ["plastic_grey"]), 1.0))
    return objs


# ---------------------------------------------------------------- bedside cabinet
def build_cabinet():
    objs = []
    w, d, h = 0.48, 0.44, 0.78
    cx, cz = X0 + 0.32, -1.72
    x0, x1, z0, z1 = cx - w / 2, cx + w / 2, cz - d / 2, cz + d / 2
    bm = bmesh.new()
    add_box(bm, (x0, 0.09, z0), (x1, h - 0.03, z1), bevel=0.01, segs=3)                     # carcass
    add_box(bm, (x0 - 0.01, h - 0.035, z0 - 0.01), (x1 + 0.01, h, z1 + 0.01), bevel=0.012, segs=3)  # top
    add_box(bm, (x0 - 0.008, h, z0 - 0.008), (x0 + 0.01, h + 0.03, z1 + 0.008), bevel=0.006)        # raised lip
    add_box(bm, (x0 - 0.008, h, z0 - 0.008), (x1 + 0.008, h + 0.03, z0 + 0.01), bevel=0.006)
    add_box(bm, (x0 - 0.008, h, z1 - 0.01), (x1 + 0.008, h + 0.03, z1 + 0.008), bevel=0.006)
    objs.append(finish(new_obj("wood__CabinetBody", bm, ["cabinet_laminate"]), 1.0))

    # front faces the bed (+X): drawer + door with recessed grips
    fx = x1
    bm = bmesh.new()
    add_box(bm, (fx, h - 0.19, z0 + 0.012), (fx + 0.018, h - 0.045, z1 - 0.012), bevel=0.006)  # drawer
    add_box(bm, (fx, 0.105, z0 + 0.012), (fx + 0.018, h - 0.20, z1 - 0.012), bevel=0.006)      # door
    objs.append(finish(new_obj("wood__CabinetFronts", bm, ["cabinet_front"]), 1.0))
    bm = bmesh.new()
    add_tube_path(bm, [(fx + 0.018, h - 0.115, z0 + 0.12), (fx + 0.045, h - 0.115, z0 + 0.12),
                       (fx + 0.045, h - 0.115, z1 - 0.12), (fx + 0.018, h - 0.115, z1 - 0.12)], 0.0065, segs=12)
    add_tube_path(bm, [(fx + 0.018, h - 0.26, z1 - 0.06), (fx + 0.045, h - 0.26, z1 - 0.06),
                       (fx + 0.045, h - 0.40, z1 - 0.06), (fx + 0.018, h - 0.40, z1 - 0.06)], 0.0065, segs=12)
    objs.append(finish(new_obj("metal__CabinetHandles", bm, ["steel_brushed"]), 1.0, 60))
    bm = bmesh.new()
    add_box(bm, (x0 + 0.01, 0.075, z0 + 0.01), (x1 - 0.01, 0.095, z1 - 0.01), bevel=0.004)
    for x in (x0 + 0.05, x1 - 0.05):
        for z in (z0 + 0.05, z1 - 0.05):
            add_cyl(bm, (x, 0.04, z), 0.035, 0.03, axis="z", segs=20)
            add_box(bm, (x - 0.02, 0.05, z - 0.02), (x + 0.02, 0.075, z + 0.02), bevel=0.004)
    objs.append(finish(new_obj("rubber__CabinetCastors", bm, ["castor_rubber"]), 1.0))

    # a plastic water jug and cup on top
    bm = bmesh.new()
    top = h
    add_cyl(bm, (cx - 0.08, top + 0.11, cz + 0.06), 0.055, 0.22, segs=32)
    add_cyl(bm, (cx + 0.09, top + 0.05, cz - 0.08), 0.035, 0.10, segs=28)
    ob = new_obj("plastic__JugCup", bm, ["jug_plastic"])
    finish(ob, 1.0, 60)
    objs.append(ob)
    return objs


def main():
    reset()
    room = build_room()
    export(OUT + "/room_shell.glb", room)
    reset()
    export(OUT + "/hospital_bed.glb", build_bed())
    reset()
    export(OUT + "/bedside_cabinet.glb", build_cabinet())


if __name__ == "__main__":
    main()
