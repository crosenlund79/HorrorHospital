// A hairline outline round a large interactable (a door leaf, a crib): the mesh is
// drawn again, back faces only, grown a few millimetres outward from the centre of its
// bounding box, so only a thin rim shows beyond its silhouette. The surface itself is
// never lit. Drawn additively (material_overlay).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_front, shadows_disabled, fog_disabled;

uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform vec3 tint : source_color = vec3(1.0, 0.9, 0.74);
uniform vec3 box_centre = vec3(0.0);
uniform vec3 box_half = vec3(0.5);
// metres added on each side
uniform float width = 0.007;

void vertex() {
	vec3 d = VERTEX - box_centre;
	VERTEX = box_centre + d * (box_half + vec3(width)) / max(box_half, vec3(0.001));
}

void fragment() {
	ALBEDO = tint * 0.13 * strength;
}
