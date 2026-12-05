// Operation 005: the lighter's flame. A camera-facing (Y-axis billboard) teardrop of
// emitted light: blue at the root, a white-yellow core, an orange tip. It flickers, and
// leans with the hand's movement and with drafts (lean, from lighter.gd).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform float intensity = 1.0;
uniform vec2 lean = vec2(0.0);      // view-space x and depth lean, metres at the tip
uniform float seed = 0.0;

varying float tip;

void vertex() {
	// Y billboard: face the camera, keep the flame upright in world space
	vec3 cam_dir = normalize((INV_VIEW_MATRIX[3].xyz) - (MODEL_MATRIX[3].xyz));
	vec3 up = vec3(0.0, 1.0, 0.0);
	vec3 right = normalize(cross(up, cam_dir));
	float h = UV.y;   // 0 at the top of the quad, 1 at the root
	tip = 1.0 - h;
	float t = TIME * 11.0 + seed;
	float wob = sin(t) * 0.25 + sin(t * 2.3 + 1.7) * 0.15 + sin(t * 5.1) * 0.06;
	vec3 local = VERTEX;
	vec3 world = MODEL_MATRIX[3].xyz + right * local.x + up * local.y;
	float k = tip * tip;
	world += right * (lean.x + wob * 0.0025) * k * 4.0;
	world += cam_dir * lean.y * k * 4.0;
	world.y += sin(t * 1.7) * 0.0015 * k;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;          // x -1..1, y -1 (top) .. 1 (root)
	float y = p.y;
	// teardrop: widest a third of the way up from the root, pointed tip
	float w = mix(0.85, 0.0, smoothstep(0.5, -1.0, y)) * smoothstep(1.05, 0.55, y);
	float d = abs(p.x) / max(w, 0.001);
	float body = smoothstep(1.0, 0.55, d) * step(-1.0, y);
	float core = smoothstep(0.75, 0.0, d) * smoothstep(-0.6, 0.6, y);
	vec3 col = mix(vec3(1.0, 0.42, 0.08), vec3(1.0, 0.78, 0.38), smoothstep(-0.9, 0.3, y));
	col = mix(col, vec3(1.0, 0.95, 0.82), core);
	vec3 blue = vec3(0.12, 0.25, 1.0) * smoothstep(0.55, 0.95, y) * (1.0 - core);
	float a = body * intensity;
	ALBEDO = (col * a * 1.5 + blue * body * 0.9 * intensity);
	ALPHA = 1.0;
}
