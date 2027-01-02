// How water looks, one rule for the real water (water.gdshader) and for the lakes and rivers that
// far_land.gdshader paints: its own colour, how much it mirrors, the mountains in it, the path of the sun.
// Needs sky_gradient, sun_light, cloud_mirror, water_waves, snow, sun_dir, sky_ambient, sky_pastel and a function
// float mirror_ground(vec2 xz): height of the land there, in the metres of the scene.
uniform vec3 absorb = vec3(0.62, 0.150, 0.185);              // light lost per metre
uniform vec3 deep_color = vec3(0.006, 0.048, 0.072);         // light the water throws back
uniform vec3 shallow_color = vec3(0.012, 0.125, 0.112);
uniform float glitter = 0.8;
global uniform vec2 air_density;  // haze and valley fog, per metre
// Of the air of the place, as in distance_fog.gdshader; see TerrainShape.air().
uniform float air_share = 1.0;
uniform float air_thins_over = 1000000.0;  // metres of height
uniform int land_steps = 18;               // looks along a mirrored ray for mountains

const float FAR_TRAY = 6.4;       // metres, as TrueShape.FAR_BED
const float FAR_DEEP = 16.0;      // as TrueShape.LAKE_DEPTH
// Between these heights above the lake, and these metres per pixel, its waves
// melt into one even surface.
const vec2 EVEN_ABOVE = vec2(120.0, 900.0);
const vec2 EVEN_PIXEL = vec2(0.60, 5.0);
const float GLINT_PIXELS = 1.5;  // size of a spark
const vec2 GLINT_ENDS = vec2(2.0, 7.0);  // metres per pixel between which sparks give way to an even glow
const vec2 SPARKS_STEEP = vec2(0.22, 0.48);  // sine of the angle down to the water where sparks fade out
const float GLOW_MOST = 1.6;     // the middle of the sun's path never gets brighter, or it burns out

const float LAND_FROM = 45.0;    // metres along the ray: first and last look for mountains
const float LAND_TO = 26000.0;
const float SHORE_FREE = 3.0;    // metres that land must rise over the water to be mirrored
const float DIM_MIRROR = 0.050;  // below this share nobody sees what is mirrored: only the sky, no search

// How much single waves have melted together, 0-1. over = metres of the eye above the water, covered = metres per pixel.
float evened(float over, float covered) {
	return smoothstep(EVEN_ABOVE.x, EVEN_ABOVE.y, over) * smoothstep(EVEN_PIXEL.x, EVEN_PIXEL.y, covered);
}

// From high above the many waves in one pixel each mirror something else: no single cloud and no cliff is
// seen in the lake any more, only the even light of the sky. 0 = clear picture, 1 = none.
const vec2 PICTURE_MELTS = vec2(0.05, 0.60);  // evened() between which that happens
float melted(float even) {
	return smoothstep(PICTURE_MELTS.x, PICTURE_MELTS.y, even);
}

// Waves too small to see still turn the mirror away at a flat angle.
float water_fresnel(float facing, float spread) {
	return 0.02 + 0.98 * pow(1.0 - facing, 5.0 * exp(-2.69 * spread)) / (1.0 + 22.7 * pow(spread, 1.5));
}

// Mirrored direction. calm = the surface without the slopes that hide behind the next wave.
vec3 mirrored_ray(vec3 eye, vec3 n, float spread) {
	vec3 calm = normalize(mix(vec3(0.0, 1.0, 0.0), n, mix(0.80, 0.45, smoothstep(0.35, 0.04, eye.y))));
	vec3 ray = reflect(-eye, calm);
	ray.y = max(ray.y, 0.012) + spread * 0.35 * (1.0 - eye.y);
	return normalize(ray);
}

// The bed of far land is a tray: the colour is that of water growing ever deeper. Gives the factor.
float tray_deeper(float depth) {
	float full = depth / FAR_TRAY;
	return clamp(depth + full * full * full * (FAR_DEEP - FAR_TRAY), depth, max(FAR_DEEP, depth)) / depth;
}

