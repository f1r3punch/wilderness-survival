shader_type canvas_item;
// Red round the edges of the screen, and the colours behind it going grey, when the camper is badly hurt.
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float strength = 0.0;
uniform float pale = 0.0;
uniform float ice = 0.0;

// Ice crystals: straight-edged patches, finer and finer.
float crystals(vec2 p) {
	float best = 9.0;
	float next = 9.0;
	vec2 cell = floor(p);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = cell + vec2(float(x), float(y));
			vec2 spot = c + fract(sin(vec2(dot(c, vec2(127.1, 311.7)), dot(c, vec2(269.5, 183.3)))) * 43758.5453);
			float d = length(p - spot);
			if (d < best) { next = best; best = d; } else if (d < next) { next = d; }
		}
	}
	return 1.0 - smoothstep(0.0, 0.22, next - best);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = pow(clamp(length(p * vec2(0.98, 0.90)) * 0.93, 0.0, 1.35), 2.8);
	// Wavy, so it looks soft rather than like a frame.
	edge *= 0.9 + 0.1 * sin(p.x * 7.0 + TIME) * sin(p.y * 6.0 - TIME * 0.7);
	vec3 seen = texture(screen, SCREEN_UV).rgb;
	float grey = dot(seen, vec3(0.3, 0.59, 0.11));
	seen = mix(seen, vec3(grey), pale * (0.45 + 0.55 * clamp(edge, 0.0, 1.0)));
	float red = clamp(edge * strength * 1.05, 0.0, 0.9);
	vec3 out_ = mix(seen, vec3(0.52, 0.015, 0.02), red);
	if (ice > 0.0) {
		vec2 q = p * vec2(16.0, 9.0);
		float lines = crystals(q * 0.55) * 0.55 + crystals(q * 1.7) * 0.35;
		float near = clamp(max(pow(abs(p.x), 5.0), pow(abs(p.y), 5.0)) * 1.1 + edge * 0.18, 0.0, 1.0);
		float frost = clamp(near * (0.55 + lines) * ice * 1.15, 0.0, 0.92);
		out_ = mix(out_, vec3(0.84, 0.93, 1.0), frost);
	}
	COLOR = vec4(out_, 1.0);
}
