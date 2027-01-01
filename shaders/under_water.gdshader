shader_type spatial;
// The picture with the eye under water: things fade into blue-green light, the
// surface is a bright window with mirrors around it, sunlight comes down in
// shafts. Through the window one sees the real world above, and whoever stands
// in the water keeps their head. One layer over the whole picture.
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
global uniform vec2 wind_vector;
global uniform vec2 wind_travel;
global uniform vec3 sky_ambient;
global uniform vec3 sun_dir;
global uniform float rain_amount;

uniform float level = 0.0;                           // height of the surface
uniform vec3 absorb = vec3(0.120, 0.026, 0.030);     // light lost per metre
uniform vec3 water_light = vec3(0.022, 0.205, 0.215);
uniform vec3 deep_light = vec3(0.008, 0.100, 0.130);
uniform float murk = 0.022;                          // fine dirt, per metre
uniform float sun = 1.0;                             // 0 = clouds or night

#include "include/water_waves.gdshaderinc"

const int SHAFT_STEPS = 12;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float net(vec2 p) {
	vec2 a = p * 0.24 + vec2(TIME * 0.031, TIME * 0.022);
	vec2 b = vec2(p.y, -p.x) * 0.195 + vec2(-TIME * 0.027, TIME * 0.035) + 0.4;
	return min(textureLod(mark_tex, a, 0.0).r, textureLod(mark_tex, b, 0.0).r) * 7.6;
}

// Light of the water itself, brighter towards the surface and the sun.
vec3 glow_of(float y, vec3 dir) {
	float down = max(level - y, 0.0);
	float upwards = dir.y * 0.5 + 0.5;
	vec3 c = mix(deep_light, water_light, exp(-down * 0.085) * mix(0.42, 1.25, upwards * upwards));
	return c * sky_ambient * 3.4 * (1.0 + 0.8 * sun * pow(max(dot(dir, sun_dir), 0.0), 4.0));
}

void fragment() {
	vec4 near = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, 1.0, 1.0);
	near.xyz /= near.w;
	vec3 near_world = (INV_VIEW_MATRIX * vec4(near.xyz, 1.0)).xyz;
	float lap = 0.012 * sin(near_world.x * 9.0 + TIME * 2.1) + 0.010 * sin(near_world.z * 13.0 - TIME * 1.7);
	float line = near_world.y - level - lap;
	if (line > 0.004) {
		discard;
	}
	vec3 from = CAMERA_POSITION_WORLD;
	// Water in front of the eye makes the picture swim a little.
	vec2 uv = SCREEN_UV + 0.0016 * vec2(sin(SCREEN_UV.y * 21.0 + TIME * 1.3), cos(SCREEN_UV.x * 17.0 + TIME * 1.1));
	float depth = textureLod(depth_tex, uv, 0.0).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, max(depth, 0.0000001), 1.0);
	view.xyz /= view.w;
	float dist = length(view.xyz);
	vec3 dir = normalize((INV_VIEW_MATRIX * vec4(view.xyz, 0.0)).xyz);
	float to_top = dir.y > 0.0005 ? max(level - from.y, 0.0) / dir.y : 1e6;
	float jitter = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));

	vec3 color = textureLod(screen_tex, uv, 0.0).rgb;
	float way = min(dist, 60.0);
	if (to_top < dist) {
		// The surface from below.
		way = min(to_top, 60.0);
		vec2 p = from.xz + dir.xz * to_top;
		float wind = length(wind_vector);
		vec2 slope = vec2(0.0);
		if (to_top < 60.0) {
			Waves waves = lake_waves(p, dFdx(p), dFdy(p), wind, mix(ruffled(p, dFdx(p), dFdy(p), wind_travel, 0.0), 1.1, smoothstep(5.0, 12.0, wind)), to_top, 0.0);
			slope = waves.slope * 0.75;
			slope += rain_amount * 0.6 * (rain_rings(p, 1.7) + rain_rings(p.yx + 4.7, 2.6));
		}
		vec3 n = normalize(vec3(slope.x, -1.0, slope.y));
		float cosine = clamp(-dot(dir, n), 0.0, 1.0);
		vec3 mirrored = glow_of(level - 1.5 - 4.0 * (1.0 - cosine), reflect(dir, n));
		// Straight through, only shaken by the waves: easier to read than the true bend.
		vec2 through = SCREEN_UV + slope * vec2(0.11, 0.15) * smoothstep(0.0, 1.5, to_top);
		through = clamp(through, vec2(0.002), vec2(0.998));
		vec4 there = INV_PROJECTION_MATRIX * vec4(through * 2.0 - 1.0, max(textureLod(depth_tex, through, 0.0).r, 0.0000001), 1.0);
		float behind = length(there.xyz / there.w) - to_top;
		if (behind < 0.0) {
			// The waves pushed it onto something in the water.
			through = uv;
			behind = dist - to_top;
		}
		vec3 above = textureLod(screen_tex, through, 0.0).rgb;
		float glare = max(dot(dir, sun_dir), 0.0);
		above += vec3(1.0, 0.90, 0.68) * sun * (pow(glare, 700.0) * 9.0 + pow(glare, 40.0) * 0.55);
		float window = smoothstep(0.26, 0.56, cosine);
		// A body that stands in the water is seen whole, from every side.
		window = max(window, smoothstep(5.0, 2.5, behind));
		color = mix(mirrored, above * vec3(0.90, 0.98, 1.0), window);
	} else {
		// Lines of light on everything that the sun reaches.
		vec3 p = from + dir * dist;
		float down = max(level - p.y, 0.0);
		vec3 n = normalize(cross(dFdx(p), dFdy(p)));
		vec2 at = p.xz + sun_dir.xz / max(sun_dir.y, 0.25) * down * 0.7;
		float lines = net(at) - 0.75;
		color *= exp(-absorb * down * 0.42);
		color *= 1.0 + lines * 0.95 * sun * exp(-down * 0.11) * smoothstep(0.0, 0.5, down) * smoothstep(-0.2, 0.6, abs(n.y)) * (1.0 - smoothstep(16.0, 38.0, dist));
	}
	vec3 left = exp(-(absorb + murk) * way);
	vec3 seen = color * left + glow_of(from.y + dir.y * way * 0.45, dir) * (1.0 - left);

	// Shafts of sunlight: how bright is the net of light above each point of the way?
	if (sun > 0.02) {
		float reach = min(way, 15.0);
		float light = 0.0;
		for (int i = 0; i < SHAFT_STEPS; i++) {
			float t = reach * (float(i) + jitter) / float(SHAFT_STEPS);
			vec3 p = from + dir * t;
			float down = max(level - p.y, 0.0);
			vec2 at = p.xz + sun_dir.xz / max(sun_dir.y, 0.25) * down * 0.72;
			float s = net(at * 0.42) - 0.35;
			light += max(s, 0.0) * exp(-down * 0.16 - t * 0.09);
		}
		light *= reach / float(SHAFT_STEPS);
		seen += vec3(0.55, 0.95, 0.80) * light * 0.040 * sun * sky_ambient * 2.0 * (0.45 + pow(max(dot(dir, sun_dir), 0.0), 3.0) * 1.6);
	}
	// Where air and water meet on the glass.
	float edge = smoothstep(-0.006, 0.0, line);
	seen = mix(seen, water_light * sky_ambient * 6.0, edge * 0.6);
	ALBEDO = seen;
	ALPHA = 1.0;
}