// Light goes down to the bed and comes back up to the eye. path = metres along the look, depth = straight down.
vec3 water_through(float path, float depth) {
	return exp(-absorb * min(path * 0.75 + depth * 0.55, 40.0));
}

vec3 water_body(float depth, vec3 through) {
	return mix(shallow_color, deep_color, 1.0 - exp(-depth * 0.33)) * (1.0 - through);
}

// Under a rosy sky little green comes back out of the depth.
vec3 water_glow(vec3 body) {
	// Under a closed cover a pale lake is never brighter than the sky above it.
	float pale = max(body.g, body.b) * sky_cover.a;
	return body / (1.0 + pale * 9.0) * sky_ambient * 2.3 * mix(vec3(1.0), vec3(0.95, 0.42, 0.56), sky_pastel);
}

// Colour of the air on this way, and in w how much of it there is.
vec4 air_between(vec3 from, vec3 dir, float dist) {
	float low = exp(-max(from.y, 0.0) / air_thins_over);
	float high = exp(-max(from.y + dir.y * dist, 0.0) / air_thins_over);
	float haze = air_density.x * air_share * (low + high) * 0.5 * dist * 0.85;
	float fog = air_density.y * dist * 0.7;
	// As in distance_fog.gdshader: under a closed cover the haze takes its colour, not that of a bright horizon.
	vec3 hazy = mix(sky_gradient(normalize(vec3(dir.x, 0.05, dir.z)), sun_dir), sky_cover.rgb * mix(COVER_THIN, 1.0, 0.55 * smoothstep(0.02, 0.30, dir.y)), sky_cover.a);
	vec3 air = (hazy * haze + sky_ambient * 2.0 * fog) / max(haze + fog, 0.00001);
	return vec4(air, 1.0 - exp(-haze - fog));
}

// Reflected land gets the same haze as the land itself.
vec3 through_air(vec3 color, vec3 from, vec3 dir, float dist) {
	vec4 air = air_between(from, dir, dist);
	return mix(color, air.rgb, air.a);
}

#include "climate_lines.gdshaderinc"

// A mountain as the water shows it: meadow, wood, rock and snow in large soft patches.
// wide = metres that melt into one. Gives its colour, and its normal for the light.
vec3 mirrored_land(vec3 q, float wide, out vec3 n) {
	float reach = max(wide, 60.0);
	float here = mirror_ground(q.xz);
	vec2 slope = vec2(mirror_ground(q.xz + vec2(reach, 0.0)) - here, mirror_ground(q.xz + vec2(0.0, reach)) - here) / reach;
	n = normalize(vec3(-slope.x, 1.0, -slope.y));
	float cold = here * climate_share;
	float steep = length(slope);
	vec2 land = q.xz + wave_zero;
	float patches = textureLod(mark_tex, land * 0.00061 + 0.23, log2(max(wide / 3.2, 1.0))).b - 0.5;
	vec3 color = by_season(vec3(0.100, 0.150, 0.034), vec3(0.086, 0.142, 0.031), vec3(0.135, 0.128, 0.036), vec3(0.155, 0.132, 0.076));
	vec3 trees = by_season(vec3(0.034, 0.064, 0.024), vec3(0.030, 0.058, 0.022), vec3(0.085, 0.066, 0.024), vec3(0.052, 0.054, 0.046));
	float line = cold - tree_line + patches * 120.0;
	color = mix(color, trees, smoothstep(-0.12, 0.12, patches * 0.9 + steep * 0.9 - 0.22) * smoothstep(30.0, -60.0, line));
	float rock = max(smoothstep(0.75, 1.15, steep - patches * 0.4 + 0.25 * smoothstep(-60.0, 60.0, line)), smoothstep(150.0, 330.0, line));
	color = mix(color, vec3(0.225, 0.224, 0.222), rock);
	float white = smoothstep(-25.0, 70.0, cold - dot(season, snow_lines) + patches * 130.0) * smoothstep(1.5, 0.9, steep);
	white = max(white, fresh_snow(here) * smoothstep(1.4, 0.8, steep));
	return mix(color, SNOW_COLOR, white);
}

