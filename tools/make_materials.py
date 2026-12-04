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


os.makedirs(ROOT, exist_ok=True)
for n, d in M.items():
    write(n, d)
print("wrote", len(M), "materials")
