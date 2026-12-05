shader_type spatial;
// Spiders and cockroaches (tools/blender/build_props.py): legs are animated in the vertex
// shader. COLOR.r = leg index / 8 (1 = body), COLOR.g = 0 at the body .. 1 at the foot.
// The script advances gait_phase with the distance walked; gait_amount fades the legs to
// rest when the creature stops.
render_mode cull_back;

instance uniform float gait_phase = 0.0;
instance uniform float gait_amount = 0.0;
instance uniform vec3 tint = vec3(0.1, 0.075, 0.06);
uniform float stride = 0.007;
uniform float lift = 0.004;

void vertex() {
	if (COLOR.r < 0.99) {
		float leg = floor(COLOR.r * 8.0 + 0.5);
		float side = mod(leg, 2.0);           // 0 left, 1 right
		float pair = floor(leg / 2.0);
		float off = mod(pair, 2.0) * PI + side * PI;   // alternating tetrapod gait
		float ph = gait_phase + off;
		float w = COLOR.g * gait_amount;
		VERTEX.z += sin(ph) * stride * w;
		VERTEX.y += max(0.0, cos(ph)) * lift * w;
	}
}

void fragment() {
	ALBEDO = tint * mix(1.0, 0.75, COLOR.g);
	ROUGHNESS = 0.38;
	SPECULAR = 0.55;
}
