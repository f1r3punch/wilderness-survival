shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Butterflies, and dragonflies with four narrow wings. INSTANCE_CUSTOM: phase, beats, how far they beat, 1 = dragonfly.
uniform float light = 1.0;

varying vec4 own;
varying vec3 tint;

void vertex() {
	own = INSTANCE_CUSTOM;
	tint = COLOR.rgb;
	float beat = own.x + TIME * own.y;
	float lift = mix(0.55 + 0.85 * sin(beat), sin(beat) * own.z, own.w);
	float side = abs(VERTEX.x);
	float way = sign(VERTEX.x);
	VERTEX.x = way * side * cos(lift) * mix(1.0, 1.25, own.w);
	VERTEX.y += side * sin(lift);
	VERTEX.z *= mix(1.7, 2.1, own.w);
}

void fragment() {
	vec2 p = vec2(UV.x, UV.y);  // x out along the wing, y from the front to the back
	float shape;
	vec3 c = tint;
	if (own.w > 0.5) {
		float fore = length((p - vec2(0.48, 0.30)) / vec2(0.52, 0.075));
		float hind = length((p - vec2(0.44, 0.47)) / vec2(0.47, 0.085));
		float tail = max(p.x / 0.055, abs(p.y - 0.52) / 0.48);
		float head = length((p - vec2(0.0, 0.14)) / vec2(0.09, 0.07));
		float body = min(tail, head);
		shape = min(min(fore, hind), body);
		c = body < 1.0 ? tint * 0.85 : mix(vec3(0.80, 0.92, 0.98), tint, 0.25);
	} else {
		float fore = length((p - vec2(0.46, 0.30)) / vec2(0.50, 0.30 - 0.06 * p.x));
		float hind = length((p - vec2(0.34, 0.70)) / vec2(0.36, 0.27));
		float body = max(p.x / 0.07, abs(p.y - 0.48) / 0.32);
		float wing = min(fore, hind);
		shape = min(wing, body);
		c = mix(tint, tint * 0.30, smoothstep(0.70, 0.86, wing));
		c = mix(c, vec3(1.0), smoothstep(0.05, 0.03, distance(p, vec2(0.80, 0.24))) * 0.8);
		c = body < 1.0 ? vec3(0.13, 0.09, 0.08) : c;
	}
	if (shape > 1.0) {
		discard;
	}
	ALBEDO = c * light;
}
