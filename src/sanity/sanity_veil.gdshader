// Operation 011 (C004): the low-sanity veil. A darkening, desaturating vignette that
// breathes slowly and unevenly, and a slight flattening of the centre. "level" 0..1.
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform float level = 0.0;

void fragment() {
	vec3 col = texture(screen_tex, SCREEN_UV).rgb;
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 c = SCREEN_UV - 0.5;
	c.x *= res.x / res.y;
	float r = length(c);
	// slow, uneven breathing (about 7 s), never quite regular
	float breath = 0.5 + 0.5 * sin(TIME * 0.9 + sin(TIME * 0.37) * 1.3);
	float reach = mix(0.95, 0.5, level) - breath * 0.06 * level;
	float edge = smoothstep(reach, reach + 0.55, r);
	float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
	vec3 grey = vec3(luma);
	// edges: lose colour, then light
	col = mix(col, grey, edge * level * 0.85);
	col *= 1.0 - edge * level * (0.55 + 0.15 * breath);
	// centre: a touch less contrast and colour overall
	col = mix(col, vec3(luma), level * 0.18);
	col = mix(col, vec3(0.5 * luma + 0.02), level * 0.06);
	COLOR = vec4(col, 1.0);
}
