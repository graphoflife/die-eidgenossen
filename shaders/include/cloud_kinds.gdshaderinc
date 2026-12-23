// The rarer clouds of the sky: fleecy rows, broken layers, the lenses and the
// wall of the foehn, pouches after a storm, torn scraps below rain clouds.
// Needs the uniforms of sky.gdshader. All colours are multiplied by alpha.

// Fleecy rows (altocumulus) four kilometres up.
vec4 fleecy_rows(vec3 dir, vec2 here, float sun_amount, vec3 lit_color, vec3 belly) {
	vec2 km = here * 0.7 + dir.xz / (dir.y + 0.09) * FLEECE_BASE;
	float depth = fleece_depth(km, cell_tex, noise_tex, fleece);
	if (depth <= 0.0) {
		return vec4(0.0);
	}
	vec2 to_sun = normalize(sun_dir.xz + 0.0001) * 0.13;
	float behind = fleece_depth(km + to_sun, cell_tex, noise_tex, fleece);
	float a = smoothstep(0.0, 0.26, depth);
	// The side towards the sun shines, the middle and the far side are soft grey.
	float lit = clamp(0.62 + (depth - behind) * 1.9 - depth * 0.35, 0.0, 1.0);
	vec3 color = mix(mix(belly, lit_color, 0.35), lit_color, lit);
	color += glow_color * pow(sun_amount, 14.0) * (1.0 - a * 0.6) * 1.1;
	a *= smoothstep(0.02, 0.15, dir.y) * 0.92;
	return vec4(color * a, a);
}

// Broken layers (stratocumulus): dark cores, bright rims, and through the gaps
// one sees the lit upper half of the clouds.
vec4 broken_layer(vec3 dir, vec2 here, float sun_amount, vec3 lit_color) {
	vec2 per_height = dir.xz / (dir.y + 0.075);
	vec2 km = here + per_height * LAYER_BASE;
	float low = layer_depth(km, cell_tex, noise_tex, layered);
	float high = layer_depth(km + per_height * min(0.24, 0.6 / length(per_height + 0.001)), cell_tex, noise_tex, layered) - 0.05;
	float a_low = smoothstep(0.0, 0.13, low);
	float a_high = smoothstep(0.0, 0.10, high);
	float towards = pow(sun_amount, 5.0);
	// Neutral grey, or the cores would pass for blue sky.
	vec3 dark = mix(mix(vec3(dot(cloud_shadow, vec3(0.333))), cloud_shadow, 0.35) * 0.60, vec3(0.36, 0.28, 0.46) * sky_pastel_light, sky_pastel * 0.85);
	vec3 unused = dark;
	set_on_fire(unused, dark, LAYER_BASE + 0.4, dir, sun_dir);
	vec3 under = mix(mix(lit_color * 0.80, mix(cloud_shadow * 1.05, dark, sky_fire.x * smoothstep(5.0, 1.0, sky_fire.y)), 0.55), dark, smoothstep(0.04, 0.46, low));
	under += (glow_color * 1.5 + lit_color * 0.30) * towards * exp(-max(low, 0.0) * 9.0);
	vec3 side = lit_color * mix(0.84, 0.98, smoothstep(0.0, 0.3, high));
	float a = 1.0 - (1.0 - a_low) * (1.0 - a_high);
	vec3 color = mix(side * a_high, under, a_low);
	float near = exp(-max(0.0, 0.20 - dir.y) * 3.2);
	color = mix(sky_gradient(dir, sun_dir) * a, color, near);
	return vec4(color, a) * smoothstep(0.0, 0.05, dir.y);
}

// Lenses of the foehn. They stand still over the land while the wind blows
// through them. x, z, height, half length, half depth, half thickness, in kilometres.
const int LENSES = 7;
const vec3 LENS_AT[LENSES] = {
	vec3(5.0, 15.0, 4.6), vec3(-12.0, 13.0, 5.2), vec3(16.0, 5.0, 4.9), vec3(-6.0, -14.0, 5.0), vec3(12.0, -15.0, 5.8), vec3(-19.0, -4.0, 5.6), vec3(-4.0, 27.0, 5.4) };
const vec3 LENS_SIZE[LENSES] = {
	vec3(5.6, 1.9, 0.42), vec3(4.4, 1.6, 0.36), vec3(3.6, 1.5, 0.38), vec3(5.0, 1.7, 0.40), vec3(4.2, 1.6, 0.34), vec3(4.0, 1.7, 0.36), vec3(8.0, 2.2, 0.45) };

