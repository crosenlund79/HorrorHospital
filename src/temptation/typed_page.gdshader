// Operation 011 (C004): one typewritten page of Claire's manuscript. Aged paper, a
// title line, double-spaced typed rows (procedural "words"), a few pencil strikes, a
// coffee ring and a soft crease.
shader_type spatial;
render_mode cull_disabled;

uniform float seed = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 17.13) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	// a slight curl and a crease across the middle
	float crease = 1.0 - abs(UV.y - 0.48) * 6.0;
	VERTEX.y += max(crease, 0.0) * 0.0025 + (UV.x - 0.5) * (UV.x - 0.5) * 0.008 + noise(UV * 4.0) * 0.0015;
}

void fragment() {
	vec2 uv = UV;
	vec3 paper = vec3(0.80, 0.76, 0.66);
	paper *= 0.92 + 0.08 * noise(uv * 30.0);
	paper = mix(paper, vec3(0.62, 0.53, 0.38), smoothstep(0.35, 0.5, distance(uv, vec2(0.5)) ) * 0.35);
	// coffee ring
	float r = distance(uv, vec2(0.72 + hash(vec2(3.0)) * 0.1, 0.78));
	paper = mix(paper, vec3(0.55, 0.42, 0.28), smoothstep(0.012, 0.0, abs(r - 0.085)) * 0.35);
	float ink = 0.0;
	// margins: 0.12 .. 0.88 across, rows from 0.1 down
	if (uv.x > 0.12 && uv.x < 0.88 && uv.y > 0.1 && uv.y < 0.93) {
		float row_h = 0.028;
		float row = floor((uv.y - 0.1) / row_h);
		float in_row = fract((uv.y - 0.1) / row_h);
		bool title = row < 1.0;
		float line_len = title ? 0.42 : (0.62 + 0.26 * hash(vec2(row, 1.0)));
		if (row == 1.0 || row > 30.0) line_len = 0.0;
		if (mod(row, 9.0) == 8.0) line_len *= 0.35; // paragraph end
		float x = (uv.x - 0.12) / 0.76;
		if (x < line_len && in_row > 0.35 && in_row < 0.62) {
			float cw = 1.0 / 62.0;
			float ch = floor(x / cw);
			float word = hash(vec2(floor(ch / (3.0 + floor(hash(vec2(row, 7.0)) * 5.0))), row));
			float space = step(0.86, hash(vec2(ch, row + 9.0)));
			float glyph = step(0.25, noise(vec2(x * 520.0, in_row * 9.0 + row)));
			ink = (1.0 - space) * glyph * (0.75 + 0.25 * hash(vec2(ch, row)));
			ink *= step(0.07, word);
		}
		// a pencil strike through a few words
		if (hash(vec2(row, 21.0)) > 0.9 && abs(in_row - 0.48) < 0.06 && x > 0.2 && x < 0.2 + 0.3 * hash(vec2(row, 5.0)))
			ink = max(ink, 0.6);
	}
	vec3 col = mix(paper, vec3(0.08, 0.07, 0.07), ink * 0.85);
	ALBEDO = col;
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
	BACKLIGHT = vec3(0.25);
}
