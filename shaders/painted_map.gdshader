shader_type canvas_item;
#include "res://shaders/include/painted_land.gdshaderinc"
// Switzerland and the Alps as a painted map: soft height colours, light from the north-west,
// ink towards the edges. Fine heights around Lake Lucerne, wide ones in the country, AlpsLand around it.
uniform sampler2D middle_heights : repeat_disable, filter_linear;
uniform sampler2D middle_lakes : repeat_disable, filter_linear_mipmap;
uniform sampler2D wide_heights : repeat_disable, filter_linear;
uniform sampler2D measured : repeat_disable, filter_linear;  // tools/make_map_edge.py, for all of the Alps
uniform sampler2D alps_heights : repeat_disable, filter_linear;
uniform sampler2D alps_lakes : repeat_disable, filter_linear_mipmap;
uniform sampler2D wide_lakes : repeat_disable, filter_linear_mipmap;
// Swiss coordinates: x = first value in the west, y = first in the north, z = metres between two, w = 0.
uniform vec3 middle_frame;
uniform vec3 wide_frame;
uniform vec3 alps_frame;
uniform vec2 middle_points;
uniform vec2 wide_points;
uniform vec2 alps_points;
// North-west corner of the picture in Swiss coordinates, and its size in metres.
uniform vec2 corner;
uniform vec2 extent;
uniform vec2 pixels = vec2(1920.0, 1080.0);
uniform vec3 ink : source_color = vec3(0.047, 0.043, 0.051);

const float METRES = 65535.0 * 0.25;

vec2 seat(vec2 at, vec3 frame, vec2 points) {
	return (vec2(at.x - frame.x, frame.y - at.y) / frame.z + 0.5) / points;
}

float inside(vec2 uv) {
	vec2 rim = min(uv, 1.0 - uv);
	return smoothstep(0.004, 0.02, min(rim.x, rim.y));
}

float height(vec2 at, float fine, float country) {
	float wide = mix(texture(alps_heights, seat(at, alps_frame, alps_points)).r, texture(wide_heights, seat(at, wide_frame, wide_points)).r, country);
	float near = texture(middle_heights, seat(at, middle_frame, middle_points)).r;
	return mix(wide, near, fine) * METRES;
}

float grain(vec2 p) {
	return fract(sin(dot(floor(p), vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 at = corner + vec2(UV.x, -UV.y) * extent;
	float pixel = extent.x / pixels.x;
	vec2 near_seat = seat(at, middle_frame, middle_points);
	float fine = inside(near_seat);
	float country = inside(seat(at, wide_frame, wide_points));
	// Slopes over some pixels: from far only the large shapes, from near every gully.
	float reach = max(pixel * 1.6, mix(mix(200.0, 100.0, country), 30.0, fine));
	float here = height(at, fine, country);
	vec2 slope = vec2(height(at + vec2(reach, 0.0), fine, country) - height(at - vec2(reach, 0.0), fine, country),
			height(at + vec2(0.0, reach), fine, country) - height(at - vec2(0.0, reach), fine, country)) / (2.0 * reach);
	float steep = 1.5 + 1.0 * smoothstep(20.0, 160.0, pixel);
	vec3 color = painted_land(here) * painted_light(slope * steep);

	float lake = mix(mix(texture(alps_lakes, seat(at, alps_frame, alps_points)).r, texture(wide_lakes, seat(at, wide_frame, wide_points)).r, country), texture(middle_lakes, near_seat).r, fine);
	float water = smoothstep(0.42, 0.58, lake);
	float shore = smoothstep(0.15, 0.45, lake) * (1.0 - smoothstep(0.55, 0.95, lake));
	color = mix(color, PAINTED_WATER * (0.92 + 0.16 * UV.y), water);
	color = mix(color, PAINTED_SHORE, shore * 0.35);

	color *= 0.965 + 0.07 * grain(UV * pixels * 0.5);
	// The land ends in ink where nobody has measured it.
	vec2 whole = seat(at, alps_frame, alps_points);
	vec2 rim = min(whole, 1.0 - whole);
	color = mix(ink, color, smoothstep(0.0, 0.03, min(rim.x, rim.y)) * smoothstep(0.10, 0.90, texture(measured, whole).r));
	vec2 off = (UV - vec2(0.56, 0.5)) * vec2(1.25, 1.5);
	color = mix(color, ink, smoothstep(0.42, 1.05, length(off)) * 0.78);
	COLOR = vec4(color, 1.0);
}
