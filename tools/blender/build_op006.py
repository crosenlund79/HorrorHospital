"""Builds the Operation 006 props with Blender (bpy 5.x).

Run:  <python-with-bpy> tools/blender/build_op006.py <output_dir>

Writes (Godot space, metres; origin at the bottom centre unless noted):
  radio.glb           1950s wooden tabletop valve radio, front +Z (nurses' station prop)
  television.glb      1950s wooden tabletop television with a bulging screen and a bent
                      indoor aerial, front +Z (nurses' station prop)
  antique_camera.glb  an early-1900s folding hand camera, opened: leather body, drop bed,
                      bellows, brass shutter and lens, a direct-vision finder on top.
                      Origin = centre of the body; the lens looks along -Z.
  projector_8mm.glb   a 1950s 8 mm cine projector, lens along -Z; "ReelFront"/"ReelRear"
                      keep their hub as origin and spin about their local X axis.

Material slot names map to res://assets/materials/<name>.tres (tools/patch_imports.py).
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy  # noqa: E402
import bmesh  # noqa: E402
from mathutils import Vector  # noqa: E402

from build_models import G, add_box, add_cyl, add_tube_path, finish, new_obj, reset  # noqa: E402
from build_props import export, lathe  # noqa: E402

OUT = sys.argv[-1] if len(sys.argv) > 1 and not sys.argv[-1].endswith(".py") else "."
RNG = random.Random(1906)


def frame(bm, x0, x1, y0, y1, z0, z1, w, mat):
    """A rectangular bezel (four bars) round x0..x1, y0..y1."""
    add_box(bm, (x0 - w, y0 - w, z0), (x1 + w, y0, z1), mat)
    add_box(bm, (x0 - w, y1, z0), (x1 + w, y1 + w, z1), mat)
    add_box(bm, (x0 - w, y0, z0), (x0, y1, z1), mat)
    add_box(bm, (x1, y0, z0), (x1 + w, y1, z1), mat)


# ---------------------------------------------------------------- radio

def build_radio():
    # 0 wood, 1 cloth, 2 brass, 3 bakelite, 4 dial paper, 5 glass, 6 black
    bm = bmesh.new()
    add_box(bm, (-0.18, 0.012, -0.085), (0.18, 0.17, 0.085), 0, bevel=0.012, segs=3)
    add_cyl(bm, (0, 0.17, 0), 0.0845, 0.355, axis="x", mat=0, segs=28)
    add_cyl(bm, (-0.1785, 0.17, 0), 0.08, 0.004, axis="x", mat=0, segs=28)
    add_cyl(bm, (0.1785, 0.17, 0), 0.08, 0.004, axis="x", mat=0, segs=28)
    # grille: cloth behind five wooden fret bars
    add_box(bm, (-0.155, 0.04, 0.082), (0.03, 0.205, 0.0865), 1)
    for i in range(5):
        x = -0.14 + i * 0.039
        add_box(bm, (x - 0.0045, 0.04, 0.084), (x + 0.0045, 0.205, 0.094), 0, bevel=0.002)
    add_box(bm, (-0.16, 0.035, 0.084), (0.035, 0.042, 0.095), 0)
    add_box(bm, (-0.16, 0.203, 0.084), (0.035, 0.21, 0.095), 0)
    # dial: yellowed scale under glass in a brass bezel
    add_box(bm, (0.052, 0.1, 0.084), (0.155, 0.19, 0.087), 4)
    add_box(bm, (0.052, 0.1, 0.0885), (0.155, 0.19, 0.0895), 5)
    frame(bm, 0.052, 0.155, 0.1, 0.19, 0.084, 0.092, 0.006, 2)
    add_box(bm, (0.1, 0.11, 0.0875), (0.102, 0.178, 0.088), 6)          # the needle
    for x in (0.072, 0.135):
        add_cyl(bm, (x, 0.055, 0.096), 0.016, 0.022, axis="z", mat=3, segs=20)
        add_cyl(bm, (x, 0.055, 0.108), 0.011, 0.004, axis="z", mat=2, segs=16)
    for x in (-0.15, 0.15):
        for z in (-0.06, 0.06):
            add_box(bm, (x - 0.015, 0.0, z - 0.012), (x + 0.015, 0.013, z + 0.012), 3)
    add_box(bm, (-0.165, 0.03, -0.0875), (0.165, 0.2, -0.084), 6)
    ob = new_obj("Radio", bm, ["wood_varnish", "flex_cloth", "brass", "bakelite", "paper_old", "crt_glass", "void_black"])
    return [finish(ob, 1.0, 30)]


# ---------------------------------------------------------------- television

def build_television():
    # 0 wood, 1 bakelite, 2 glass, 3 cloth, 4 brass, 5 chrome, 6 black
    bm = bmesh.new()
    add_box(bm, (-0.27, 0.0, -0.22), (0.27, 0.48, 0.24), 0, bevel=0.022, segs=3)
    add_box(bm, (-0.17, 0.07, -0.42), (0.17, 0.4, -0.215), 0, bevel=0.03, segs=3)     # tube housing
    add_box(bm, (-0.215, 0.155, 0.235), (0.135, 0.445, 0.246), 1, bevel=0.01, segs=3)  # mask
    # the screen: a bulging, dusty glass face
    nx, ny = 18, 14
    x0, x1, y0, y1 = -0.19, 0.11, 0.175, 0.425
    verts = []
    for j in range(ny + 1):
        row = []
        for i in range(nx + 1):
            u = i / nx * 2 - 1
            v = j / ny * 2 - 1
            # rounded-rectangle corners pulled in
            cx = x0 + (x1 - x0) * (i / nx)
            cy = y0 + (y1 - y0) * (j / ny)
            k = (1 - u * u) * (1 - v * v)
            row.append(bm.verts.new(G(cx, cy, 0.246 + 0.016 * k)))
        verts.append(row)
    for j in range(ny):
        for i in range(nx):
            f = bm.faces.new((verts[j][i], verts[j][i + 1], verts[j + 1][i + 1], verts[j + 1][i]))
            f.material_index = 2
    frame(bm, x0, x1, y0, y1, 0.244, 0.252, 0.008, 4)
    # control column on the right: channel and volume knobs, a little plate
    for y in (0.36, 0.27):
        add_cyl(bm, (0.195, y, 0.252), 0.022, 0.026, axis="z", mat=1, segs=22)
        add_cyl(bm, (0.195, y, 0.266), 0.014, 0.004, axis="z", mat=4, segs=16)
    add_box(bm, (0.165, 0.18, 0.24), (0.225, 0.21, 0.244), 4)
    # speaker grille below the screen
    add_box(bm, (-0.215, 0.035, 0.238), (0.135, 0.13, 0.242), 3)
    for i in range(7):
        x = -0.2 + i * 0.053
        add_box(bm, (x - 0.004, 0.035, 0.24), (x + 0.004, 0.13, 0.247), 0)
    # bent indoor aerial ("rabbit ears")
    add_cyl(bm, (0.04, 0.495, -0.06), 0.04, 0.03, axis="y", mat=1, segs=20)
    add_tube_path(bm, [(0.025, 0.505, -0.06), (-0.14, 0.73, -0.1), (-0.21, 0.83, -0.13)], 0.0035, mat=5, segs=8)
    add_tube_path(bm, [(0.055, 0.505, -0.06), (0.17, 0.66, -0.09), (0.32, 0.7, -0.1)], 0.0035, mat=5, segs=8)
    add_box(bm, (-0.255, 0.02, -0.225), (0.255, 0.45, -0.218), 6)
    ob = new_obj("Television", bm, ["wood_varnish", "bakelite", "crt_glass", "flex_cloth", "brass", "chrome_tarnished", "void_black"])
    return [finish(ob, 1.0, 30)]


# ---------------------------------------------------------------- folding camera

def build_camera():
    # 0 leather, 1 chrome, 2 brass, 3 glass, 4 black
    bm = bmesh.new()
    add_box(bm, (-0.085, -0.052, 0.0), (0.085, 0.052, 0.044), 0, bevel=0.006, segs=2)
    add_box(bm, (-0.083, -0.05, 0.043), (0.083, 0.05, 0.047), 1, bevel=0.003)        # back
    # drop bed under the bellows, with its struts
    add_box(bm, (-0.05, -0.058, -0.112), (0.05, -0.052, 0.0), 1, bevel=0.002)
    add_tube_path(bm, [(-0.045, -0.052, -0.004), (-0.04, -0.03, -0.09)], 0.0018, mat=1, segs=6)
    add_tube_path(bm, [(0.045, -0.052, -0.004), (0.04, -0.03, -0.09)], 0.0018, mat=1, segs=6)
    # bellows: alternating pleats tapering to the lens board
    n = 9
    for i in range(n):
        t = i / (n - 1)
        z = -0.004 - t * 0.088
        h = 0.044 - t * 0.012 + (0.003 if i % 2 == 0 else -0.002)
        w = 0.044 - t * 0.012 + (0.003 if i % 2 == 0 else -0.002)
        add_box(bm, (-w, -h, z - 0.0055), (w, h, z + 0.0055), 0)
    add_box(bm, (-0.034, -0.036, -0.1), (0.034, 0.036, -0.092), 1, bevel=0.002)
    add_cyl(bm, (0, 0, -0.106), 0.026, 0.014, axis="z", mat=2, segs=28)
    add_cyl(bm, (0, 0, -0.116), 0.017, 0.008, axis="z", mat=1, segs=24)
    add_cyl(bm, (0, 0, -0.1205), 0.0115, 0.002, axis="z", mat=3, segs=20)
    add_box(bm, (0.022, 0.012, -0.11), (0.03, 0.016, -0.102), 1)                 # shutter lever
    # direct-vision finder on top and the winding key on the side
    add_box(bm, (0.035, 0.052, 0.006), (0.07, 0.07, 0.04), 4, bevel=0.002)
    add_cyl(bm, (0.0525, 0.061, 0.004), 0.0075, 0.006, axis="z", mat=3, segs=16)
    add_cyl(bm, (0.0525, 0.061, 0.041), 0.005, 0.003, axis="z", mat=3, segs=16)
    add_cyl(bm, (0.092, 0.015, 0.022), 0.011, 0.01, axis="x", mat=1, segs=18)
    add_tube_path(bm, [(-0.05, 0.052, 0.022), (-0.04, 0.068, 0.022), (0.0, 0.07, 0.022), (0.02, 0.052, 0.022)], 0.003, mat=0, segs=8)
    ob = new_obj("Camera", bm, ["leather_black", "chrome_tarnished", "brass", "crt_glass", "void_black"])
    return [finish(ob, 1.0, 30)]


# ---------------------------------------------------------------- 8 mm projector

def _reel(name, hub, radius):
    """A spoked film reel round its hub (object origin), in the YZ plane."""
    bm = bmesh.new()
    for x in (-0.0055, 0.0055):
        lathe_ring(bm, radius, x)
    add_cyl(bm, (0, 0, 0), 0.014, 0.016, axis="x", mat=0, segs=16)
    add_cyl(bm, (0, 0, 0), radius * 0.62, 0.009, axis="x", mat=1, segs=32)        # wound film
    for k in range(3):
        a = k * 2 * math.pi / 3
        p = (0, math.sin(a) * radius * 0.6, math.cos(a) * radius * 0.6)
        add_tube_path(bm, [(-0.006, 0, 0), (-0.006, p[1], p[2])], 0.004, mat=0, segs=6)
        add_tube_path(bm, [(0.006, 0, 0), (0.006, p[1], p[2])], 0.004, mat=0, segs=6)
    ob = new_obj(name, bm, ["chrome_tarnished", "void_black"])
    finish(ob, 1.0, 30)
    ob.location = G(*hub)
    return ob


def lathe_ring(bm, radius, x, t=0.0015, segs=40):
    """A flat annulus (reel flange) in the YZ plane at [param x], [param t] thick."""
    rings = []
    for (r, dx) in ((radius, -t), (radius, t), (radius * 0.9, t), (radius * 0.9, -t)):
        rings.append([bm.verts.new(G(x + dx, math.sin(2 * math.pi * i / segs) * r, math.cos(2 * math.pi * i / segs) * r))
                      for i in range(segs)])
    for k in range(4):
        a, b = rings[k], rings[(k + 1) % 4]
        for i in range(segs):
            j = (i + 1) % segs
            bm.faces.new((a[i], a[j], b[j], b[i]))


def build_projector():
    # 0 paint, 1 chrome, 2 glass, 3 black, 4 bakelite
    bm = bmesh.new()
    add_box(bm, (-0.075, 0.0, -0.165), (0.075, 0.03, 0.165), 0, bevel=0.008)
    add_box(bm, (-0.062, 0.03, -0.135), (0.062, 0.205, 0.125), 0, bevel=0.012, segs=3)
    add_box(bm, (-0.048, 0.205, -0.03), (0.048, 0.265, 0.1), 0, bevel=0.014, segs=3)      # lamp house
    for i in range(6):
        z = -0.015 + i * 0.019
        add_box(bm, (-0.05, 0.215, z - 0.004), (0.05, 0.255, z + 0.004), 3)              # vents
    add_cyl(bm, (0, 0.125, -0.175), 0.027, 0.08, axis="z", mat=1, segs=28)                # lens barrel
    add_cyl(bm, (0, 0.125, -0.21), 0.031, 0.012, axis="z", mat=1, segs=28)
    add_cyl(bm, (0, 0.125, -0.2165), 0.02, 0.002, axis="z", mat=2, segs=24)
    add_cyl(bm, (0.0, 0.125, -0.14), 0.034, 0.012, axis="z", mat=4, segs=28)             # focus ring
    # reel arms
    add_tube_path(bm, [(0.0, 0.2, -0.09), (0.0, 0.3, -0.14), (0.0, 0.345, -0.15)], 0.007, mat=1, segs=8)
    add_tube_path(bm, [(0.0, 0.2, 0.08), (0.0, 0.32, 0.13), (0.0, 0.36, 0.14)], 0.007, mat=1, segs=8)
    # film path from the reels into the gate
    add_tube_path(bm, [(-0.07, 0.3, -0.19), (-0.066, 0.17, -0.12), (-0.064, 0.13, -0.1)], 0.0025, mat=3, segs=6)
    add_tube_path(bm, [(-0.064, 0.1, -0.06), (-0.068, 0.2, 0.08), (-0.072, 0.32, 0.2)], 0.0025, mat=3, segs=6)
    # switches and the motor knob on the operator's side
    for z in (0.02, 0.06):
        add_box(bm, (0.062, 0.06, z - 0.008), (0.072, 0.075, z + 0.008), 4)
    add_cyl(bm, (0.07, 0.15, 0.04), 0.018, 0.014, axis="x", mat=4, segs=20)
    add_box(bm, (-0.004, 0.03, 0.125), (0.004, 0.05, 0.2), 3)                             # power cord
    ob = new_obj("Projector", bm, ["projector_paint", "chrome_tarnished", "crt_glass", "void_black", "bakelite"])
    finish(ob, 1.0, 30)
    front = _reel("ReelFront", (-0.07, 0.36, -0.15), 0.09)
    rear = _reel("ReelRear", (-0.07, 0.37, 0.14), 0.09)
    return [ob, front, rear]


def main():
    reset()
    export(OUT + "/radio.glb", build_radio())
    reset()
    export(OUT + "/television.glb", build_television())
    reset()
    export(OUT + "/antique_camera.glb", build_camera())
    reset()
    export(OUT + "/projector_8mm.glb", build_projector())


if __name__ == "__main__":
    main()
