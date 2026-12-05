// Subtle highlight of the interactable the player is looking at: a faint warm rim and a
// barely-there lift, drawn additively over the object's own material (material_overlay).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform vec3 tint : source_color = vec3(1.0, 0.92, 0.78);

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.6);
	ALBEDO = tint * (0.03 + rim * 0.2) * strength;
}
