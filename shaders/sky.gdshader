shader_type sky;
render_mode use_half_res_pass;
// Clear sky, sun, moon and stars at full size; the high and the rare clouds at half size, flat.
// Heaps, broken layers and rain clouds stand in space, see clouds_march.glsl.
#include "include/sky_gradient.gdshaderinc"
#include "include/cloud_sheets.gdshaderinc"

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler3D billow_tex : repeat_enable, filter_linear;
uniform vec3 glow_color;
uniform vec3 cloud_light;    // side towards the sun
uniform vec3 cloud_shadow;   // belly
uniform vec3 cover_light;    // closed cover: thin places
uniform vec3 cover_dark;     // closed cover: heavy places
global uniform vec3 sun_dir;
uniform vec3 moon_dir;
uniform float closed = 0.0;  // the closed cover of grey days; only high fog and mirrors take it from here
uniform float veil = 0.5;    // thin ice clouds high above, 0-1
uniform float night = 0.0;
uniform vec2 cloud_travel;   // km
uniform float above_ground = 0.0;  // height of the eye, km
uniform sampler2D cell_tex : repeat_enable, filter_linear_mipmap;
// How much of each rarer cloud there is, 0-1. See WeatherParams.
uniform float fleece = 0.0;
uniform float halo = 0.0;
uniform float foehn = 0.0;
uniform float towers = 0.0;
uniform float mammatus = 0.0;
uniform float even_cover = 0.0;  // the closed cover is high fog: pale and without folds

