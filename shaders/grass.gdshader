shader_type spatial;
// A carpet of grass that follows the camera. Every clump finds its own place in the world here: how high the ground
// is, what colour it is, and whether anything grows there at all (see scripts/grass.gd). There is a lot of it, so
// everything is worked out once at each corner of a leaf, and hardly anything at every dot of the screen.
render_mode cull_disabled, world_vertex_coords, diffuse_lambert, specular_disabled;
#include "seasons.gdshaderinc"

uniform sampler2D heights : filter_linear, repeat_disable;
uniform sampler2D paints : filter_linear, repeat_disable;  // alpha is how much of the ground is grass
uniform sampler2D trims : filter_linear, repeat_disable;  // how high it may grow: nothing under floors, short round loose things
uniform vec4 lands;  // corner of the land (x, z), its width, and one over the squares along it
uniform vec4 middle;  // where the carpet is laid just now (x, z), and how far it goes
uniform vec4 tread;  // her feet (x, y, z), and how much she presses it down
uniform float tall = 0.34;

varying vec3 shade;

float ground(vec2 p) {
	return textureLod(heights, (p - lands.xy) / lands.z * (1.0 - lands.w) + lands.w * 0.5, 0.0).r;
}

void vertex() {
	vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float luck = season_hash(floor(root.xz * 37.0) + 5.0);
	float luck2 = season_hash(floor(root.zx * 41.0) + 17.0);
	vec2 p = root.xz + (vec2(luck, luck2) - 0.5) * 0.25;
	float high = 1.0 - smoothstep(middle.z - 7.0, middle.z, distance(p, middle.xy));
	vec4 here = vec4(0.0);
	float cut = 0.0;
	float wild = 0.0;
	// Nothing more is worked out for a clump that's too far off to show.
	if (high > 0.0) {
		here = textureLod(paints, (p - lands.xy) / lands.z * (1.0 - lands.w) + lands.w * 0.5, 0.0);
		cut = textureLod(trims, (p - lands.xy) / lands.z, 0.0).r;
		float amount = smoothstep(0.30, 0.95, here.a);
		wild = season_noise(p * 0.55 + 3.0);
		high *= tall * mix(0.65, 1.3, wild) * mix(0.8, 1.2, luck) * mix(1.0, 0.3, snow) * cut * mix(0.55, 1.0, amount);
		high *= step(luck2 * 0.9 + 0.04, amount * smoothstep(0.02, 0.30, cut));
	}
	if (high < 0.012) {
		VERTEX = root;  // all its corners in one place: nothing to draw
		shade = vec3(0.0);
		NORMAL = vec3(0.0, 1.0, 0.0);
	} else {
		float up = UV.y;
		float turn = luck * 6.283;
		vec3 own = VERTEX - root;
		vec2 across = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * own.xz;
		// Snow weighs the leaves down and leaves less of each one showing.
		vec3 v = vec3(across.x, own.y * high, across.y) * vec3(mix(1.0, 0.65, snow), 1.0, mix(1.0, 0.65, snow));

		vec2 way = vec2(0.82, 0.57);
		float gust = season_noise(p * 0.16 - way * TIME * 0.62);
		float push = (0.14 + 0.7 * smoothstep(0.35, 0.85, gust) + 0.1 * sin(TIME * 2.6 + luck * 6.3 + p.x * 1.7)) * mix(1.0, 0.3, snow);
		v.xz += way * push * up * up * high * 0.7;
		v.y -= push * push * up * up * high * 0.15;

		float floor_here = ground(p);
		vec2 from = p - tread.xz;
		float close = (1.0 - smoothstep(0.16, 0.52, length(from))) * tread.w * (1.0 - smoothstep(0.3, 0.7, abs(floor_here - tread.y)));
		v.xz += normalize(from + vec2(0.001)) * close * up * high * 0.95;
		v.y *= 1.0 - 0.62 * close;
		VERTEX = vec3(p.x + v.x, floor_here - 0.015 + v.y, p.y + v.z);

		float e = 0.5;
		vec3 n = normalize(vec3(ground(p - vec2(e, 0.0)) - ground(p + vec2(e, 0.0)), 2.0 * e, ground(p - vec2(0.0, e)) - ground(p + vec2(0.0, e))));
		NORMAL = normalize(n + vec3(across.x, 0.0, across.y) * up);

		vec3 paint = season_plain(here.rgb);
		vec3 c = season_ground(paint, p, season_green(paint)) * mix(0.92, 1.12, wild);
		c *= mix(0.5, 1.42, up) * mix(0.88, 1.12, luck2);
		c *= mix(vec3(1.0), mix(vec3(0.92, 1.02, 0.86), vec3(1.20, 1.08, 0.66), luck2), up * 0.6);
		c *= 1.0 - 0.20 * wet;
		if (snow > 0.0) {
			c = mix(c, vec3(0.60, 0.66, 0.76), season_snow(vec3(p.x, floor_here, p.y), 1.0, 0.0, 0.1) * mix(0.8, 0.97, up));
		}
		shade = c;
	}
}

void fragment() {
	ALBEDO = shade;
	// Godot turns the normal over on the back of a leaf; this turns it back, so both sides are lit like the ground.
	NORMAL = normalize(NORMAL * (FRONT_FACING ? 1.0 : -1.0));
	ROUGHNESS = 1.0;
}
