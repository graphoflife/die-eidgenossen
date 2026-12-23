shader_type spatial;
// Shoe print in snow. Fades as new snow falls and vanishes with the thaw.
// Instance custom: x = snow fallen before this print was made.
render_mode depth_draw_never;
#include "include/snow.gdshaderinc"

uniform float fallen_snow = 0.0;
/** Share of a full snow cover that fills a print. */
uniform float fill = 0.30;

varying float left_over;
varying vec3 lit_pos;
#include "include/surface_light.gdshaderinc"

void vertex() {
	lit_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	left_over = 1.0 - clamp((fallen_snow - INSTANCE_CUSTOM.x) / fill, 0.0, 1.0);
	left_over *= smoothstep(0.10, 0.45, fresh_snow(lit_pos.y));
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float sole = length((q - vec2(0.0, -0.32)) * vec2(1.25, 1.65));
	float heel = length((q - vec2(0.0, 0.62)) * vec2(1.6, 2.9));
	float shape = max(1.0 - smoothstep(0.75, 1.0, sole), 1.0 - smoothstep(0.7, 1.0, heel));
	ALBEDO = vec3(0.20, 0.23, 0.30);
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
	ALPHA = shape * left_over * 0.72;
}
