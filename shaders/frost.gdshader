shader_type spatial;
render_mode depth_draw_never, cull_back;
// Laid over stones, logs and roofs in winter: snow on everything that faces up.
#include "seasons.gdshaderinc"

varying vec3 at;
varying float up;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
}

void fragment() {
	ALBEDO = vec3(0.58, 0.63, 0.72);
	ROUGHNESS = 0.95;
	ALPHA = season_snow(at, up, 0.32, 0.64) * 0.96;
}
