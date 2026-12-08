#!/usr/bin/env python3
"""Operation 012: the children's ward's materials (assets/materials/cw_*.tres).

    python3 tools/make_op012_materials.py

The wing's walls, floors and ceiling reuse the decay shader of the Operation 001 ward with
their own paint and wear, without the ward's world-space decay map (it covers the old
ward only). The rest are plain StandardMaterial3Ds: toy paints chipped by the decay
noise, plush, rubber, enamel, clear and wired glass, an oxygen tent's yellowed plastic.
"""
import os
import re

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
MAT = os.path.join(ROOT, "assets", "materials")


def derive(src, name, params, drop=("use_decay_map", "decay_map", "use_room_paint", "paint_hi_map", "paint_lo_map")):
    t = open(os.path.join(MAT, src + ".tres")).read()
    t = re.sub(r'resource_name = ".*?"', 'resource_name = "%s"' % name, t)
    for d in drop:
        t = re.sub(r"^shader_parameter/%s = .*\n" % d, "", t, flags=re.M)
    for k, v in params.items():
        line = "shader_parameter/%s = %s" % (k, v)
        if re.search(r"^shader_parameter/%s = " % k, t, flags=re.M):
            t = re.sub(r"^shader_parameter/%s = .*$" % k, line, t, flags=re.M)
        else:
            t = t.rstrip("\n") + "\n" + line + "\n"
    open(os.path.join(MAT, name + ".tres"), "w").write(t)


def std(name, body, textures=()):
    ext = "".join('[ext_resource type="Texture2D" path="res://assets/graphics/%s" id="%d"]\n' % (p, i + 1)
                  for i, p in enumerate(textures))
    head = '[gd_resource type="StandardMaterial3D" load_steps=%d format=3]\n\n' % (len(textures) + 1)
    open(os.path.join(MAT, name + ".tres"), "w").write(
        head + ext + ("\n" if ext else "") + '[resource]\nresource_name = "%s"\n' % name + body.strip() + "\n")


def C(r, g, b, a=1.0):
    return "Color(%g, %g, %g, %g)" % (r, g, b, a)


