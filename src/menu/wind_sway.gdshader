shader_type spatial;
// Foliage and reeds moving in the wind: the higher up the mesh (0..1 in model space), the
// more it sways; each instance has its own phase. Colour from the vertex colours.
render_mode cull_disabled;

uniform float sway = 0.02;
uniform float speed = 0.7;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float phase = origin.x * 0.37 + origin.z * 0.21;
	float h = clamp(VERTEX.y, 0.0, 1.0);
	float bend = h * h;
	float gust = 0.6 + 0.4 * sin(TIME * 0.31 + origin.x * 0.02);
	VERTEX.x += (sin(TIME * speed + phase) * 0.7 + sin(TIME * speed * 2.3 + phase * 1.7) * 0.3) * sway * bend * gust;
	VERTEX.z += sin(TIME * speed * 0.8 + phase * 1.3) * sway * 0.5 * bend * gust;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
