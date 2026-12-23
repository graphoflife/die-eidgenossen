// Thunder clouds far away over the Alps, up to twelve kilometres high, with an
// anvil of ice on top. Each is a solid that the ray walks up to.
// Needs the uniforms of sky.gdshader. Lengths in kilometres.
const int TOWERS = 4;
// Middle x, z and size. South and east of every place we have.
const vec3 TOWER_AT[TOWERS] = { vec3(9.0, 37.0, 1.30), vec3(-25.0, 39.0, 1.05), vec3(39.0, 22.0, 1.15), vec3(-7.0, 55.0, 1.25) };
const float TOWER_BASE = 1.9;
const float TOWER_REACH = 9.4;
const int TOWER_STEPS = 26;

// Distance to one rising column with a round head, before the lumps.
float column(vec3 p, vec2 at, float radius, float top) {
	float up = clamp((p.y - TOWER_BASE) / (top - TOWER_BASE), 0.0, 1.0);
	// Under the anvil the column spreads again.
	float r = radius * (mix(1.0, 0.72, up) + 0.45 * smoothstep(0.80, 1.0, up)) + 0.35 * sin(p.y * 1.7 + at.x * 3.0);
	float head = top - r;
	return p.y > head ? length(vec3(p.xz - at, p.y - head)) - r : length(p.xz - at) - r;
}

float tower_shape(vec3 p, float size, float top, float turn) {
	float d = column(p, vec2(0.0), 3.7 * size, top);
	d = min(d, column(p, vec2(3.6, -0.9) * turn * size, 2.7 * size, mix(TOWER_BASE, top, 0.66)));
	d = min(d, column(p, vec2(-4.0, -0.4) * turn * size, 2.6 * size, mix(TOWER_BASE, top, 0.44)));
	d = min(d, column(p, vec2(-1.6, -2.4) * turn * size, 2.5 * size, mix(TOWER_BASE, top, 0.80)));
	d = min(d, column(p, vec2(6.2, -0.4) * turn * size, 2.0 * size, mix(TOWER_BASE, top, 0.30)));
	if (d > 1.5) {
		return d;
	}
	vec3 q = p + turn * 3.3;
	float lumps = textureLod(billow_tex, q * 0.075, 0.0).r * 0.60 + textureLod(billow_tex, q * 0.19 + 0.4, 0.0).r * 0.28 + textureLod(billow_tex, q * 0.61 + 0.7, 0.0).r * 0.12;
	d += (clamp(lumps * 1.9 - 0.36, 0.0, 1.0) - 0.34) * 1.55 * size;
	return max(d, TOWER_BASE - p.y);
}

vec4 anvil(vec3 from, vec3 dir, float size, float top, float spread, vec3 lit_color, vec3 belly) {
	// A flat shield, drawn out by the wind towards the north-east.
	vec3 half_size = vec3(12.0, 1.25, 4.6) * size * spread;
	vec3 o = (from - vec3(3.6 * size, top - 0.75 * size, -0.6 * size)) / half_size;
	vec3 d = dir / half_size;
	float dd = dot(d, d);
	float od = dot(o, d);
	float inner = od * od - dd * (dot(o, o) - 1.0);
	if (inner <= 0.0) {
		return vec4(0.0);
	}
	float root = sqrt(inner);
	vec3 hit = o + d * (-od - root) / dd;
	float comb = textureLod(noise_tex, vec2(hit.x * 0.11 - hit.z * 0.05, hit.y * 0.05 + hit.z * 0.16) + 0.3, 1.0).r;
	float fine = textureLod(noise_tex, vec2(hit.x * 0.21 + hit.z * 0.12, hit.z * 0.30 + hit.y * 0.12) + 0.6, 0.0).r;
	float solid = clamp(root / sqrt(dd), 0.0, 1.0);
	float a = smoothstep(0.08, 0.95, solid * 1.25 + (comb - 0.5) * 0.9 + (fine - 0.5) * 0.35) * 0.96;
	float lit = smoothstep(-0.45, 0.55, hit.y + dot(hit.xz, sun_dir.xz) * 0.5 + (fine - 0.5) * 0.8);
	return vec4(mix(mix(belly, lit_color, 0.22) * 0.92, lit_color * 0.97, lit) * a, a);
}

