"""Writes the room's PBR material resources (assets/materials/*.tres).

Texture UVs from tools/blender/build_models.py are 1 unit == 1 metre, so
uv1_scale is 1 / (physical texture size in metres).
"""
import os

ROOT = os.path.join(os.path.dirname(__file__), "..", "assets", "materials")
TEX = "res://assets/graphics/template_%s.jpg"

# name: dict(albedo=tex|None, color=(r,g,b), normal=tex, orm=tex, scale=uv, rough=, metal=, nscale=, extra={})
M = {
}


def fmt(v):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, tuple):
        return "Color(%g, %g, %g, 1)" % v
    return repr(v)


def write(name, d):
    ext = []
    lines = []
    def tex(key):
        ext.append(key if key.startswith("res://") else TEX % key)
        return 'ExtResource("%d")' % len(ext)
    lines.append("shading_mode = 1")
    color = d.get("color", (1.0, 1.0, 1.0))
    lines.append("albedo_color = " + fmt(color))
    if d.get("albedo"):
        lines.append("albedo_texture = " + tex(d["albedo"]))
    if d.get("orm"):
        lines.append("orm_texture = " + tex(d["orm"]))
    if d.get("normal"):
        lines.append("normal_enabled = true")
        lines.append("normal_scale = %g" % d.get("nscale", 1.0))
        lines.append("normal_texture = " + tex(d["normal"]))
    extra = dict(d.get("extra", {}))
    if d.get("orm") == "plastic_orm":
        # Plastic010 roughness averages ~0.36: keep the map's own range (semi-gloss paint/moulding).
        extra["roughness"] = 1.0
    for k, v in extra.items():
        lines.append("%s = %s" % (k, fmt(v)))
    s = d.get("scale", 1.0)
    lines.append("uv1_scale = Vector3(%g, %g, %g)" % (s, s, s))
    lines.append("texture_filter = 5")
    cls = "ORMMaterial3D" if d.get("orm") else "StandardMaterial3D"
    if not d.get("orm"):
        lines = [l for l in lines]
        if "roughness" not in d.get("extra", {}):
            lines.append("roughness = 0.5")
    out = ['[gd_resource type="%s" load_steps=%d format=3]' % (cls, len(ext) + 1), ""]
    for i, p in enumerate(ext):
        out.append('[ext_resource type="Texture2D" path="%s" id="%d"]' % (p, i + 1))
    if ext:
        out.append("")
    out.append("[resource]")
    out.append('resource_name = "%s"' % name)
    out += lines
    with open(os.path.join(ROOT, name + ".tres"), "w") as f:
        f.write("\n".join(out) + "\n")


# ---------------------------------------------------------------- Operation 001 ward
M.update({
    "window_steel":   dict(albedo="rusty_paint_albedo", normal="rusty_paint_normal", orm="rusty_paint_orm", scale=1.5,
                           nscale=0.8, color=(0.93, 0.91, 0.83)),
    "frame_steel":    dict(albedo="rusty_paint_albedo", normal="rusty_paint_normal", orm="rusty_paint_orm", scale=1.2,
                           nscale=0.8, color=(0.72, 0.78, 0.70)),
    "iron_paint":     dict(albedo="rusty_paint_albedo", normal="rusty_paint_normal", orm="rusty_paint_orm", scale=1.8,
                           nscale=1.0, color=(0.88, 0.85, 0.76)),
    "chrome_tarnished": dict(albedo="steel_albedo", normal="steel_normal", orm="steel_orm", scale=3.0, nscale=0.4,
                             color=(0.62, 0.60, 0.55), extra={"roughness": 0.7, "metallic": 1.0}),
    "paper_old":      dict(color=(0.66, 0.64, 0.55), extra={"roughness": 0.92, "cull_mode": 2}),
    "mattress_ticking": dict(albedo="ticking_albedo", normal="linen_normal", orm="linen_orm", scale=1 / 0.4, nscale=0.9,
                             extra={"roughness": 1.0}),
    "wall_exterior":  dict(color=(0.30, 0.29, 0.27), extra={"roughness": 0.95}),
})

