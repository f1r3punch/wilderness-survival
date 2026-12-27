shader_type particles;
render_mode keep_data;
// Petals and leaves: they tumble as they fall, slip from side to side and go with the gusts.
uniform vec3 area = vec3(15.0, 2.5, 15.0);
uniform vec2 fall = vec2(0.6, 1.0);
uniform float swing = 0.6;
uniform vec2 wind = vec2(0.85, 0.30);

float rand(uint n) {
	n = (n << 13U) ^ n;
	n = n * (n * n * 15731U + 789221U) + 1376312589U;
	return float(n & 0x7fffffffU) / float(0x7fffffff);
}

void start() {
	uint n = NUMBER * 11U + RANDOM_SEED;
	CUSTOM = vec4(rand(n + 4U) * 6.2832, 0.0, mix(1.0, 2.1, rand(n + 5U)), rand(n + 3U));
	TRANSFORM = mat4(1.0);
	TRANSFORM[3].xyz = vec3(rand(n) * 2.0 - 1.0, rand(n + 1U) * 2.0 - 1.0, rand(n + 2U) * 2.0 - 1.0) * area;
	TRANSFORM = EMISSION_TRANSFORM * TRANSFORM;
	COLOR = vec4(rand(n + 6U), rand(n + 7U), 0.0, 0.0);
}

void process() {
	CUSTOM.y += DELTA;
	float t = CUSTOM.y * CUSTOM.z + CUSTOM.x;
	float gust = 0.7 + 0.5 * sin(TIME * 0.5 + TRANSFORM[3].x * 0.08) + 0.35 * sin(TIME * 1.3 + TRANSFORM[3].z * 0.11);
	VELOCITY = vec3(
		wind.x * gust + cos(t) * swing,
		-mix(fall.x, fall.y, CUSTOM.w) * (1.0 + 0.45 * sin(t * 2.0)),
		wind.y * gust + sin(t * 0.7) * swing * 0.6);
	// Rocking one way while it turns the other.
	float a = sin(t) * 1.1 + 0.5;
	float b = t * (0.6 + CUSTOM.w);
	float size = 0.7 + 0.6 * COLOR.y;
	vec3 x = vec3(cos(b), 0.0, -sin(b));
	vec3 y = vec3(sin(b) * sin(a), cos(a), cos(b) * sin(a));
	TRANSFORM[0].xyz = x * size;
	TRANSFORM[1].xyz = y * size;
	TRANSFORM[2].xyz = cross(x, y) * size;
	COLOR.a = smoothstep(0.0, 0.08, CUSTOM.y / LIFETIME) * (1.0 - smoothstep(0.88, 1.0, CUSTOM.y / LIFETIME));
}
