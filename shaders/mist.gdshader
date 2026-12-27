shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Low mist: a flat drifting layer that thins out at its edges and where the ground comes up through it.
#include "seasons.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec4 tint : source_color = vec4(0.9, 0.85, 0.85, 1.0);
uniform float strength = 1.0;

varying vec3 at;
varying float own;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	own = INSTANCE_CUSTOM.x;
}

void fragment() {
	float raw = texture(depth_tex, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	float gap = VERTEX.z - behind.z / behind.w;
	vec2 p = at.xz * 0.34 + own * 31.0;
	mat2 turned = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	p += 0.6 * vec2(season_noise(p * 1.7 + TIME * 0.05), season_noise(p.yx * 1.7 + 9.0));  // curls it
	float cloud = season_noise(p + vec2(TIME * 0.09, TIME * 0.03)) * 0.55 + season_noise(turned * p * 2.1 - vec2(TIME * 0.06, -TIME * 0.08)) * 0.30
			+ season_noise(turned * turned * p * 4.3 + TIME * 0.05) * 0.15;
	float edge = 1.0 - smoothstep(0.25, 1.0, length(UV * 2.0 - 1.0));
	ALBEDO = tint.rgb;
	ALPHA = clamp(smoothstep(0.22, 0.85, cloud) * edge * COLOR.a * strength * 0.72 * smoothstep(0.0, 0.7, gap), 0.0, 0.7);
}
