shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Raindrops and snowflakes. None of them come into a house.
global uniform vec4 shelter;  // where the camper is indoors, and how far round to keep dry
uniform vec4 tint : source_color = vec4(0.8, 0.9, 1.0, 0.4);
uniform float round_ = 0.0;  // 0 = a streak, 1 = a flake
uniform float light = 1.0;   // dimmer at night
uniform float close = 0.0;   // 1 = soft and allowed near the camera

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (distance(at.xz, shelter.xz) < shelter.w) {
		discard;
	}
	vec2 p = UV * 2.0 - 1.0;
	float streak = (1.0 - p.x * p.x) * smoothstep(1.0, 0.2, abs(p.y));
	float flake = smoothstep(1.0, mix(0.25, -0.2, close), length(p));
	// By day each flake has a soft blue rim, or it would be lost against the snow on the ground.
	float rim = round_ * smoothstep(0.35, 0.9, length(p)) * smoothstep(0.4, 1.0, light);
	ALBEDO = mix(tint.rgb, vec3(0.42, 0.55, 0.80), rim) * light;
	ALPHA = tint.a * COLOR.a * mix(streak, flake, round_) * smoothstep(mix(5.0, 3.0, close), mix(11.0, 6.0, close), -VERTEX.z);  // not right in your face
}
