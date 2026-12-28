shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

#include "seasons.gdshaderinc"

global uniform float ice;  // how frozen the pond is, 0 to 1

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 shallow_color : source_color = vec3(0.30, 0.72, 0.68);
uniform vec3 deep_color : source_color = vec3(0.05, 0.24, 0.40);
uniform vec3 foam_color : source_color = vec3(0.95, 0.97, 0.90);

uniform vec3 swimmer = vec3(0.0);  // where she's swimming (x and z), and how much she is: she isn't a shore

varying vec3 world_pos;

float wave(vec2 p) {
	return sin(p.x * 2.1 + TIME * 1.3) * 0.5
		+ sin(p.y * 2.7 - TIME * 1.1) * 0.35
		+ sin((p.x + p.y) * 4.3 + TIME * 2.0) * 0.15;
}

// Thin bright lines where big plates of ice have cracked: how near the edge between two of them this is.
float cracks(vec2 p) {
	vec2 cell = floor(p);
	float a = 9.0;
	float b = 9.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			vec2 c = cell + vec2(float(x), float(y));
			float d = distance(p, c + 0.5 + 0.42 * (vec2(season_hash(c), season_hash(c + 19.0)) * 2.0 - 1.0));
			if (d < a) {
				b = a;
				a = d;
			} else if (d < b) {
				b = d;
			}
		}
	}
	return b - a;
}

float hash(vec2 c) {
	return fract(sin(dot(c, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += wave(world_pos.xz) * 0.025 * (1.0 - smoothstep(0.1, 0.6, ice));
}

void fragment() {
	float raw = texture(depth_tex, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	float gap = VERTEX.z - behind.z / behind.w;
	float depth = gap < -0.05 ? 1.5 : max(gap, 0.0);  // something in front of the water is not a shore

	vec2 p = world_pos.xz;
	float e = 0.12;
	vec3 n = normalize(vec3(
		(wave(p - vec2(e, 0.0)) - wave(p + vec2(e, 0.0))) * 0.12,
		1.0,
		(wave(p - vec2(0.0, e)) - wave(p + vec2(0.0, e))) * 0.12));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

	float hers = swimmer.z * (1.0 - smoothstep(1.15, 1.6, distance(p, swimmer.xy)));
	vec3 col = mix(shallow_color, deep_color, smoothstep(0.1, 1.6, depth));
	col = mix(col, mix(shallow_color, deep_color, 0.55), hers * (1.0 - smoothstep(0.7, 1.4, depth)));

	float edge = 1.0 - smoothstep(0.0, 0.28, depth + sin(p.x * 6.0 + p.y * 5.0 + TIME * 2.0) * 0.04);
	float ring = smoothstep(0.75, 1.0, sin(depth * 18.0 - TIME * 2.5)) * (1.0 - smoothstep(0.2, 0.75, depth));
	float foam = clamp(edge + ring * 0.6, 0.0, 1.0);
	foam = mix(foam, 0.55 * (1.0 - smoothstep(0.0, 0.035, depth)), hers);  // only a thin line where she meets the water

	// Scattered twinkles: a few random spots that fade in and out at different times.
	vec2 g = p * 3.2;
	vec2 cell = floor(g);
	float h = hash(cell);
	vec2 spot = vec2(hash(cell + 17.0), hash(cell + 43.0)) * 0.6 + 0.2;
	vec2 d = fract(g) - spot;
	float star = smoothstep(0.16, 0.0, abs(d.x) * 0.5 + abs(d.y) * 2.0);
	float glint = step(0.82, h) * star * pow(max(sin(TIME * 2.2 + h * 90.0), 0.0), 10.0);

	foam = clamp(foam + season_drops(p, TIME) * 0.55, 0.0, 1.0);

	ALBEDO = mix(col, foam_color, foam);
	ROUGHNESS = 0.08;
	METALLIC = 0.1;
	EMISSION = vec3(1.0, 0.85, 0.55) * glint * 3.0 + foam_color * foam * 0.08;
	ALPHA = clamp(smoothstep(0.0, 0.9, depth) * 0.35 + 0.55 - 0.20 * hers * (1.0 - smoothstep(0.6, 1.3, depth)) + foam, 0.0, 1.0);

	// The pond freezes from the shore inward.
	if (ice > 0.0) {
		float rough = season_noise(p * 1.4) * 0.6 + season_noise(p * 5.0) * 0.4;
		float hard = smoothstep(0.0, 0.18, ice * 1.9 - smoothstep(0.0, 1.4, depth) * 0.7 - rough * 0.35);
		vec3 sheet = mix(vec3(0.42, 0.66, 0.78), vec3(0.24, 0.48, 0.64), smoothstep(0.2, 1.5, depth));
		sheet = mix(sheet, vec3(0.70, 0.85, 0.92), smoothstep(0.45, 0.85, rough) * 0.55);
		float big = cracks(p * 0.62 + (season_noise(p * 2.0) - 0.5) * 0.35);
		float small = cracks(p * 1.7 + 4.0);
		sheet = mix(sheet, vec3(0.93, 0.98, 1.0), smoothstep(0.045, 0.0, big) * 0.85);
		sheet = mix(sheet, vec3(0.85, 0.95, 1.0), smoothstep(0.03, 0.0, small) * step(0.55, season_noise(p * 0.8 + 7.0)) * 0.45);
		// Powder blown into drifts on top.
		float drift = smoothstep(0.52, 0.80, season_noise(p * vec2(0.55, 0.9) + 3.0) * 0.75 + rough * 0.3) * smoothstep(0.1, 0.8, snow);
		sheet = mix(sheet, vec3(0.90, 0.94, 0.99), drift * 0.9);
		ALBEDO = mix(ALBEDO, sheet, hard);
		EMISSION *= 1.0 - hard;
		ROUGHNESS = mix(ROUGHNESS, mix(0.22, 0.85, drift), hard);
		ALPHA = mix(ALPHA, 0.97, hard);
		NORMAL = normalize(mix(NORMAL, normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz), hard));
	}
}
