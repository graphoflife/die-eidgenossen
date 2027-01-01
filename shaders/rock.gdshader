shader_type spatial;
render_mode world_vertex_coords, diffuse_burley, specular_schlick_ggx;
// Boulders and pebbles: cut faces, moss on top, snow, wet.
// Instance custom: x = brightness, y = warmth, z = random.
#include "include/patterns.gdshaderinc"
#include "include/rock_surface.gdshaderinc"
#include "include/snow.gdshaderinc"
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
global uniform float wetness;

varying vec3 lit_pos;
varying vec3 face;
varying float brightness;
varying float shift;
varying float foot;  // 1 where the stone meets the ground
#define FINE_SURFACE
#define SNOWY_SURFACE
#include "include/surface_light.gdshaderinc"

void vertex() {
	lit_pos = VERTEX;
	face = NORMAL;
	brightness = INSTANCE_CUSTOM.x;
	shift = INSTANCE_CUSTOM.z * 40.0;
	foot = 1.0 - smoothstep(-0.05, 0.38, (VERTEX.y - MODEL_MATRIX[3].y) / length(MODEL_MATRIX[1].xyz));
}

void fragment() {
	vec3 n = normalize(face);
	vec3 bend;
	vec3 color = rock_surface(lit_pos + shift, n, 2.6, length(VERTEX), bend) * mix(0.8, brightness, 0.6);
	float cloud = texture(noise_tex, lit_pos.xz * 0.35 + lit_pos.y * 0.2).r;
	float moss = smoothstep(0.35, 0.85, n.y + (cloud - 0.5) * 1.5);
	color = mix(color, mix(vec3(0.055, 0.095, 0.020), vec3(0.15, 0.21, 0.045), cloud), moss * 0.85);
	// Rain splashes soil against the foot of every stone.
	color = mix(color, vec3(0.215, 0.150, 0.092) * (0.75 + 0.5 * cloud), foot * 0.6);
	color *= mix(1.0, 0.6, wetness);
	float white = smoothstep(cloud * 0.8, cloud * 0.8 + 0.2, fresh_snow(lit_pos.y) * smoothstep(0.2, 0.7, n.y) * 1.1);
	ALBEDO = mix(color, SNOW_COLOR, white);
	ROUGHNESS = mix(0.92, 0.45, wetness * (1.0 - white));
	SPECULAR = 0.3;
	fine_rough = ROUGHNESS;
	fine_normal = (VIEW_MATRIX * vec4(normalize(n + bend * (1.0 - moss * 0.6)), 0.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