// Mountains and sky along a mirrored ray. spread = slope of the waves nobody sees: it blurs the skyline.
// covered = metres of water per pixel, away = metres to the eye. strength = how much of it is seen at all.
// melts = melted(). sunlit = what the sun adds when it shines, for light().
vec3 land_and_sky(vec3 from, vec3 ray, float spread, float covered, float away, float strength, float rough, float jitter, float melts, out vec3 sunlit) {
	vec3 sky = sky_gradient(ray, sun_dir);
	sunlit = vec3(0.0);
	if (melts > 0.99) {
		return under_cover(sky, ray, 0.0);
	}
	vec3 color = mix(with_clouds(sky, from, ray, rough, jitter), under_cover(sky, ray, 0.0), melts);
	if (strength < DIM_MIRROR) {
		return color;
	}
	// How far the land rises over the ray, as a slope: its largest value is the skyline. Every look takes
	// part in it, so that no single step shows.
	float soft = 0.006 + spread * 0.22 + melts * 0.10;
	float growth = pow(LAND_TO / LAND_FROM, 1.0 / float(max(land_steps - 1, 1)));
	float d = LAND_FROM;
	float most = -1.0;
	float most_at = d;
	float before = -SHORE_FREE;
	float before_at = 0.0;
	float hit = 0.0;
	for (int i = 0; i < land_steps; i++) {
		vec3 p = from + ray * d;
		if (p.y > 4300.0) {
			break;
		}
		float over = mirror_ground(p.xz) - p.y - SHORE_FREE * smoothstep(1500.0, 200.0, d);
		if (over / d > most) {
			most = over / d;
			most_at = d;
		}
		if (over > 0.0 && hit <= 0.0) {
			// Between this look and the one before, where a straight slope would meet the ray; then once more.
			float low = before_at;
			float high = d;
			float below = before;
			float above = over;
			for (int k = 0; k < 2; k++) {
				float at = mix(low, high, clamp(below / (below - above), 0.05, 0.95));
				vec3 q = from + ray * at;
				float there = mirror_ground(q.xz) - q.y - SHORE_FREE * smoothstep(1500.0, 200.0, at);
				if (there > 0.0) {
					high = at;
					above = there;
				} else {
					low = at;
					below = there;
				}
			}
			hit = mix(low, high, clamp(below / (below - above), 0.0, 1.0));
		}
		if (hit > 0.0 && most > soft) {
			break;
		}
		before = over;
		before_at = d;
		d *= growth;
	}
	if (most > -soft * 4.0 && most < soft) {
		// The ridge itself lies between two looks.
		float half_way = sqrt(growth);
		for (int k = 0; k < 2; k++) {
			float at = k == 0 ? most_at * half_way : most_at / half_way;
			vec3 q = from + ray * at;
			most = max(most, (mirror_ground(q.xz) - q.y - SHORE_FREE * smoothstep(1500.0, 200.0, at)) / at);
		}
	}
	float share = smoothstep(-soft, soft, most) * smoothstep(DIM_MIRROR, DIM_MIRROR * 1.8, strength) * (1.0 - melts);
	if (share <= 0.0) {
		return color;
	}
	float at = hit > 0.0 ? hit : most_at;
	vec3 q = from + ray * at;
	vec3 n;
	vec3 land = mirrored_land(q, at * (0.012 + spread * 0.5) + covered * (1.0 + at / away), n);
	vec4 air = air_between(from, ray, at);
	vec3 seen = land * (sky_ambient * 1.15 + sky_horizon * 0.35);
	float reaches = light_reaches(vec3(q.x, mirror_ground(q.xz) + 8.0, q.z));
	// Alpenglow, as on the land itself.
	float glows = sky_pastel * smoothstep(0.10, -0.02, sun_dir.y) * smoothstep(-0.12, -0.05, sun_dir.y) * smoothstep(300.0, 560.0, q.y * climate_share);
	seen += land * vec3(1.0, 0.107, 0.055) * 0.6 * glows * reaches * smoothstep(-0.15, 0.75, dot(n.xz, normalize(sun_dir.xz + 0.0001)) * 1.4 + n.y * 0.25);
	sunlit = land * smoothstep(0.0, 0.75, dot(n, sun_dir)) * reaches * (1.0 - air.a) * share;
	return mix(color, mix(seen, air.rgb, air.a), share);
}

