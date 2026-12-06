// Subtle highlight of a small interactable part (a door handle, a pull cord, a lever,
// a button): a faint warm rim drawn additively over the object's own material
// (material_overlay). With focus_radius > 0 only the part of the mesh within that radius
// of focus (mesh space) is lit, e.g. the handle of a door's hardware, not its hinges.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform vec3 tint : source_color = vec3(1.0, 0.92, 0.78);
uniform vec3 focus = vec3(0.0);
uniform float focus_radius = 0.0;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	float mask = 1.0;
	if (focus_radius > 0.0) {
		mask = 1.0 - smoothstep(focus_radius * 0.6, focus_radius, length(local_pos - focus));
	}
	ALBEDO = tint * (0.012 + rim * 0.16) * strength * mask;
}
