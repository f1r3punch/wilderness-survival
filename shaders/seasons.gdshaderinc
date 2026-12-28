// What the seasons and the weather do to every surface. Weather (scripts/weather.gd) sets these.
global uniform float snow;          // how much lies on the ground, 0 to 1
global uniform float rain;          // how hard it's raining now, 0 to 1
global uniform float wet;           // how damp everything is, 0 to 1
global uniform vec4 season_grass;   // colour the grass turns, and how much of it does
global uniform vec4 season_leaf;    // the same for the leaves of trees that lose them

float season_hash(vec2 c) {
	// No sin() here: some graphics cards round it differently from one square to the next, which showed as hard edges.
	vec3 p = fract(c.xyx * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float season_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(season_hash(i), season_hash(i + vec2(1.0, 0.0)), f.x),
		mix(season_hash(i + vec2(0.0, 1.0)), season_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// How green a colour is: 0 for earth, sand and stone, 1 for grass.
float season_green(vec3 c) {
	return clamp((c.g - max(c.r, c.b)) / max(c.g, 0.001) * 5.0, 0.0, 1.0);
}

// The colours painted on the ground are kept the way a screen shows them; light needs them plain.
vec3 season_plain(vec3 c) {
	return mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

// The ground's own colour at a spot, turned by the season.
vec3 season_ground(vec3 c, vec2 p, float green) {
	float bright = dot(c, vec3(0.3, 0.6, 0.1));
	return mix(c, season_grass.rgb * bright * 4.0, season_grass.a * green * (0.75 + 0.5 * season_noise(p * 0.35)));
}

// How much snow lies here. `up` is how level the surface is.
float season_snow(vec3 at, float up, float low, float high) {
	// Bent and turned layers, so the edges of a patch wander instead of following a grid.
	vec2 p = at.xz + 0.55 * vec2(season_noise(at.xz * 1.3 + 7.0), season_noise(at.zx * 1.3 + 19.0));
	float patches = season_noise(mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * p * 0.8) * 0.62
			+ season_noise(mat2(vec2(0.28, 0.96), vec2(-0.96, 0.28)) * p * 2.1) * 0.28 + season_noise(mat2(vec2(0.92, -0.39), vec2(0.39, 0.92)) * p * 5.0) * 0.10;
	float lies = smoothstep(patches * 0.75, patches * 0.75 + 0.25, snow);
	return lies * smoothstep(low, high, up + (patches - 0.5) * 0.15);
}

// Little rings where raindrops land.
float season_drops(vec2 p, float time) {
	float all = 0.0;
	for (int i = 0; i < 2; i++) {
		vec2 g = p * (1.7 + float(i) * 0.7) + float(i) * 5.3;
		vec2 cell = floor(g);
		float h = season_hash(cell + float(i) * 31.0);
		float t = fract(time * 1.3 + h * 7.0);
		float turn = floor(time * 1.3 + h * 7.0);
		vec2 spot = 0.25 + 0.5 * vec2(season_hash(cell + turn), season_hash(cell + turn + 9.0));
		float d = length(fract(g) - spot);
		all += smoothstep(0.045, 0.0, abs(d - t * 0.24)) * (1.0 - t) * step(season_hash(cell + turn + 3.0), rain * 0.9);
	}
	return all;
}
