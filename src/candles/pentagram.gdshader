// Operation 011 (C003): a faint, sooty five-pointed star on the elevator floor between
// the candles, as if burnt into the steel. Lines join every second point; their edges
// are ragged. "points" are the five candle positions in UV space; "fade" 0..1.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform vec2 points[5];
uniform float fade = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h);
}

void fragment() {
	vec2 p = UV;
	float d = 1.0;
	for (int i = 0; i < 5; i++) {
		d = min(d, seg(p, points[i], points[(i + 2) % 5]));
	}
	float n = noise(p * 90.0) * 0.6 + noise(p * 23.0) * 0.4;
	float w = 0.006 + n * 0.006;
	float line = 1.0 - smoothstep(w * 0.4, w, d);
	float halo = (1.0 - smoothstep(0.0, w * 4.0, d)) * 0.35;
	float a = clamp(line * (0.65 + 0.35 * n) + halo * n, 0.0, 1.0) * fade;
	ALBEDO = vec3(0.025, 0.02, 0.018);
	ROUGHNESS = 0.95;
	ALPHA = a * 0.85;
}
