shader_type sky;
render_mode use_half_res_pass;
// Clear sky, sun, moon and stars at full size; the clouds are a real volume
// that is walked through at half size.
#include "include/sky_gradient.gdshaderinc"
#include "include/cloud_field.gdshaderinc"
#include "include/cloud_sheets.gdshaderinc"

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler3D billow_tex : repeat_enable, filter_linear;
uniform sampler2D cloud_map : repeat_enable, filter_linear;
uniform vec3 glow_color;
uniform vec3 cloud_light;    // side towards the sun
uniform vec3 cloud_shadow;   // belly
uniform vec3 cover_light;    // closed cover: thin places
uniform vec3 cover_dark;     // closed cover: heavy places
global uniform vec3 sun_dir;
uniform vec3 moon_dir;
uniform float cloud_cover = 0.3;
uniform float veil = 0.5;    // thin ice clouds high above, 0-1
uniform float night = 0.0;
uniform vec2 cloud_travel;   // km
uniform int cloud_steps = 14;
uniform sampler2D cell_tex : repeat_enable, filter_linear_mipmap;
// How much of each rarer cloud there is, 0-1. See WeatherParams.
uniform float fleece = 0.0;
uniform float layered = 0.0;
uniform float halo = 0.0;
uniform float foehn = 0.0;
uniform float towers = 0.0;
uniform float mammatus = 0.0;
uniform float scraps = 0.0;
uniform float even_cover = 0.0;  // the closed cover is high fog: pale and without folds

const float EDGE = 9.0;  // sharpness of the cloud borders, per km