vec4 storm_towers(vec3 dir, vec3 eye, float jitter, vec3 lit_color, vec3 belly) {
	vec4 sum = vec4(0.0);
	float level = length(dir.xz);
	if (level < 0.5) {
		return sum;  // they never stand overhead
	}
	vec3 to_sun = normalize(vec3(sun_dir.x, max(sun_dir.y, 0.10), sun_dir.z));
	for (int i = 0; i < TOWERS; i++) {
		float grow = smoothstep(0.0, 1.0, towers * 1.5 - float(i) * 0.14);
		if (grow <= 0.02 || sum.a > 0.97) {
			continue;
		}
		float size = TOWER_AT[i].z;
		float turn = i % 2 == 0 ? 1.0 : -1.0;
		float top = TOWER_BASE + (10.4 * size - TOWER_BASE) * mix(0.18, 1.0, grow);
		vec3 from = vec3(eye.x - TOWER_AT[i].x, eye.y, eye.z - TOWER_AT[i].y);
		float spread = smoothstep(0.62, 1.0, grow);
		vec4 found = vec4(0.0);
		float middle = -dot(from.xz, dir.xz) / (level * level);
		vec2 beside = from.xz + dir.xz * middle;
		float air = 1.0 - exp(-max(middle, 0.0) * 0.0115);
		float reach = TOWER_REACH * size;
		if (middle > 0.0 && dot(beside, beside) < reach * reach) {
			float half_way = sqrt(reach * reach - dot(beside, beside)) / level;
			float t = middle - half_way;
			float end = middle + half_way;
			float nearest = 10.0;
			for (int s = 0; s < TOWER_STEPS && t < end; s++) {
				vec3 p = from + dir * t;
				float d = tower_shape(p, size, top, turn);
				nearest = min(nearest, d);
				if (d < 0.05) {
					float close = tower_shape(p + to_sun * 0.55, size, top, turn);
					float further = tower_shape(p + to_sun * 1.7, size, top, turn);
					float lit = exp(-1.5 * clamp(0.55 - close, 0.0, 1.2)) * mix(0.42, 1.0, smoothstep(-0.9, 0.9, further));
					lit *= mix(0.45, 1.0, smoothstep(TOWER_BASE, TOWER_BASE + 2.8, p.y));
					// Towers this large glow from within; their shade is never as dark as the sky.
					vec3 shade = mix(belly, lit_color, 0.30) * mix(0.66, 1.04, smoothstep(TOWER_BASE, top, p.y));
					vec3 shine = lit_color;
					set_on_fire(shine, shade, p.y * 0.85, dir, sun_dir);
					found = vec4(mix(shade, shine, smoothstep(0.08, 0.92, lit)), 1.0);
					break;
				}
				t += max(d * 0.72, 0.10);
			}
			// Below the base hangs a grey curtain of rain.
			float base_way = from.y + dir.y * middle;
			if (found.a < 0.5 && grow > 0.7 && base_way < TOWER_BASE + 0.4) {
				float streak = textureLod(noise_tex, vec2(dot(beside, vec2(-dir.z, dir.x)) * 0.09 + base_way * 0.02, 0.3), 0.0).r;
				float rain = smoothstep(4.2 * size, 1.2 * size, length(beside)) * smoothstep(0.25, 0.7, streak) * 0.62 * (grow - 0.7) / 0.3;
				found = vec4(belly * 0.66 * rain, rain);
			}
		}
		if (spread > 0.0 && middle > 0.0) {
			vec3 ice_lit = lit_color;
			vec3 ice_belly = belly;
			set_on_fire(ice_lit, ice_belly, top * 0.85, dir, sun_dir);
			vec4 ice = anvil(from, dir, size, top, spread, ice_lit, ice_belly);
			found = found.a > 0.5 ? vec4(mix(found.rgb, ice.rgb / max(ice.a, 0.001), ice.a * smoothstep(top - 1.9, top - 0.6, from.y + dir.y * middle)), 1.0) : ice + found * (1.0 - ice.a);
		}
		found.rgb = mix(found.rgb, sky_gradient(dir, sun_dir) * found.a, air);
		sum += found * (1.0 - sum.a);
	}
	return sum * smoothstep(-0.005, 0.02, dir.y);
}
