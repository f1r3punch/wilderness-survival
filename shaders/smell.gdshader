shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// A ribbon of bad smell: it stands upright facing the camera, sways like a snake and fades at both ends.

instance uniform float beat = 0.0;
instance uniform float strength = 1.0;

void vertex() {
	// Turn to the camera, but stay upright.
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 look = CAMERA_POSITION_WORLD - at;
	look.y = 0.0;
	look = normalize(look + vec3(0.0001, 0.0, 0.0));
	vec3 side = cross(vec3(0.0, 1.0, 0.0), look);
	float size = length(MODEL_MATRIX[1].xyz);
	float up = 1.0 - UV.y;
	float sway = sin(up * 9.0 - TIME * 2.6 + beat) * (0.03 + 0.10 * up) + 0.04 * sin(TIME * 0.9 + beat * 3.0) * up;
	vec3 world = at + (side * (VERTEX.x + sway) + vec3(0.0, VERTEX.y, 0.0)) * size;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	float up = 1.0 - UV.y;
	float wide = mix(0.42, 0.24, up);
	float body = smoothstep(wide, wide * 0.25, abs(UV.x - 0.5) * 2.0);
	// Thicker and thinner patches climb it.
	float puffs = 0.62 + 0.38 * sin(up * 13.0 - TIME * 3.1 + beat * 2.0);
	float ends = smoothstep(0.0, 0.18, up) * smoothstep(1.0, 0.45, up);
	float comes = 0.55 + 0.45 * sin(TIME * 0.8 + beat * 1.9);
	ALBEDO = mix(vec3(0.42, 0.52, 0.10), vec3(0.70, 0.80, 0.32), up);
	ALPHA = body * puffs * ends * comes * 0.62 * strength;
}
