shader_type spatial;
// Far-off carnival lights seen through rain: a ferris wheel and strings of bulbs, all
// out of focus (soft, overlapping blobs), chasing and blinking. Additive, no geometry
// visible. The card is 46 x 16 m; [level] 0..1 is the overall brightness.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float level = 0.0;

vec3 pal(float i) {
	int k = int(mod(i, 5.0));
	if (k == 0) return vec3(1.0, 0.22, 0.15);
	if (k == 1) return vec3(1.0, 0.7, 0.22);
	if (k == 2) return vec3(0.28, 0.5, 1.0);
	if (k == 3) return vec3(0.4, 1.0, 0.45);
	return vec3(1.0, 0.32, 0.8);
}

float blob(vec2 p, vec2 c, float r) {
	vec2 d = (p - c) / r;
	return exp(-dot(d, d));
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) * vec2(46.0, 16.0);
	p.y = -p.y;
	vec3 col = vec3(0.0);
	// a warm haze over the whole fairground
	col += vec3(1.0, 0.5, 0.28) * 0.06 * blob(p, vec2(2.0, -5.0), 13.0);
	// ferris wheel: a slowly turning ring of bulbs and a glowing hub
	vec2 wheel = vec2(-9.0, 0.5);
	for (int i = 0; i < 16; i++) {
		float a = float(i) / 16.0 * 6.2832 + TIME * 0.07;
		vec2 c = wheel + 5.2 * vec2(cos(a), sin(a));
		float on = 0.55 + 0.45 * step(0.45, fract(TIME * 0.6 + float(i) * 0.27));
		col += pal(float(i)) * blob(p, c, 0.95) * on * 0.32;
	}
	col += vec3(1.0, 0.8, 0.5) * blob(p, wheel, 1.6) * 0.18;
	// strings of bulbs sagging between poles, the light chasing along them
	for (int s = 0; s < 2; s++) {
		float y0 = -1.2 - float(s) * 2.2;
		for (int i = 0; i < 18; i++) {
			float t = float(i) / 17.0;
			float x = mix(-3.0 + float(s) * 2.0, 19.0, t);
			float y = y0 - 1.6 * (1.0 - pow(2.0 * t - 1.0, 2.0));
			float on = 0.35 + 0.65 * step(0.6, fract(t * 5.0 - TIME * (1.1 + float(s) * 0.4)));
			col += pal(float(i + s * 3) + 1.0) * blob(p, vec2(x, y), 0.8) * on * 0.26;
		}
	}
	// a lit tent, low and wide
	col += vec3(1.0, 0.62, 0.3) * blob(p, vec2(9.0, -6.2), 3.2) * 0.22;
	// slow breathing of the whole thing (generators, distance, rain)
	float breathe = 0.85 + 0.15 * sin(TIME * 0.9) * sin(TIME * 0.37 + 1.0);
	ALBEDO = col * level * breathe * 1.6;
}
