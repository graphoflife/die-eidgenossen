shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Walls of a hollow in the rock: rough, broken stone, a crust of small quartz
// deeper in, and only as much light as falls through the mouth.
// COLOR.r = light that arrives, COLOR.g = share of quartz.
#include "include/patterns.gdshaderinc"
#include "include/rock_surface.gdshaderinc"
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying vec3 lit_pos;
varying vec3 face;
#include "include/surface_light.gdshaderinc"

void vertex() {
	lit_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec3 n = normalize(face);
	vec3 bend;
	vec3 color = rock_surface(lit_pos * 2.0, n, 3.2, 1.0, bend);
	vec2 uv = lit_pos.xz * 2.1 + lit_pos.y * vec2(1.7, -1.3);
	float broad = texture(noise_tex, uv).r;
	float fine = texture(noise_tex, uv * 6.0).r;
	color = mix(color, vec3(0.42, 0.35, 0.26), 0.35) * (0.6 + 0.8 * broad);
	// The rust that water leaves in every cleft.
	color = mix(color, vec3(0.30, 0.17, 0.08) * (0.6 + 0.8 * fine), smoothstep(0.52, 0.75, broad) * 0.45);
	float crust = smoothstep(0.42, 0.58, COLOR.g + (broad - 0.5) * 0.9);
	color = mix(color, vec3(0.70, 0.69, 0.66) * (0.55 + 0.75 * fine), crust * 0.85);
	bend += (vec3(fine, broad, fract(fine * 7.0)) - 0.5) * mix(0.5, 1.7, crust);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + bend * 0.8), 0.0)).xyz);
	ALBEDO = color * COLOR.r;
	ROUGHNESS = mix(0.95, 0.35, crust);
	SPECULAR = 0.35 * COLOR.r;
	AO = COLOR.r;
	AO_LIGHT_AFFECT = 0.0;
}
