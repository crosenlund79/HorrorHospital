shader_type spatial;
// Operation 013: the thinnest film of frost on glass, never animated. Crystals gather in a
// ragged band along the edges of the quad (corners_only = 0, a window pane) or only in its
// outer corners (corners_only = 1, a mirror); nothing anywhere else.

render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec2 size_m = vec2(1.0, 1.0);
uniform float corners_only = 0.0;
uniform float reach = 0.04;          // m from the edge (or corner) the frost reaches at most
uniform float strength = 0.42;
uniform vec2 seed = vec2(0.0);

void fragment() {
	vec2 m = UV * size_m;
	vec2 e = min(UV, 1.0 - UV) * size_m;
	float edge = min(e.x, e.y);
	float corner = length(e);
	float d = mix(min(edge, corner * 0.6), corner * 0.62, corners_only);
	float n1 = texture(noise_tex, m * 1.7 + seed).r;
	float n2 = texture(noise_tex, m * 8.0 + seed * 3.1 + vec2(0.3, 0.7)).g;
	float n3 = texture(noise_tex, m * 29.0 + seed * 5.3 + vec2(0.6, 0.1)).b;
	float r = reach * (0.35 + 0.95 * n1);
	float body = 1.0 - smoothstep(r * 0.25, r, d);
	float crystals = smoothstep(0.42, 0.78, n2 * 0.55 + n3 * 0.65);
	ALBEDO = vec3(0.86, 0.9, 0.95);
	ROUGHNESS = 0.5;
	SPECULAR = 0.6;
	ALPHA = clamp(body * (0.3 + 0.7 * crystals) * strength, 0.0, 1.0);
}
