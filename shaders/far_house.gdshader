shader_type spatial;
// A simple house of a far town. It sinks behind the round earth as seen from the
// eye, as the land of far_land.gdshader does.
render_mode cull_disabled;

// Pale walls would shine in the moonlight, far brighter than the land around them.
uniform float at_night = 0.30;
// 0 where the houses already stand as low as the round earth wants them.
uniform float sinks = 1.0;
// Half the side of the place in the middle, metres: real houses stand there, so none of these.
uniform float left_out = 0.0;
global uniform vec3 sun_dir;
#include "include/snow.gdshaderinc"
varying float snowy;  // snow on the roof

const float DROP = 0.87 / (2.0 * 6371000.0);

void vertex() {
	VERTEX *= step(left_out, max(abs(MODEL_MATRIX[3].x), abs(MODEL_MATRIX[3].z)));
	// Walls look sideways, only roofs look up.
	// Walls count below zero: they look darker beside all the white.
	snowy = mix(-0.40, 0.82, step(0.25, abs(NORMAL.y))) * fresh_snow(MODEL_MATRIX[3].y);
	vec2 off = MODEL_MATRIX[3].xz - CAMERA_POSITION_WORLD.xz;
	VERTEX.y -= dot(off, off) * DROP * sinks / length(MODEL_MATRIX[1].xyz);
}

void fragment() {
	ALBEDO = mix(COLOR.rgb * (1.0 + min(snowy, 0.0)), SNOW_COLOR, max(snowy, 0.0)) * mix(at_night, 1.0, smoothstep(-0.12, 0.05, sun_dir.y));
	ROUGHNESS = 0.95;
}
