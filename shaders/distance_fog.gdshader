shader_type spatial;
// Fullscreen layer: haze and valley fog over any distance, integrated along the
// view ray. The built-in volumetric fog only reaches a short way and adds shafts.
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
#include "include/fog_height.gdshaderinc"
#include "include/sky_gradient.gdshaderinc"
#include "include/sun_light.gdshaderinc"
#include "include/room.gdshaderinc"
#include "include/cloud_sheets.gdshaderinc"

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
global uniform sampler2D cloud_veil : repeat_disable, filter_linear;  // clouds before this spot: how much, how far
global uniform float cloud_height;                                    // of their bases, m
global uniform vec2 wind_travel;
uniform vec3 fog_color;
uniform vec3 shade_color;   // haze where no sun reaches
uniform vec3 sun_part;      // the share of fog_color that comes from the sun
uniform vec3 glow_color;
global uniform vec3 sun_dir;
uniform float haze_density = 0.0003;
uniform float haze_scale = 650.0;
uniform vec2 wood_haze = vec2(0.0, 110.0);  // damp air between the trunks: per metre, and how far, metres
uniform float fog_density = 0.0;
uniform float fog_top = 40.0;
uniform float fog_waves = 1.0;    // how many times larger the billows of the fog are
uniform float near_share = 1.0;   // valley fog close by that is left to this layer
uniform float near_range = 160.0; // the rest is drawn by the volumetric fog, up to here
global uniform float rain_amount;
uniform float closed = 0.0;       // 1 = closed cloud cover
uniform vec3 cover_light;         // colours of the closed cover, as in sky.gdshader
uniform vec3 cover_dark;
uniform vec4 deck;                // high fog: lower edge, upper edge, amount
uniform float sky_closed = 0.0;   // share of the closed cover in the sky
uniform float below_deck;         // 1 = the camera looks at it from below
uniform sampler2D cell_tex : repeat_enable, filter_linear_mipmap;
uniform float layered = 0.0;      // broken layers that let single beams through
uniform vec3 gap_beam;            // their colour
uniform vec2 cloud_travel;        // km
// Air far below the eye lies in blue shade while the sun is low. 0 = off, see TerrainShape.air().
uniform float deep_shade = 0.0;
const vec2 DEEP = vec2(60.0, 230.0);       // metres below the eye
const vec3 DEEP_BLUE = vec3(0.50, 0.80, 1.34);
uniform vec3 beam_color;          // light shafts around the sun, black = none

const float CLOUD_HAZE = 0.45;
const int LIGHT_STEPS = 10;
const int BEAM_STEPS = 14;
const int GAP_STEPS = 14;
const float GAP_REACH = 9000.0;   // metres in front of the camera where beams show
uniform float sky_distance = 6000.0;
// Whoever flies high looks through the air down to the horizon: it counts so far, from and to these heights of the eye.
const vec2 HIGH_EYE = vec2(1500.0, 6000.0);
const float HIGH_DISTANCE = 200000.0;
uniform float blue_from = 300.0;  // between these distances haze turns blue
uniform float blue_to = 2600.0;

// Shafts of light between ridges, trees and towers: how much open sky lies
// between this pixel and the sun?
float beams(vec2 uv, vec4 sun_clip, float jitter, sampler2D depths) {
	if (sun_clip.w <= 0.0) {
		return 0.0;
	}
	vec2 sun_uv = sun_clip.xy / sun_clip.w * 0.5 + 0.5;
	vec2 off = abs(sun_uv - 0.5);
	float in_view = 1.0 - smoothstep(0.5, 0.85, max(off.x, off.y));
	if (in_view <= 0.0) {
		return 0.0;
	}
	vec2 hop = (sun_uv - uv) * 0.92 / float(BEAM_STEPS);
	float open = 0.0;
	for (int i = 0; i < BEAM_STEPS; i++) {
		vec2 at = clamp(uv + hop * (float(i) + jitter), vec2(0.002), vec2(0.998));
		open += step(textureLod(depths, at, 0.0).r, 0.0000001);
	}
	open /= float(BEAM_STEPS);
	return open * open * in_view;
}

