shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
// Leaves and needles that a blow has shaken out of a crown, see leaf_cloud.gd.
// Color red = one random number for every leaf.
#include "include/plant_seasons.gdshaderinc"
uniform int kind = 1; // 0 = needles, 19 = needles of the larch

varying vec3 lit_pos;
#include "include/surface_light.gdshaderinc"

void vertex() {
	float luck = COLOR.r;
	// They tumble while they fly, each at its own pace.
	float t = TIME * (1.3 + 1.7 * luck) + luck * 40.0;
	VERTEX = vec3(VERTEX.x, VERTEX.y * cos(t), VERTEX.y * sin(t));
	NORMAL = vec3(0.0, -sin(t), cos(t));
	// Right before the eye a leaf would fill the picture.
	VERTEX *= smoothstep(1.0, 4.0, distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD));
	lit_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	COLOR.rgb = kind == 0 ? mix(vec3(0.050, 0.105, 0.036), vec3(0.085, 0.165, 0.045), luck) : leaf_color(kind, luck) * (0.8 + 0.5 * fract(luck * 7.3));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	if (kind > 0 && kind != 19 && abs(p.x) > 1.0 - p.y * p.y) {
		discard;
	}
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.8;
	BACKLIGHT = COLOR.rgb * vec3(1.2, 1.0, 0.5);
}
