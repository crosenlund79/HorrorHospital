shader_type spatial;
// Faded green enamel of an old portable typewriter: sun-faded patches, grime in the
// low spots, a soft satin sheen, and small chips where bare dark metal shows through.
// Procedural (object-space value noise), so no texture is needed.

uniform vec3 paint : source_color = vec3(0.30, 0.40, 0.33);
uniform vec3 faded : source_color = vec3(0.47, 0.53, 0.45);
uniform vec3 grime : source_color = vec3(0.12, 0.13, 0.10);
uniform vec3 metal : source_color = vec3(0.16, 0.16, 0.16);

varying vec3 opos;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i + vec3(0, 0, 0)), hash(i + vec3(1, 0, 0)), f.x),
			mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
			mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		s += a * vnoise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return s;
}

void vertex() {
	opos = VERTEX;
}

void fragment() {
	float fade = smoothstep(0.35, 0.75, fbm(opos * 18.0));
	float dirt = smoothstep(0.5, 0.8, fbm(opos * 55.0 + 3.0));
	float chip = smoothstep(0.78, 0.8, fbm(opos * 140.0 + 7.0));
	vec3 c = mix(paint, faded, fade * 0.55);
	c = mix(c, grime, dirt * 0.35);
	c = mix(c, metal, chip);
	ALBEDO = c;
	ROUGHNESS = mix(0.42 + fade * 0.25 + dirt * 0.2, 0.35, chip);
	METALLIC = chip * 0.8;
	SPECULAR = 0.45;
}