// How much sun comes through the gaps of a broken layer along this ray, 0-1?
float gap_beams(vec3 from, vec3 dir, float dist, float jitter) {
	float under = cloud_height + 100.0 - from.y;
	if (under <= 0.0) {
		return 0.0;  // no beams above the layer
	}
	float way = min(dist, GAP_REACH);
	if (dir.y > 0.001) {
		way = min(way, under / dir.y);
	}
	vec2 slant = sun_dir.xz / max(sun_dir.y, 0.12);
	float sum = 0.0;
	for (int i = 0; i < GAP_STEPS; i++) {
		vec3 p = from + dir * way * (float(i) + jitter) / float(GAP_STEPS);
		vec2 km = (p.xz + slant * (under + from.y - p.y)) * 0.001 - cloud_travel;
		sum += 1.0 - smoothstep(-0.10, 0.07, layer_depth(km, cell_tex, noise_tex, layered));
	}
	sum /= float(GAP_STEPS);
	// More contrast between beam and shade.
	return smoothstep(0.05, 0.75, sum) * smoothstep(0.0, GAP_REACH * 0.35, way);
}

// Height of the billows on the sea of fog, about -0.5 to 0.5.
float deck_wave(vec2 at, float scale) {
	return textureLod(noise_tex, at * 0.00070 / scale, 1.0).r * 0.72 + textureLod(noise_tex, at * vec2(0.0031, 0.0042) / scale + 0.3, 1.0).r * 0.28 - 0.5;
}

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, max(depth, 0.0000001), 1.0);
	view.xyz /= view.w;
	vec3 dir = normalize((INV_VIEW_MATRIX * vec4(view.xyz, 0.0)).xyz);
	// Exactly 0: land just before the end of the view has less than a ten-millionth.
	bool is_sky = depth <= 0.0;
	// A cloud also hides the air behind it: haze only up to the cloud, whatever stands there.
	vec2 clouded = textureLod(cloud_veil, SCREEN_UV, 0.0).rg;
	vec3 from = CAMERA_POSITION_WORLD;
	float counts = is_sky ? sky_distance : mix(sky_distance, max(sky_distance, HIGH_DISTANCE), smoothstep(HIGH_EYE.x, HIGH_EYE.y, from.y));
	float dist = is_sky ? sky_distance : min(mix(length(view.xyz), min(length(view.xyz), clouded.g), clouded.r), counts);
	vec3 to = from + dir * dist;
	float whole = is_sky ? dist : min(length(view.xyz), counts);  // to the land, whatever cloud is before it
	float sky_share = mix(1.0, 0.22, smoothstep(0.03, 0.30, dir.y));  // folds of the clouds stay visible
	float cloud_tau = 0.0;
	if (clouded.r > 0.01) {
		float there = max(from.y + dir.y * clouded.g, 0.0);
		float here = max(from.y, 0.0);
		cloud_tau = haze_density * clouded.g * (abs(there - here) < 0.5 ? exp(-here / haze_scale) : haze_scale * (exp(-here / haze_scale) - exp(-there / haze_scale)) / (there - here));
		// The colour of the cloud has some of its air already, see clouds_march.glsl.
		cloud_tau *= CLOUD_HAZE;
	}

	// Waves in the fog surface, taken where the ray meets the fog top.
	float to_top = abs(dir.y) > 0.001 ? (fog_top - from.y) / dir.y : whole;
	vec2 surface = from.xz + dir.xz * clamp(to_top, 0.0, whole);
	float wave = textureLod(noise_tex, (surface - wind_travel) * 0.0016 / fog_waves, 0.0).r;
	wave = mix(wave, textureLod(noise_tex, (surface - wind_travel * 1.6) * 0.0061 / fog_waves, 0.0).r, 0.3) - 0.5;
	// From inside the fog its upper side is seen only as far as the fog lets one see, and not
	// where land stands before it: else its waves lie like a ceiling over fogged land.
	float under = smoothstep(0.0, 15.0, fog_top - from.y);
	wave *= mix(1.0, to_top > 0.0 && to_top < whole ? exp(-fog_density * to_top) : 0.0, under);
	float top = fog_top + wave * 34.0 * fog_waves;

	// Close by the volumetric fog takes over, because it knows light and shadow.
	float fog_way = max(dist - min(dist, near_range) * (1.0 - near_share), 0.0);
	float fog_tau = fog_density * fog_way * fog_mean(from.y, to.y, top);
	if (clouded.r > 0.01 && !is_sky && fog_density > 0.0) {
		// A thin cloud hides only its share of the fog behind it. A shorter way would end above the
		// valley fog, and every wisp would cut a hole into it.
		float before = min(whole, clouded.g);
		vec2 ways = max(vec2(whole, before) - min(vec2(whole, before), vec2(near_range)) * (1.0 - near_share), vec2(0.0));
		vec2 taus = fog_density * ways * vec2(fog_mean(from.y, from.y + dir.y * whole, top), fog_mean(from.y, from.y + dir.y * before, top));
		fog_tau = -log(max(mix(exp(-taus.x), exp(-taus.y), clouded.r), 0.000001));
	}
	float y0 = max(from.y, 0.0);
	float y1 = max(to.y, 0.0);
	float dy = y1 - y0;
	float haze_mean = abs(dy) < 0.5 ? exp(-y0 / haze_scale) : haze_scale * (exp(-y0 / haze_scale) - exp(-y1 / haze_scale)) / dy;
	float haze_tau = haze_density * dist * haze_mean;
	if (is_sky) {
		haze_tau *= sky_share;
	}

	float in_the_deep = is_sky ? 0.0 : (1.0 - clouded.r) * deep_shade * smoothstep(DEEP.x, DEEP.y, from.y - to.y) * smoothstep(0.40, 0.12, sun_dir.y);
	haze_tau += in_the_deep * 0.55 * smoothstep(0.0, 900.0, dist);
	// Not towards the sky: there one looks out of the wood.
	haze_tau += is_sky ? 0.0 : wood_haze.x * max(min(dist, wood_haze.y) - 8.0, 0.0) * (1.0 - smoothstep(0.05, 0.35, dir.y));
	haze_tau = mix(haze_tau, cloud_tau, clouded.r);
	float open_air = 1.0 - way_through_room(from, dir, dist) / max(dist, 0.01);
	fog_tau *= open_air;
	haze_tau *= open_air;
	float tau = fog_tau + haze_tau;
	float sun_amount = max(dot(dir, sun_dir), 0.0);
	vec3 glow = glow_color * (pow(sun_amount, 6.0) * 0.45 + pow(sun_amount, 40.0) * 0.25);
	// Haze takes the sky colour near the horizon in this direction.
	vec3 haze_color = sky_gradient(normalize(vec3(dir.x, clamp(dir.y, 0.0, 0.10), dir.z)), sun_dir);
	// Much clean air scatters blue: far mountains turn blue, not yellow.
	if (!is_sky) {
		haze_color *= mix(vec3(1.0), mix(vec3(0.70, 0.90, 1.16), vec3(0.92, 0.97, 1.02), closed), smoothstep(blue_from, blue_to, dist) * (1.0 - clouded.r));
	}
	// Under dark clouds distant slopes melt into the cover behind them and never outshine it.
	haze_color = mix(haze_color, mix(cover_light, cover_dark, 0.55 * smoothstep(0.02, 0.30, dir.y)), closed);
	vec3 direct = sun_part;
	float jitter = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	// Deep in very thick fog neither its surface nor what stands far behind can be made out.
	float thick = smoothstep(0.04, 0.12, fog_density);
	wave *= 1.0 - thick;
	// Instead slow veils drift past close to the eye, thicker and thinner.
	float veil = 0.0;
	if (thick > 0.0) {
		float seen = min(dist, 60.0);
		for (int i = 0; i < 4; i++) {
			vec3 p = from + dir * min(seen, 3.0 * exp2(float(i)));
			veil += textureLod(noise_tex, vec2(p.x + p.z * 0.35, p.y * 2.6 + p.z * 0.25) * 0.011 - wind_travel * 0.010 * vec2(1.0, 0.15) + float(i) * 0.37, 1.0).r - 0.5;
		}
		veil *= thick * 0.5;
		tau *= 1.0 + 1.6 * clamp(veil, -0.45, 0.6);
	}
	if (!is_sky) {
		// How much of the air in front of this spot does the sun reach?
		float lit = 0.0;
		// Air so thin that it hides less than a fiftieth needs no close look.
		int steps = tau < 0.02 ? 2 : LIGHT_STEPS;
		for (int i = 0; i < steps; i++) {
			float part = (float(i) + jitter) / float(steps);
			lit += light_reaches(from + dir * dist * part);
		}
		lit /= float(steps);
		lit = mix(lit, 1.0, max(thick, clouded.r));
		glow *= lit;
		direct *= lit;
		// High slopes still melt into the bright sky behind them.
		// Once the sun is down no air is warm any more in front of dark slopes.
		float day = smoothstep(0.0, 0.14, sun_dir.y);
		haze_color = mix(shade_color, haze_color, max(max(lit * day, clouded.r), smoothstep(-0.03, 0.22, dir.y) * mix(0.15, 0.65, day)));
	}
	haze_color = mix(haze_color, shade_color * DEEP_BLUE, in_the_deep);
	// The glare hangs around the sun, not over the ground of the valley.
	glow *= 1.0 - in_the_deep;
	vec3 fog = (fog_color + direct) * (1.0 + wave * 0.45) + glow * 0.8;
	if (thick > 0.0) {
		// The side of the sun is brighter, even when it cannot be seen.
		float flat_side = dot(normalize(dir.xz + 0.00001), normalize(sun_dir.xz + 0.00001)) * 0.5 + 0.5;
		fog *= 1.0 + thick * (0.80 * veil + mix(-0.14, 0.30, flat_side * flat_side) + 0.10 * smoothstep(0.0, 0.5, dir.y));
		fog += sun_part * thick * 0.35 * pow(flat_side, 4.0) * smoothstep(-0.25, 0.1, dir.y);
	}
	// Nor does fog in the rain outshine the cover above it.
	fog = mix(fog, mix(cover_light, cover_dark, 0.35) * (1.0 + wave * 0.45), closed * min(rain_amount * 1.4, 1.0) * 0.8);
	vec3 color = mix(haze_color + glow, fog, min(fog_tau / max(tau, 0.000001), 1.0));
	float cover = 1.0 - exp(-tau);
	if (layered > 0.01) {
		// Beams are seen best when one looks towards the sun.
		vec3 beam = gap_beam * gap_beams(from, dir, dist, jitter) * (0.12 + 0.88 * pow(sun_amount, 4.0)) * open_air;
		float share = max(cover, 0.05);
		color = (color * cover + beam) / share;
		cover = share;
	}
	if (deck.z > 0.01) {
		float thick = deck.y - deck.x;
		float outside = max(from.y - deck.y, deck.x - from.y);
		float scale = thick / 45.0;
		float to_deck = abs(dir.y) > 0.0005 ? ((below_deck > 0.5 ? deck.x : deck.y) - from.y) / dir.y : dist;
		// A ray that never meets the surface takes the billow at its far end, but not straight up.
		float billow = to_deck < 0.0 ? smoothstep(0.14, 0.0, abs(dir.y)) : 1.0;
		to_deck = to_deck < 0.0 ? dist : min(to_deck, dist);
		vec2 at = from.xz + dir.xz * to_deck - wind_travel * 2.0;
		// Inside the deck there is no surface to see.
		float seen_from_outside = smoothstep(0.0, thick * 0.4, outside);
		float height = deck_wave(at, scale) * seen_from_outside * billow;
		float upper = deck.y + height * thick * 0.75;
		float lower = deck.x + height * thick * 0.45;
		float inside = max(fog_mean(from.y, to.y, upper) - fog_mean(from.y, to.y, lower), 0.0);
		float deck_tau = deck.z * deck.z * 4.0 / thick * dist * inside * open_air;
		if (is_sky) {
			// Well below it the closed cover of the sky shows a little too.
			deck_tau *= 1.0 - 0.85 * below_deck * sky_closed * smoothstep(0.0, thick * 0.5, deck.x - from.y);
		}
		// From above: a sea in the sun, with light and shadow on its billows.
		float ahead = deck_wave(at + normalize(sun_dir.xz + 0.0001) * 110.0 * scale, scale);
		float slope = seen_from_outside * clamp((height - ahead) * 2.6 / max(sun_dir.y + 0.35, 0.35), -0.45, 0.45) * exp(-to_deck * 0.00025 / scale);
		vec3 sea = fog_color * (1.0 + height * 0.35) * 1.02 + sun_part * (1.12 + slope * 1.5) + glow * 0.5 * seen_from_outside;
		sea = mix(sea, haze_color, (1.0 - exp(-haze_tau * 0.8)) * seen_from_outside);
		// From below: the grey of the cover.
		vec3 grey = mix(fog_color * 1.1, mix(cover_light, cover_dark, 0.45 + height * 0.5), sky_closed);
		float deck_cover = 1.0 - exp(-deck_tau);
		vec3 both = mix(color * cover, mix(sea, grey, below_deck), deck_cover);
		cover = 1.0 - (1.0 - cover) * (1.0 - deck_cover);
		color = both / max(cover, 0.0001);
	}
	float around_sun = pow(sun_amount, 6.0);
	if (beam_color.r * around_sun > 0.002) {
		vec3 beam = beam_color * beams(SCREEN_UV, PROJECTION_MATRIX * (VIEW_MATRIX * vec4(sun_dir, 0.0)), jitter, depth_tex);
		beam *= around_sun * open_air * (1.0 - 0.85 * in_the_deep);
		color = (color * cover + beam) / max(cover, 0.03);
		cover = max(cover, 0.03);
	}
	ALBEDO = color;
	ALPHA = cover;
}
