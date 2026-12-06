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
// Carnival Window (scare figure only; 0 everywhere else): smeared blood, and the
// disintegration front that eats the figure from [dissolve_origin] along [dissolve_axis].
uniform float blood = 0.0;
uniform float dissolve = 0.0;
uniform vec3 dissolve_origin = vec3(0.0);
uniform vec3 dissolve_axis = vec3(0.0, 1.0, 0.0);
uniform float dissolve_length = 1.7;

varying float facing;
varying vec3 wpos;

void vertex() {
	facing = NORMAL.z; // model space: the face projection only applies to the front of the head
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 m = UV * uv_to_m;
	float ash = 0.0;
	if (dissolve > 0.0) {
		// the front climbs from the feet to the face, broken into flakes by noise
		float h = clamp(dot(wpos - dissolve_origin, dissolve_axis) / dissolve_length, 0.0, 1.0);
		float dn = texture(noise_tex, m * 2.3 + vec2(0.17, 0.53)).r * 0.6 + texture(noise_tex, m * 9.0 + vec2(0.4, 0.1)).g * 0.4;
		float v = h * 0.7 + dn * 0.3;
		float front = dissolve * 1.08 + 0.03;
		if (v < front) {
			discard;
		}
		ash = 1.0 - smoothstep(front, front + 0.07, v);
	}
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
	if (blood > 0.0) {
		// heavy, irregular smears with runs, the bare paint showing between them; the
		// face is smeared too, but its painted eyes still show through in places
		float s1 = texture(noise_tex, m * vec2(0.7, 2.2) + vec2(0.31, 0.07)).r;
		float s2 = texture(noise_tex, m * 4.1 + vec2(0.61, 0.29)).g;
		float runs = texture(noise_tex, vec2(m.x * 8.0, m.y * 0.55) + vec2(0.2, 0.9)).b;
		float on_face = use_face ? 0.07 * smoothstep(0.0, 0.5, facing) : 0.0;
		float a = s1 * 0.55 + s2 * 0.3 + runs * 0.15 + on_face + (blood - 1.0) * 0.2;
		float stain = smoothstep(0.52, 0.6, a);
		float thick = smoothstep(0.6, 0.67, a + (s2 - 0.5) * 0.12);
		col = mix(col, col * vec3(0.55, 0.24, 0.2), stain * 0.85);
		col = mix(col, mix(vec3(0.3, 0.07, 0.045), vec3(0.16, 0.014, 0.009), thick), max(thick, stain * 0.3));
		rough = mix(rough, mix(0.55, 0.3, thick), max(stain * 0.6, thick));
		paint = mix(paint, 1.0, thick);
	}
	col = mix(col, vec3(0.07, 0.066, 0.062), ash);
	vec3 cn = texture(chip_normal, m * chip_scale).xyz * 2.0 - 1.0;
	vec3 nrm = normalize(mix(vec3(0.0, 0.0, 1.0), cn, (1.0 - paint) * 0.7 + 0.15));
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	NORMAL_MAP = nrm * 0.5 + 0.5;
}
