shader_type spatial;
// The same leaves as sway.gdshader, faded so the camper behind them can be seen.
render_mode cull_back, diffuse_lambert_wrap, depth_draw_always;

#include "seasons.gdshaderinc"

uniform float turns = 0.0;  // 1 for leaves that change colour in autumn
uniform float grassy = 0.0;  // 1 for grass, which snow presses down
varying vec3 at;
varying vec3 root_at;

uniform vec3 tint : source_color = vec3(0.25, 0.50, 0.22);
uniform float strength = 0.06;
uniform float fade = 0.38;

void vertex() {
	vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = max((MODEL_MATRIX * vec4(VERTEX, 1.0)).y - root.y, 0.0);
	float phase = root.x * 0.7 + root.z * 0.9;
	VERTEX.y *= 1.0 - 0.45 * grassy * snow;
	VERTEX.x += sin(TIME * 1.4 + phase) * strength * h;
	VERTEX.z += cos(TIME * 1.1 + phase) * strength * 0.6 * h;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	root_at = root;
}

void fragment() {
	vec3 c = tint * COLOR.rgb;
	float bright = dot(c, vec3(0.3, 0.6, 0.1));
	float own = season_hash(floor(root_at.xz * 3.0));  // no two trees turn quite the same
	vec3 leaf = mix(season_leaf.rgb, season_leaf.rgb * vec3(1.05, 1.75, 1.3), own);
	c = mix(c, leaf * bright * 2.6, season_leaf.a * turns * (0.6 + 0.4 * season_noise(at.xz * 1.3 + at.y)) * season_green(c));
	c = mix(c, season_grass.rgb * bright * 4.0, season_grass.a * grassy);
	c *= 1.0 - 0.16 * wet;
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	c = mix(c, vec3(0.57, 0.62, 0.71), season_snow(at, mix(up, 0.6, grassy * 0.7), 0.15, 0.6) * mix(0.92, 0.6, grassy));
	ALBEDO = c;
	ROUGHNESS = 0.95;
	ALPHA = fade;
}