# ---------------------------------------------------------------- Operation 007 details and props
M.update({
    "enamel_green":   dict(color=(0.15, 0.24, 0.2), extra={"roughness": 0.32}),
    "enamel_white":   dict(color=(0.8, 0.79, 0.74), extra={"roughness": 0.28}),
    "curtain_cloth":  dict(albedo="linen_albedo", normal="linen_normal", scale=1 / 0.5, nscale=0.6,
                           color=(0.62, 0.68, 0.6), extra={"roughness": 0.95, "cull_mode": 2,
                                                           "backlight_enabled": True,
                                                           "backlight": (0.25, 0.27, 0.24)}),
    "wood_raw":       dict(color=(0.36, 0.29, 0.21), extra={"roughness": 0.92}),
    "leather_brown":  dict(color=(0.26, 0.16, 0.1), extra={"roughness": 0.62}),
    "extinguisher_red": dict(color=(0.42, 0.07, 0.05), extra={"roughness": 0.5}),
    "manila":         dict(color=(0.6, 0.5, 0.34), extra={"roughness": 0.9}),
    "record_paper":   dict(albedo="res://assets/graphics/template_record_albedo.png",
                           extra={"roughness": 0.9, "cull_mode": 2}),
    "sign_enamel":    dict(albedo="res://assets/graphics/template_signs_albedo.png", extra={"roughness": 0.3}),
})

DECAY_SHADER = "res://src/environment/decay.gdshader"
COMMON = dict(noise_tex="decay_noise", peel_tex="peel_detail_mask", peel_normal="peel_normal",
              moss_albedo="moss_albedo", moss_mask="moss_mask", dirt_albedo="debris_albedo", dirt_normal="debris_normal")
PLASTER = dict(base_albedo="plaster_albedo", base_normal="plaster_normal", base_orm="plaster_orm")
# Operation 007: localised deterioration and room paint schemes (tools/gen_decay_map.py)
LOCAL = dict(use_decay_map=True, decay_map="res://assets/graphics/template_decay_map.png")
ROOM_PAINT = dict(use_room_paint=True, paint_hi_map="res://assets/graphics/template_paint_hi_map.png",
                  paint_lo_map="res://assets/graphics/template_paint_lo_map.png")
