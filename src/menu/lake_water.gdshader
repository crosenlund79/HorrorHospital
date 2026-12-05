shader_type spatial;
// The menu's lake at night: dark, almost still water that mirrors the lit cabin and the
// sky (screen-space reflections), with slow wind ripples and the pocking of light rain.
render_mode cull_back;

uniform sampler2D ripples : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rain_pocks : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 deep_colour : source_color = vec3(0.004, 0.006, 0.008);
uniform float ripple_strength = 0.18;
uniform float rain_strength = 0.12;

void fragment() {
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 uv = w.xz;
	vec3 n1 = texture(ripples, uv * 0.035 + vec2(TIME * 0.006, TIME * 0.004)).xyz;
	vec3 n2 = texture(ripples, uv * 0.06 - vec2(TIME * 0.004, -TIME * 0.007)).xyz;
	// rain: a fine pattern that jumps about, so the surface keeps breaking up
	vec2 j = vec2(floor(TIME * 6.0) * 0.137, floor(TIME * 6.0) * 0.291);
	vec3 r = texture(rain_pocks, uv * 0.9 + j).xyz;
	vec3 n = normalize(mix(vec3(0.5, 0.5, 1.0), (n1 + n2) * 0.5, ripple_strength * 2.0) * 2.0 - 1.0);
	n = normalize(n + (r * 2.0 - 1.0) * rain_strength);
	NORMAL_MAP = n * 0.5 + 0.5;
	ALBEDO = deep_colour;
	ROUGHNESS = 0.06;
	METALLIC = 0.0;
	SPECULAR = 0.7;
}