vec4 foehn_lenses(vec3 dir, vec3 eye, float sun_amount, vec3 lit_color, vec3 belly) {
	vec4 sum = vec4(0.0);
	for (int i = 0; i < LENSES; i++) {
		float grow = clamp(foehn * 1.7 - float(i) * 0.1, 0.0, 1.0);
		if (grow <= 0.0) {
			continue;
		}
		// Two or three plates lie on top of each other, the upper ones smaller.
		for (int k = 0; k < 3; k++) {
			float up = float(k);
			vec3 size = LENS_SIZE[i] * vec3(1.0 - up * 0.24, 1.0 - up * 0.20, 1.0 - up * 0.15) * vec3(grow, grow, 1.0);
			vec3 off = vec3(LENS_AT[i].x + up * 0.5 * (i % 2 == 0 ? 1.0 : -1.0), LENS_AT[i].z + up * 0.46, LENS_AT[i].y - up * 0.25) - eye;
			vec3 o = -off / size.xzy;
			vec3 d = dir / size.xzy;
			float dd = dot(d, d);
			float od = dot(o, d);
			float inner = od * od - dd * (dot(o, o) - 1.0);
			if (inner <= 0.0 || -od <= 0.0) {
				continue;
			}
			float root = sqrt(inner);
			vec3 hit = o + d * (-od - root) / dd;
			float chord = root / dd * 2.0;
			// Combed along by the wind.
			float comb = textureLod(noise_tex, vec2(hit.x * 0.10, hit.z * 0.42) + LENS_AT[i].xy * 0.07 + up * 0.3, 0.0).r;
			float a = 1.0 - exp(-chord * mix(0.7, 1.9, comb));
			a *= smoothstep(0.0, 0.22, inner / dd * 0.6);
			vec3 normal = normalize(hit / size.xzy);
			float lit = smoothstep(-0.55, 0.75, dot(normal, normalize(sun_dir + vec3(0.0, 0.15, 0.0))));
			// The rim is thin and lets the light through.
			lit = max(lit, exp(-chord * 0.55) * 0.9);
			vec3 color = mix(belly * 0.86, lit_color, lit) * mix(0.90, 1.06, comb);
			color += glow_color * pow(sun_amount, 12.0) * (1.0 - a) * 1.5;
			color = mix(color, sky_gradient(dir, sun_dir), 1.0 - exp(-length(off) * 0.011));
			sum += vec4(color * a, a) * (1.0 - sum.a);
		}
	}
	return sum;
}

// The wall of clouds that the south wind piles up behind the main chain.
vec4 foehn_wall(vec3 dir, vec3 eye, vec3 lit_color, vec3 belly) {
	float south = smoothstep(0.35, 0.85, dir.z / max(length(dir.xz), 0.001));
	float up = dir.y + eye.y * 0.022;
	if (south <= 0.0 || up > 0.16) {
		return vec4(0.0);
	}
	float side = atan(dir.x, dir.z);
	float heap = textureLod(noise_tex, vec2(side * 0.55, 0.2), 0.0).r * 0.6 + textureLod(noise_tex, vec2(side * 2.1, up * 2.6 + 0.6), 0.0).r * 0.4;
	float top = (0.045 + 0.100 * heap) * south * foehn;
	float below = top - up;
	float a = smoothstep(0.0, 0.010, below) * south * 0.94;
	vec3 color = mix(lit_color * 0.95, belly * 0.95, smoothstep(0.0, 0.045, below + (heap - 0.5) * 0.03));
	color = mix(color, sky_gradient(dir, sun_dir), 0.30);
	return vec4(color * a, a);
}

// Pouches (mammatus) under the shield of a storm that has moved away.
vec4 hanging_pouches(vec3 dir, vec2 here, vec3 eye, float sun_amount, vec3 lit_color) {
	vec2 flat_way = dir.xz / (dir.y + 0.12) * 4.2;
	vec2 km = here * 0.5 + flat_way;
	float edge = textureLod(noise_tex, km * 0.012 + 0.4, 0.0).r - 0.5;
	// The storm went east; in the west the sky is open again.
	float shield = smoothstep(-4.0, 9.0, flat_way.x - flat_way.y * 0.25 + edge * 26.0 + (mammatus - 1.0) * 60.0);
	if (shield <= 0.0) {
		return vec4(0.0);
	}
	vec2 bend = vec2(textureLod(noise_tex, km * 0.028, 4.0).r, textureLod(noise_tex, km.yx * 0.028 + 0.5, 4.0).r) - 0.5;
	vec2 uv = (km + bend * 2.6) / (1.15 * CELLS_ACROSS);
	vec2 to_sun = normalize(sun_dir.xz + 0.0001) * 0.22 / (1.15 * CELLS_ACROSS);
	float pouch = textureLod(cell_tex, uv, 0.0).r;
	float next = textureLod(cell_tex, uv + to_sun, 0.0).r;
	float some = smoothstep(0.28, 0.50, textureLod(noise_tex, km * 0.024 + 0.7, 0.0).r + 0.12) * smoothstep(0.1, 0.8, shield);
	float round_light = clamp(0.42 + (pouch - next) * 2.6 + (pouch - 0.62) * 1.25, 0.0, 1.0);
	float light = mix(0.45 + edge * 0.5, round_light, some);
	vec3 dark = mix(cloud_shadow * vec3(0.52, 0.56, 0.66), vec3(0.36, 0.30, 0.52) * sky_pastel_light, sky_pastel * 0.8);
	vec3 burnt = dark;
	set_on_fire(burnt, dark, 4.4, dir, sun_dir);
	// A low sun shines in below the shield.
	float low_sun = smoothstep(0.55, 0.12, sun_dir.y);
	vec3 bright = mix(cloud_shadow * 1.08, lit_color * 0.92, 0.22 + 0.62 * low_sun);
	float a = smoothstep(0.0, 0.7, shield) * smoothstep(0.0, 0.08, dir.y) * 0.97;
	return vec4(mix(dark, bright, light) * a, a);
}

// Torn scraps that chase along below the rain clouds.
vec4 torn_scraps(vec3 dir, vec2 here) {
	vec2 km = here * 1.5 + dir.xz / (dir.y + 0.10) * 0.55;
	float big = textureLod(noise_tex, km * vec2(0.17, 0.21), 0.0).r;
	float fine = textureLod(noise_tex, km * 0.71 + big * 0.3, 0.0).r;
	float body = big * 0.70 + fine * 0.42 - mix(0.92, 0.60, scraps);
	float a = smoothstep(0.0, 0.17, body) * 0.80 * smoothstep(0.01, 0.10, dir.y) * smoothstep(0.95, 0.45, dir.y);
	vec3 color = mix(cover_light * 0.80, cover_dark * 0.80, smoothstep(0.0, 0.22, body));
	return vec4(color * a, a);
}
