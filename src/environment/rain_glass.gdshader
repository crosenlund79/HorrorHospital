// Wet window glass seen from inside at night.
// Exterior rain: static beads that appear/evaporate, drops that slide down in
// stick-slip motion leaving trails of small beads, and a thin moving water film.
// The drop height field perturbs the normal (specular glints / reflections of the
// room) and refracts whatever is behind the glass (black night, lightning flashes).
// UV: 0..1 across the pane (x right, y down as imported); m is in metres with y up.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
instance uniform vec2 pane_size_m = vec2(0.76, 1.21); // set per pane from its mesh
instance uniform float frost = 0.0;                    // 1 = obscured (frosted) glass
uniform float static_density = 34.0;      // cells per metre for static beads
uniform float slide_columns = 9.0;        // sliding drop columns per metre
uniform float speed = 1.0;
uniform float refraction = 0.055;
uniform float glass_tint = 0.035;         // dark glass base albedo
uniform float film_strength = 0.25;
instance uniform float seed = 0.0;
uniform float flash = 0.0;                // optional lightning boost (0..1)
// Faint diffuse night-sky glow behind the glass (no features). Beads act as lenses
// and gather it, which is what makes rain readable on a dark window at night.
uniform vec3 exterior_glow : source_color = vec3(0.30, 0.34, 0.46);
uniform float exterior_glow_energy = 0.035;

float hash11(float p) { p = fract(p * 0.1031); p *= p + 33.33; p *= p + p; return fract(p); }
vec2 hash21(float p) { vec3 p3 = fract(vec3(p) * vec3(0.1031, 0.1030, 0.0973)); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.xx + p3.yz) * p3.zy); }
vec4 hash42(vec2 p) {
	vec4 p4 = fract(vec4(p.xyxy) * vec4(0.1031, 0.1030, 0.0973, 0.1099));
	p4 += dot(p4, p4.wzxy + 33.33);
	return fract((p4.xxyz + p4.yzzw) * p4.zywx);
}

// Dome-shaped bead: returns height (0..1) for offset d and radius r.
float bead(vec2 d, float r) {
	float q = dot(d, d) / (r * r);
	return q < 1.0 ? sqrt(1.0 - q) : 0.0;
}

// Static beads on a jittered grid; each lives, then evaporates/merges away.
float static_beads(vec2 m, float t, float density, float occupancy) {
	vec2 g = m * density;
	vec2 id = floor(g);
	vec2 f = fract(g) - 0.5;
	vec4 h = hash42(id + seed * 13.1);
	vec2 c = (h.xy - 0.5) * 0.7;
	float life = fract(t * (0.035 + 0.05 * h.z) + h.w);
	float fade = smoothstep(0.0, 0.04, life) * (1.0 - smoothstep(0.7, 1.0, life));
	float r = mix(0.10, 0.28, h.z * h.z);
	return bead((f - c) * vec2(1.0, 0.92), r) * fade * step(1.0 - occupancy, h.y);
}

// Sliding drops: one per column cell; stick-slip vertical motion with lateral wobble,
// followed by a trail of small beads left behind on the glass.
float sliding(vec2 m, float t, float cols) {
	float colw = 1.0 / cols;
	float cx = floor(m.x / colw);
	vec4 h = hash42(vec2(cx, 7.3 + seed));
	float period = mix(2.4, 7.0, h.x);         // metres of glass per cycle
	float v = mix(0.05, 0.16, h.y) * speed;     // mean speed m/s
	float tt = t * v + h.z * period;
	// stick-slip: progress advances in uneven bursts
	float ph = tt / 0.11;
	float slip = floor(ph) + smoothstep(0.25, 0.95, fract(ph));
	float y_head = period - mod(slip * 0.11, period); // head position (metres, falls)
	float ly = mod(m.y, period);
	float dy = ly - y_head;
	float x0 = (cx + 0.5 + (h.w - 0.5) * 0.5) * colw;
	float wob = sin(ly * 23.0 + h.x * 40.0) * 0.0035 + sin(ly * 61.0 + h.y * 9.0) * 0.0012;
	float dx = m.x - x0 - wob;
	float r = mix(0.0035, 0.0065, h.w);
	// head drop (slightly elongated, heavier at the bottom)
	float head = bead(vec2(dx, dy * (dy < 0.0 ? 0.75 : 1.25)), r);
	// trail behind (above) the head: thin water line + discrete beads
	float trail_len = mix(0.12, 0.45, h.z);
	float above = dy;  // >0 above the head
	float in_trail = step(0.0, above) * (1.0 - smoothstep(0.0, trail_len, above));
	float line = bead(vec2(dx, 0.0), r * 0.33) * in_trail * 0.35;
	float seg = 0.018;
	float k = floor(above / seg);
	vec2 hb = hash21(k + cx * 17.0 + seed);
	float by = (k + 0.5) * seg - above;
	float tb = bead(vec2(dx - (hb.x - 0.5) * 0.004, by), r * mix(0.25, 0.5, hb.y)) * in_trail * step(0.45, hb.x);
	return max(head, max(line, tb));
}

