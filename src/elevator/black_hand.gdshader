// Operation 005: the black hands. Almost no albedo, a faint wet sheen so the lamp draws
// their outline, and a noise dissolve (the edge goes ash-grey just before it is eaten).
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform float dissolve : hint_range(0.0, 1.0) = 0.0;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i + vec3(0, 0, 0)), hash(i + vec3(1, 0, 0)), f.x),
	               mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
	           mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
	               mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n = noise(wpos * 90.0) * 0.6 + noise(wpos * 23.0) * 0.4;
	if (n < dissolve * 1.05 - 0.02) {
		discard;
	}
	float edge = smoothstep(0.06, 0.0, n - (dissolve * 1.05 - 0.02)) * step(0.001, dissolve);
	ALBEDO = mix(vec3(0.006, 0.006, 0.007), vec3(0.09, 0.088, 0.085), edge);
	ROUGHNESS = 0.42;
	SPECULAR = 0.35;
	// skin creases: a little roughness noise breaks the sheen
	ROUGHNESS += noise(wpos * 160.0) * 0.25;
}
