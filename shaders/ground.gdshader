shader_type spatial;
// The forest floor: the painted colours, plus whatever the season and the weather do to them.
#include "seasons.gdshaderinc"

varying vec3 at;
varying float up;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = NORMAL.y;
}

void fragment() {
	vec3 c = mix(pow((COLOR.rgb + vec3(0.055)) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	float green = season_green(c);
	float bright = dot(c, vec3(0.3, 0.6, 0.1));
	c = mix(c, season_grass.rgb * bright * 4.0, season_grass.a * green * (0.75 + 0.5 * season_noise(at.xz * 0.35)));
	c *= 1.0 - 0.30 * wet;
	float under = COLOR.a;  // no snow on the bed of the river or the pond
	float white = season_snow(at, up, 0.55, 0.85) * under;
	float dips = season_noise(at.xz * 1.6);
	c = mix(c, mix(vec3(0.44, 0.52, 0.68), vec3(0.60, 0.65, 0.74), dips), white);
	float drops = season_drops(at.xz, TIME) * (1.0 - white) * under;
	ALBEDO = c + drops * 0.16;
	ROUGHNESS = mix(1.0, 0.55, wet * (1.0 - white) * smoothstep(0.45, 0.75, dips));
}
