// Farmed land, painted by field_mosaic.gd: r = grazed, g = hay, b = grain,
// a = tone of the strip, below a half: furrows along tended_along, above: across.
// Needs season.gdshaderinc and LAND_SIZE.
uniform sampler2D tended_tex : repeat_disable, filter_linear, hint_default_black;
uniform float tended = 0.0;  // 0 = this place has no such picture
uniform vec2 tended_along = vec2(0.0, 1.0);

const float FURROW = 0.85;  // metres from furrow to furrow

vec4 tended_at(vec2 xz) {
	return tended > 0.5 ? textureLod(tended_tex, xz / LAND_SIZE + 0.5, 0.0) : vec4(0.0);
}

// 0-1, the same for a whole strip.
float strip_tone(float a) {
	return clamp((a > 0.5 ? a - 0.55 : a) / 0.45, 0.0, 1.0);
}

// 0 = bottom of a furrow, 1 = ridge.
float furrow_at(vec2 xz, float a) {
	vec2 across = a > 0.5 ? tended_along : vec2(-tended_along.y, tended_along.x);
	return 0.5 + 0.5 * sin(dot(xz, across) * 6.2832 / FURROW);
}

// Pasture is short and yellow-green, hay dense and blue-green, gold before the
// harvest. Grain: dark earth with the first shoots in spring, ripe in summer, stubble in autumn.
// Each strip belongs to somebody else: sown, mown and dunged on other days.
vec3 tended_color(vec3 meadow, vec4 kind) {
	float tone = strip_tone(kind.a);
	// Whoever tends his land makes it even: fewer wild patches than in the free meadow.
	vec3 even = by_season(vec3(0.050, 0.116, 0.023), vec3(0.058, 0.102, 0.020), vec3(0.078, 0.096, 0.025), vec3(0.150, 0.130, 0.068));
	meadow = mix(meadow, even, 0.62 * max(kind.r, kind.g));
	meadow *= mix(vec3(1.0), mix(vec3(1.40, 1.16, 0.84), vec3(1.72, 1.30, 0.78), tone) , kind.r * (1.0 - season.w * 0.6));
	vec3 hay = by_season(vec3(0.62, 0.90, 0.94), vec3(1.30, 1.06, 0.80), vec3(0.92, 1.10, 0.80), vec3(0.95));
	meadow *= mix(vec3(1.0), hay * mix(vec3(0.62, 0.78, 0.92), vec3(1.75, 1.28, 0.80), tone), kind.g);
	vec3 grain = by_season(vec3(0.128, 0.104, 0.046), vec3(0.310, 0.225, 0.070), vec3(0.215, 0.160, 0.070), vec3(0.120, 0.088, 0.052));
	// Some strips are already green, winter grain sown in autumn.
	grain = mix(grain, by_season(vec3(0.070, 0.165, 0.030), vec3(0.260, 0.235, 0.080), vec3(0.150, 0.120, 0.060), vec3(0.090, 0.100, 0.050)), step(0.75, tone));
	return mix(meadow, grain * (0.72 + 1.2 * meadow.g + 0.35 * tone), kind.b * 0.92);
}

float tended_height(vec2 xz, vec4 kind) {
	float tone = strip_tone(kind.a);
	float rows = mix(1.0, 0.35 + 0.65 * furrow_at(xz, kind.a), kind.b);
	return rows * (1.0 - 0.52 * kind.r + kind.g * (dot(season, vec4(0.12, 0.18, -0.25, -0.10)) - 0.30 * tone)
			+ kind.b * dot(season, vec4(mix(-0.74, -0.35, step(0.75, tone)), 0.30, -0.65, -0.70)));
}
