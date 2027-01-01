// Waves of lake and river, and foam. The patterns come from
// tools/make_water.py. Slopes are world slopes along x and z.
#include "rain_rings.gdshaderinc"
uniform sampler2D wave_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D small_wave_tex : repeat_enable, filter_linear_mipmap;  // the same picture, cheaper to read
uniform sampler2D mark_tex : repeat_enable, filter_linear_mipmap;
const float TILE_SLOPE = 0.27;                // rms slope in the wave picture
const vec2 WIND_AXIS = vec2(0.94, -0.34);     // where the usual wind blows to

// Keeps the waves of a lake on their spot when the zero point of the world moves, metres.
uniform vec2 wave_zero = vec2(0.0);

struct Waves {
	vec2 slope;
	float spread;   // slopes too small to see here, squared
	float height;   // -1 to 1, 1 = crest
};

// axis = where these waves run to, travel = metres they have run.
void add_found(inout Waves w, vec4 found, vec2 axis, float steep) {
	vec2 s = (found.rg - 0.50196) * 2.0;
	w.spread += max(found.a - dot(s, s), 0.0) * steep * steep;
	w.slope += (axis * s.x + vec2(-axis.y, axis.x) * s.y) * steep;
	w.height += (found.b * 2.0 - 1.0) * steep;
}

void add_waves(inout Waves w, vec2 p, float size, vec2 axis, float travel, float steep) {
	vec2 uv = vec2(dot(p, axis) - travel, dot(p, vec2(-axis.y, axis.x))) / size;
	add_found(w, texture(wave_tex, uv), axis, steep);
}

void add_small_waves(inout Waves w, vec2 p, float size, vec2 axis, float travel, float steep) {
	vec2 uv = vec2(dot(p, axis) - travel, dot(p, vec2(-axis.y, axis.x))) / size;
	add_found(w, texture(small_wave_tex, uv), axis, steep);
}

// The same for lakes. dx and dy = how p changes from pixel to pixel: far_land asks only where there is water.
// Gives the spot in the picture and its two changes, the turn of the waves already in them.
mat3 lake_uv(vec2 p, vec2 dx, vec2 dy, float size, vec2 axis, float travel) {
	vec2 side = vec2(-axis.y, axis.x);
	// The zero point apart from the rest: together they are too large for fine waves.
	vec2 uv = vec2(dot(p, axis) - travel, dot(p, side)) / size + fract(vec2(dot(wave_zero, axis), dot(wave_zero, side)) / size);
	return mat3(vec3(uv, 0.0), vec3(dot(dx, axis), dot(dx, side), 0.0) / size, vec3(dot(dy, axis), dot(dy, side), 0.0) / size);
}

void add_lake_waves(inout Waves w, vec2 p, vec2 dx, vec2 dy, float size, vec2 axis, float travel, float steep) {
	// Smaller than a pixel even across the look: the picture would only give its mean.
	if (min(dot(dx, dx), dot(dy, dy)) > size * size * 0.25) {
		w.spread += steep * steep * TILE_SLOPE * TILE_SLOPE;
		return;
	}
	mat3 at = lake_uv(p, dx, dy, size, axis, travel);
	add_found(w, textureGrad(wave_tex, at[0].xy, at[1].xy, at[2].xy), axis, steep);
}

void add_small_lake_waves(inout Waves w, vec2 p, vec2 dx, vec2 dy, float size, vec2 axis, float travel, float steep) {
	mat3 at = lake_uv(p, dx, dy, size, axis, travel);
	add_found(w, textureGrad(small_wave_tex, at[0].xy, at[1].xy, at[2].xy), axis, steep);
}

float mark_at(vec2 p, vec2 dx, vec2 dy, vec2 scale, float more) {
	return textureGrad(mark_tex, p * scale + fract(wave_zero * scale) + more, dx * scale, dy * scale).b;
}

