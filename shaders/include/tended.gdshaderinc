// Farmed land, painted by field_mosaic.gd: r = grazed, g = hay, a = tone of the strip,
// b = ploughed: no gravel in the bare earth there. Its strips and crops: fields.gdshader.
// Needs season.gdshaderinc and LAND_SIZE.
uniform sampler2D tended_tex : repeat_disable, filter_linear, hint_default_black;
uniform float tended = 0.0;  // 0 = this place has no such picture

vec4 tended_at(vec2 xz) {
	return tended > 0.5 ? textureLod(tended_tex, xz / LAND_SIZE + 0.5, 0.0) : vec4(0.0);
}

// Pasture is short and yellow-green, hay dense and blue-green, gold before the
// harvest.
// Each strip belongs to somebody else: mown and dunged on other days.
vec3 tended_color(vec3 meadow, vec4 kind) {
	// Whoever tends his land makes it even: fewer wild patches than in the free meadow.
	vec3 even = by_season(vec3(0.050, 0.116, 0.023), vec3(0.058, 0.102, 0.020), vec3(0.078, 0.096, 0.025), vec3(0.150, 0.130, 0.068));
	meadow = mix(meadow, even, 0.62 * max(kind.r, kind.g));
	meadow *= mix(vec3(1.0), mix(vec3(1.40, 1.16, 0.84), vec3(1.72, 1.30, 0.78), kind.a) , kind.r * (1.0 - season.w * 0.6));
	vec3 hay = by_season(vec3(0.62, 0.90, 0.94), vec3(1.30, 1.06, 0.80), vec3(0.92, 1.10, 0.80), vec3(0.95));
	meadow *= mix(vec3(1.0), hay * mix(vec3(0.62, 0.78, 0.92), vec3(1.75, 1.28, 0.80), kind.a), kind.g);
	return meadow;
}

float tended_height(vec4 kind) {
	return 1.0 - 0.52 * kind.r + kind.g * (dot(season, vec4(0.12, 0.18, -0.25, -0.10)) - 0.30 * kind.a);
}
