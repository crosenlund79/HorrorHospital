shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
// R001: the shimmering surface behind an opened memory door (and a memory's way out).
// A slow, oily ripple of pale light with drifting motes; brighter at the edges, never opaque.

uniform vec3 tint : source_color = vec3(0.62, 0.78, 1.0);
uniform float intensity = 1.0;
uniform float time_scale = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int i = 0; i < 4; i++) { v += a * noise(p); p *= 2.03; a *= 0.5; }
	return v;
}

void fragment() {
	float t = TIME * time_scale;
	vec2 uv = UV;
	vec2 c = uv - 0.5;
	// a swirl that is barely a swirl
	float r = length(c * vec2(1.0, 0.55));
	float ang = atan(c.y, c.x) + 0.35 * sin(t * 0.21 + r * 5.0);
	vec2 q = vec2(cos(ang), sin(ang)) * r * 4.0;
	float n = fbm(q + vec2(t * 0.11, -t * 0.07)) ;
	float n2 = fbm(uv * vec2(3.0, 6.0) + vec2(-t * 0.05, t * 0.13) + n * 1.7);
	float bands = 0.5 + 0.5 * sin(n2 * 12.0 - t * 1.3);
	// edges glow, the centre is a deep, moving haze
	float edge = smoothstep(0.32, 0.5, max(abs(c.x) * 1.0, abs(c.y) * 1.0));
	float motes = step(0.985, hash(floor(uv * vec2(40.0, 80.0)) + floor(t * 3.0))) * 0.8;
	float body = 0.18 + 0.45 * n2 * bands + 0.6 * edge + motes;
	float fade = smoothstep(0.5, 0.42, abs(c.x)) * smoothstep(0.5, 0.44, abs(c.y));
	ALBEDO = tint * body * intensity * fade;
	ALPHA = 1.0;
}