float hash(vec3 p) {
	p = fract(p * 0.3183 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

// Ice clouds eight kilometres up: fine combed threads in loose fields.
vec4 ice_veil(vec3 dir, vec2 here, float sun_amount) {
	vec2 km = here * 0.4 + dir.xz / (dir.y + 0.11) * 8.0;
	vec2 bend = vec2(textureLod(noise_tex, km * 0.0061, 0.0).r, textureLod(noise_tex, km.yx * 0.0061 + 0.4, 0.0).r) - 0.5;
	vec2 combed = mat2(vec2(0.82, 0.57), vec2(-0.57, 0.82)) * km + bend * 9.0;
	float threads = textureLod(noise_tex, combed * vec2(0.0065, 0.046), 0.0).r * 0.6 + textureLod(noise_tex, combed * vec2(0.019, 0.15) + 0.3, 0.0).r * 0.4;
	float field = textureLod(noise_tex, km * 0.0105 + bend * 0.2 + 0.63, 0.0).r;
	// Overhead one looks at them from below and close: there the threads are finer
	// and shorter and lie in small fields, or they would hang down like ribbons.
	float overhead = smoothstep(0.20, 0.62, dir.y);
	if (overhead > 0.0) {
		float fine = textureLod(noise_tex, combed * vec2(0.034, 0.128) + bend * 0.5 + 0.17, 0.0).r * 0.55 + textureLod(noise_tex, combed * vec2(0.11, 0.40) + 0.7, 0.0).r * 0.45;
		float patches = textureLod(noise_tex, km * 0.036 + bend * 0.6 + 0.21, 0.0).r;
		threads = mix(threads, fine + 0.04, overhead);
		field = mix(field, field * 0.45 + patches * 0.55, overhead);
	}
	float a = smoothstep(0.36, 0.80, threads) * smoothstep(0.44, 0.74, field + (veil - 0.5) * 0.5) * veil;
	a *= smoothstep(0.03, 0.22, dir.y) * 0.75;
	vec3 color = mix(cloud_light * 0.92, vec3(1.30, 0.66, 0.68) * sky_pastel_light, sky_pastel * 0.9) + glow_color * pow(sun_amount, 12.0);
	vec3 below = color;
	set_on_fire(color, below, 7.0, dir, sun_dir);
	return vec4(color * a, a);
}

// The closed cover of grey days: heavy folds with thinner places between.
vec3 closed_cover(vec3 dir, vec2 here) {
	vec2 km = here + dir.xz / (dir.y + 0.13) * 1.3;
	vec2 bend = vec2(textureLod(noise_tex, km * 0.043, 0.0).r, textureLod(noise_tex, km.yx * 0.043 + 0.5, 0.0).r) - 0.5;
	float n = textureLod(noise_tex, km * 0.060 + bend * 0.35, 0.0).r * 0.62;
	n += textureLod(noise_tex, km * 0.17 + bend * 0.7 + 0.2, 0.0).r * 0.26;
	n += textureLod(noise_tex, km * 0.47 + bend, 0.0).r * 0.12;
	float heavy = mix(smoothstep(0.24, 0.66, n), 0.10 + 0.45 * n, even_cover);
	// Lighter towards the horizon, where one looks under the cover.
	return mix(cover_light, cover_dark, heavy * smoothstep(0.02, 0.30, dir.y) * 0.9 + 0.1 * smoothstep(0.0, 0.5, dir.y));
}

#include "include/cloud_kinds.gdshaderinc"
#include "include/cloud_towers.gdshaderinc"

// Lays a cloud behind what is already there.
void put_behind(inout vec4 front, vec4 cloud) {
	front += cloud * (1.0 - front.a);
}

vec4 clouds(vec3 dir, vec3 eye, float flat_cover) {
	vec2 here = eye.xz - cloud_travel;
	if (dir.y < 0.002) {
		return vec4(0.0);
	}
	vec4 result = vec4(0.0);
	if (closed < 0.99) {
		float sun_amount = max(dot(dir, sun_dir), 0.0);
		vec3 lit_color = mix(cloud_light, mix(vec3(1.75, 0.98, 0.88), vec3(2.1, 1.22, 0.76), pow(sun_amount, 4.0) * 0.8) * sky_pastel_light, sky_pastel * 0.9);
		vec3 belly = mix(cloud_shadow, vec3(0.52, 0.41, 0.70) * sky_pastel_light, sky_pastel * 0.9);
		vec3 plain_lit = lit_color;
		vec3 plain_belly = belly;
		// From near to far.
		// The middle and high clouds burn longest.
		set_on_fire(lit_color, belly, FLEECE_BASE, dir, sun_dir);
		if (fleece > 0.01) {
			put_behind(result, fleecy_rows(dir, here, sun_amount, lit_color, belly));
		}
		if (foehn > 0.01) {
			put_behind(result, foehn_lenses(dir, eye, sun_amount, lit_color, belly));
			put_behind(result, foehn_wall(dir, eye, lit_color, belly));
		}
		if (mammatus > 0.01) {
			put_behind(result, hanging_pouches(dir, here, eye, sun_amount, lit_color));
		}
		if (towers > 0.01 && result.a < 0.97) {
			put_behind(result, storm_towers(dir, eye, 0.5, plain_lit, plain_belly));
		}
		if (veil > 0.01 && result.a < 0.97) {
			put_behind(result, ice_veil(dir, here, sun_amount));
		}
		result *= 1.0 - flat_cover;
	}
	if (flat_cover > 0.01) {
		float a = flat_cover * smoothstep(0.0, 0.05, dir.y);
		vec3 cover = closed_cover(dir, here);
		result.rgb += cover * a;
		result.a += a;
	}
	return result;
}

// A thin, even sheet of ice clouds: the sky turns milky and a ring stands
// around the sun, 22 degrees wide, red inside, with a mock sun on each side.
vec3 ice_sheet(vec3 color, vec3 dir) {
	vec3 light = sun_dir.y > -0.09 ? sun_dir : moon_dir;
	float bright = sun_dir.y > -0.09 ? 1.0 : 0.25 * night;
	float away = degrees(acos(clamp(dot(dir, light), -1.0, 1.0)));
	vec2 km = dir.xz / (dir.y + 0.15) * 7.0;
	float streaks = textureLod(noise_tex, km * vec2(0.008, 0.021), 0.0).r;
	float sheet = halo * smoothstep(-0.02, 0.20, dir.y) * mix(0.34, 0.66, streaks);
	vec3 milk = mix(sky_horizon * 1.16, vec3(1.12, 0.66, 0.68) * sky_pastel_light, sky_pastel * 0.8);
	milk += glow_color * 0.55 * exp(-away * 0.055);
	vec3 below = milk;
	set_on_fire(milk, below, 7.0, dir, sun_dir);
	color = mix(color, milk, sheet);
	// The dispersion: each colour has its own ring.
	vec3 off = vec3(away) - vec3(21.7, 22.2, 22.7);
	vec3 ring = exp(-off * off / mix(vec3(0.5), vec3(9.0), step(0.0, off)));
	color += ring * vec3(1.0, 0.94, 0.90) * sky_horizon * 0.34 * bright * halo * mix(0.5, 1.1, streaks) * smoothstep(0.0, 0.1, dir.y);
	// Mock suns stand level with the sun, a little outside the ring.
	float low = smoothstep(0.75, 0.45, light.y) * smoothstep(-0.03, 0.05, light.y);
	float level = (dir.y - light.y) * 57.3;
	float beyond = away - 22.6 - 3.5 * light.y * light.y;
	vec3 dog = exp(-level * level * 0.9) * exp(-abs(vec3(beyond) - vec3(-0.6, 0.0, 0.7)) * mix(vec3(2.0), vec3(0.45), step(0.0, beyond)));
	return color + dog * vec3(1.0, 0.86, 0.72) * sky_horizon * 1.5 * low * halo * bright;
}

void sky() {
	vec3 dir = EYEDIR;
	if (AT_HALF_RES_PASS) {
		vec4 found = clouds(dir, POSITION * 0.001, closed * (AT_CUBEMAP_PASS ? 1.0 : even_cover));
		COLOR = found.rgb;
		ALPHA = found.a;
	} else {
		float up = max(dir.y, 0.0);
		float sun_amount = max(dot(dir, sun_dir), 0.0);
		vec3 color = sky_gradient(dir, sun_dir);
		// Glow: wide along the horizon, tight around the sun.
		color += glow_color * pow(sun_amount, 5.0) * exp(-up * 4.5) * 0.65;
		color += glow_color * pow(sun_amount, 60.0) * 0.55;
		color += glow_color * pow(sun_amount, 600.0) * 1.2;
		if (halo > 0.01) {
			color = ice_sheet(color, dir);
		}
		if (!AT_CUBEMAP_PASS) {
			if (night > 0.0 && dir.y > 0.0) {
				vec3 cell = floor(dir * 170.0);
				float star = hash(cell);
				float shape = 1.0 - smoothstep(0.12, 0.42, length(fract(dir * 170.0) - 0.5));
				color += vec3(0.75, 0.82, 1.0) * shape * smoothstep(0.990, 1.0, star) * night * smoothstep(0.02, 0.25, dir.y) * 0.9;
			}
			color += vec3(6.0, 4.6, 3.0) * smoothstep(0.99990, 0.99996, dot(dir, sun_dir)) * step(0.001, glow_color.r);
		}
		float moon_dot = dot(dir, moon_dir);
		float moon_disc = smoothstep(0.99985, 0.99990, moon_dot);
		vec3 moon = vec3(0.80, 0.86, 1.0) * (0.7 + 0.5 * textureLod(noise_tex, dir.xy * 9.0, 0.0).r);
		color = mix(color, moon, moon_disc * night);
		color += vec3(0.10, 0.13, 0.20) * pow(max(moon_dot, 0.0), 260.0) * night;
		COLOR = color * (1.0 - HALF_RES_COLOR.a) + HALF_RES_COLOR.rgb;
	}
}