# name: shader parameters (texture params name template_ textures)
D = {
    "wall_paint": dict(PLASTER, surface_kind=0, base_scale=0.5, base_tint=(1.0, 0.98, 0.93), paint_coverage=1.0,
                       paint_low=(0.47, 0.57, 0.47), paint_high=(0.80, 0.77, 0.64), dado_height=1.35,
                       peel_scale=1 / 1.8, peel_level=0.3, damp_amount=0.7, rising_damp_height=0.85,
                       leak_amount=0.4, moss_amount=0.45, **LOCAL, **ROOM_PAINT),
    "wall_bath": dict(PLASTER, surface_kind=0, base_scale=0.5, base_tint=(1.0, 0.98, 0.93), use_band=True,
                      band_albedo="wall_tiles_albedo", band_normal="wall_tiles_normal", band_orm="wall_tiles_orm",
                      band_scale=1 / 1.27, band_height=1.52, band_tint=(0.93, 0.92, 0.84), paint_coverage=1.0,
                      paint_low=(0.80, 0.78, 0.68), paint_high=(0.80, 0.78, 0.68), dado_height=-1.0,
                      peel_scale=1 / 1.8, peel_level=0.36, damp_amount=0.55, rising_damp_height=0.7,
                      leak_amount=0.45, moss_amount=0.3, **LOCAL, **ROOM_PAINT),
    "ceiling_plaster": dict(surface_kind=2, base_albedo="ceiling_plaster_albedo", base_normal="ceiling_plaster_normal",
                            base_orm="ceiling_plaster_orm", base_scale=0.5, base_tint=(0.74, 0.72, 0.67),
                            paint_coverage=1.0,
                            paint_low=(0.66, 0.65, 0.6), paint_high=(0.66, 0.65, 0.6),
                            dado_height=-1.0, peel_scale=1 / 1.8, peel_level=0.33, leak_amount=0.55, grime_ceiling=0.0,
                            **LOCAL),
    "floor_terrazzo": dict(surface_kind=1, base_albedo="terrazzo_albedo", base_normal="terrazzo_normal",
                           base_orm="terrazzo_orm", base_scale=0.5, base_tint=(0.92, 0.9, 0.86), base_roughness=0.85,
                           damp_amount=0.7, dirt_amount=0.75, puddle_amount=0.6, floor_min_roughness=0.5, **LOCAL),
    "floor_ward": dict(surface_kind=1, base_albedo="ward_tiles_albedo", base_normal="ward_tiles_normal",
                       base_orm="ward_tiles_orm", base_scale=1 / 2.2, base_tint=(0.95, 0.95, 0.92),
                       damp_amount=0.7, dirt_amount=0.85, puddle_amount=0.6, floor_min_roughness=0.55, **LOCAL),
    "floor_mosaic": dict(surface_kind=1, base_albedo="mosaic_albedo", base_normal="mosaic_normal",
                         base_orm="mosaic_orm", base_scale=0.5, base_tint=(1.0, 0.98, 0.94),
                         damp_amount=0.8, dirt_amount=0.55, puddle_amount=0.9, floor_min_roughness=0.42, **LOCAL),
    "door_paint": dict(PLASTER, surface_kind=0, base_scale=1.0, base_tint=(0.48, 0.40, 0.31), paint_coverage=1.0,
                       paint_low=(0.70, 0.71, 0.60), paint_high=(0.70, 0.71, 0.60), dado_height=-1.0,
                       peel_scale=1 / 1.2, peel_level=0.32, damp_amount=0.25, rising_damp_height=0.4,
                       leak_amount=0.1, grime_floor=0.5, paint_roughness=0.45),
    "sill_paint": dict(PLASTER, surface_kind=0, base_scale=1.0, base_tint=(0.48, 0.40, 0.31), paint_coverage=1.0,
                       paint_low=(0.82, 0.80, 0.72), paint_high=(0.82, 0.80, 0.72), dado_height=-1.0,
                       peel_scale=1 / 1.2, peel_level=0.55, damp_amount=0.0, leak_amount=0.35,
                       paint_roughness=0.45, moss_amount=0.0),
    "skirting_paint": dict(PLASTER, surface_kind=0, base_scale=1.0, base_tint=(0.40, 0.33, 0.25), paint_coverage=1.0,
                           paint_low=(0.17, 0.13, 0.10), paint_high=(0.17, 0.13, 0.10), dado_height=-1.0,
                           peel_scale=1 / 1.2, peel_level=0.4, damp_amount=0.4, rising_damp_height=0.3,
                           leak_amount=0.0, grime_floor=0.2, paint_roughness=0.5, **LOCAL),
    "ceramic_aged": dict(surface_kind=0, base_tint=(0.86, 0.85, 0.80), base_roughness=0.14, damp_amount=0.0,
                         leak_amount=0.55, damp_tint=(0.72, 0.55, 0.32), grime_floor=0.55, grime_ceiling=0.0),
}


def write_decay(name, params):
    params = dict(COMMON, **params)
    ext = [("Shader", DECAY_SHADER)]
    lines = []
    for k, v in params.items():
        if isinstance(v, str):
            ext.append(("Texture2D", v if v.startswith("res://") else TEX % v))
            lines.append("shader_parameter/%s = ExtResource(\"%d\")" % (k, len(ext)))
        elif isinstance(v, tuple):
            lines.append("shader_parameter/%s = Color(%g, %g, %g, 1)" % ((k,) + v))
        elif isinstance(v, bool):
            lines.append("shader_parameter/%s = %s" % (k, "true" if v else "false"))
        else:
            lines.append("shader_parameter/%s = %r" % (k, v))
    out = ['[gd_resource type="ShaderMaterial" load_steps=%d format=3]' % (len(ext) + 1), ""]
    for i, (t, p) in enumerate(ext):
        out.append('[ext_resource type="%s" path="%s" id="%d"]' % (t, p, i + 1))
    out += ["", "[resource]", 'resource_name = "%s"' % name, 'shader = ExtResource("1")'] + lines
    with open(os.path.join(ROOT, name + ".tres"), "w") as f:
        f.write("\n".join(out) + "\n")


os.makedirs(ROOT, exist_ok=True)
for n, d in M.items():
    write(n, d)
for n, d in D.items():
    write_decay(n, d)
print("wrote", len(M) + len(D), "materials")
