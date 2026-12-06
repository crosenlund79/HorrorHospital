shader_type spatial;
// Far-off carnival lights seen through rain: a ferris wheel, a big top with its two king
// poles and a garland of warm bulbs strung between their tops, and strings of coloured
// bulbs. Each bulb is a small, sharp point with a faint halo (never one diffuse glow);
// the coloured ones fade in and out on their own, irregularly. Additive, unshaded, no
// geometry visible. The card is 46 x 16 m; [level] 0..1 is the overall brightness.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float level = 0.0;
// bulb core and halo radii (metres on the card, ~38 m away), and their strengths
uniform float core_radius = 0.1;
uniform float halo_radius = 0.42;
uniform float core_gain = 2.6;
uniform float halo_gain = 0.16;

const vec2 POLE_L = vec2(5.4, -1.9);
const vec2 POLE_R = vec2(11.6, -1.9);
const float POLE_TOP = 1.4;       // how far the poles stand above the canvas peaks
const float GROUND = -7.2;

vec3 pal(float i) {
	int k = int(mod(i, 5.0));
	if (k == 0) return vec3(1.0, 0.2, 0.13);
	if (k == 1) return vec3(1.0, 0.66, 0.2);
	if (k == 2) return vec3(0.3, 0.5, 1.0);
	if (k == 3) return vec3(0.38, 1.0, 0.42);
	return vec3(1.0, 0.3, 0.78);
}

float hash(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

// smooth 1D value noise
float vnoise(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash(i), hash(i + 1.0), f);
}

// a bulb: a sharp core and a faint halo
float bulb(vec2 p, vec2 c) {
	vec2 d = p - c;
	float r2 = dot(d, d);
	return exp(-r2 / (core_radius * core_radius)) * core_gain + exp(-r2 / (halo_radius * halo_radius)) * halo_gain;
}

// an individually fading coloured bulb: long on, long off, slow irregular fades
float fade(float id) {
	float rate = mix(0.05, 0.22, hash(id * 3.1));
	float n = vnoise(TIME * rate + hash(id) * 40.0) * 0.75 + vnoise(TIME * rate * 2.7 + id) * 0.25;
	return smoothstep(0.3, 0.52, n);
}

