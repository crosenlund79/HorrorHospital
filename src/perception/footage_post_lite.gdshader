// Found-footage pass, reduced (Operation 009, graphics settings): the same lens and sensor
// model in outline at a fraction of the cost. One distorted sample of the frame (no
// mipmapped copy, no chromatic aberration, no in-camera sharpening), a single cheap noise
// term and the vignette. Uniform names match footage_post.gdshader.
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform float k1 = 0.045;
uniform float k2 = 0.012;
uniform float noise_luma = 0.045;
uniform float black_lift = 0.012;
uniform float vignette = 0.22;
uniform float frame_seed = 0.0;

float hash(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	float aspect = res.x / res.y;
	vec2 c = SCREEN_UV - 0.5;
	c.x *= aspect;
	float r2 = dot(c, c);
	float rc2 = 0.25 * (aspect * aspect + 1.0);
	float f = (1.0 + k1 * r2 + k2 * r2 * r2) / (1.0 + k1 * rc2 + k2 * rc2 * rc2);
	vec2 uv = vec2(c.x * f / aspect, c.y * f) + 0.5;
	vec3 col = texture(screen_tex, uv).rgb;
	float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
	float sigma = noise_luma * (0.35 + 1.6 * sqrt(max(luma, 0.0))) * (1.0 - 0.6 * smoothstep(0.55, 1.0, luma));
	float n = (hash(vec3(floor(FRAGCOORD.xy), frame_seed)) - 0.5) * 3.4;
	col += n * sigma;
	col = col * (1.0 - black_lift) + black_lift;
	col *= 1.0 - vignette * smoothstep(0.25, 1.05, sqrt(r2) * 1.1);
	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
