shader_type canvas_item;
// Red round the edges of the screen, and the colours behind it going grey, when the camper is badly hurt.
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float strength = 0.0;
uniform float pale = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = pow(clamp(length(p * vec2(0.98, 0.90)) * 0.93, 0.0, 1.35), 2.8);
	// Wavy, so it looks soft rather than like a frame.
	edge *= 0.9 + 0.1 * sin(p.x * 7.0 + TIME) * sin(p.y * 6.0 - TIME * 0.7);
	vec3 seen = texture(screen, SCREEN_UV).rgb;
	float grey = dot(seen, vec3(0.3, 0.59, 0.11));
	seen = mix(seen, vec3(grey), pale * (0.45 + 0.55 * clamp(edge, 0.0, 1.0)));
	float red = clamp(edge * strength * 1.05, 0.0, 0.9);
	COLOR = vec4(mix(seen, vec3(0.52, 0.015, 0.02), red), 1.0);
}
