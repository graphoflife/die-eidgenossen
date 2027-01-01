shader_type spatial;
// Snow on roofs and icicles, see roof_snow.gd. UV = direction over the edge,
// UV2 = share of the height (negative: hangs down) and how far it bulges,
// red = ice. The weather decides how thick it lies.
#include "include/snow.gdshaderinc"
#include "include/bent_walls.gdshaderinc"
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float thickness = 0.34;
uniform float bulge = 0.10;
varying vec3 lit_pos;
#define SNOWY_SURFACE
#include "include/surface_light.gdshaderinc"

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float cover = fresh_snow(at.y);
	float uneven = 0.72 + 0.56 * textureLod(noise_tex, at.xz * 0.13, 0.0).r;
	float high = UV2.x > 0.0 ? thickness * uneven : thickness;
	VERTEX.y += UV2.x * high * cover;
	VERTEX.xz += UV * UV2.y * bulge * cover;
	VERTEX += transpose(mat3(MODEL_MATRIX)) * bent_by(at, 8.0) * step(0.5, COLOR.g);
	lit_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float grain = texture(noise_tex, lit_pos.xz * 0.9 + lit_pos.y * 0.6).r;
	float ice = COLOR.r;
	ALBEDO = mix(SNOW_COLOR * (0.94 + 0.12 * grain), vec3(0.42, 0.56, 0.66), ice);
	ROUGHNESS = mix(0.85, 0.12, ice);
	SPECULAR = mix(0.3, 0.7, ice);
	BACKLIGHT = mix(vec3(0.05, 0.07, 0.10), vec3(0.30, 0.38, 0.42), ice);
}
