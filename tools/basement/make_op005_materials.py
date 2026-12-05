"""Writes the Operation 005 material resources (assets/materials/*.tres) for the elevator,
the basement and its pipes. Mesh UVs from the Blender builders are 1 unit == 1 metre."""
import os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "materials")
G = "res://assets/graphics/template_%s_%s.jpg"


def orm_mat(name, tex, scale, color=(1, 1, 1), extra=""):
    s = '''[gd_resource type="ORMMaterial3D" load_steps=4 format=3]

[ext_resource type="Texture2D" path="%s" id="1"]
[ext_resource type="Texture2D" path="%s" id="2"]
[ext_resource type="Texture2D" path="%s" id="3"]

[resource]
resource_name = "%s"
albedo_color = Color(%g, %g, %g, 1)
albedo_texture = ExtResource("1")
orm_texture = ExtResource("2")
normal_enabled = true
normal_texture = ExtResource("3")
uv1_scale = Vector3(%g, %g, %g)
texture_filter = 5
%s''' % (G % (tex, "albedo"), G % (tex, "orm"), G % (tex, "normal"), name, color[0], color[1], color[2], scale, scale, scale, extra)
    open(os.path.join(ROOT, name + ".tres"), "w").write(s)


def damp_mat(name, tex, scale, tint, wet, puddles, grime):
    s = '''[gd_resource type="ShaderMaterial" load_steps=6 format=3]

[ext_resource type="Shader" path="res://src/basement/damp_concrete.gdshader" id="1"]
[ext_resource type="Texture2D" path="%s" id="2"]
[ext_resource type="Texture2D" path="%s" id="3"]
[ext_resource type="Texture2D" path="%s" id="4"]
[ext_resource type="Texture2D" path="res://assets/graphics/template_decay_noise.jpg" id="5"]

[resource]
resource_name = "%s"
render_priority = 0
shader = ExtResource("1")
shader_parameter/albedo_tex = ExtResource("2")
shader_parameter/orm_tex = ExtResource("3")
shader_parameter/normal_tex = ExtResource("4")
shader_parameter/noise_tex = ExtResource("5")
shader_parameter/tint = Color(%g, %g, %g, 1)
shader_parameter/uv_scale = %g
shader_parameter/wetness = %g
shader_parameter/puddles = %g
shader_parameter/grime = %g
''' % (G % (tex, "albedo"), G % (tex, "orm"), G % (tex, "normal"), name, tint[0], tint[1], tint[2], scale, wet, puddles, grime)
    open(os.path.join(ROOT, name + ".tres"), "w").write(s)


damp_mat("bsm_wall", "bsm_wall", 0.4, (0.82, 0.8, 0.74), 0.8, 0.0, 0.6)
damp_mat("bsm_wall_paint", "bsm_wall", 0.4, (0.55, 0.62, 0.56), 0.7, 0.0, 0.7)
damp_mat("bsm_floor", "bsm_floor", 0.33, (0.78, 0.76, 0.72), 0.9, 0.75, 0.8)
damp_mat("bsm_ceiling", "bsm_ceiling", 0.33, (0.7, 0.69, 0.66), 0.5, 0.0, 0.3)
orm_mat("elev_wall", "elev_wall", 0.8, (0.92, 0.95, 0.9))
orm_mat("elev_floor", "elev_floor", 1.2, (0.75, 0.74, 0.72))
# doors and trim: the car's own green-grey steel, darker (the rusty_painted_metal set read as wood)
orm_mat("elev_door", "elev_wall", 0.9, (0.5, 0.5, 0.45))
orm_mat("bsm_pipe", "bsm_pipe", 1.5, (0.85, 0.8, 0.74))


def tex_mat(name, png, rough, metal=0.0, extra=""):
    s = '''[gd_resource type="StandardMaterial3D" load_steps=2 format=3]

[ext_resource type="Texture2D" path="res://assets/graphics/template_%s.png" id="1"]

[resource]
resource_name = "%s"
albedo_texture = ExtResource("1")
metallic = %g
roughness = %g
texture_filter = 5
%s''' % (png, name, metal, rough, extra)
    open(os.path.join(ROOT, name + ".tres"), "w").write(s)


tex_mat("elev_dial", "elev_dial", 0.35)                 # enamel
tex_mat("elev_panel", "elev_panel", 0.42, 0.85)        # engraved brass
tex_mat("bsm_sign", "bsm_sign", 0.9)
# the unlit black behind the mid-shaft opening: no light ever shows a surface there
open(os.path.join(ROOT, "void_black.tres"), "w").write('''[gd_resource type="StandardMaterial3D" format=3]

[resource]
resource_name = "void_black"
shading_mode = 0
cull_mode = 2
albedo_color = Color(0, 0, 0, 1)
''')
print("materials written")
