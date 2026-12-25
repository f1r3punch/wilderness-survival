shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;

uniform vec3 tint : source_color = vec3(0.25, 0.50, 0.22);
uniform float strength = 0.06;

void vertex() {
	vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = max((MODEL_MATRIX * vec4(VERTEX, 1.0)).y - root.y, 0.0);
	float phase = root.x * 0.7 + root.z * 0.9;
	VERTEX.x += sin(TIME * 1.4 + phase) * strength * h;
	VERTEX.z += cos(TIME * 1.1 + phase) * strength * 0.6 * h;
}

void fragment() {
	ALBEDO = tint * COLOR.rgb;
	ROUGHNESS = 0.95;
}
