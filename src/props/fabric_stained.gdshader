shader_type spatial;
// Old fire blanket: a tiling wool weave (UV in metres x weave_scale) under a non-tiling
// stain map that spans the whole blanket (UV / blanket_size): water stains, soot towards
// the edges, tide lines.
render_mode cull_disabled;

uniform sampler2D weave_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D weave_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D weave_rough : hint_roughness_gray, filter_linear_mipmap, repeat_enable;
uniform sampler2D stains : filter_linear_mipmap, repeat_disable;
uniform float weave_scale = 2.2;
uniform vec2 blanket_size = vec2(2.1, 1.7);

void fragment() {
	vec2 wuv = UV * weave_scale;
	vec3 a = texture(weave_albedo, wuv).rgb;
	vec3 st = texture(stains, UV / blanket_size).rgb;
	a = mix(a, a * vec3(0.72, 0.6, 0.44), st.r * 0.8);          // water stain
	a = mix(a, a * vec3(0.55, 0.45, 0.33), st.b * 0.6);         // tide lines
	a = mix(a, vec3(0.06, 0.055, 0.05), st.g * 0.85);           // soot
	ALBEDO = a * (FRONT_FACING ? 1.0 : 0.6);
	NORMAL_MAP = texture(weave_normal, wuv).rgb;
	NORMAL_MAP_DEPTH = 1.2;
	ROUGHNESS = clamp(texture(weave_rough, wuv).r + 0.1, 0.0, 1.0);
	SPECULAR = 0.3;
}
