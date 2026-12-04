// Found-footage sensor/lens model applied to the final frame.
// Order: lens (barrel distortion + lateral chroma) -> optics softness and
// in-camera sharpening -> sensor (luma-dependent temporal noise, coarse chroma
// noise) -> mild lens vignette. All effects are deliberately subtle.
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float k1 = 0.045;              // barrel distortion (r^2)
uniform float k2 = 0.012;              // barrel distortion (r^4)
uniform float chroma = 0.0012;         // lateral chromatic aberration at the corners
uniform float softness = 0.55;         // mip bias of the "lens" sample
uniform float sharpen = 0.35;          // in-camera unsharp mask
uniform float noise_luma = 0.045;      // sensor noise at mid-grey
uniform float noise_chroma = 0.018;
uniform float black_lift = 0.012;      // sensor black level (no crushed blacks)
uniform float vignette = 0.22;
uniform float frame_seed = 0.0;

float hash(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

// Approximate Gaussian from 4 uniforms (Irwin-Hall), mean 0, sd ~1.
float gnoise(vec2 px, float s) {
	float a = hash(vec3(px, s));
	float b = hash(vec3(px + 17.3, s + 3.1));
	float c = hash(vec3(px + 41.7, s + 7.7));
	float d = hash(vec3(px + 93.1, s + 11.9));
	return (a + b + c + d - 2.0) * 1.732;
}

vec2 distort(vec2 uv, float k_scale, float aspect) {
	vec2 c = uv - 0.5;
	c.x *= aspect;
	float r2 = dot(c, c);
	float f = 1.0 + k1 * k_scale * r2 + k2 * k_scale * r2 * r2;
	// rescale so the corners stay inside the frame (no black borders)
	float rc2 = 0.25 * (aspect * aspect + 1.0);
	float fc = 1.0 + k1 * k_scale * rc2 + k2 * k_scale * rc2 * rc2;
	c *= f / fc;
	c.x /= aspect;
	return c + 0.5;
}

void fragment() {
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	float aspect = res.x / res.y;
	vec2 uv = SCREEN_UV;
	vec2 cuv = uv - 0.5;
	float r = length(cuv * vec2(aspect, 1.0));

	// lens: per-channel distortion gives lateral chromatic aberration
	float ca = chroma * r * r * 40.0;
	vec2 uv_r = distort(uv, 1.0 + ca, aspect);
	vec2 uv_g = distort(uv, 1.0, aspect);
	vec2 uv_b = distort(uv, 1.0 - ca, aspect);
	vec3 col;
	col.r = textureLod(screen_tex, uv_r, softness).r;
	col.g = textureLod(screen_tex, uv_g, softness).g;
	col.b = textureLod(screen_tex, uv_b, softness).b;

	// in-camera sharpening (small-radius unsharp mask)
	vec3 blur = textureLod(screen_tex, uv_g, softness + 1.6).rgb;
	col = max(col + (col - blur) * sharpen, vec3(0.0));

	// sensor noise: stronger in dark/mid tones, temporal, slightly coarse
	float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
	float sigma = noise_luma * (0.35 + 1.6 * sqrt(max(luma, 0.0))) * (1.0 - 0.6 * smoothstep(0.55, 1.0, luma));
	vec2 px = floor(FRAGCOORD.xy);
	float n = gnoise(px, frame_seed) * 0.7 + gnoise(floor(px * 0.5), frame_seed + 5.0) * 0.45;
	vec2 cpx = floor(px / 3.0);
	vec3 cn = vec3(gnoise(cpx, frame_seed + 9.0), gnoise(cpx, frame_seed + 19.0), gnoise(cpx, frame_seed + 29.0));
	cn -= dot(cn, vec3(0.333));
	col += n * sigma + cn * noise_chroma * (1.0 - smoothstep(0.2, 0.7, luma));

	// sensor black level + lens vignette (cos^4-like, gentle)
	col = col * (1.0 - black_lift) + black_lift;
	float v = 1.0 - vignette * smoothstep(0.25, 1.05, r * 1.1);
	col *= v;
	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
