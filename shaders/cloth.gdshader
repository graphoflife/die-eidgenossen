shader_type spatial;
// Clothes of people: woven cloth, leather, skin. Vertex colour = colour,
// alpha = how coarse the weave is (0 = smooth skin or leather).
render_mode cull_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
global uniform float wetness;
varying vec3 local_pos;
varying vec3 lit_pos;
#include "include/surface_light.gdshaderinc"

void vertex() {
	local_pos = VERTEX;
	lit_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 around = vec2(atan(local_pos.x, local_pos.z) * 0.25, local_pos.y);
	float stain = texture(noise_tex, around * vec2(1.3, 0.9)).r;
	vec2 thread = sin(around * 520.0);
	float weave = thread.x * thread.y * (1.0 - smoothstep(1.0, 4.0, length(VERTEX)));
	ALBEDO = COLOR.rgb * (0.70 + 0.6 * stain + 0.28 * weave * COLOR.a) * mix(1.0, 0.72, wetness);
	ROUGHNESS = mix(0.95, 0.65, wetness);
	SPECULAR = 0.2;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
