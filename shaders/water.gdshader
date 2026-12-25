shader_type spatial;
// Lakes, river and brook. See water.gd for UV and COLOR.
// Light that comes back from the bed and out of the water itself, tinted by
// depth, plus the mirror image, foam and the glitter of sun and moon.
render_mode cull_disabled, depth_draw_never, ambient_light_disabled;
#include "include/sky_gradient.gdshaderinc"
#include "include/sun_light.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
global uniform sampler2D mountain_heights : repeat_disable, filter_linear;
global uniform float rain_amount;
global uniform vec2 wind_vector;
global uniform vec2 wind_travel;
global uniform vec3 sky_ambient;
global uniform vec2 air_density;  // haze and valley fog, per metre
global uniform vec3 sun_dir;

uniform float current_speed = 1.15;                          // m/s
uniform vec3 absorb = vec3(0.62, 0.150, 0.185);              // light lost per metre
uniform vec3 deep_color = vec3(0.006, 0.048, 0.072);         // light the water throws back
uniform vec3 shallow_color = vec3(0.012, 0.125, 0.112);
uniform vec3 crest_color = vec3(0.030, 0.230, 0.170);        // sun shining through a crest
uniform vec3 foam_color = vec3(0.74, 0.79, 0.80);
uniform float caustic_strength = 0.85;
uniform float glitter = 0.8;
// On the big map the water bends with the round earth, metres per square metre.
uniform float earth_drop = 0.0;
// The bed of far land is a tray FAR_TRAY metres deep. Between these distances from the middle
// of the place the true bed ends; beyond, the colour is that of water growing ever deeper.
uniform vec2 true_bed = vec2(1000000.0, 1000001.0);
const float FAR_TRAY = 6.4;       // as TrueShape.FAR_BED
const float FAR_DEEP = 16.0;      // as TrueShape.LAKE_DEPTH

// White water behind stones, piles and mill wheels, in the river's UV.
uniform sampler2D wake_tex : repeat_disable, filter_linear, hint_default_black;
uniform vec4 wake_area = vec4(0.0, 0.0, 1.0, 1.0);           // UV corner and size
// Rings and wakes round the player and the boat, see water_ripples.gd.
uniform sampler2D ripple_tex : repeat_disable, filter_linear, hint_default_black;
uniform vec4 ripple_area = vec4(0.0);                        // middle x, z, size, strength

#include "include/water_waves.gdshaderinc"
#include "include/cloud_mirror.gdshaderinc"
#include "include/season.gdshaderinc"
#include "include/water_mirror.gdshaderinc"

// Long waves under boats, see swell.gd: metres high, and seconds. 0 = none.
uniform float swell = 0.0;
uniform float swell_seconds = 0.0;
// Inside of a boat that must stay dry: x, z, sine and cosine of its turn; half width and length.
uniform vec4 dry_hull = vec4(0.0);
uniform vec2 dry_half = vec2(0.0);

// Between these heights above the lake, and these metres per pixel, its waves
// melt into one even surface.
const vec2 EVEN_ABOVE = vec2(40.0, 160.0);
const vec2 EVEN_PIXEL = vec2(0.12, 0.60);
const float GLINT_PIXELS = 2.6;  // size of a spark
const vec2 STEEP = vec2(0.22, 0.48);  // sine of the angle down to the water where sparks fade out
const float GLOW_MOST = 1.6;     // the middle of the sun's path never gets brighter, or it burns out

varying vec3 world_pos;
varying float swell_here;
varying float under_rock;    // 1 = inside a passage, where no sun comes: UV2.y
// From fragment() to light().
varying vec3 body_light;     // colour of the water body in full light
varying vec3 crest_light;
varying vec3 bed_glow;       // bright lines on the bed, minus the shade between them
varying float glitter_width; // GGX alpha squared
varying float foam_cover;
varying float glints;        // sparks of far waves, 1 on average
varying float seen_even;

