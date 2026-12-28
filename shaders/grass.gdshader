shader_type spatial;
// A carpet of grass that follows the camera. Every clump finds its own place in the world here: how high the ground
// is, what colour it is, and whether anything grows there at all (see scripts/grass.gd).
render_mode cull_disabled, world_vertex_coords;
#include "seasons.gdshaderinc"

uniform sampler2D heights : filter_linear, repeat_disable;
uniform sampler2D paints : filter_linear, repeat_disable;  // alpha is how much of the ground is grass
uniform sampler2D trims : filter_linear, repeat_disable;  // how high it may grow: nothing under floors, short round loose things
uniform vec4 lands;  // corner of the land (x, z), its width, and one over the squares along it
uniform vec4 middle;  // where the carpet is laid just now (x, z), and how far it goes
uniform vec4 tread;  // her feet (x, y, z), and how much she presses it down
uniform float tall = 0.33;

varying vec3 paint;
varying vec3 world;
varying vec3 upright;
varying vec4 blade;  // how far up the blade, luck, snow, how green

float ground(vec2 p) {
	return textureLod(heights, (p - lands.xy) / lands.z * (1.0 - lands.w) + lands.w * 0.5, 0.0).r;
}

void vertex() {
	vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float luck = season_hash(floor(root.xz * 37.0) + 5.0);
	float luck2 = season_hash(floor(root.zx * 41.0) + 17.0);
	vec2 p = root.xz + (vec2(luck, luck2) - 0.5) * 0.12;
	vec2 uv = (p - lands.xy) / lands.z * (1.0 - lands.w) + lands.w * 0.5;
	vec4 here = textureLod(paints, uv, 0.0);
	float cut = textureLod(trims, (p - lands.xy) / lands.z, 0.0).r;
	paint = season_plain(here.rgb);
	float amount = smoothstep(0.30, 0.95, here.a);

	// Tall patches and short ones, with a few clumps that outgrow the rest.
	float wild = season_noise(p * 0.55 + 3.0);
	float high = tall * mix(0.58, 1.34, wild) * mix(0.75, 1.25, luck) * (1.0 + 0.75 * step(0.955, luck2) * smoothstep(0.35, 0.6, wild));
	high *= mix(1.0, 0.42, snow) * cut * mix(0.55, 1.0, amount);
	high *= step(luck2 * 0.9 + 0.04, amount * smoothstep(0.02, 0.30, cut));
	high *= 1.0 - smoothstep(middle.z - 4.0, middle.z, distance(p, middle.xy));

	float up = UV.y;
	float turn = luck * 6.283;
	vec3 own = VERTEX - root;
	vec2 across = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * own.xz;
	float spread = mix(0.75, 1.0, luck2);
	vec3 v = vec3(across.x * spread, own.y * high, across.y * spread) * step(0.012, high);

	// The wind comes in long waves you can see run over the grass.
	vec2 way = vec2(0.82, 0.57);
	float gust = season_noise(p * 0.16 - way * TIME * 0.62);
	float flutter = sin(TIME * 2.6 + luck * 6.3 + p.x * 1.7) * 0.5 + sin(TIME * 4.1 + luck2 * 6.3) * 0.25;
	float push = (0.16 + 0.75 * smoothstep(0.35, 0.85, gust) + 0.12 * flutter) * mix(1.0, 0.3, snow);
	v.xz += way * push * up * up * high * 0.75;
	v.y -= push * push * up * up * high * 0.16;

	float floor_here = ground(p);
	// Pressed down and away from her legs.
	vec2 from = p - tread.xz;
	float close = (1.0 - smoothstep(0.16, 0.52, length(from))) * tread.w * (1.0 - smoothstep(0.3, 0.7, abs(floor_here - tread.y)));
	v.xz += normalize(from + vec2(0.001)) * close * up * high * 0.95;
	v.y *= 1.0 - 0.62 * close;

	float e = 0.5;
	upright = normalize(vec3(ground(p - vec2(e, 0.0)) - ground(p + vec2(e, 0.0)), 2.0 * e, ground(p - vec2(0.0, e)) - ground(p + vec2(0.0, e))));
	world = vec3(p.x + v.x, floor_here - 0.015 + v.y, p.y + v.z);
	VERTEX = world;
	// Lit almost like the ground it stands on, so it reads as one soft carpet and not as a thousand sticks.
	upright = normalize(upright + vec3(across.x, 0.0, across.y) * 1.6 * up + vec3(way.x, 0.0, way.y) * push * 0.22 * up);
	NORMAL = upright;
	upright = (VIEW_MATRIX * vec4(upright, 0.0)).xyz;
	float lies = season_snow(vec3(p.x, floor_here, p.y), 1.0, 0.0, 0.1);
	blade = vec4(up, luck, lies, season_green(paint));
}

void fragment() {
	float up = blade.x;
	vec3 c = season_ground(paint, world.xz, blade.w) * mix(0.90, 1.12, season_noise(world.xz * 0.45));
	c *= mix(0.42, 1.30, smoothstep(0.0, 0.95, up)) * mix(0.84, 1.16, blade.y);
	c *= mix(vec3(1.0), mix(vec3(0.92, 1.02, 0.86), vec3(1.20, 1.08, 0.66), blade.y), up * 0.7);  // sunnier at the tips
	c *= 1.0 - 0.20 * wet;
	c = mix(c, vec3(0.60, 0.66, 0.76), blade.z * smoothstep(0.05, 0.75, up) * 0.88);
	ALBEDO = c;
	NORMAL = normalize(upright);
	ROUGHNESS = mix(0.88, 0.62, wet);
	SPECULAR = 0.25;
	BACKLIGHT = c * 0.35 * up;
	AO = mix(0.45, 1.0, up);
	AO_LIGHT_AFFECT = 0.25;
}
