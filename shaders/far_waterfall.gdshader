shader_type spatial;
// A thin white thread down a far rock face. UV.y = metres along the fall.
render_mode cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying vec3 lit_pos;
#include "include/surface_light.gdshaderinc"

void vertex() {
	lit_pos = VERTEX;
	// Leans towards the camera and never gets thinner than about a pixel.
	vec3 view = normalize(CAMERA_POSITION_WORLD - VERTEX);
	vec3 across = normalize(cross(vec3(0.0, 1.0, 0.0), view));
	float away = distance(VERTEX, CAMERA_POSITION_WORLD);
	VERTEX += across * (UV.x - 0.5) * max(COLOR.r * 6.0, away * 0.0016) + view * max(3.0, away * 0.006);  // the far net of the land is coarse
	NORMAL = normalize(view + vec3(0.0, 0.9, 0.0));
}

void fragment() {
	float falling = textureLod(noise_tex, vec2(UV.x * 0.10, UV.y * 0.012 - TIME * 0.09), 0.0).r;
	ALBEDO = vec3(0.80, 0.86, 0.92);
	ROUGHNESS = 1.0;
	ALPHA = smoothstep(1.0, 0.2, abs(UV.x - 0.5) * 2.0) * COLOR.g * (0.10 + 1.1 * falling);
}
