shader_type spatial;
// A piece of a groove in the snow. Instance custom: x = snow fallen before it
// was made, y = depth, z = width in metres.
render_mode depth_draw_never;
#include "include/snow.gdshaderinc"

uniform float fallen_snow = 0.0;
/** Share of a full snow cover that fills a groove. */
uniform float fill = 0.35;

varying float left_over;
varying flat float wide;
varying vec3 lit_pos;
#define SNOWY_SURFACE
#include "include/surface_light.gdshaderinc"

void vertex() {
	lit_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wide = INSTANCE_CUSTOM.z;
	left_over = 1.0 - clamp((fallen_snow - INSTANCE_CUSTOM.x) / fill, 0.0, 1.0);
	left_over *= smoothstep(0.10, 0.45, fresh_snow(lit_pos.y)) * INSTANCE_CUSTOM.y;
	// A little towards the viewer, more from afar: never at odds with the ground.
	vec3 seen = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float away = length(seen);
	seen *= 1.0 - (0.004 + 0.0022 * away) / max(away, 0.1);
	POSITION = PROJECTION_MATRIX * vec4(seen, 1.0);
}

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	// Walls of a finger's breadth, whatever the width.
	float wall = clamp(0.055 / wide, 0.10, 0.55);
	float inside = 1.0 - smoothstep(1.0 - wall, 1.0, abs(x));
	float bank = smoothstep(1.0 - wall * 1.8, 1.0 - wall, abs(x)) * sign(x);
	NORMAL = normalize(NORMAL - TANGENT * bank * 0.85);
	ALBEDO = mix(SNOW_COLOR * 0.90, vec3(0.30, 0.37, 0.52), inside * 0.8);
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
	ALPHA = smoothstep(1.0, 0.80, abs(x)) * left_over * 0.95;
}
