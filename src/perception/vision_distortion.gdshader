shader_type canvas_item;
// Wooziness: blur, drifting double vision, slow warp and a darkening edge.
// Drawn on its own CanvasLayer below the found-footage layer, so it reads the same
// whether found footage is on or off.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform float time_s = 0.0;
// Operation 014: 0 = blurred all over; 1 = the centre of the view stays nearly sharp (the
// eyes fix on something) while the edges keep the blur, the ghost and the tunnel.
uniform float focus : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	float a = amount;
	// slow, uneven warp
	vec2 w = vec2(sin(uv.y * 6.0 + time_s * 0.9) + sin(uv.y * 2.3 - time_s * 0.4),
				  cos(uv.x * 5.0 - time_s * 0.7) + sin(uv.x * 1.7 + time_s * 0.5));
	uv += w * 0.0045 * a;
	// blur via mip level, plus a ghost image drifting sideways
	vec2 d = (SCREEN_UV - 0.5) * vec2(1.6, 1.0);
	float centre = focus * (1.0 - smoothstep(0.06, 0.5, length(d)));
	float lod = a * mix(3.2, 0.35, centre);
	vec2 ghost = vec2(sin(time_s * 0.55), cos(time_s * 0.37) * 0.35) * 0.018 * a;
	vec3 c = textureLod(screen_tex, uv, lod).rgb;
	vec3 g = textureLod(screen_tex, uv + ghost, lod + 0.6).rgb;
	c = mix(c, g, 0.42 * smoothstep(0.0, 0.5, a) * (1.0 - 0.85 * centre));
	// tunnel: darker, blurrier edges
	float v = smoothstep(0.35, 1.05, length(d));
	vec3 edge = textureLod(screen_tex, uv, lod + 1.5).rgb;
	c = mix(c, edge, v * a);
	c *= 1.0 - v * 0.55 * a;
	COLOR = vec4(c, 1.0);
}