// Height and slope along x and z, for a height of one metre.
vec3 swell_wave(vec2 p) {
	const vec4 waves[3] = {vec4(17.0, 0.97, -0.24, 0.50), vec4(10.5, 0.80, -0.60, 0.32), vec4(7.0, 0.90, 0.43, 0.18)};
	const float speeds[3] = {5.1, 4.0, 3.3};
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 3; i++) {
		float k = TAU / waves[i].x;
		float phase = k * (dot(p, waves[i].yz) - speeds[i] * swell_seconds);
		sum += waves[i].w * vec3(sin(phase), k * cos(phase) * waves[i].yz);
	}
	return sum;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	swell_here = swell * smoothstep(0.2, 3.0, UV2.x);
	under_rock = UV2.y;
	if (swell_here > 0.0) {
		float up = swell_wave(world_pos.xz).x * swell_here;
		VERTEX.y += up;
		world_pos.y += up;
	}
	vec2 off = world_pos.xz - CAMERA_POSITION_WORLD.xz;
	VERTEX.y -= dot(off, off) * earth_drop;
}

float bed_caustics(vec2 p) {
	vec2 a = p * 0.29 + vec2(TIME * 0.031, TIME * 0.022);
	vec2 b = vec2(p.y, -p.x) * 0.235 + vec2(-TIME * 0.027, TIME * 0.035) + 0.4;
	return min(texture(mark_tex, a).r, texture(mark_tex, b).r) * 7.6;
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

void fragment() {
	vec2 current = normalize(COLOR.rg * 2.0 - 1.0);
	float lake = COLOR.b;
	vec2 xz = world_pos.xz;
	if (dry_half.x > 0.0) {
		vec2 off = xz - dry_hull.xy;
		vec2 in_hull = vec2(off.x * dry_hull.w - off.y * dry_hull.z, off.x * dry_hull.z + off.y * dry_hull.w) / dry_half;
		if (abs(in_hull.y) < 0.65 && abs(in_hull.x) < pow(1.0 - pow(abs(in_hull.y), 2.7), 0.8)) {
			discard;
		}
	}
	float far = -VERTEX.z;
	vec3 to_eye = CAMERA_POSITION_WORLD - world_pos;
	float away = length(to_eye);
	vec3 eye = to_eye / away;
	float wind = length(wind_vector);

	vec2 wake_uv = (UV - wake_area.xy) / wake_area.zw;
	float wake = texture(wake_tex, wake_uv).r * (1.0 - lake * 0.7);
	float rapid = clamp(COLOR.a * (1.0 - lake) + wake * 0.6, 0.0, 1.0);

	// Waves.
	Waves waves = Waves(vec2(0.0), 0.0, 0.0);
	float ruffle = 0.0;
	float even = 0.0;
	float covered = 1.0;
	if (lake > 0.01) {
		// Metres of lake that one pixel covers, only seen from a hill or mountain.
		// Whoever stands at the shore or sits in a boat sees every wave as before.
		covered = away * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
		even = smoothstep(EVEN_ABOVE.x, EVEN_ABOVE.y, to_eye.y) * smoothstep(EVEN_PIXEL.x, EVEN_PIXEL.y, covered) * lake;
		ruffle = ruffled(xz, wind_travel, even);
		ruffle = mix(ruffle, mix(1.1, 0.65 + 0.55 * ruffle, even), smoothstep(5.0, 12.0, wind));
		waves = lake_waves(xz, wind, ruffle, away, even);
	}
	if (swell_here > 0.0) {
		vec3 rise = swell_wave(xz) * swell_here;
		waves.slope += rise.yz;
		waves.height += rise.x * 1.2;
	}
	if (lake < 0.99) {
		Waves river = river_waves(UV, current_speed, rapid, away);
		// UV.x grows to the right of the way upstream.
		river.slope = vec2(-current.y, current.x) * river.slope.x - current * river.slope.y;
		waves.slope = mix(river.slope, waves.slope, lake);
		waves.spread = mix(river.spread, waves.spread, lake);
		waves.height = mix(river.height, waves.height, lake);
	}
	if (rain_amount > 0.01) {
		float close = 1.0 - smoothstep(14.0, 38.0, away);
		if (close > 0.0) {
			vec2 rings = rain_rings(xz, 1.7) + rain_rings(xz.yx + 4.7, 2.6) + rain_rings(xz + 9.1, 3.9);
			waves.slope += rings * 0.55 * min(rain_amount * 1.4, 1.0) * close;
		}
		waves.spread += rain_amount * 0.006 * (1.0 - close * 0.7);
	}
	float ripple_foam = 0.0;
	if (ripple_area.w > 0.0) {
		vec2 ruv = (xz - ripple_area.xy) / ripple_area.z + 0.5;
		vec2 rim = smoothstep(vec2(0.5), vec2(0.42), abs(ruv - 0.5));
		float inside = rim.x * rim.y * ripple_area.w;
		if (inside > 0.0) {
			vec2 texel = 1.0 / vec2(textureSize(ripple_tex, 0));
			vec4 here = textureLod(ripple_tex, ruv, 0.0);
			float right = textureLod(ripple_tex, ruv + vec2(texel.x, 0.0), 0.0).r;
			float left = textureLod(ripple_tex, ruv - vec2(texel.x, 0.0), 0.0).r;
			float down = textureLod(ripple_tex, ruv + vec2(0.0, texel.y), 0.0).r;
			float up = textureLod(ripple_tex, ruv - vec2(0.0, texel.y), 0.0).r;
			waves.slope += clamp(vec2(right - left, down - up) / (2.0 * texel.x * ripple_area.z), vec2(-0.6), vec2(0.6)) * inside;
			ripple_foam = here.b * inside;
		}
	}
	vec3 n = normalize(vec3(-waves.slope.x, 1.0, -waves.slope.y));
	vec3 view_n = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float spread = sqrt(waves.spread);

	// The bed, seen through moving water.
	float straight = view_depth(SCREEN_UV, INV_PROJECTION_MATRIX);
	float thick = max(straight - far, 0.0);
	vec3 flat_n = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec2 bent_uv = SCREEN_UV + (view_n.xy - flat_n.xy) * vec2(1.0, -1.0) * 0.085 * clamp(thick, 0.0, 1.0) / max(far * 0.35, 1.0);
	bent_uv = clamp(bent_uv, vec2(0.002), vec2(0.998));
	float bent = view_depth(bent_uv, INV_PROJECTION_MATRIX);
	if (bent < far + 0.02) {
		bent_uv = SCREEN_UV;
		bent = straight;
	}
	float path = max(bent - far, 0.0) * away / max(far, 0.01);
	float depth = thick * away / max(far, 0.01) * max(eye.y, 0.02);  // metres straight down
	float bent_depth = path * max(eye.y, 0.02);
	float in_tray = smoothstep(true_bed.x, true_bed.y, max(abs(xz.x), abs(xz.y))) * lake;
	if (in_tray > 0.0 && bent_depth > 0.01) {
		float full = bent_depth / FAR_TRAY;
		float deeper = mix(1.0, clamp(bent_depth + full * full * full * (FAR_DEEP - FAR_TRAY), bent_depth, max(FAR_DEEP, bent_depth)) / bent_depth, in_tray);
		path *= deeper;
		bent_depth *= deeper;
	}
	// Light goes down to the bed and comes back up to the eye.
	vec3 through = exp(-absorb * min(path * 0.75 + bent_depth * 0.55, 40.0));
	vec3 bed = textureLod(screen_tex, bent_uv, 0.0).rgb * through;
	vec3 body = mix(shallow_color, deep_color, 1.0 - exp(-bent_depth * 0.33)) * (1.0 - through);

	// Waves too small to see still turn the mirror away at a flat angle.
	float facing = clamp(dot(n, eye), 0.0, 1.0);
	float fresnel = 0.02 + 0.98 * pow(1.0 - facing, 5.0 * exp(-2.69 * spread)) / (1.0 + 22.7 * pow(spread, 1.5));

	// Slopes that lean away from a flat eye are hidden behind the next wave.
	vec3 calm = normalize(mix(vec3(0.0, 1.0, 0.0), n, mix(0.80, 0.45, smoothstep(0.35, 0.04, eye.y))));
	vec3 ray = reflect(-eye, calm);
	ray.y = max(ray.y, 0.012) + spread * 0.35 * (1.0 - eye.y);
	ray = normalize(ray);
	float blur = min(spread * 0.55 * abs(PROJECTION_MATRIX[1][1]) * 0.5, 0.10);
	vec3 mirrored = mirror_image(world_pos, VERTEX, ray, SCREEN_UV, FRAGCOORD.xy, blur, fresnel, even * spread, VIEW_MATRIX, PROJECTION_MATRIX, INV_PROJECTION_MATRIX);

	// Foam: at the edge, around stones, on rapids, on storm waves.
	float t = TIME * current_speed;
	float foam_near = 1.0 - smoothstep(60.0, 220.0, away);
	float amount = 0.0;
	if (lake < 0.99) {
		float shore = 1.0 - smoothstep(0.03, 0.20, depth);
		amount = shore * mix(0.18, 0.55, rapid) + smoothstep(0.35, 1.0, rapid) * (0.42 + waves.height * 0.35) + wake * 0.85;
		// Long threads of foam travel down the middle.
		float thread = texture(mark_tex, vec2(UV.x * 0.30, (UV.y + t * 1.1) * 0.022)).b;
		amount += smoothstep(0.70, 0.96, thread) * mix(0.22, 0.42, rapid) * foam_near;
		amount *= 1.0 - lake;
	}
	if (lake > 0.01) {
		float caps = smoothstep(5.5, 13.0, wind) * smoothstep(0.35, 1.0, waves.height * 0.6 + ruffle * 0.45) * 0.55;
		if (depth < 0.65) {
			// Small waves run up the shore: lines that follow the depth.
			float shoal = depth * 5.2 + TIME * 0.33 + texture(mark_tex, xz * 0.021).b * 1.6;
			float swash = pow(1.0 - fract(shoal), 5.0) * smoothstep(0.62, 0.10, depth) * mix(0.40, 0.75, smoothstep(1.0, 8.0, wind));
			// Glassy water only wets the stones.
			caps += (swash * foam_near + (1.0 - smoothstep(0.0, 0.06, depth)) * 0.30) * mix(0.15, 1.0, smoothstep(GLASS_WIND.x, GLASS_WIND.y, wind));
		}
		amount += caps * lake;
	}
	amount = clamp(amount + ripple_foam, 0.0, 1.0);
	float foam = 0.0;
	if (amount > 0.02) {
		vec2 river_p = vec2(UV.x, (UV.y + t) * 0.45);
		float lace = lake > 0.5 ? texture(mark_tex, xz * 0.36 + vec2(TIME * 0.011, -TIME * 0.007) + waves.slope * 0.10).g
				: texture(mark_tex, river_p * 0.34).g * 0.6 + texture(mark_tex, vec2(UV.x * 0.8 + 0.3, (UV.y + t * 1.25) * 0.24) * 0.62).g * 0.4;
		foam = smoothstep(1.02 - amount * 0.92, 1.28 - amount * 0.80, lace + amount * 0.12) * min(amount * 3.0, 1.0);
		// Foam is a skin of bubbles: thin at its edges, never one flat white.
		float bubbles = texture(mark_tex, vec2(UV.x, UV.y + t * (1.0 - lake)) * 1.35).g;
		foam *= mix(1.0, 0.45 + 0.75 * bubbles, 1.0 - smoothstep(12.0, 45.0, away));
	}
	// Air bubbles below the foam turn the water pale.
	float milk = clamp(amount * 1.3 - 0.42, 0.0, 0.75) * (1.0 - lake * 0.5);

	// Thin water at the shore laps up and down and lets the gravel through.
	float lap = 0.018 * sin(TIME * 0.9 + (sin(xz.x * 0.31) + sin(xz.y * 0.37 + xz.x * 0.11)) * 1.7) + 0.018;
	float cover = smoothstep(0.0, 0.055, depth - lap);

	body = mix(body, vec3(0.075, 0.215, 0.205), milk);
	bed *= 1.0 - milk;
	vec3 glow = body * sky_ambient * 2.3 + crest_color * sky_ambient * max(waves.height, 0.0) * 0.25 * (1.0 - through.g);
	// Under a rosy sky little green comes back out of the depth.
	glow *= mix(vec3(1.0), vec3(0.95, 0.42, 0.56), sky_pastel);
	vec3 water = mix(bed + glow, mirrored, fresnel);
	water = mix(water, foam_color * sky_ambient * 1.05, foam);
	EMISSION = mix(textureLod(screen_tex, SCREEN_UV, 0.0).rgb, water, cover);

	float wet_part = (1.0 - fresnel) * (1.0 - foam) * cover;
	body_light = body * wet_part;
	float crest = smoothstep(0.25, 1.2, waves.height + length(waves.slope) * 0.8);
	crest_light = crest_color * crest * (1.0 - through.g) * wet_part * (1.0 - smoothstep(80.0, 300.0, away));
	bed_glow = vec3(0.0);
	float clear_view = (1.0 - smoothstep(2.0, 5.5, bent_depth)) * smoothstep(0.05, 0.45, bent_depth) * (1.0 - smoothstep(25.0, 70.0, away));
	if (clear_view > 0.01) {
		vec2 bed_xz = CAMERA_POSITION_WORLD.xz - eye.xz * (away + path) - sun_dir.xz * bent_depth * 0.6;
		bed_glow = bed * (bed_caustics(bed_xz) - 0.75) * caustic_strength * clear_view * wet_part;
	}
	// Never narrower than the sun looks through the softest waves.
	// From above gusts of all sizes lie in one pixel: the edge of the path frays out.
	glitter_width = 0.0011 + 2.0 * waves.spread * (1.0 + 0.7 * even);
	foam_cover = foam * cover;
	seen_even = even;
	// Looking steeply down one sees them as single dots: there the even glow stays.
	float flat_view = 1.0 - smoothstep(STEEP.x, STEEP.y, eye.y);
	glints = even * flat_view > 0.0 ? mix(1.0, far_glints(xz, covered / sqrt(max(eye.y, 0.05))), even * flat_view) : 1.0;
	ALBEDO = vec3(1.0);
	ROUGHNESS = 0.2;
	SPECULAR = cover * (1.0 - foam);
	NORMAL = view_n;
}

void light() {
	float unblocked = LIGHT_IS_DIRECTIONAL ? light_reaches(world_pos) * (1.0 - under_rock) : 1.0;
	vec3 incoming = LIGHT_COLOR * ATTENUATION * unblocked;
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float height = clamp(dot(up, LIGHT), 0.0, 1.0);
	float facing = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	// The body scatters light from all depths, so a low sun still fills it.
	vec3 scattered = body_light * sqrt(height) * 0.52;
	float against = pow(clamp(dot(VIEW, -normalize(LIGHT - up * dot(up, LIGHT) + 0.0001)), 0.0, 1.0), 2.0);
	scattered += crest_light * (0.18 + 1.1 * against);
	scattered += foam_color * foam_cover * mix(facing, 1.0, 0.25);
	DIFFUSE_LIGHT += incoming * scattered / PI;
	float strength = dot(incoming, vec3(0.333)) / PI;
	DIFFUSE_LIGHT += bed_glow * strength * strength / (strength * strength + 1.0) * 1.15 * height;

	vec3 halfway = normalize(VIEW + LIGHT);
	float nh = clamp(dot(NORMAL, halfway), 0.0, 1.0);
	float d = nh * nh * (glitter_width - 1.0) + 1.0;
	float fresnel = 0.02 + 0.98 * pow(1.0 - clamp(dot(LIGHT, halfway), 0.0, 1.0), 5.0);
	float seen = max(max(facing, 0.05) * max(dot(NORMAL, VIEW), 0.05), 0.02);
	float shine = glitter_width / (PI * d * d) * fresnel * facing / (4.0 * seen);
	if (seen_even > 0.0) {
		// The middle glows, towards the edge the path breaks up into glints.
		float middle = glitter_width / d;
		float soft = GLOW_MOST * (1.0 - exp(-shine / GLOW_MOST));
		float broken = smoothstep(0.04, 0.22, middle) * (1.0 - 0.75 * smoothstep(0.35, 0.95, middle));
		shine = mix(shine, soft * mix(1.0, glints, broken), seen_even);
	}
	SPECULAR_LIGHT += incoming / PI * SPECULAR_AMOUNT * min(shine, 120.0) * glitter;
}
