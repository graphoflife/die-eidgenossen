shader_type spatial;
// A building of today, see house_looks.gd: walls with windows, roof, snow. It sinks behind the round earth as seen from
// the eye, as the land of far_land.gdshader does.
// UV: x 1 = roof, y 1 = wall with windows. Instance: COLOR = wall (alpha 1: people live or work here),
// INSTANCE_CUSTOM = roof, alpha = chance.
render_mode cull_disabled;

global uniform vec3 sun_dir;
varying vec3 lit_pos;
#include "include/surface_light.gdshaderinc"
#include "include/snow.gdshaderinc"

const float DROP = 0.87 / (2.0 * 6371000.0);
const vec2 WINDOW = vec2(2.9, 2.9);      // metres from one to the next, sideways and up
const vec3 PANE = vec3(0.045, 0.062, 0.080);
const vec3 LAMP = vec3(1.0, 0.62, 0.28);

// Half the side of a place in the middle that has houses of its own, metres.
uniform float left_out = 0.0;

varying flat vec3 roof_color;
varying flat float chance;
varying flat vec3 metres;
varying vec3 local;                       // metres from the middle of the ground plan
varying float is_roof;
varying float has_windows;
varying float snowy;
varying flat vec3 side;                   // the normal before it is turned

void vertex() {
	VERTEX *= step(left_out, max(abs(MODEL_MATRIX[3].x), abs(MODEL_MATRIX[3].z)));
	metres = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	local = VERTEX * metres;
	is_roof = UV.x;
	side = NORMAL;
	snowy = is_roof * fresh_snow(MODEL_MATRIX[3].y);
	roof_color = INSTANCE_CUSTOM.rgb;
	chance = INSTANCE_CUSTOM.a;
	vec2 off = MODEL_MATRIX[3].xz - MAIN_CAM_INV_VIEW_MATRIX[3].xz;
	VERTEX.y -= dot(off, off) * DROP / metres.y;
	lit_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	has_windows = UV.y * COLOR.a;
}

void fragment() {
	vec3 color = mix(COLOR.rgb, roof_color, is_roof);
	float glow = 0.0;
	if (has_windows > 0.5) {
		bool gable_side = abs(side.z) > 0.5;
		float along = gable_side ? local.x : local.z;
		float wide = gable_side ? metres.x : metres.z;
		// Whole windows only, evenly along the wall, the first floor a metre over the ground.
		float number = max(floor((wide - 0.8) / WINDOW.x), 1.0);
		vec2 at = vec2((along / wide + 0.5) * number, (local.y - 0.7) / WINDOW.y);
		vec2 cell = floor(at);
		vec2 in_cell = (fract(at) - vec2(0.5, 0.52)) * vec2(wide / number, WINDOW.y);
		vec2 soft = max(fwidth(at) * vec2(wide / number, WINDOW.y), vec2(0.02));
		vec2 near = 1.0 - smoothstep(vec2(0.50, 0.62) - soft, vec2(0.50, 0.62) + soft, abs(in_cell));
		vec2 framed = 1.0 - smoothstep(vec2(0.64, 0.76) - soft, vec2(0.64, 0.76) + soft, abs(in_cell));
		// Far away only their share of the wall is left.
		float clear = 1.0 - smoothstep(0.5, 1.6, max(soft.x, soft.y));
		float pane = mix(0.13, near.x * near.y, clear);
		float frame = framed.x * framed.y * clear;
		color = mix(color, mix(color, vec3(0.62), 0.6), frame);
		color = mix(color, PANE, pane);
		float luck = fract(sin(dot(cell, vec2(12.9898, 78.233)) + chance * 91.7 + side.x * 3.1 + side.z * 7.7) * 43758.5453);
		glow = pane * step(luck, 0.34) * (1.0 - smoothstep(-0.14, 0.0, sun_dir.y)) * clear;
	} else if (is_roof > 0.5 && metres.y > 0.0) {
		// Rows of tiles near by.
		float row = local.y * 3.2;
		color *= 1.0 - 0.10 * smoothstep(0.35, 0.5, abs(fract(row) - 0.5)) * (1.0 - smoothstep(0.15, 0.5, fwidth(row)));
	}
	// By moonlight pale walls would outshine every lamp of a town.
	ALBEDO = mix(color, SNOW_COLOR, max(snowy, 0.0)) * mix(0.42, 1.0, smoothstep(-0.14, 0.05, sun_dir.y));
	EMISSION = LAMP * glow * 0.8;
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
}
