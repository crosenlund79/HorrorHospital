shader_type spatial;
// Decayed interior surface for the abandoned ward: a base surface (plaster, terrazzo,
// tiles), optional two-tone 1950s paint that flakes off along its crack network,
// rising damp with tide marks, leak streaks from the ceiling, water stains, restrained
// moss in the wettest spots, floor dirt drifts along the walls and puddles.
//
// UVs are world-scale (1 unit == 1 metre, see tools/blender/build_ward.py).
// Vertex colour: R = proximity to a wall/corner (floor dirt), G = local damp factor,
// B = per-surface random. Godot supplies white when a mesh has no colours.

render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform int surface_kind = 0; // 0 wall, 1 floor, 2 ceiling

group_uniforms base;
uniform sampler2D base_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D base_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D base_orm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float base_scale = 0.5;
uniform vec3 base_tint : source_color = vec3(1.0);
uniform float base_normal_strength = 1.0;
uniform float base_roughness = 1.0;

group_uniforms band; // lower tiled band (bathroom walls)
uniform bool use_band = false;
uniform sampler2D band_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D band_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D band_orm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float band_scale = 1.0;
uniform float band_height = 1.5;
uniform vec3 band_tint : source_color = vec3(1.0);

group_uniforms paint;
uniform float paint_coverage = 0.0;
uniform vec3 paint_low : source_color = vec3(0.42, 0.50, 0.42);
uniform vec3 paint_high : source_color = vec3(0.78, 0.74, 0.62);
uniform float dado_height = 1.35;
uniform vec3 dado_color : source_color = vec3(0.24, 0.26, 0.22);
uniform sampler2D peel_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D peel_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float peel_scale = 0.55;
uniform float peel_level = 0.35;
uniform float paint_roughness = 0.6;

group_uniforms decay;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float damp_amount = 0.6;
uniform float rising_damp_height = 0.75;
uniform float leak_amount = 0.35;
uniform vec3 damp_tint : source_color = vec3(0.62, 0.53, 0.40);
uniform sampler2D moss_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_mask : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform float moss_amount = 0.0;
uniform sampler2D dirt_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float dirt_amount = 0.0;
uniform float puddle_amount = 0.0;
uniform float grime_floor = 0.45;
uniform float grime_ceiling = 0.35;
uniform float ceiling_height = 3.0;

// Operation 007: localised deterioration. A world-space map over the ward (x, z in
// decay_rect) says where decades of leaks, a fire and neglect actually left their marks:
// R deterioration, G water, B scorch, A dust (tools/gen_decay_map.py). Off by default, so
// materials that do not opt in (the basement's) keep their uniform behaviour.
group_uniforms localisation;
uniform bool use_decay_map = false;
uniform sampler2D decay_map : filter_linear, repeat_disable;
uniform vec4 decay_rect = vec4(-8.4, -7.0, 16.8, 12.0);
uniform bool use_room_paint = false;
uniform sampler2D paint_hi_map : source_color, filter_linear, repeat_disable;
uniform sampler2D paint_lo_map : source_color, filter_linear, repeat_disable;
uniform vec3 soot_color : source_color = vec3(0.045, 0.04, 0.035);
uniform vec3 dust_color : source_color = vec3(0.44, 0.42, 0.38);
uniform float floor_min_roughness = 0.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 unpack_n(vec4 t, float s) {
	vec3 n = t.xyz * 2.0 - 1.0;
	n.xy *= s;
	return normalize(n);
}

vec4 pack_n(vec3 n) {
	return vec4(normalize(n) * 0.5 + 0.5, 1.0);
}