// Wave tops that flash for a moment: one round spark per cell of the lake, two
// or three pixels large at every distance, so they show no pattern.
float far_glints(vec2 p, float covered) {
	float level = log2(covered * GLINT_PIXELS);
	float share = fract(level);
	float sum = 0.0;
	// Turned, every row pushed aside, every spark at its own place and some
	// missing: or they would stand in rows and columns.
	p = mat2(vec2(0.788, 0.616), vec2(-0.616, 0.788)) * p;
	for (int i = 0; i < 2; i++) {
		vec2 at = p / exp2(floor(level) + float(i));
		at.x += fract(sin(mod(floor(at.y), 4096.0) * 91.345) * 47453.5453) * 7.0;
		vec2 cell = mod(floor(at), 4096.0);
		vec2 rnd = fract(sin(vec2(dot(cell, vec2(12.9898, 78.233)), dot(cell, vec2(39.346, 11.135)))) * 43758.5453);
		float flash = max(sin(TIME * (0.9 + rnd.y * 0.9) + rnd.x * TAU), 0.0) * step(0.35, fract(rnd.x * 57.31 + rnd.y * 23.17));
		vec2 off = fract(at) - 0.5 - (fract(rnd * 31.7) - 0.5) * 0.34;
		sum += flash * flash * 22.0 * smoothstep(0.36, 0.04, length(off)) * (i == 0 ? 1.0 - share : share);
	}
	return sum;
}

// Sparks of far waves, 1 on average. Looking steeply down one sees them as single dots, and from far
// away they would only flicker: there the even glow stays.
float sparks(vec2 p, float covered, float up, float even) {
	float flat_view = (1.0 - smoothstep(SPARKS_STEEP.x, SPARKS_STEEP.y, up)) * (1.0 - smoothstep(GLINT_ENDS.x, GLINT_ENDS.y, covered));
	return even * flat_view > 0.0 ? mix(1.0, far_glints(p, covered / sqrt(max(up, 0.05))), even * flat_view) : 1.0;
}

// Never narrower than the sun looks through the softest waves.
// From above gusts of all sizes lie in one pixel: the edge of the path frays out.
float sun_path_width(float spread_squared, float even) {
	return 0.0011 + 2.0 * spread_squared * (1.0 + 0.7 * even);
}

const float SPARKS_STRONG = 0.45;  // how much of the path breaks up into them

// Weak warm light over blue water would be brown: from high above a high sun lays silver on it, a low one gold.
vec3 shine_color(vec3 light, float height, float even) {
	return mix(light, vec3(dot(light, vec3(0.30, 0.50, 0.20))) * vec3(0.94, 1.0, 1.05), even * 0.85 * smoothstep(0.12, 0.45, height));
}

// The path of the sun or the moon on the water. width = GGX alpha squared.
float water_shine(vec3 n, vec3 v, vec3 l, float width, float even, float spark) {
	vec3 halfway = normalize(v + l);
	float facing = clamp(dot(n, l), 0.0, 1.0);
	float nh = clamp(dot(n, halfway), 0.0, 1.0);
	float d = nh * nh * (width - 1.0) + 1.0;
	float fresnel = 0.02 + 0.98 * pow(1.0 - clamp(dot(l, halfway), 0.0, 1.0), 5.0);
	float seen = max(max(facing, 0.05) * max(dot(n, v), 0.05), 0.02);
	float shine = width / (PI * d * d) * fresnel * facing / (4.0 * seen);
	if (even > 0.0) {
		// The middle glows, towards the edge the path breaks up into glints.
		float middle = width / d;
		float soft = GLOW_MOST * (1.0 - exp(-shine / GLOW_MOST));
		float broken = smoothstep(0.04, 0.22, middle) * (1.0 - 0.75 * smoothstep(0.35, 0.95, middle));
		shine = mix(shine, soft * mix(1.0, spark, broken * SPARKS_STRONG), even);
	}
	return min(shine, 120.0) * glitter;
}
