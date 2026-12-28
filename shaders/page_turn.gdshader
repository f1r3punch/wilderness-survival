shader_type canvas_item;
render_mode unshaded;
// One page of the camp journal, bent as it turns. It sits on a CanvasGroup, so what is written on the page bends with it.

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform float lift = 0.0; // 0 lies flat, 1 stands straight up from the fold
uniform float fold = 0.0; // where the fold is, across the page
uniform float side = 1.0; // 1 for a page right of the fold, -1 for one left of it
uniform vec2 page = vec2(535.0, 586.0);

varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float angle = clamp(lift, 0.0, 1.0) * PI * 0.5;
	float c = max(cos(angle), 0.0005);
	float s = sin(angle);
	float p = (at.x - fold) * side / page.x;
	// The outer edge is pulled up first, so the paper curves.
	float b = 0.42 * c * s;
	float reach = c - b;
	float u = b < 0.0001 ? p / c : (c - sqrt(max(c * c - 4.0 * b * p, 0.0))) / (2.0 * b);
	float tall = 1.0 + 0.09 * s * clamp(u, 0.0, 1.0);
	vec2 from = vec2(fold + side * u * page.x, page.y * 0.5 + (at.y - page.y * 0.5) / tall);
	// How far one menu pixel is on the real screen.
	vec2 step_ = vec2(dFdx(SCREEN_UV.x) / dFdx(at.x), dFdy(SCREEN_UV.y) / dFdy(at.y));
	vec4 ink = textureLod(screen_texture, SCREEN_UV + (from - at) * step_, 0.0);
	if (ink.a > 0.0001) {
		ink.rgb /= ink.a;
	}
	ink.rgb *= 1.0 - s * mix(0.42, 0.10, clamp(u, 0.0, 1.0));
	bool on = p >= 0.0 && p <= reach && from.y >= 0.0 && from.y <= page.y;
	// Its shadow on the page underneath.
	float inside = step(0.0, at.y) * step(at.y, page.y) * step(0.0, p) * step(p, 1.0);
	float shade = inside * 0.38 * s * exp(-max(p - reach, 0.0) * 5.0);
	COLOR = on ? ink : vec4(0.10, 0.05, 0.02, shade);
}
