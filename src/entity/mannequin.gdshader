shader_type spatial;
// Aged painted-fibreglass skin of the vintage mannequin: satin paint, yellowed and
// grimy, crazed, chipped at edges to the grey-brown core; painted face on the head.
// All patterns use the mesh UVs (fixed to the surface), so nothing swims as it moves.

render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 skin_color : source_color = vec3(0.80, 0.72, 0.64);
uniform vec3 core_color : source_color = vec3(0.50, 0.46, 0.40);
uniform sampler2D chip_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D chip_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float uv_to_m = 1.0;      // metres per UV unit (body 1.0, face projection 0.2)
uniform float chip_scale = 7.0;
uniform float chip_level = 0.22;
uniform float grime = 0.35;
uniform float paint_roughness = 0.42;
uniform bool use_face = false;
uniform sampler2D face_tex : source_color, hint_default_transparent, filter_linear_mipmap, repeat_disable;

varying float facing;

void vertex() {
	facing = NORMAL.z; // model space: the face projection only applies to the front of the head
}

void fragment() {
	vec2 m = UV * uv_to_m;
	float n = texture(noise_tex, m * 0.9).r;
	float n2 = texture(noise_tex, m * 3.1 + vec2(0.3, 0.7)).g;
	vec3 col = skin_color * (0.94 + 0.1 * n2);
	col *= mix(vec3(1.0), vec3(1.0, 0.93, 0.8), n * 0.55);
	if (use_face) {
		vec4 f = texture(face_tex, UV);
		col = mix(col, f.rgb, f.a * smoothstep(0.05, 0.3, facing));
	}
	vec3 pk = texture(chip_tex, m * chip_scale).rgb;
	// chips cluster in a few worn areas instead of covering the figure evenly
	float level = chip_level * smoothstep(0.5, 0.85, n);
	float paint = smoothstep(level - 0.02, level + 0.02, pk.b);
	float craze = texture(chip_tex, m * chip_scale * 2.3 + vec2(0.37, 0.11)).g;
	col *= mix(1.0, mix(0.86, 1.0, craze), 0.5);
	col = mix(core_color * (0.8 + 0.4 * n2), col, paint);
	col *= 1.0 - grime * smoothstep(0.45, 0.95, n) * 0.6;
	float rough = mix(0.85, paint_roughness * (0.85 + 0.35 * n2), paint);
	vec3 cn = texture(chip_normal, m * chip_scale).xyz * 2.0 - 1.0;
	vec3 nrm = normalize(mix(vec3(0.0, 0.0, 1.0), cn, (1.0 - paint) * 0.7 + 0.15));
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	NORMAL_MAP = nrm * 0.5 + 0.5;
}
