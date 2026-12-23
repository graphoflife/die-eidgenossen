shader_type spatial;
render_mode world_vertex_coords, cull_disabled, diffuse_burley, specular_disabled;
#include "include/wind.gdshaderinc"
#include "include/plant_seasons.gdshaderinc"
#include "include/drawn_ground.gdshaderinc"

// Single leaves on their way down. Instance custom: four random numbers.
uniform sampler2D leaf_map : repeat_disable, filter_linear;
uniform float range = 34.0;     // side of the box around the viewer
uniform float highest = 9.0;    // where they start above the ground
uniform float fall_speed = 0.85;
uniform float leaf_size = 0.052;

varying vec3 lit_pos;
varying vec3 leaf_normal;
#include "include/surface_light.gdshaderinc"

void vertex() {
	vec4 luck = INSTANCE_CUSTOM;
	vec3 viewer = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	vec2 corner = UV - 0.5;
	float fall = fract(luck.y - TIME * fall_speed * (0.75 + 0.5 * luck.z) / highest);
	vec2 start = luck.xw * range + wind_travel * 0.45;
	vec2 xz = viewer.xz + mod(start - viewer.xz, range) - range * 0.5;
	// They swing from side to side while they sink.
	float t = TIME * (1.6 + luck.z) + luck.x * 40.0;
	xz += vec2(sin(t), cos(t * 0.83 + luck.w * 9.0)) * 0.30;
	float leafy = textureLod(leaf_map, xz / LAND_SIZE + 0.5, 0.0).r;
	float edge = max(abs(xz.x - viewer.x), abs(xz.y - viewer.z)) / (range * 0.5);
	float size = leaf_size * (0.7 + 0.6 * luck.w) * step(luck.y, leafy * 1.4) * smoothstep(1.0, 0.85, edge) * step(0.05, season.z);
	size *= smoothstep(0.0, 0.04, fall) * smoothstep(1.0, 0.93, fall);
	vec3 a = normalize(vec3(cos(t * 1.3), 0.55 * sin(t), sin(t * 1.3)));
	vec3 b = normalize(cross(a, vec3(0.3 * sin(t * 0.7), 1.0, 0.4 * cos(t))));
	vec3 at = vec3(xz.x, drawn_height(xz, viewer) + fall * highest, xz.y);
	VERTEX = at + (a * corner.x * 0.75 + b * corner.y * 1.2) * size * 2.0;
	leaf_normal = normalize(cross(a, b));
	leaf_normal *= sign(leaf_normal.y + 0.001);
	NORMAL = leaf_normal;
	lit_pos = VERTEX;
	COLOR.rgb = leaf_color(1 + int(luck.x * 1.99), luck.z);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	if (abs(p.x) > 1.0 - p.y * p.y) {
		discard;
	}
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.8;
	BACKLIGHT = COLOR.rgb * vec3(1.2, 1.0, 0.5);
	NORMAL = normalize((VIEW_MATRIX * vec4(leaf_normal, 0.0)).xyz);
}
