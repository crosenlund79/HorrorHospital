"""Writes the room's PBR material resources (assets/materials/*.tres).

Texture UVs from tools/blender/build_models.py are 1 unit == 1 metre, so
uv1_scale is 1 / (physical texture size in metres).
"""
import os

ROOT = os.path.join(os.path.dirname(__file__), "..", "assets", "materials")
TEX = "res://assets/graphics/template_%s.jpg"

# name: dict(albedo=tex|None, color=(r,g,b), normal=tex, orm=tex, scale=uv, rough=, metal=, nscale=, extra={})
M = {
    "wall_paint":     dict(albedo="wall_albedo", normal="wall_normal", orm="wall_orm", scale=1 / 3.0, nscale=0.6),
    "floor_vinyl":    dict(albedo="floor_albedo", normal="floor_normal", orm="floor_orm", scale=1 / 2.0, nscale=0.5,
                           extra={"roughness": 0.55}),
    "skirting_vinyl": dict(albedo="floor_albedo", normal="floor_normal", orm="floor_orm", scale=1 / 2.0, nscale=0.4,
                           color=(0.78, 0.8, 0.77)),
    "ceiling_tile":   dict(albedo="ceiling_albedo", normal="ceiling_normal", orm="ceiling_orm", scale=1 / 3.6, nscale=0.8,
                           color=(0.92, 0.92, 0.9)),
    "aluminium":      dict(albedo="aluminium_albedo", normal="aluminium_normal", orm="aluminium_orm", scale=1.5, nscale=0.3,
                           color=(0.86, 0.87, 0.88), extra={"roughness": 0.9, "metallic": 1.0}),
    "steel_brushed":  dict(albedo="steel_albedo", normal="steel_normal", orm="steel_orm", scale=2.0, nscale=0.5,
                           extra={"roughness": 0.9, "metallic": 1.0}),
    "sill_white":     dict(color=(0.80, 0.80, 0.77), normal="plastic_normal", orm="plastic_orm", scale=1.0, nscale=0.25,
                           extra={"roughness": 0.4}),
    "radiator_paint": dict(color=(0.83, 0.83, 0.80), normal="plastic_normal", orm="plastic_orm", scale=2.0, nscale=0.35,
                           extra={"roughness": 0.35}),
    "frame_paint":    dict(color=(0.74, 0.75, 0.73), normal="plastic_normal", orm="plastic_orm", scale=2.0, nscale=0.3,
                           extra={"roughness": 0.4}),
    "door_laminate":  dict(color=(0.62, 0.64, 0.63), normal="plastic_normal", orm="plastic_orm", scale=1.0, nscale=0.3,
                           extra={"roughness": 0.55}),
    "plastic_white":  dict(color=(0.82, 0.82, 0.80), normal="plastic_normal", orm="plastic_orm", scale=2.0, nscale=0.3),
    "plastic_grey":   dict(color=(0.32, 0.33, 0.34), normal="plastic_normal", orm="plastic_orm", scale=2.0, nscale=0.3),
    "luminaire_frame": dict(color=(0.85, 0.85, 0.84), normal="plastic_normal", orm="plastic_orm", scale=2.0, nscale=0.2,
                            extra={"roughness": 0.35}),
    "luminaire_diffuser": dict(color=(0.86, 0.87, 0.88), extra={"roughness": 0.25}),
    "bed_frame_paint": dict(color=(0.55, 0.57, 0.58), normal="plastic_normal", orm="plastic_orm", scale=2.0, nscale=0.4,
                            extra={"roughness": 0.45}),
    "bed_board":      dict(color=(0.77, 0.78, 0.76), normal="plastic_normal", orm="plastic_orm", scale=1.5, nscale=0.35,
                           extra={"roughness": 0.45}),
    "castor_rubber":  dict(color=(0.07, 0.07, 0.075), normal="plastic_normal", scale=3.0, nscale=0.5,
                           extra={"roughness": 0.8}),
    "mattress_vinyl": dict(albedo="vinyl_albedo", normal="vinyl_normal", orm="vinyl_orm", scale=1 / 0.6, nscale=0.6),
    "linen_white":    dict(albedo="linen_albedo", normal="linen_normal", orm="linen_orm", scale=1 / 0.27, nscale=0.8,
                           extra={"roughness": 0.95}),
    "blanket_wool":   dict(albedo="blanket_albedo", normal="linen_normal", orm="linen_orm", scale=1 / 0.2, nscale=1.0,
                           extra={"roughness": 1.0}),
    "curtain_fabric": dict(albedo="curtain_albedo", normal="linen_normal", orm="linen_orm", scale=1 / 0.27, nscale=0.6,
                           extra={"roughness": 0.95, "cull_mode": 2}),
    "cabinet_laminate": dict(color=(0.80, 0.79, 0.75), normal="plastic_normal", orm="plastic_orm", scale=1.0, nscale=0.2,
                             extra={"roughness": 0.5}),
    "cabinet_front":  dict(color=(0.60, 0.70, 0.74), normal="plastic_normal", orm="plastic_orm", scale=1.0, nscale=0.2,
                           extra={"roughness": 0.45}),
    "jug_plastic":    dict(color=(0.75, 0.80, 0.85), extra={"roughness": 0.3}),
    "nightlight_lens": dict(color=(1.0, 0.86, 0.66), extra={"emission_enabled": True, "emission": (1.0, 0.72, 0.45),
                                                           "emission_energy_multiplier": 6.0, "roughness": 0.3}),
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
        ext.append((TEX % key))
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

DECAY_SHADER = "res://src/environment/decay.gdshader"
COMMON = dict(noise_tex="decay_noise", peel_tex="peel_detail_mask", peel_normal="peel_normal",
              moss_albedo="moss_albedo", moss_mask="moss_mask", dirt_albedo="debris_albedo", dirt_normal="debris_normal")
PLASTER = dict(base_albedo="plaster_albedo", base_normal="plaster_normal", base_orm="plaster_orm")
# name: shader parameters (texture params name template_ textures)
D = {
    "wall_paint": dict(PLASTER, surface_kind=0, base_scale=0.5, base_tint=(1.0, 0.98, 0.93), paint_coverage=1.0,
                       paint_low=(0.47, 0.57, 0.47), paint_high=(0.80, 0.77, 0.64), dado_height=1.35,
                       peel_scale=1 / 1.8, peel_level=0.3, damp_amount=0.7, rising_damp_height=0.85,
                       leak_amount=0.4, moss_amount=0.45),
    "wall_bath": dict(PLASTER, surface_kind=0, base_scale=0.5, base_tint=(1.0, 0.98, 0.93), use_band=True,
                      band_albedo="wall_tiles_albedo", band_normal="wall_tiles_normal", band_orm="wall_tiles_orm",
                      band_scale=1 / 1.27, band_height=1.52, band_tint=(0.93, 0.92, 0.84), paint_coverage=1.0,
                      paint_low=(0.80, 0.78, 0.68), paint_high=(0.80, 0.78, 0.68), dado_height=-1.0,
                      peel_scale=1 / 1.8, peel_level=0.36, damp_amount=0.55, rising_damp_height=0.7,
                      leak_amount=0.45, moss_amount=0.3),
    "ceiling_plaster": dict(surface_kind=2, base_albedo="ceiling_plaster_albedo", base_normal="ceiling_plaster_normal",
                            base_orm="ceiling_plaster_orm", base_scale=0.5, base_tint=(0.9, 0.88, 0.82),
                            paint_coverage=1.0, paint_low=(0.80, 0.79, 0.72), paint_high=(0.80, 0.79, 0.72),
                            dado_height=-1.0, peel_scale=1 / 1.8, peel_level=0.33, leak_amount=0.55),
    "floor_terrazzo": dict(surface_kind=1, base_albedo="terrazzo_albedo", base_normal="terrazzo_normal",
                           base_orm="terrazzo_orm", base_scale=0.5, base_tint=(0.92, 0.9, 0.86), base_roughness=0.85,
                           damp_amount=0.7, dirt_amount=0.75, puddle_amount=0.6),
    "floor_ward": dict(surface_kind=1, base_albedo="ward_tiles_albedo", base_normal="ward_tiles_normal",
                       base_orm="ward_tiles_orm", base_scale=1 / 2.2, base_tint=(0.95, 0.95, 0.92),
                       damp_amount=0.7, dirt_amount=0.85, puddle_amount=0.6),
    "floor_mosaic": dict(surface_kind=1, base_albedo="mosaic_albedo", base_normal="mosaic_normal",
                         base_orm="mosaic_orm", base_scale=0.5, base_tint=(1.0, 0.98, 0.94),
                         damp_amount=0.8, dirt_amount=0.55, puddle_amount=0.9),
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
                           leak_amount=0.0, grime_floor=0.2, paint_roughness=0.5),
    "ceramic_aged": dict(surface_kind=0, base_tint=(0.86, 0.85, 0.80), base_roughness=0.14, damp_amount=0.0,
                         leak_amount=0.55, damp_tint=(0.72, 0.55, 0.32), grime_floor=0.55, grime_ceiling=0.0),
}


def write_decay(name, params):
    params = dict(COMMON, **params)
    ext = [("Shader", DECAY_SHADER)]
    lines = []
    for k, v in params.items():
        if isinstance(v, str):
            ext.append(("Texture2D", TEX % v))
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
