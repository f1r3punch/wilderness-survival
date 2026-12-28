shader_type canvas_item;
// Heavy eyelids: dark comes down from the top and up from the bottom, soft and curved.
uniform float shut = 0.0;  // 0 open, 1 closed
uniform float dim = 0.0;  // darker edges all the time

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float open = (1.0 - shut) * 1.75 - 0.35;  // how far from the middle the lids are
	float edge = open - 0.28 * p.x * p.x * shut;
	float dark = smoothstep(edge - 0.12, edge + 0.42, abs(p.y + 0.10 * shut)) * smoothstep(0.0, 0.12, shut);
	dark = max(dark, shut * shut * 0.92);
	float rim = dim * smoothstep(0.45, 1.35, length(p));
	COLOR = vec4(0.015, 0.012, 0.03, clamp(max(dark, rim), 0.0, 0.985));
}