// a sagging string of bulbs from a to b
vec3 string_of(vec2 p, vec2 a, vec2 b, float sag, int count, float seed, bool warm) {
	vec3 col = vec3(0.0);
	// cheap reject: far from the string's box
	vec2 lo = min(a, b) - vec2(1.0, sag + 1.0);
	vec2 hi = max(a, b) + vec2(1.0, 1.0);
	if (p.x < lo.x || p.x > hi.x || p.y < lo.y || p.y > hi.y) {
		return col;
	}
	for (int i = 0; i < count; i++) {
		float t = (float(i) + 0.5) / float(count);
		vec2 c = mix(a, b, t);
		c.y -= sag * 4.0 * t * (1.0 - t);
		float id = seed * 37.0 + float(i);
		if (warm) {
			// warm filament bulbs: steady, each with its own slight shimmer; one is failing
			float sh = 0.86 + 0.14 * vnoise(TIME * 1.7 + id * 5.0);
			if (i == 9) {
				sh *= 0.2 + 0.8 * step(0.35, vnoise(TIME * 3.0 + 11.0));
			}
			col += vec3(1.0, 0.7, 0.4) * bulb(p, c) * sh;
		} else {
			col += pal(id) * bulb(p, c) * fade(id);
		}
	}
	return col;
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) * vec2(46.0, 16.0);
	p.y = -p.y;
	vec3 col = vec3(0.0);
	// a faint warm haze low over the whole fairground
	vec2 hz = (p - vec2(3.0, GROUND + 0.5)) / vec2(16.0, 3.0);
	col += vec3(1.0, 0.5, 0.26) * 0.03 * exp(-dot(hz, hz));

	// ferris wheel: a slowly turning ring of bulbs, faint spokes, a glowing hub
	vec2 wheel = vec2(-10.0, 0.0);
	float wr = 5.0;
	vec2 wd = p - wheel;
	if (length(wd) < wr + 1.5) {
		for (int i = 0; i < 20; i++) {
			float a = float(i) / 20.0 * 6.2832 + TIME * 0.05;
			col += pal(float(i)) * bulb(p, wheel + wr * vec2(cos(a), sin(a))) * fade(float(i) + 100.0) * 0.8;
		}
		col += vec3(1.0, 0.78, 0.5) * exp(-dot(wd, wd) / 0.5) * 0.25;
		// faint rim and spokes, caught by the bulbs' light
		float r = length(wd);
		float ang = atan(wd.y, wd.x) - TIME * 0.05;
		float spoke = smoothstep(0.07, 0.0, abs(sin(ang * 4.0)) * r) * step(r, wr);
		float rim = smoothstep(0.08, 0.0, abs(r - wr));
		col += vec3(0.8, 0.62, 0.45) * 0.05 * (spoke + rim);
		// its stand: two legs down to the ground
		for (int k = 0; k < 2; k++) {
			vec2 foot = wheel + vec2(k == 0 ? -2.6 : 2.6, GROUND - wheel.y);
			vec2 ab = foot - wheel;
			float h = clamp(dot(wd, ab) / dot(ab, ab), 0.0, 1.0);
			col += vec3(0.7, 0.55, 0.4) * 0.04 * smoothstep(0.09, 0.0, length(wd - ab * h));
		}
	}

	// the big top: a striped canvas roof rising from the eaves to two peaks, one at each
	// king pole, sagging between them; lit from inside, brightest at the walls and the door
	float eave = -4.6;
	float xl = 0.6;
	float xr = 16.4;
	if (p.x > xl - 0.6 && p.x < xr + 0.6 && p.y > GROUND - 0.2 && p.y < POLE_L.y + POLE_TOP + 1.2) {
		float roof;
		if (p.x < POLE_L.x) {
			float t = clamp((p.x - xl) / (POLE_L.x - xl), 0.0, 1.0);
			roof = mix(eave, POLE_L.y, pow(t, 1.8));
		} else if (p.x > POLE_R.x) {
			float t = clamp((xr - p.x) / (xr - POLE_R.x), 0.0, 1.0);
			roof = mix(eave, POLE_R.y, pow(t, 1.8));
		} else {
			float t = (p.x - POLE_L.x) / (POLE_R.x - POLE_L.x);
			roof = POLE_L.y - 1.1 * 4.0 * t * (1.0 - t);
		}
		float inside = step(xl, p.x) * step(p.x, xr) * step(GROUND, p.y) * smoothstep(roof + 0.05, roof - 0.05, p.y);
		// radial stripes on the roof converge on the peaks; vertical ones on the walls
		float on_roof = step(eave, p.y);
		vec2 pk = p.x < (POLE_L.x + POLE_R.x) * 0.5 ? POLE_L : POLE_R;
		float rad = atan(p.x - pk.x, pk.y - p.y + 0.001);
		float stripe = mix(step(0.5, fract(p.x / 1.0)), step(0.5, fract(rad * 3.2)), on_roof);
		vec3 canvas = mix(vec3(0.6, 0.12, 0.08), vec3(0.66, 0.52, 0.35), stripe);
		float glow = on_roof > 0.5 ? 0.05 + 0.03 * smoothstep(roof, eave, p.y) : 0.045 + 0.06 * smoothstep(eave, GROUND, p.y);
		col += canvas * glow * inside;
		// a scalloped valance along the eaves, and the roof's edge picked out faintly
		float scal = eave - 0.25 + 0.18 * abs(sin(p.x * 2.4));
		col += vec3(0.75, 0.6, 0.42) * 0.09 * step(scal, p.y) * step(p.y, eave + 0.02) * step(xl, p.x) * step(p.x, xr);
		col += vec3(0.8, 0.6, 0.4) * 0.07 * smoothstep(0.1, 0.0, abs(p.y - roof)) * step(xl, p.x) * step(p.x, xr);
		// the open entrance, warm light inside
		vec2 ent = (p - vec2(8.5, GROUND + 1.0)) / vec2(0.85, 1.15);
		col += vec3(1.0, 0.62, 0.3) * 0.5 * smoothstep(1.0, 0.55, length(ent)) * step(GROUND, p.y);
		// the two king poles, standing above the peaks, lit by the garland
		for (int k = 0; k < 2; k++) {
			vec2 pole = k == 0 ? POLE_L : POLE_R;
			float onp = smoothstep(0.07, 0.0, abs(p.x - pole.x)) * step(pole.y - 0.15, p.y) * step(p.y, pole.y + POLE_TOP);
			col += vec3(0.62, 0.45, 0.3) * 0.16 * onp;
			// a pennant at the top, moving in the wind
			vec2 f = p - (pole + vec2(0.0, POLE_TOP));
			float flap = 0.08 * sin(TIME * 2.2 + float(k) * 1.7 + f.x * 3.0);
			float flag = step(0.0, f.x) * step(f.x, 0.8) * step(abs(f.y + 0.18 - flap), 0.17 * (1.0 - f.x / 0.8));
			col += vec3(0.7, 0.12, 0.08) * 0.16 * flag;
		}
	}
	// the garland of warm bulbs strung between the tops of the two king poles
	vec2 top_l = POLE_L + vec2(0.0, POLE_TOP - 0.12);
	vec2 top_r = POLE_R + vec2(0.0, POLE_TOP - 0.12);
	col += string_of(p, top_l, top_r, 0.85, 21, 1.0, true);
	// coloured bulbs running from the pole tops down to the eaves
	col += string_of(p, top_l, vec2(xl - 0.2, eave - 0.1), 0.35, 15, 2.0, false);
	col += string_of(p, top_r, vec2(xr + 0.2, eave - 0.1), 0.35, 15, 3.0, false);
	// and strings between the wheel and the tent, and along the midway
	col += string_of(p, vec2(-6.0, -3.0), vec2(xl - 0.2, eave - 0.1), 0.8, 16, 4.0, false);
	col += string_of(p, vec2(-14.0, -5.8), vec2(-6.5, -6.0), 0.5, 12, 5.0, false);

	// slow breathing of the whole thing (generators, distance, rain)
	float breathe = 0.88 + 0.12 * sin(TIME * 0.9) * sin(TIME * 0.37 + 1.0);
	// nothing reaches the card's edges (no visible rectangle in the dark)
	vec2 e = min(UV, vec2(1.0) - UV) * vec2(46.0, 16.0);
	float edge = smoothstep(0.0, 1.5, min(e.x, e.y));
	ALBEDO = col * level * breathe * 1.3 * edge;
}
