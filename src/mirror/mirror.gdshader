shader_type spatial;
// Old silvered glass. The reflection (rendered by PlanarMirror's reflected camera) is
// emitted, so lighting, exposure and the found-footage look apply to it like to the rest
// of the scene. Age: silvering lost from the edges inwards and in scattered spots (dark
// backing shows through), finger smudges and grime that soften and dull the image.

render_mode diffuse_burley, specular_schlick_ggx, cull_back;

uniform sampler2D reflection : filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec2 size_m = vec2(1.0, 0.6);
uniform float reflectance = 0.8;
uniform float desilver = 0.5;
uniform float grime = 0.35;

void fragment() {
	vec2 m = UV * size_m;
	vec2 e = min(UV, 1.0 - UV) * size_m;
	float edge = min(e.x, e.y);
	float n1 = texture(noise_tex, m * 0.8 + vec2(0.21, 0.63)).r;
	float n2 = texture(noise_tex, m * 3.5 + vec2(0.37, 0.11)).g;
	float n3 = texture(noise_tex, m * 11.0 + vec2(0.71, 0.29)).b;

	// silvering lost: a ragged front creeping in from the frame, plus isolated spots
	float reach = desilver * (0.015 + 0.09 * n1 + 0.04 * n2);
	float lost = 1.0 - smoothstep(reach - 0.004, reach + 0.006, edge);
	float spots = smoothstep(0.80, 0.86, n2 * 0.55 + n3 * 0.55) * desilver;
	lost = clamp(max(lost, spots), 0.0, 1.0);
	float tarnish = smoothstep(reach + 0.03, reach, edge) * (1.0 - lost);

	// smudges and grime: duller and slightly blurred reflection
	float smudge = smoothstep(0.55, 0.95, texture(noise_tex, m * 1.6 + vec2(0.5, 0.2)).g + 0.25 * n3) * grime;
	vec2 ruv = vec2(1.0 - UV.x, UV.y);
	vec3 refl = texture(reflection, ruv).rgb;
	if (smudge > 0.02) {
		vec2 o = vec2(0.004 / size_m.x, 0.004 / size_m.y) * (1.0 + 2.0 * smudge);
		vec3 blur = (texture(reflection, ruv + vec2(o.x, 0.0)).rgb + texture(reflection, ruv - vec2(o.x, 0.0)).rgb
				+ texture(reflection, ruv + vec2(0.0, o.y)).rgb + texture(reflection, ruv - vec2(0.0, o.y)).rgb) * 0.25;
		refl = mix(refl, blur, smudge);
	}
	vec3 silver = mix(vec3(1.0), vec3(0.93, 0.88, 0.78), tarnish * 0.8 + 0.15);
	EMISSION = refl * reflectance * (1.0 - lost) * silver * (1.0 - 0.3 * smudge);
	// what is not reflected: dark glass, brown-black backing where the silver is gone,
	// a pale film of grime that catches the light
	ALBEDO = mix(vec3(0.015), vec3(0.06, 0.045, 0.03), lost) + vec3(0.05, 0.047, 0.043) * smudge;
	ROUGHNESS = mix(0.05, 0.6, smudge);
	SPECULAR = 0.5;
	METALLIC = 0.0;
}
