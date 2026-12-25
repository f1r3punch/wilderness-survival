shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
// Flowing water. UV.x = metres across, UV.y = metres downstream.
// Vertex colour: red = how foamy, alpha = fade (used where the river meets the pond).

uniform float speed = 1.6;
uniform float steepness = 0.0;  // 0 = river, 1 = waterfall
uniform vec3 shallow_color : source_color = vec3(0.30, 0.72, 0.68);
uniform vec3 deep_color : source_color = vec3(0.10, 0.40, 0.52);
uniform vec3 foam_color : source_color = vec3(0.95, 0.97, 0.93);
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

float hash(vec2 c) {
	return fract(sin(dot(c, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float raw = texture(depth_tex, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	float gap = VERTEX.z - behind.z / behind.w;
	float depth = gap < -0.05 ? 1.0 : max(gap, 0.0);  // something in front of the water is not a shore

	vec2 flow = vec2(UV.x, UV.y - TIME * speed);
	// Long streaks running with the current.
	float streaks = noise(flow * vec2(4.5, 0.75)) * 0.65 + noise(flow * vec2(9.0, 1.6) + 7.0) * 0.35;
	float ripple = noise(flow * vec2(2.2, 1.8) + 3.0);

	float shore = (1.0 - smoothstep(0.0, 0.16, depth + (ripple - 0.5) * 0.08)) * (1.0 - steepness);
	float lines = smoothstep(0.66, 0.80, streaks) * mix(0.35, 0.8, steepness);
	float splash = COLOR.r * smoothstep(0.25, 0.65, streaks + COLOR.r * 0.35);
	float foam = clamp(shore + lines + splash, 0.0, 1.0);

	vec3 col = mix(shallow_color, deep_color, mix(smoothstep(0.05, 0.6, depth), streaks * 0.5, steepness));
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4((ripple - 0.5) * 0.35, 0.0, (streaks - 0.5) * 0.35, 0.0)).xyz);
	ALBEDO = mix(col, foam_color, foam);
	EMISSION = foam_color * foam * 0.06;
	ROUGHNESS = mix(0.12, 0.6, foam);
	ALPHA = clamp(0.72 + foam * 0.3 + steepness * 0.15, 0.0, 1.0) * COLOR.a;
}
