shader_type canvas_item;
// Operation 006: looking through the direct-vision finder of an early-1900s folding camera.
// A small, bright, slightly barrel-distorted window with soft rounded corners in darkness
// (the eye at the finder), a little chromatic fringe and fall-off towards its edges, and
// the finder's own old glass: soft dust motes, a hair, a faint scratch. Nothing digital.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform float aspect = 1.7778;
uniform vec2 half_size = vec2(0.6, 0.43);
uniform float corner = 0.09;
uniform float barrel = 0.07;
uniform float fringe = 0.006;
uniform float warmth = 0.3;
uniform float seed = 3.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + seed) * 43758.5453); }

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 orig = texture(screen_tex, uv).rgb;
	vec2 c = uv - 0.5;
	vec2 ca = vec2(c.x * aspect, c.y);
	// the window: a rounded rectangle, a touch wobbly (hand-cut mask)
	vec2 q = abs(ca) - (half_size - corner);
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner;
	d += sin(ca.x * 23.0 + seed) * 0.0015 + sin(ca.y * 31.0) * 0.0012;
	float inside = 1.0 - smoothstep(-0.012, 0.01, d);
	// the image: barrel-distorted, fringed at the edges
	float r2 = dot(ca, ca);
	vec2 duv = 0.5 + c * (1.0 - barrel * r2);
	vec2 dir = c * fringe * (0.4 + r2 * 2.0);
	vec3 col = vec3(texture(screen_tex, duv + dir).r, texture(screen_tex, duv).g, texture(screen_tex, duv - dir).b);
	// old glass: a little milky, warm and lower in contrast
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, vec3(l) * vec3(1.06, 1.0, 0.86), warmth);
	col = col * 0.94 + 0.012;
	col *= mix(0.5, 1.0, smoothstep(0.0, -0.3, d));
	// dust motes on the finder's lens: soft, out-of-focus dark spots
	vec2 g = ca * 11.0;
	vec2 cell = floor(g);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 cc = cell + vec2(float(i), float(j));
			float h = hash(cc);
			if (h > 0.83) {
				vec2 p = cc + vec2(hash(cc + 7.1), hash(cc + 3.3));
				float rr = 0.06 + hash(cc + 1.7) * 0.18;
				col *= 1.0 - 0.32 * (1.0 - smoothstep(0.0, rr, length(g - p)));
			}
		}
	}
	// a hair across one corner and a fine scratch
	float hair = abs(ca.y - 0.24 - 0.05 * sin(ca.x * 9.0 + 1.3) - 0.3 * (ca.x - 0.32));
	col *= 1.0 - 0.55 * (1.0 - smoothstep(0.0, 0.0022, hair)) * step(0.22, ca.x) * step(ca.x, 0.55);
	float scr = abs(ca.x + 0.18 + 0.02 * sin(ca.y * 5.0));
	col += 0.05 * (1.0 - smoothstep(0.0, 0.0012, scr)) * step(-0.3, ca.y) * step(ca.y, 0.1);
	// the dark eyepiece round the window, with a faint glint on the metal edge
	vec3 outside = vec3(0.006, 0.0055, 0.005) + vec3(0.05, 0.045, 0.04) * exp(-pow(d / 0.01, 2.0));
	vec3 vf = mix(outside, col, inside);
	COLOR = vec4(mix(orig, vf, amount), 1.0);
}
