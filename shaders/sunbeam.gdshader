shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// A shaft of light: a strip that runs from the ground toward the sun and always turns its flat side to you.
uniform vec3 toward = vec3(0.0, 1.0, 0.0);  // which way the sun is
uniform vec4 tint : source_color = vec4(1.0, 0.85, 0.6, 1.0);
uniform float strength = 1.0;

varying float own;
varying float near;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	float wide = length(MODEL_MATRIX[0].xyz);
	float tall = length(MODEL_MATRIX[1].xyz);
	vec3 at = foot + toward * VERTEX.y * tall;
	vec3 side = normalize(cross(toward, CAMERA_POSITION_WORLD - at));
	at += side * VERTEX.x * wide * (1.0 + 0.5 * VERTEX.y);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	own = INSTANCE_CUSTOM.x;
	near = distance(at, CAMERA_POSITION_WORLD);
}

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float up = 1.0 - UV.y;
	float soft = pow(max(1.0 - x * x, 0.0), 2.0);
	// Finer strands inside it that slide past each other.
	float strands = 0.86 + 0.14 * sin(x * 4.0 + own * 40.0 + TIME * 0.25) * sin(x * 6.5 - TIME * 0.17 + own * 17.0);
	float ends = smoothstep(0.0, 0.22, up) * (1.0 - smoothstep(0.35, 1.0, up));
	ALBEDO = tint.rgb * soft * strands * ends * COLOR.a * strength * 0.36 * smoothstep(5.0, 11.0, near);
}
