shader_type spatial;
render_mode specular_disabled;
// Tiny houses on far slopes. Vertex colour red = 1 on the roof.
#include "include/snow.gdshaderinc"
uniform float climb = 1.0;
global uniform float wetness;
varying vec3 lit_pos;
varying float roof;
varying vec3 wall;
#include "include/surface_light.gdshaderinc"

void vertex() {
	lit_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	roof = COLOR.r;
	wall = INSTANCE_CUSTOM.rgb;
}

void fragment() {
	vec3 shingles = vec3(0.115, 0.092, 0.076);
	vec3 color = mix(wall, shingles, roof) * mix(1.0, 0.65, wetness);
	ALBEDO = mix(color, SNOW_COLOR, roof * smoothstep(0.1, 0.5, fresh_snow(lit_pos.y * climb)));
	ROUGHNESS = 0.95;
}
