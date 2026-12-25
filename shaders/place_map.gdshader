shader_type canvas_item;
#include "res://shaders/include/painted_land.gdshaderinc"
#include "res://shaders/include/snow.gdshaderinc"
// The land of a place as a painted map, round or filling its sheet, from the
// textures the place already has. See PlacePaint.
uniform sampler2D height_tex : repeat_disable, filter_linear;
uniform sampler2D water_tex : repeat_disable, filter_linear;
uniform sampler2D forest_tex : repeat_disable, filter_linear;
uniform sampler2D trodden_tex : repeat_disable, filter_linear;
// Red: roofs. Green: ways over water. Blue: ways. See GroundPlan.
uniform sampler2D plan_tex : repeat_disable, filter_linear;
uniform float land_size = 1024.0;
// Height above the sea of the zero of this place.
uniform float sea = 0.0;
// Middle in metres of the place, half of what is seen, and what lies up.
uniform vec2 middle;
uniform vec2 half_seen = vec2(120.0);
uniform float turned = 0.0;
// The way one looks, radians clockwise from up.
uniform float view = 0.0;
uniform bool is_round = true;
uniform float strength = 0.94;
// How bright the disc is: at night it must not shine.
uniform float light = 1.0;
uniform vec3 blank : source_color = vec3(0.76, 0.70, 0.58);
uniform vec3 way_color : source_color = vec3(0.93, 0.85, 0.68);
uniform vec3 roof_color : source_color = vec3(0.56, 0.27, 0.19);
uniform vec3 paper : source_color = vec3(0.957, 0.914, 0.820);
uniform vec3 ink : source_color = vec3(0.047, 0.043, 0.051);

float height(vec2 xz) {
	return textureLod(height_tex, xz / land_size + 0.5, 0.0).r;
}

void fragment() {
	vec2 off = UV * 2.0 - 1.0;
	vec2 way = off * half_seen;
	vec2 xz = middle + vec2(way.x * cos(turned) - way.y * sin(turned), way.x * sin(turned) + way.y * cos(turned));
	float pixel = max(fwidth(way.x), 0.01);
	float reach = max(3.0, pixel);
	float here = height(xz);
	vec2 slope = vec2(height(xz + vec2(reach, 0.0)) - height(xz - vec2(reach, 0.0)),
			height(xz - vec2(0.0, reach)) - height(xz + vec2(0.0, reach))) / (2.0 * reach);
	// Steep land must not drown in its own shade: slopes count less the steeper they are.
	slope *= 0.95 / (1.0 + 1.3 * length(slope));
	vec3 lit = mix(vec3(1.0), painted_light(slope), 0.82) * 1.12;
	vec3 color = painted_land(here + sea) * lit;
	// White where snow lies now, grey-blue in the shade.
	float snow = fresh_snow(here);
	color = mix(color, vec3(0.66, 0.70, 0.77) * mix(vec3(1.0), lit, 0.75), snow);
	vec2 seat = xz / land_size + 0.5;
	color = mix(color, color * mix(vec3(0.50, 0.66, 0.54), vec3(0.50, 0.58, 0.60), snow), smoothstep(0.25, 0.75, textureLod(forest_tex, seat, 0.0).r) * 0.9);
	// A trodden way is darker than snow.
	vec3 lane = mix(way_color, vec3(0.44, 0.40, 0.38), snow);
	float bare = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 beside = vec2(i < 2 ? 0.8 : -0.8, i % 2 == 0 ? 0.8 : -0.8) * max(1.0, pixel);
		bare += 0.25 * textureLod(trodden_tex, seat + beside / land_size, 0.0).r;
	}
	// Yards and ploughed land (0.94) stay fainter than what one walks on (1.0).
	color = mix(color, lane, smoothstep(0.80, 0.92, bare) * 0.34);
	color = mix(color, lane, smoothstep(0.945, 0.985, bare) * 0.74);
	vec3 plan = textureLod(plan_tex, seat, 0.0).rgb;
	color = mix(color, lane, smoothstep(0.20, 0.60, plan.b) * 0.78);
	float deep = textureLod(water_tex, seat, 0.0).r - here;
	color = mix(color, PAINTED_WATER * 1.25, smoothstep(0.0, 0.25, deep));
	color = mix(color, PAINTED_SHORE, (smoothstep(-0.25, 0.0, deep) - smoothstep(0.1, 0.8, deep)) * 0.45);
	color = mix(color, way_color, smoothstep(0.25, 0.60, plan.g));
	color = mix(color, roof_color * 0.45, smoothstep(0.10, 0.45, plan.r));
	color = mix(color, roof_color, smoothstep(0.50, 0.80, plan.r));
	// Beyond the square nobody has drawn anything yet: plain paper.
	vec2 rim = 0.5 * land_size - abs(xz);
	color = mix(blank, color, smoothstep(2.0, 46.0, min(rim.x, rim.y)));
	float cover = is_round ? strength : 1.0;
	if (is_round) {
		float far = length(off);
		float edge = fwidth(far);
		// A soft fan of light where one looks.
		float aside = abs(mod(atan(off.x, -off.y) - view + PI, TAU) - PI);
		color += paper * 0.34 * smoothstep(0.60, 0.44, aside) * smoothstep(0.80, 0.05, far);
		color = mix(color, ink, smoothstep(0.74, 1.0, far) * 0.40);
		color = mix(color, paper, smoothstep(0.965 - edge, 0.965, far) * 0.85);
		cover *= 1.0 - smoothstep(1.0 - 1.5 * edge, 1.0, far);
	}
	COLOR = vec4(color * light, cover * COLOR.a);
}