float hash(vec3 p) {
	p = fract(p * 0.3183 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

// Kilometres inside a cloud, negative outside. h = 0 at the flat base, 1 at the highest tops.
float cloud_shape(vec2 km, float h, float fine) {
	float shape = cloud_top(km, cloud_map, cloud_cover) - h * CLOUD_THICK;
	if (shape < 0.0) {
		return shape;  // billows only take away, so nothing can be here
	}
	vec3 p = vec3(km.x, h * CLOUD_THICK, km.y);
	float billow = textureLod(billow_tex, p * 0.37, 0.0).r * 0.62 + textureLod(billow_tex, p * 1.13 + 0.4, 0.0).r * 0.38;
	billow = clamp(billow * 1.9 - 0.36, 0.0, 1.0);
	// Round lumps above, a calmer and nearly level belly.
	shape -= mix(0.35, billow, max(fine, 0.65)) * mix(0.14, 0.46, smoothstep(0.0, 0.25, h));
	if (shape > 0.0 && shape < 0.16 && fine > 0.3) {
		// Small curls and frayed edges.
		shape -= textureLod(billow_tex, p * 3.4 + 0.7, 0.0).r * 0.16 * fine;
	}
	return shape;
}

// Area under a line that is cut off below 0 and above 1.
float cut_area(float x) {
	return x < 0.0 ? 0.0 : (x < 1.0 ? x * x * 0.5 : x - 0.5);
}

// Mean density between two samples. Exact for straight slopes, so that few
// steps are enough and no layers show.
float mean_density(float a, float b) {
	a *= EDGE;
	b *= EDGE;
	return abs(b - a) < 0.02 ? clamp((a + b) * 0.5, 0.0, 1.0) : (cut_area(b) - cut_area(a)) / (b - a);
}

// Fair-weather clouds. rgb is already multiplied by a.
vec4 heaped_clouds(vec3 dir, vec2 here, float sun_amount, vec3 lit_color, vec3 belly) {
	// A slightly bent layer, so that clouds sink to the horizon without smearing.
	vec2 per_height = dir.xz / (dir.y + 0.055);
	float fine = smoothstep(0.02, 0.18, dir.y);
	vec3 to_sun = normalize(vec3(sun_dir.x, max(sun_dir.y, 0.12), sun_dir.z));
	vec3 moonlit = vec3(0.09, 0.115, 0.17) * pow(max(dot(dir, moon_dir), 0.0), 6.0) * night;
	vec3 sum = vec3(0.0);
	float through = 1.0;
	float before = cloud_shape(here + per_height * CLOUD_BASE, 0.0, fine);
	// Long strides through open air, short ones inside the clouds.
	float stride = 1.0 / float(cloud_steps);
	float stride_near = stride / 3.5;
	float h = stride_near * 0.5;
	bool inside = before > -0.20;
	float came = h;  // length of the last step
	for (int i = 0; i < cloud_steps * 4 && h < 1.0; i++) {
		vec2 km = here + per_height * (CLOUD_BASE + h * CLOUD_THICK);
		float shape = cloud_shape(km, h, fine);
		if (!inside && shape > -0.14) {
			// Step back and look closer.
			inside = true;
			h -= stride - stride_near;
			came -= stride - stride_near;
			continue;
		}
		float density = mean_density(before, shape) * smoothstep(0.0, 0.05, h);
		// Light where the ray is inside the cloud, not at the end of the step: else every step shows as a ring.
		float entry = before < 0.0 && shape > 0.0 ? -before / (shape - before) : (before > 0.0 && shape < 0.0 ? before / (before - shape) - 1.0 : 0.0);
		float back = came * 0.5 * (1.0 - entry);
		before = shape;
		// Billows take away up to 0.46: a gap between two of them is not the end of the cloud yet.
		inside = shape > -0.45;
		float moved = inside ? stride_near : stride;
		float at = h - back;
		km -= per_height * back * CLOUD_THICK;
		h += moved;
		came = moved;
		if (density <= 0.001) {
			continue;
		}
		// How much cloud lies between here and the sun, close by and further on?
		vec3 near_sun = to_sun * 0.10;
		vec3 far_sun = to_sun * 0.34;
		float blocked = 0.9 * (1.0 - exp(-max(cloud_shape(km + near_sun.xz, at + near_sun.y / CLOUD_THICK, fine), 0.0) * 9.0));
		blocked += 1.9 * (1.0 - exp(-max(cloud_top(km + far_sun.xz, cloud_map, cloud_cover) - at * CLOUD_THICK - far_sun.y + 0.10, 0.0) * 1.7));
		float lit = exp(-blocked * 1.7);
		// Light also seeps through from above, so tops stay bright and bellies blue-grey.
		vec3 color = mix(belly * mix(0.80, 1.35, smoothstep(0.0, 0.7, at)), lit_color, lit * mix(0.55, 1.0, smoothstep(0.0, 0.30, at))) + moonlit;
		// Thin edges in front of the sun light up.
		color += glow_color * pow(sun_amount, 10.0) * (1.0 - density) * 1.4;
		float alpha = 1.0 - exp(-density * 40.0 * stride_near);
		sum += color * alpha * through;
		through *= 1.0 - alpha;
		if (through < 0.03) {
			break;
		}
	}
	float a = 1.0 - through;
	// Far clouds melt into the air.
	float near = exp(-max(0.0, 0.24 - dir.y) * 2.6);
	return vec4(mix(sky_gradient(dir, sun_dir) * a, sum, near), a) * smoothstep(0.0, 0.05, dir.y);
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

vec3 burning(vec3 lit_color, float height, vec3 dir) {
	vec3 belly = lit_color;
	set_on_fire(lit_color, belly, height, dir, sun_dir);
	return lit_color;
}

vec4 clouds(vec3 dir, vec3 eye) {
	vec2 here = eye.xz - cloud_travel;
	if (dir.y < 0.002) {
		return vec4(0.0);
	}
	float closed = smoothstep(0.55, 0.95, cloud_cover);
	vec4 result = vec4(0.0);
	if (closed < 0.99) {
		float sun_amount = max(dot(dir, sun_dir), 0.0);
		vec3 lit_color = mix(cloud_light, mix(vec3(1.75, 0.98, 0.88), vec3(2.1, 1.22, 0.76), pow(sun_amount, 4.0) * 0.8) * sky_pastel_light, sky_pastel * 0.9);
		vec3 belly = mix(cloud_shadow, vec3(0.52, 0.41, 0.70) * sky_pastel_light, sky_pastel * 0.9);
		vec3 plain_lit = lit_color;
		vec3 plain_belly = belly;
		// From near to far.
		if (layered > 0.01) {
			result = broken_layer(dir, here, sun_amount, burning(lit_color, LAYER_BASE + 0.7, dir));
		}
		if (cloud_cover > 0.02 && result.a < 0.97) {
			vec3 heap_lit = lit_color;
			vec3 heap_belly = belly;
			set_on_fire(heap_lit, heap_belly, CLOUD_BASE, dir, sun_dir);
			put_behind(result, heaped_clouds(dir, here, sun_amount, heap_lit, heap_belly));
		}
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
		result *= 1.0 - closed;
	}
	if (closed > 0.01) {
		float a = closed * smoothstep(0.0, 0.05, dir.y);
		vec3 cover = closed_cover(dir, here);
		if (scraps > 0.01) {
			vec4 torn = torn_scraps(dir, here);
			cover = cover * (1.0 - torn.a) + torn.rgb;
		}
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
		vec4 found = clouds(dir, POSITION * 0.001);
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
