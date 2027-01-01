shader_type spatial;
// Water on a far wall, built by far_falls.gd: torn threads that spread on their way down, a thin brook where the slope
// is gentle, spray below. UV = across (0-1) and metres along; colour = width, how solid, how freely it falls;
// NORMAL = the way it runs; UV2.x = 1: a cloud of spray, UV2.y metres large.
render_mode cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
const float WIDTH_UNIT = 64.0;       // as in far_falls.gd
const float FALL_SPEED = 17.0;       // metres a second
const float THINNEST = 0.0017;       // of the distance, about two pixels: thinner it breaks up into dots
global uniform vec4 season;          // spring, summer, autumn, winter
varying vec3 lit_pos;
varying float wide;                  // metres as drawn
varying float shows;                 // less than 1 where it had to be drawn wider than it is
#include "include/surface_light.gdshaderinc"

void vertex() {
	lit_pos = VERTEX;
	// Turned to the eye, and drawn before the coarser net of the far land.
	vec3 view = normalize(CAMERA_POSITION_WORLD - VERTEX);
	vec3 across = normalize(cross(view, NORMAL) + vec3(0.0001));
	float away = distance(VERTEX, CAMERA_POSITION_WORLD);
	if (UV2.x > 0.5) {
		wide = UV2.y;
		shows = smoothstep(60.0, 200.0, away);
		VERTEX += (across * (UV.x - 0.5) * 1.5 + vec3(0.0, 1.0, 0.0) * (UV.y - 0.25)) * wide + view * max(6.0, away * 0.016);
	} else {
		float is = COLOR.r * WIDTH_UNIT;
		wide = max(is, away * THINNEST);
		shows = mix(0.35, 1.0, is / wide);
		VERTEX += across * (UV.x - 0.5) * wide + view * max(2.0, away * 0.012);
	}
	NORMAL = normalize(view + vec3(0.0, 0.9, 0.0));
}

void fragment() {
	float side = abs(UV.x - 0.5) * 2.0;
	ROUGHNESS = 1.0;
	if (UV2.x > 0.5) {
		vec2 at = UV - vec2(0.5, 0.42);
		vec2 inside = min(UV, 1.0 - UV);
		float puffs = textureLod(noise_tex, UV * vec2(0.23, 0.17) + vec2(TIME * 0.006, TIME * -0.014) + lit_pos.xz * 0.01, 1.0).r;
		ALBEDO = vec3(0.80, 0.86, 0.90);
		ALPHA = smoothstep(0.60, 0.05, length(at * vec2(1.15, 1.3)) + (0.5 - puffs) * 0.55) * 0.40 * (1.0 - season.w) * smoothstep(0.0, 0.28, min(inside.x, inside.y)) * shows;
	} else {
		float x = (UV.x - 0.5) * wide;
		float falls = COLOR.b;
		float t = season.w > 0.5 ? 0.0 : TIME * mix(0.25, 1.0, falls) * FALL_SPEED;  // in winter it hangs there as ice
		// Ledges stay where they are: there the water bursts, and is thin right above.
		float ledge = textureLod(noise_tex, vec2(lit_pos.x * 0.002, UV.y * 0.0085), 0.0).r;
		float threads = textureLod(noise_tex, vec2(x * 0.055 + 0.3, (UV.y - t) * 0.0062), 0.0).r;
		float fine = textureLod(noise_tex, vec2(x * 0.17, (UV.y - t * 1.3) * 0.0170), 0.0).r;
		float body = threads * 0.6 + fine * 0.4;
		// The edge is torn, the more so the wider it is.
		float torn = smoothstep(1.0, 0.25, side + (0.5 - body) * 1.6 * falls + (0.5 - ledge) * 1.1 * falls);
		float thick = mix(1.0, smoothstep(0.32, 0.66, body + (ledge - 0.5) * 0.5), falls);
		ALBEDO = mix(mix(vec3(0.46, 0.55, 0.60), vec3(0.78, 0.84, 0.88), max(falls * 0.6, smoothstep(0.4, 0.65, body))), vec3(0.50, 0.66, 0.76), season.w * 0.7);
		ALPHA = torn * mix(0.46, 0.10 + 0.72 * thick, falls) * COLOR.g * shows * mix(1.0, falls, season.w);  // snow lies on the brooks
	}
}
