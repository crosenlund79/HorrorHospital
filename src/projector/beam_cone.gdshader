// Operation 009: the projector's beam as faint light in the air when volumetric fog is off
// (Performance Mode and lower settings): an additive cone from the lens to the wall,
// brightest along its axis and towards the lens. Volumetric fog draws the real beam.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 tint : source_color = vec3(1.0, 0.9, 0.72);
uniform float energy = 0.0;

void fragment() {
	float facing = abs(dot(NORMAL, VIEW));
	float core = facing * facing;
	// UV.y runs from the lens (top of the cylinder) to the wall
	float fall = mix(1.0, 0.3, UV.y);
	ALBEDO = tint * energy * core * fall;
}
