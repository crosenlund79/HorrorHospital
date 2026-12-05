// Damp basement concrete (Operation 005): PBR concrete with wet patches from world-space
// noise and the mesh's vertex colours (R = grime near the walls' feet, G = damp factor,
// B = per-object random). Wet areas darken and turn glossy; on floors (normal up) the
// wettest patches become shallow standing water that reflects (SSR) the lighter's flame.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float uv_scale = 0.33;
uniform float wetness = 0.5;
uniform float puddles = 0.0;
uniform float grime = 0.5;
// world height of the floor (wet rising damp near it)
uniform float floor_y = -14.4;
uniform vec3 water_tint : source_color = vec3(0.28, 0.26, 0.22);

varying vec3 world_pos;
varying vec3 world_nrm;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv = UV * uv_scale;
	vec3 alb = texture(albedo_tex, uv).rgb * tint;
	vec3 orm = texture(orm_tex, uv).rgb;
	vec3 n = texture(normal_tex, uv).rgb;
	// large, slow wet stains (world space so they run across seams), streaks down walls
	vec2 wp = abs(world_nrm.y) > 0.6 ? world_pos.xz : vec2(world_pos.x + world_pos.z, world_pos.y * 0.35);
	float big = texture(noise_tex, wp * 0.06 + COLOR.b * 3.7).r;
	float fine = texture(noise_tex, wp * 0.41 + 0.37).r;
	float damp = clamp(COLOR.g * wetness * 1.4, 0.0, 1.0);
	float wet = smoothstep(0.42, 0.78, big * 0.75 + fine * 0.25 + damp * 0.45 - 0.2);
	// walls: wetter near the floor
	if (abs(world_nrm.y) < 0.6) {
		wet = max(wet, smoothstep(0.6, 0.0, world_pos.y - floor_y) * damp * 0.85);
	}
	float dirt = COLOR.r * grime;
	alb *= mix(1.0, 0.62, dirt);
	alb = mix(alb, alb * 0.55, wet);
	float rough = mix(orm.g, 0.22, wet);
	// standing water on floors
	float pud = 0.0;
	if (world_nrm.y > 0.6 && puddles > 0.0) {
		pud = smoothstep(0.58, 0.66, big * 0.8 + fine * 0.2 + damp * 0.15 - (1.0 - puddles) * 0.4);
		alb = mix(alb, alb * water_tint * 1.4, pud);
		rough = mix(rough, 0.03, pud);
		n = mix(n, vec3(0.5, 0.5, 1.0), pud);
	}
	ALBEDO = alb;
	ROUGHNESS = rough;
	METALLIC = 0.0;
	SPECULAR = mix(0.5, 0.65, wet);
	AO = orm.r;
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = mix(1.0, 0.4, wet);
}
