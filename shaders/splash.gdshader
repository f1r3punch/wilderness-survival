shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// A raindrop landing: a little crown of drops that jumps up and falls back.
uniform float light = 1.0;

varying float age;
varying float own;

void vertex() {
	age = INSTANCE_CUSTOM.x;
	own = INSTANCE_CUSTOM.y;
	// Stands upright and turns to face you.
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 side = normalize(vec3(CAMERA_POSITION_WORLD.z - at.z, 0.0, at.x - CAMERA_POSITION_WORLD.x));
	float size = length(MODEL_MATRIX[0].xyz);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at + (side * VERTEX.x + vec3(0.0, VERTEX.y, 0.0)) * size, 1.0)).xyz;
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float all = 0.0;
	for (int i = 0; i < 5; i++) {
		float k = float(i) - 2.0;
		float out_ = k * 0.38 + sin(own * 9.0 + k * 2.0) * 0.12;
		float high = (0.95 - abs(k) * 0.16) * 3.2 * age * (1.0 - age);
		vec2 d = (p - vec2(out_ * age * 1.25, 0.05 + high)) / vec2(0.075, 0.11);
		all += smoothstep(1.0, 0.45, length(d));
	}
	float ring = smoothstep(0.20, 0.0, abs(length(p / vec2(0.9, 0.20)) - age)) * 0.5;
	ALBEDO = vec3(0.82, 0.91, 1.0) * light;
	ALPHA = clamp(all + ring, 0.0, 1.0) * (1.0 - age * age) * 0.75 * step(0.001, age);
}