void fragment() {
	vec2 uv = UV;
	float y = world_pos.y;
	float n1 = texture(noise_tex, uv * 0.11).r;
	float n2 = texture(noise_tex, uv * 0.37 + vec2(0.31, 0.17)).g;
	float n3 = texture(noise_tex, uv * 0.05 + vec2(0.7, 0.2) + COLOR.b).b;

	// ---- where this surface is in the building (sampled a little into the room it faces)
	vec4 dmap = vec4(0.5, 0.5, 0.0, 0.0);
	vec2 muv = vec2(0.5);
	float k_dec = 1.0;
	float k_wat = 1.0;
	if (use_decay_map) {
		vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		muv = (world_pos.xz + wn.xz * 0.2 - decay_rect.xy) / decay_rect.zw;
		dmap = texture(decay_map, muv);
		k_dec = mix(0.1, 1.75, dmap.r);
		k_wat = mix(0.12, 1.8, dmap.g);
	}

	// ---- base surface (or the lower tiled band)
	vec2 buv = uv * base_scale;
	vec3 alb = texture(base_albedo, buv).rgb * base_tint;
	vec3 nrm = unpack_n(texture(base_normal, buv), base_normal_strength);
	vec3 orm = texture(base_orm, buv).rgb;
	float rough = clamp(orm.g * base_roughness, 0.02, 1.0);
	float band = 0.0;
	if (use_band && surface_kind == 0) {
		band = 1.0 - step(band_height, y);
		if (band > 0.5) {
			vec2 tuv = uv * band_scale;
			alb = texture(band_albedo, tuv).rgb * band_tint;
			nrm = unpack_n(texture(band_normal, tuv), 1.0);
			orm = texture(band_orm, tuv).rgb;
			rough = orm.g;
		}
	}

	// ---- damp field
	float damp_local = COLOR.g * k_wat;
	float damp = 0.0;
	float tide = 0.0;
	if (surface_kind == 0) {
		float edge_h = rising_damp_height * (0.55 + 0.9 * n1);
		damp = (1.0 - smoothstep(edge_h - 0.25, edge_h, y)) * damp_amount;
		tide = exp(-pow((y - edge_h + 0.02) / 0.035, 2.0)) * damp_amount;
		float streak = texture(noise_tex, vec2(uv.x * 1.3, y * 0.035 + n3 * 0.2)).r;
		float leak = smoothstep(0.66, 0.82, streak) * smoothstep(0.2, 2.4, y) * leak_amount * (use_decay_map ? dmap.g * 1.6 : 1.0);
		damp = max(damp, leak);
	} else if (surface_kind == 2) {
		float s = texture(noise_tex, uv * 0.16 + vec2(0.13, 0.57)).r;
		damp = smoothstep(0.6, 0.7, s) * leak_amount * 1.6;
		tide = exp(-pow((s - 0.64) / 0.012, 2.0)) * leak_amount * 1.4;
	} else {
		damp = smoothstep(0.55, 0.75, n1) * damp_amount * 0.5;
	}
	damp = clamp(damp * damp_local, 0.0, 1.0);
	tide = clamp(tide * damp_local, 0.0, 1.0) * (1.0 - band * 0.6);

	// ---- paint (flakes off along the crack network; more where damp)
	if (paint_coverage > 0.0 && band < 0.5) {
		vec3 pk = texture(peel_tex, uv * peel_scale).rgb;
		float level = clamp(peel_level * k_dec * (0.35 + 1.3 * n3) + damp * 0.45 + dmap.b * 0.3, 0.0, 0.995);
		float paint = smoothstep(level - 0.015, level + 0.015, pk.b);
		// The scan's large bare patches only open up where the wall is badly affected,
		// so they do not repeat with every texture tile.
		paint *= mix(1.0, pk.g, smoothstep(0.38, 0.62, level));
		paint *= paint_coverage;
		vec3 pl = paint_low;
		vec3 ph = paint_high;
		if (use_room_paint) {
			pl = texture(paint_lo_map, muv).rgb;
			ph = texture(paint_hi_map, muv).rgb;
		}
		vec3 pc = (y < dado_height) ? pl : ph;
		if (surface_kind == 0 && abs(y - dado_height) < 0.014) {
			pc = dado_color;
		}
		pc *= mix(1.0, pk.r * 2.0, 0.55);
		pc *= mix(vec3(1.0), vec3(1.0, 0.93, 0.78), n2 * 0.55);
		// lifted flake edges catch dirt
		float lip = smoothstep(level + 0.06, level + 0.015, pk.b) * paint;
		pc *= 1.0 - 0.35 * lip;
		alb = mix(alb, pc, paint);
		nrm = normalize(mix(nrm, unpack_n(texture(peel_normal, uv * peel_scale), 1.4), paint));
		rough = mix(rough, paint_roughness * (0.85 + 0.3 * n2), paint);
	}

	// ---- damp, tide marks, moss
	vec3 damp_col = alb * mix(vec3(1.0), damp_tint, 0.8) * 0.72;
	alb = mix(alb, damp_col, damp * 0.85);
	alb = mix(alb, alb * damp_tint * 0.55, tide * 0.7);
	rough = mix(rough, rough * ((surface_kind == 2) ? 0.9 : (use_decay_map ? 0.8 : 0.55)), damp);
	if (moss_amount > 0.0) {
		float low = (surface_kind == 0) ? 1.0 - smoothstep(0.15, 0.7, y) : 1.0;
		float m = texture(moss_mask, uv * 0.9).r;
		m *= smoothstep(0.45, 0.85, damp + (n2 - 0.5) * 0.5) * low * moss_amount;
		if (use_decay_map) {
			m *= smoothstep(0.5, 0.8, dmap.g);
		}
		m = smoothstep(0.15, 0.5, m);
		alb = mix(alb, texture(moss_albedo, uv * 0.9).rgb * vec3(0.8, 0.95, 0.7), m);
		rough = mix(rough, 0.92, m);
	}

	// ---- floor dirt drifts and puddles
	if (surface_kind == 1) {
		vec2 duv = uv * 0.9;
		vec3 da = texture(dirt_albedo, duv).rgb;
		float dl = dot(da, vec3(0.333));
		float d = clamp(COLOR.r * dirt_amount * (0.55 + 0.9 * n2) + dirt_amount * 0.25 * n1, 0.0, 1.0);
		float dm = smoothstep(0.35, 0.75, d + (dl - 0.5) * 0.6);
		alb = mix(alb, da * vec3(0.85, 0.82, 0.76), dm);
		nrm = normalize(mix(nrm, unpack_n(texture(dirt_normal, duv), 1.2), dm));
		rough = mix(rough, 0.95, dm);
		rough = max(rough, floor_min_roughness);
		// settled dust: matt and grey, thinner where people walked and where it is wet
		if (use_decay_map) {
			float dust = clamp(dmap.a * (0.55 + 0.8 * n2) - dmap.g * 0.4, 0.0, 1.0);
			alb = mix(alb, dust_color * (0.85 + 0.3 * n1), dust * 0.6);
			rough = mix(rough, 0.97, dust);
		}
		float p = smoothstep(0.74, 0.79, n1 + 0.2 * (n2 - 0.5)) * puddle_amount * damp_local;
		if (use_decay_map) {
			p = smoothstep(0.7, 0.76, n1 + 0.25 * (n2 - 0.5) + dmap.g * 0.12) * puddle_amount * smoothstep(0.45, 0.8, dmap.g);
		}
		alb *= 1.0 - 0.3 * p;
		rough = mix(rough, 0.05, p);
		nrm = normalize(mix(nrm, vec3(0.0, 0.0, 1.0), p));
	}

	// ---- grime gradients at the floor and under the ceiling
	if (surface_kind == 0) {
		float g = 1.0 - smoothstep(0.0, 0.3, y);
		alb *= 1.0 - grime_floor * g * (0.6 + 0.4 * n2);
		float c = smoothstep(ceiling_height - 0.6, ceiling_height, y);
		alb *= 1.0 - grime_ceiling * c * (0.5 + 0.5 * n1);
	}

	// ---- soot from the fire: rises up the walls and spreads under the ceiling
	if (use_decay_map && dmap.b > 0.01) {
		float rise = (surface_kind == 0) ? 0.3 + smoothstep(0.2, 2.6, y) : ((surface_kind == 2) ? 1.15 : 0.6);
		float s = dmap.b * rise * (0.55 + 0.9 * n2) + (n3 - 0.5) * 0.25;
		float sc = smoothstep(0.22, 0.62, s);
		alb = mix(alb, soot_color + alb * 0.06, sc);
		rough = mix(rough, 0.9, sc);
	}

	ALBEDO = clamp(alb, 0.0, 1.0);
	ROUGHNESS = clamp(rough, 0.03, 1.0);
	METALLIC = 0.0;
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.35;
	NORMAL_MAP = pack_n(nrm).xyz;
}