def main():
    # walls: cream above a duck-egg green dado, the paper frieze sits on the line
    derive("wall_paint", "cw_wall_paint", {
        "paint_low": C(0.5, 0.62, 0.58), "paint_high": C(0.84, 0.8, 0.66), "dado_height": "1.38",
        "dado_color": C(0.3, 0.36, 0.32), "peel_level": "0.34", "damp_amount": "0.6", "rising_damp_height": "0.7",
        "leak_amount": "0.38", "moss_amount": "0.12"})
    derive("wall_bath", "cw_wall_bath", {
        "band_tint": C(0.82, 0.9, 0.9), "band_height": "1.3", "paint_low": C(0.82, 0.82, 0.72),
        "paint_high": C(0.82, 0.82, 0.72), "damp_amount": "0.65", "moss_amount": "0.3", "leak_amount": "0.5"})
    derive("floor_ward", "cw_floor", {"base_tint": C(0.86, 0.84, 0.8), "dirt_amount": "0.8", "puddle_amount": "0.35",
                                      "damp_amount": "0.6"})
    derive("floor_terrazzo", "cw_floor_corr", {"dirt_amount": "0.75", "puddle_amount": "0.4"})
    derive("floor_mosaic", "cw_floor_mosaic", {"dirt_amount": "0.8", "puddle_amount": "0.7"})
    derive("ceiling_plaster", "cw_ceiling", {"leak_amount": "0.6", "peel_level": "0.36"})
    # the playroom's floor: worn parquet (the cabin's boards through the decay shader)
    derive("floor_ward", "cw_floor_wood", {"base_tint": C(0.62, 0.5, 0.4), "dirt_amount": "0.6", "puddle_amount": "0.15",
                                           "base_scale": "0.7", "floor_min_roughness": "0.45"})
    t = open(os.path.join(MAT, "cw_floor_wood.tres")).read()
    for kind in ("albedo", "normal", "orm"):
        t = t.replace("template_ward_tiles_%s.jpg" % kind, "template_cabin_floor_%s.jpg" % kind)
    open(os.path.join(MAT, "cw_floor_wood.tres"), "w").write(t)

    # a greyscale grain (one channel of the decay noise: its channels are independent, so
    # as an albedo it would tint surfaces in rainbow speckles)
    tex = "template_cw_grain.png"
    from PIL import Image
    src = Image.open(os.path.join(MAT, "..", "graphics", "template_decay_noise.jpg")).split()[0]
    src = src.point(lambda v: int(150 + (v - 128) * 0.6))
    src.resize((512, 512), Image.LANCZOS).save(os.path.join(MAT, "..", "graphics", tex))
    for name, col in (("cw_toy_red", (0.5, 0.11, 0.08)), ("cw_toy_blue", (0.13, 0.2, 0.38)),
                      ("cw_toy_yellow", (0.62, 0.46, 0.12)), ("cw_toy_green", (0.18, 0.32, 0.18)),
                      ("cw_toy_cream", (0.62, 0.58, 0.48)), ("cw_toy_white", (0.66, 0.64, 0.6)),
                      ("cw_cot_paint", (0.5, 0.58, 0.62)), ("cw_pram", (0.07, 0.09, 0.13))):
        std(name, "albedo_color = %s\nalbedo_texture = ExtResource(\"1\")\nroughness = 0.55\n"
                  "uv1_scale = Vector3(3, 3, 3)\nuv1_triplanar = true\ntexture_filter = 5" % C(*col), [tex])
    std("cw_ribbon", "albedo_color = %s\nroughness = 0.8" % C(0.42, 0.1, 0.1))
    std("cw_teddy", "albedo_color = %s\nalbedo_texture = ExtResource(\"1\")\nnormal_enabled = true\nnormal_scale = 1.2\n"
                    "normal_texture = ExtResource(\"2\")\nroughness = 1.0\nuv1_scale = Vector3(6, 6, 6)\nuv1_triplanar = true\n"
                    "backlight_enabled = true\nbacklight = Color(0.12, 0.08, 0.05, 1)\ntexture_filter = 5" % C(0.5, 0.36, 0.24),
        ["template_blanket_weave_albedo.jpg", "template_blanket_weave_normal.jpg"])
    std("cw_teddy_pale", "albedo_color = %s\nalbedo_texture = ExtResource(\"1\")\nroughness = 1.0\nuv1_scale = Vector3(8, 8, 8)\n"
                         "uv1_triplanar = true\ntexture_filter = 5" % C(0.72, 0.62, 0.48), ["template_blanket_weave_albedo.jpg"])
    std("cw_blanket", "albedo_color = %s\nalbedo_texture = ExtResource(\"1\")\nnormal_enabled = true\nnormal_scale = 0.8\n"
                      "normal_texture = ExtResource(\"2\")\nroughness = 1.0\nuv1_scale = Vector3(3, 3, 3)\nuv1_triplanar = true\n"
                      "texture_filter = 5" % C(0.62, 0.5, 0.5),
        ["template_blanket_weave_albedo.jpg", "template_blanket_weave_normal.jpg"])
    std("cw_linen", "albedo_color = %s\nalbedo_texture = ExtResource(\"1\")\nroughness = 0.95\nuv1_scale = Vector3(3, 3, 3)\n"
                    "uv1_triplanar = true\ntexture_filter = 5" % C(0.7, 0.68, 0.62), ["template_linen_albedo.jpg"])
    std("cw_rubber", "albedo_color = %s\nroughness = 0.62\nalbedo_texture = ExtResource(\"1\")\nuv1_scale = Vector3(4, 4, 4)\n"
                     "uv1_triplanar = true" % C(0.5, 0.1, 0.08), [tex])
    std("cw_child_skin", "albedo_color = %s\nroughness = 0.62\nsubsurf_scatter_enabled = true\nsubsurf_scatter_strength = 0.25\n"
                         "albedo_texture = ExtResource(\"1\")\nuv1_scale = Vector3(6, 6, 6)\nuv1_triplanar = true" % C(0.56, 0.54, 0.52),
        [tex])
    std("cw_nail", "albedo_color = %s\nroughness = 0.5" % C(0.28, 0.24, 0.22))
    std("cw_eye", "albedo_color = %s\nroughness = 0.04\nmetallic_specular = 1.0\nclearcoat_enabled = true\n"
                  "clearcoat = 1.0\nclearcoat_roughness = 0.02" % C(0.03, 0.028, 0.026))
    std("cw_nightdress", "albedo_color = %s\nalbedo_texture = ExtResource(\"1\")\nroughness = 0.95\nuv1_scale = Vector3(3, 3, 3)\n"
                         "uv1_triplanar = true\ntexture_filter = 5" % C(0.42, 0.4, 0.36), ["template_linen_albedo.jpg"])
    std("cw_glass_clear", "transparency = 1\nalbedo_color = %s\nroughness = 0.22\nmetallic_specular = 0.35\n"
                          "cull_mode = 2" % C(0.5, 0.55, 0.53, 0.2), [])
    std("cw_tent", "transparency = 1\nalbedo_color = %s\nroughness = 0.3\ncull_mode = 2\nalbedo_texture = ExtResource(\"1\")\n"
                   "uv1_scale = Vector3(2, 2, 2)\nuv1_triplanar = true" % C(0.78, 0.74, 0.56, 0.3), [tex])
    std("cw_drawings", "albedo_texture = ExtResource(\"1\")\nroughness = 0.92\ncull_mode = 2\ntexture_filter = 5",
        ["template_cw_drawings.png"])
    std("cw_frieze", "albedo_texture = ExtResource(\"1\")\nroughness = 0.85\ntexture_filter = 5", ["template_cw_frieze.png"])
    std("cw_signs", "albedo_texture = ExtResource(\"1\")\nroughness = 0.3\ntexture_filter = 5", ["template_cw_signs.png"])
    std("cw_blocks", "albedo_texture = ExtResource(\"1\")\nroughness = 0.6\ntexture_filter = 5", ["template_cw_blocks.png"])
    std("cw_chalk", "albedo_texture = ExtResource(\"1\")\nroughness = 0.95\ntexture_filter = 5", ["template_cw_chalk.png"])
    print("wrote the children's ward materials")


if __name__ == "__main__":
    main()
