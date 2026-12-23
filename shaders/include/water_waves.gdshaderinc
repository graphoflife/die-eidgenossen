// Waves of lake and river, foam and rain rings. The patterns come from
// tools/make_water.py. Slopes are world slopes along x and z.
uniform sampler2D wave_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D small_wave_tex : repeat_enable, filter_linear_mipmap;  // the same picture, cheaper to read
uniform sampler2D mark_tex : repeat_enable, filter_linear_mipmap;
const float TILE_SLOPE = 0.27;                // rms slope in the wave picture
const vec2 WIND_AXIS = vec2(0.94, -0.34);     // where the usual wind blows to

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

// 0 = mirror, 1 = usual, more = a gust. Patches drift with the wind; long
// lanes along the wind stay smooth.
float ruffled(vec2 p, vec2 travelled) {
	float gust = texture(mark_tex, (p - travelled * 0.8) * 0.0031).b;
	float small = texture(mark_tex, (p - travelled * 1.3) * vec2(0.013, 0.017) + 0.3).b;
	vec2 along = vec2(dot(p, WIND_AXIS), dot(p, vec2(-WIND_AXIS.y, WIND_AXIS.x)));
	float lane = texture(mark_tex, along * vec2(0.0014, 0.0105) + 0.6).b;
	return mix(0.20, 1.50, smoothstep(0.28, 0.82, gust * 0.42 + small * 0.20 + lane * 0.38));
}

// Rough sea state from the wind speed (after Cox and Munk).
Waves lake_waves(vec2 p, float wind, float ruffle, float away) {
	Waves w = Waves(vec2(0.0), 0.0, 0.0);
	float slope = sqrt(0.0011 + 0.0042 * wind) / TILE_SLOPE;
	float long_part = slope * mix(0.40, 1.0, ruffle) * smoothstep(0.0, 9.0, wind + 2.5);
	add_waves(w, p, 47.0, vec2(0.985, -0.17), TIME * 2.9, long_part * 0.42);
	add_waves(w, p, 19.0, vec2(0.62, -0.785), TIME * 1.75, long_part * 0.46);
	float short_part = slope * ruffle;
	add_waves(w, p, 7.3, vec2(0.85, 0.527), TIME * 1.05, short_part * 0.55);
	if (away < 140.0) {
		add_small_waves(w, p, 2.9, vec2(0.78, -0.626), TIME * 0.68, short_part * 0.60);
	} else {
		w.spread += short_part * short_part * 0.36 * TILE_SLOPE * TILE_SLOPE;
	}
	// Cat's paws close to the eye, a few of them even in calm lanes.
	float skin = slope * max(ruffle, 0.45) * 0.55;
	if (away < 45.0) {
		add_small_waves(w, p, 1.27, vec2(0.99, 0.14), TIME * 0.42, skin * (1.0 - smoothstep(25.0, 45.0, away)));
	}
	w.height = clamp(w.height / max(slope, 0.01), -1.0, 1.0);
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

// Rings of falling drops, as slopes.
vec2 rain_rings(vec2 p, float per_metre) {
	vec2 cell = floor(p * per_metre);
	vec2 rnd = fract(sin(vec2(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)))) * 43758.5453);
	float beat = TIME * 1.15 + rnd.x * 7.0;
	rnd = fract(rnd + floor(beat) * vec2(0.618, 0.382));
	float age = fract(beat);
	vec2 off = fract(p * per_metre) - 0.32 - rnd * 0.36;
	float r = length(off);
	float ring = r - age * 0.32;
	return off / max(r, 0.01) * sin(ring * 62.0) * smoothstep(0.085, 0.0, abs(ring)) * (1.0 - age) * (1.0 - age);
}