float drops(vec2 m, float t) {
	float h = static_beads(m, t, static_density, 0.42) * 0.8;
	h = max(h, static_beads(m + 0.37, t * 1.3, static_density * 1.9, 0.30) * 0.55);
	h = max(h, static_beads(m + 1.91, t * 0.7, static_density * 0.55, 0.22) * 1.0);
	h = max(h, sliding(m, t, slide_columns));
	h = max(h, sliding(m + vec2(0.031, 0.0), t * 0.83 + 11.0, slide_columns * 0.6));
	return h;
}

void fragment() {
	float t = TIME;
	vec2 m = vec2(UV.x, 1.0 - UV.y) * pane_size_m;
	float e = 0.0012;
	float h = drops(m, t);
	float hx = drops(m + vec2(e, 0.0), t);
	float hy = drops(m + vec2(0.0, e), t);
	vec2 grad = vec2(hx - h, hy - h) / e;
	// thin flowing film: low-amplitude, slowly running down
	vec2 fm = m * vec2(9.0, 2.5) + vec2(0.0, t * 0.35);
	float film = sin(fm.x + sin(fm.y * 1.7) * 1.3) * sin(fm.y * 1.3 + fm.x * 0.4);
	grad += vec2(cos(fm.x * 1.1 + fm.y), sin(fm.y * 0.9)) * film_strength * 0.12;
	vec3 n_ts = normalize(vec3(-grad * 0.006, 1.0));
	NORMAL_MAP = n_ts * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.0;

	float wet = clamp(h * 1.5, 0.0, 1.0);
	// refraction of the exterior (night / lightning) through beads
	vec2 off = grad * refraction * 0.004 * (0.4 + wet);
	vec3 behind = textureLod(screen_tex, SCREEN_UV + off, wet * 1.5).rgb;
	vec3 base = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	vec3 transmitted = mix(base, behind, clamp(wet * 2.0, 0.0, 1.0));
	// beads gather light and look slightly brighter than flat glass
	transmitted *= mix(0.86, 1.0 + flash * 0.3, wet);
	vec3 sky = exterior_glow * exterior_glow_energy * (1.25 - 0.5 * UV.y);
	// A bead is a small lens: light from the brighter sky above is focused into a
	// crescent on its lower edge; the rest of the drop is slightly darker than dry glass.
	float lens = clamp(length(grad) * 0.0035, 0.0, 1.0);
	float crescent = clamp(grad.y * 0.004, 0.0, 1.0);
	transmitted += sky * (0.35 * (1.0 - 0.6 * wet) + lens * 0.2 + crescent * crescent * 8.0);
	// Frosted glass scatters what is behind it and glows faintly with the sky; drops on the
	// outside only show as soft darker blots.
	vec3 diffuse = textureLod(screen_tex, SCREEN_UV, 5.0).rgb * 0.5 + sky * 2.2 * (1.0 - 0.35 * wet);
	transmitted = mix(transmitted, diffuse, frost);
	NORMAL_MAP = mix(NORMAL_MAP, vec3(0.5, 0.5, 1.0), frost * 0.8);
	ALBEDO = vec3(mix(glass_tint, 0.11, frost));
	EMISSION = transmitted;
	ROUGHNESS = mix(0.06, 0.02, wet);
	METALLIC = 0.0;
	SPECULAR = 0.5;
	ALPHA = 1.0;
}
