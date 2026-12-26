shader_type particles;
render_mode keep_data;
// Snowflakes that really come down: each has its own weight, swings from side to side as it falls,
// and they all lean together when a gust goes by.
uniform vec3 area = vec3(17.0, 0.6, 17.0);  // where they start, either side of the middle
uniform float size_low = 0.5;
uniform float size_high = 1.3;
uniform float fall_low = 2.4;   // metres a second
uniform float fall_high = 3.9;
uniform float swing = 0.55;     // how far they swing
uniform vec2 wind = vec2(0.9, 0.35);

float rand(uint n) {
	n = (n << 13U) ^ n;
	n = n * (n * n * 15731U + 789221U) + 1376312589U;
	return float(n & 0x7fffffffU) / float(0x7fffffff);
}

void start() {
	uint n = NUMBER * 7U + RANDOM_SEED;
	float heavy = rand(n + 3U);
	CUSTOM = vec4(rand(n + 4U) * 6.2832, 0.0, mix(1.3, 2.6, rand(n + 5U)), mix(fall_low, fall_high, heavy));
	float size = mix(size_low, size_high, heavy * 0.7 + rand(n + 6U) * 0.3);
	TRANSFORM = mat4(1.0);
	TRANSFORM[0].xyz *= size;
	TRANSFORM[1].xyz *= size;
	TRANSFORM[2].xyz *= size;
	TRANSFORM[3].xyz = vec3(rand(n) * 2.0 - 1.0, rand(n + 1U) * 2.0 - 1.0, rand(n + 2U) * 2.0 - 1.0) * area;
	TRANSFORM = EMISSION_TRANSFORM * TRANSFORM;
	COLOR = vec4(1.0, 1.0, 1.0, mix(0.65, 1.0, heavy));
}

void process() {
	CUSTOM.y += DELTA;
	float t = CUSTOM.y * CUSTOM.z + CUSTOM.x;
	float gust = 0.6 + 0.4 * sin(TIME * 0.45 + TRANSFORM[3].x * 0.06) + 0.35 * sin(TIME * 1.1 + TRANSFORM[3].z * 0.09);
	VELOCITY = vec3(
		wind.x * gust + cos(t) * swing * CUSTOM.z * 0.6,
		-CUSTOM.w * (1.0 + 0.16 * sin(t * 2.0)),  // slower at the ends of each swing
		wind.y * gust + sin(t * 0.8) * swing * CUSTOM.z * 0.35);
}
