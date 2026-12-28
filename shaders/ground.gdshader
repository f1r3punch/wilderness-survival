shader_type spatial;
// The forest floor: the painted colours with grass or trodden earth over them, the cart road to the trader, and
// whatever the season and the weather do to it all.
#include "seasons.gdshaderinc"

uniform float snow_light = 1.0;  // how bright its glitter is
uniform sampler2D grass_paint : filter_linear_mipmap_anisotropic, repeat_enable;  // alpha is how high it stands
uniform sampler2D grass_bump : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_paint : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_bump : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 at;
varying float up;
varying vec3 across;  // along x and z on the ground, as the camera sees them
varying vec3 along;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = NORMAL.y;
	vec3 side = normalize(vec3(NORMAL.y, -NORMAL.x, 0.0));
	across = (MODELVIEW_MATRIX * vec4(side, 0.0)).xyz;
	along = (MODELVIEW_MATRIX * vec4(cross(side, NORMAL), 0.0)).xyz;
}

vec2 lean(vec3 map) {
	return map.xy * 2.0 - 1.0;
}

void fragment() {
	vec3 c = season_plain(COLOR.rgb);
	float under = COLOR.a;  // no snow on the bed of the river or the pond
	float green = season_green(c);
	vec2 p = at.xz;
	float cloud = season_noise(p * 0.45);
	float small = season_noise(p * 2.3 + 11.0);

	// Two sizes of each picture, turned against each other, so the eye finds no pattern.
	vec2 p2 = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * p;
	vec4 blades = mix(texture(grass_paint, p / 2.6), texture(grass_paint, p2 / 4.1), 0.45);
	vec4 earth = texture(dirt_paint, p / 3.1);
	vec4 earth2 = texture(dirt_paint, p2 / 5.3);
	float other = smoothstep(0.35, 0.65, cloud);
	earth = mix(earth, earth2, other);
	vec2 earth_lean = mix(lean(texture(dirt_bump, p / 3.1).xyz), lean(texture(dirt_bump, p2 / 5.3).xyz) * mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)), other);

	// The road: two wheel ruts with a ridge of grass between them, and ragged edges.
	float off = UV.x + (season_noise(vec2(UV.y * 0.55, 3.0)) - 0.5) * 0.30;
	float beside = abs(off);
	float rag = (small - 0.5) * 0.42 + (cloud - 0.5) * 0.35;
	float road = (1.0 - smoothstep(0.88, 1.22, beside + rag)) * smoothstep(0.05, 0.75, UV2.x + rag * 0.4);
	float middle = (1.0 - smoothstep(0.02, 0.27, beside + rag * 0.45 + (0.5 - blades.a) * 0.22)) * smoothstep(0.30, 0.62, season_noise(vec2(UV.y * 0.42, 9.0)) + small * 0.25) * smoothstep(1.5, 5.0, UV.y);
	float to_rut = (beside - 0.50) / 0.17;
	float rut = exp(-to_rut * to_rut) * road * (0.72 + 0.5 * season_noise(vec2(UV.y * 0.8, off * 2.0)));

	float bare = max(1.0 - green, road * (1.0 - 0.80 * middle));
	// Whichever stands higher shows at the edge, so stones poke out of the grass and grass out of the earth.
	float worn = smoothstep(-0.16, 0.16, (bare - 0.5) * 1.5 + (earth.a - blades.a) * 0.55);
	worn = mix(worn, 1.0, smoothstep(0.75, 1.0, bare));
	worn *= smoothstep(0.02, 0.22, bare);

	vec3 lawn = season_ground(c, p, green) * mix(0.90, 1.12, cloud);
	lawn *= mix(vec3(1.0), blades.rgb * 2.0, 0.80) * 0.80;
	vec3 soil = mix(c, vec3(0.265, 0.180, 0.105) * mix(0.82, 1.18, cloud), max(road, green));  // the road's own earth
	soil *= mix(vec3(1.0), earth.rgb * 2.0, 0.92);
	soil *= 1.0 - 0.34 * rut;
	soil *= 1.0 + 0.16 * road * exp(-pow((beside - 0.80) / 0.13, 2.0));  // dry crumbs pushed up beside the ruts
	c = mix(lawn, soil, worn);

	// Rain darkens the earth most, and stands in the ruts.
	float puddle = smoothstep(0.55, 0.95, wet) * smoothstep(0.52, 0.80, rut + (season_noise(vec2(UV.y * 0.6, 21.0)) - 0.5) * 0.7 - (earth.a - 0.5) * 0.7) * worn;
	c *= 1.0 - mix(0.26, 0.42, worn) * wet;
	c = mix(c, c * 0.45 + vec3(0.02, 0.026, 0.035), puddle);

	float white = season_snow(at, up, 0.55, 0.85) * under * (1.0 - 0.45 * rut * smoothstep(0.25, 0.6, earth.a));
	float dips = season_noise(p * 1.6);
	c = mix(c, mix(vec3(0.44, 0.52, 0.68), vec3(0.60, 0.65, 0.74), dips) * (1.0 - 0.14 * rut), white);
	float drops = season_drops(p, TIME) * (1.0 - white) * under;
	ALBEDO = c + drops * 0.16;

	vec2 tip = mix(lean(texture(grass_bump, p / 2.6).xyz) * 0.55, earth_lean * 0.75, worn);
	float side = sign(off) * road * 0.55 * (exp(-pow((beside - 0.34) / 0.10, 2.0)) - exp(-pow((beside - 0.68) / 0.10, 2.0)));  // the walls of the ruts
	vec2 e = vec2(dFdx(UV.x), dFdy(UV.x));  // which way "off the road" is on the ground
	vec2 px = dFdx(p);
	vec2 py = dFdy(p);
	float det = px.x * py.y - px.y * py.x;
	vec2 out_way = abs(det) > 1e-9 ? vec2(e.x * py.y - e.y * px.y, e.y * px.x - e.x * py.x) / det : vec2(0.0);
	tip += clamp(out_way, vec2(-1.2), vec2(1.2)) * side;
	tip *= (1.0 - 0.75 * white) * (1.0 - 0.9 * puddle);
	NORMAL = normalize(NORMAL + (normalize(across) * tip.x - normalize(along) * tip.y) * vec3(1.0));
	AO = mix(1.0, mix(0.55, 1.0, smoothstep(0.1, 0.7, mix(blades.a, earth.a, worn))), 1.0 - white);
	AO_LIGHT_AFFECT = 0.35;

	// Snow glitters: single grains that catch the light as you move past.
	float sparkle = 0.0;
	if (white > 0.3) {
		vec2 g = p * 26.0;
		vec2 grain = floor(g);
		float h = season_hash(grain);
		float facing = fract(h * 57.0 + dot(CAMERA_POSITION_WORLD.xz, vec2(0.21, 0.17)) + TIME * 0.05);
		sparkle = step(0.965, h) * smoothstep(0.07, 0.0, abs(facing - 0.5)) * smoothstep(0.42, 0.08, length(fract(g) - 0.5)) * white * smoothstep(34.0, 14.0, -VERTEX.z);
	}
	ROUGHNESS = mix(mix(1.0, 0.92 - 0.12 * earth.a, worn), mix(0.55, 0.06, puddle), wet * (1.0 - white) * max(smoothstep(0.45, 0.75, dips), puddle));
	EMISSION = vec3(0.85, 0.93, 1.0) * sparkle * snow_light;
}