// 0 = mirror, 1 = usual, more = a gust. Patches drift with the wind; long
// lanes along the wind stay smooth.
// even = 0-1, how much single waves vanish because one looks from high above:
// see lake_waves. Then patches a kilometre wide take over, as the small ones
// would repeat again and again.
float ruffled(vec2 p, vec2 dx, vec2 dy, vec2 travelled, float even) {
	float broad = 0.0;
	if (even > 0.0) {
		vec2 land = p + wave_zero;
		vec2 turned = vec2(0.80 * land.x - 0.60 * land.y, 0.60 * land.x + 0.80 * land.y);
		float wide = textureLod(mark_tex, turned * 0.00031 + 0.17, 2.0).b;
		float middle = textureLod(mark_tex, (land - travelled) * vec2(0.00083, 0.00107) + 0.41, 2.0).b;
		broad = mix(0.35, 1.35, smoothstep(0.25, 0.75, wide * 0.62 + middle * 0.38));
		if (even > 0.999) {
			return broad;
		}
	}
	float gust = mark_at(p - travelled * 0.8, dx, dy, vec2(0.0031), 0.0);
	float small = mark_at(p - travelled * 1.3, dx, dy, vec2(0.013, 0.017), 0.3);
	const mat2 TO_WIND = mat2(vec2(WIND_AXIS.x, -WIND_AXIS.y), vec2(WIND_AXIS.y, WIND_AXIS.x));
	const vec2 LANE = vec2(0.0014, 0.0105);
	float lane = textureGrad(mark_tex, TO_WIND * p * LANE + fract(TO_WIND * wave_zero * LANE) + 0.6, TO_WIND * dx * LANE, TO_WIND * dy * LANE).b;
	return mix(mix(0.20, 1.50, smoothstep(0.28, 0.82, gust * 0.42 + small * 0.20 + lane * 0.38)), broad, even);
}

// Rough sea state from the wind speed (after Cox and Munk).
// From high above no single wave can be seen, only how rough they make the
// mirror (even = 1). So the lake lies smooth, and the sun draws one broad path.
const vec2 GLASS_WIND = vec2(0.25, 1.1);  // m/s: smooth as glass below, ordinary waves above
const float GLASS_ROUGH = 0.03;           // share of the roughness that is left then

Waves lake_waves(vec2 p, vec2 dx, vec2 dy, float wind, float ruffle, float away, float even) {
	Waves w = Waves(vec2(0.0), 0.0, 0.0);
	// Below one metre a second a lake lies like glass, with a breath here and there.
	float glass = smoothstep(GLASS_WIND.y, GLASS_WIND.x, wind);
	float rough = (0.0011 + 0.0042 * wind) * mix(1.0, GLASS_ROUGH, glass);
	float all_waves = rough * mix(0.40, 1.15, clamp(ruffle / 1.35, 0.0, 1.0));
	if (even > 0.999) {
		w.spread = all_waves;
		return w;
	}
	float slope = sqrt(rough) / TILE_SLOPE;
	float long_part = slope * mix(0.40, 1.0, ruffle) * smoothstep(0.0, 9.0, wind + 2.5);
	add_lake_waves(w, p, dx, dy, 47.0, vec2(0.985, -0.17), TIME * 2.9, long_part * 0.42);
	add_lake_waves(w, p, dx, dy, 19.0, vec2(0.62, -0.785), TIME * 1.75, long_part * 0.46);
	float short_part = slope * ruffle;
	add_lake_waves(w, p, dx, dy, 7.3, vec2(0.85, 0.527), TIME * 1.05, short_part * 0.55);
	if (away < 140.0) {
		add_small_lake_waves(w, p, dx, dy, 2.9, vec2(0.78, -0.626), TIME * 0.68, short_part * 0.60);
	} else {
		w.spread += short_part * short_part * 0.36 * TILE_SLOPE * TILE_SLOPE;
	}
	// Cat's paws close to the eye, a few of them even in calm lanes.
	float skin = slope * max(ruffle, 0.45) * 0.55;
	if (away < 45.0) {
		add_small_lake_waves(w, p, dx, dy, 1.27, vec2(0.99, 0.14), TIME * 0.42, skin * (1.0 - smoothstep(25.0, 45.0, away)));
	}
	w.height = clamp(w.height / max(slope, 0.01), -1.0, 1.0) * (1.0 - even);
	w.slope *= 1.0 - even;
	w.spread = mix(all_waves, w.spread, (1.0 - even) * (1.0 - even));
	return w;
}

// p = metres across and along the river; +y is upstream, so waves run to -y.
// Slopes come out in the same directions.
Waves river_waves(vec2 p, float speed, float rapid, float away) {
	Waves w = Waves(vec2(0.0), 0.0, 0.0);
	float t = TIME * speed;
	// Long threads of current, then ripples that the bed holds back.
	add_waves(w, p * vec2(1.0, 0.30), 9.0, vec2(0.0, -1.0), t * 0.30, mix(0.22, 0.42, rapid));
	add_waves(w, p * vec2(1.0, 0.62), 4.3, vec2(0.30, -0.954), t * 0.80, mix(0.16, 0.62, rapid));
	if (away < 90.0) {
		add_small_waves(w, p, 2.1, vec2(-0.35, -0.937), t * 1.25, mix(0.13, 0.50, rapid));
	}
	// Standing waves: they stay where they are and only tremble.
	if (rapid > 0.05) {
		add_waves(w, p * vec2(0.8, 1.0), 13.0, vec2(0.10, 0.995), sin(TIME * 0.9) * 0.10 + t * 0.04, rapid * 0.85);
	}
	return w;
}
