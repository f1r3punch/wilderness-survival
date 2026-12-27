shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// A petal or a leaf, cut out of a square. None of them come into a house.
global uniform vec4 shelter;
uniform float leaf = 0.0;  // 0 = a petal, 1 = a leaf
uniform float light = 1.0;
uniform vec4 color_1 : source_color = vec4(1.0);
uniform vec4 color_2 : source_color = vec4(1.0);
uniform vec4 color_3 : source_color = vec4(1.0);

varying vec3 at;
varying vec4 own;
varying float lit;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	own = COLOR;
	lit = 0.72 + 0.28 * abs(normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float petal = length(vec2(p.x * (1.35 + 0.5 * p.y), p.y)) + smoothstep(0.35, 0.0, abs(p.x)) * smoothstep(-0.6, -1.0, p.y) * 0.5;
	// Pointed at both ends, with a wavy edge.
	float half_ = 0.52 * pow(max(cos(p.y * 1.5708), 0.0), 0.8) * (1.0 + 0.16 * sin(p.y * 16.0));
	float blade = abs(p.x) / max(half_, 0.001);
	float shape = mix(petal, blade, leaf);
	if (shape > 0.95 || own.a < 0.5 || distance(at.xz, shelter.xz) < shelter.w) {
		discard;
	}
	vec3 c = own.x < 0.34 ? color_1.rgb : own.x < 0.67 ? color_2.rgb : color_3.rgb;
	c *= 1.0 - leaf * 0.30 * smoothstep(0.12, 0.0, abs(p.x));  // the rib
	ALBEDO = c * lit * light;
}
