shader_type spatial;
// Skin of the player's body (MPFB/MakeHuman diffuse texture): subsurface scattering,
// fine pore and crease relief, and an oilier, smoother sheen where skin is thinner.
render_mode cull_back, depth_draw_opaque;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D pore_noise : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float pore_scale = 70.0;
uniform float pore_strength = 0.35;
uniform float roughness_base : hint_range(0.0, 1.0) = 0.58;
uniform float sss_strength : hint_range(0.0, 1.0) = 0.38;
// colder, slightly mottled tint in the low light of the ward
uniform float mottle = 0.06;

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb * tint.rgb;
	float m = texture(pore_noise, UV * 7.0).r;
	c *= 1.0 - mottle * (m - 0.5);
	ALBEDO = c;
	vec3 n = texture(pore_noise, UV * pore_scale).rgb;
	NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), n, pore_strength);
	ROUGHNESS = clamp(roughness_base + (texture(pore_noise, UV * pore_scale * 0.37).g - 0.5) * 0.18, 0.3, 0.9);
	SPECULAR = 0.42;
	// Operation 009: subsurface scattering and transmittance only in Forward+ (the Mobile
	// renderer of Godot 4.6.3 fails to compile this material with them)
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	SSS_STRENGTH = sss_strength;
	SSS_TRANSMITTANCE_COLOR = vec4(1.0, 0.36, 0.24, 1.0);
	SSS_TRANSMITTANCE_DEPTH = 0.18;
	SSS_TRANSMITTANCE_BOOST = 0.12;
#endif
}
