shader_type spatial;
// Operation 006: the 8mm film as it lands on the staff quarters' wall: light added to the
// wall (not a screen), sepia-toned monochrome, grain, dust, hairs and scratches, gate weave,
// lamp flicker, a hot centre and soft dark edges. Fed by the replay camera's SubViewport.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D frame : source_color, filter_linear, repeat_disable;
uniform float brightness = 0.62;
uniform float fade = 1.0;          // 0 lamp off .. 1 on
uniform float seed = 0.0;
uniform float frame_rate = 18.0;
uniform vec3 tint = vec3(1.0, 0.84, 0.62);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	float ft = floor(TIME * frame_rate) + seed;          // film frame number
	vec2 uv = UV;
	// gate weave: the frame drifts and jumps a hair between frames
	vec2 weave = vec2(noise(vec2(ft * 0.11, 3.1)) - 0.5, noise(vec2(ft * 0.13, 7.7)) - 0.5) * vec2(0.006, 0.012);
	if (hash(vec2(ft, 1.7)) > 0.985) weave.y += 0.03;
	uv += weave;
	vec3 c = texture(frame, uv).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	// Operation 014: a readable print. A light unsharp mask gives the figures their edges,
	// the exposure is lifted (the recording is a dark room) and the curve only gently
	// contrasty; it used to crush the shadows, where everything on the film happens.
	vec2 px = 1.0 / vec2(textureSize(frame, 0));
	float nb = 0.0;
	nb += dot(texture(frame, uv + vec2(px.x, 0.0)).rgb, vec3(0.299, 0.587, 0.114));
	nb += dot(texture(frame, uv - vec2(px.x, 0.0)).rgb, vec3(0.299, 0.587, 0.114));
	nb += dot(texture(frame, uv + vec2(0.0, px.y)).rgb, vec3(0.299, 0.587, 0.114));
	nb += dot(texture(frame, uv - vec2(0.0, px.y)).rgb, vec3(0.299, 0.587, 0.114));
	l = max(l + (l - nb * 0.25) * 0.8, 0.0);
	l = pow(clamp(l * 1.7, 0.0, 1.0), 0.8);
	l = mix(l, smoothstep(0.0, 1.0, l), 0.6);
	// grain, per frame
	float g = hash(floor(UV * vec2(320.0, 240.0)) + ft * 1.37) - 0.5;
	l += g * 0.08;
	// dust: a few dark specks and bright pinholes, different every frame
	for (int k = 0; k < 4; k++) {
		vec2 p = vec2(hash(vec2(ft, float(k))), hash(vec2(float(k), ft + 0.5)));
		float r = 0.002 + 0.006 * hash(vec2(ft + float(k), 9.0));
		float d = length((UV - p) * vec2(1.33, 1.0));
		float speck = 1.0 - smoothstep(r * 0.5, r, d);
		l = mix(l, (k == 0) ? 1.0 : 0.0, speck * step(0.45, hash(vec2(ft, float(k) + 20.0))));
	}
	// a hair that lingers a few frames
	float hf = floor(ft / 9.0);
	if (hash(vec2(hf, 4.4)) > 0.6) {
		vec2 a = vec2(hash(vec2(hf, 1.0)), hash(vec2(hf, 2.0)));
		float curve = sin((UV.y - a.y) * 9.0 + hf) * 0.03;
		float d = abs(UV.x - a.x - curve);
		l *= 1.0 - (1.0 - smoothstep(0.0007, 0.0018, d)) * step(abs(UV.y - a.y), 0.18) * 0.8;
	}
	// vertical scratches running down the reel
	float sx = hash(vec2(floor(ft / 40.0), 5.0));
	float scratch = 1.0 - smoothstep(0.0004, 0.0012, abs(UV.x - sx - sin(UV.y * 3.0 + ft * 0.2) * 0.002));
	l += scratch * 0.35 * step(0.3, hash(vec2(ft, 6.0)));
	// lamp flicker and the projector's hot centre, falling off to soft dark edges
	float flick = 0.9 + 0.1 * noise(vec2(TIME * 23.0, seed));
	vec2 q = UV - 0.5;
	float hot = 1.0 - dot(q, q) * 1.0;
	float edge = smoothstep(0.0, 0.04, UV.x) * smoothstep(0.0, 0.04, 1.0 - UV.x) *
			smoothstep(0.0, 0.05, UV.y) * smoothstep(0.0, 0.05, 1.0 - UV.y);
	l = clamp(l, 0.0, 1.2);
	// the lamp's own light even where the film is black (a projected frame is never truly dark)
	float lamp = 0.05;
	vec3 col = tint * (lamp + l * 0.95) * hot * flick * edge * brightness * fade;
	ALBEDO = col;
}
