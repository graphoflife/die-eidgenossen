shader_type spatial;
render_mode world_vertex_coords, cull_disabled, diffuse_burley, specular_schlick_ggx;
// Stalks and leaves on the fields around the camera, placed like the blades of
// grass.gdshader. field_tex: r = crop, g = height of the ridge.
// Mesh: UV.x across the blade, UV.y = 0 at the root, 1 at the tip.
#include "include/wind.gdshaderinc"
#include "include/crops.gdshaderinc"
#include "include/snow.gdshaderinc"
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D height_tex : repeat_disable, filter_linear;
uniform sampler2D field_tex : repeat_disable, filter_nearest;
uniform float reach = 42.0;
global uniform vec3 player_position;
global uniform float wetness;
varying vec3 blade_color;
varying vec3 lit_pos;
#include "include/surface_light.gdshaderinc"

float land_height(vec2 xz) {
	return textureLod(height_tex, (xz + 0.5 * float(textureSize(height_tex, 0).x)) / float(textureSize(height_tex, 0).x), 0.0).r;
}

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec2 side = VERTEX.xz - root.xz;
	vec4 field = textureLod(field_tex, root.xz / float(textureSize(field_tex, 0).x) + 0.5, 0.0);
	float kind = floor(field.r * 255.0 / 20.0 + 0.5);
	float ground = land_height(root.xz) + field.g * 255.0 / 400.0;
	float dist = distance(root.xz, CAMERA_POSITION_WORLD.xz);
	float high = crop_height(kind);
	float order = INSTANCE_CUSTOM.x;
	float keep = crop_cover(kind) * mix(1.0, 0.35, smoothstep(6.0, reach * 0.8, dist));
	float size = step(0.5, kind) * step(order, keep) * smoothstep(reach, reach * 0.75, dist);
	// The same strips as in fields.gdshader stand empty under the plough.
	float buried = fresh_snow(ground);
	size *= 1.0 - buried * step(high, 0.3);
	bool grain = kind < 4.5;
	bool leafy = is_crop(kind, CABBAGE) || is_crop(kind, WEEDS);
	float up = UV.y * high * mix(0.80, 1.16, INSTANCE_CUSTOM.y);
	// Ears hang heavy in summer; hemp and cabbage carry broad leaves.
	float ear = grain ? smoothstep(0.80, 0.86, UV.y) * season.y : 0.0;
	float wide = (leafy ? 5.5 : (grain ? 0.9 : 1.6)) * (1.0 + ear * 2.4);
	if (is_crop(kind, HEMP)) {
		wide *= 2.4 * smoothstep(0.1, 0.4, UV.y);
	}
	side *= size * wide * mix(1.0, 2.2, smoothstep(8.0, reach * 0.8, dist));
	if (leafy) {
		side += normalize(side + 0.0001) * UV.y * high * 0.9 * size;
		up *= 0.75;
	}
	up *= size;
	float speed = length(wind_vector);
	vec2 dir = wind_vector / max(speed, 0.001);
	float gust = gust_at(root.xz, noise_tex);
	float shiver = swing(2.6, INSTANCE_CUSTOM.z * TAU + root.x * 0.6) * 0.012 * speed;
	vec2 push = dir * (clamp(speed * (0.010 + 0.050 * gust), 0.0, 0.6) + shiver) * min(high, 1.2);
	vec2 away = root.xz - player_position.xz;
	push += normalize(away + 0.001) * (1.0 - smoothstep(0.3, 1.0, length(away))) * 0.9;
	float tip = UV.y * UV.y;
	push += vec2(cos(INSTANCE_CUSTOM.z * TAU), sin(INSTANCE_CUSTOM.z * TAU)) * ear * 0.10;
	VERTEX.xz = root.xz + side + push * tip * step(0.001, size);
	VERTEX.y = ground - 0.03 + up * (1.0 - 0.35 * tip * min(dot(push, push), 1.0));
	vec3 base = crop_color(kind, INSTANCE_CUSTOM.y);
	blade_color = base * mix(0.38, mix(1.0, 1.5, INSTANCE_CUSTOM.z), UV.y);
	blade_color = mix(blade_color, vec3(0.60, 0.40, 0.13) * mix(vec3(1.0), DEEP_GOLD, painted_look) * (0.7 + 0.6 * INSTANCE_CUSTOM.y), ear * 0.7);
	// Poppies and cornflowers among the grain, blue flax.
	float bloom = step(0.86, UV.y) * season.y;
	if (grain && INSTANCE_CUSTOM.z > 0.965) {
		blade_color = mix(blade_color, INSTANCE_CUSTOM.y > 0.45 ? vec3(0.62, 0.045, 0.020) : vec3(0.075, 0.120, 0.560), bloom);
	} else if (is_crop(kind, FLAX) && INSTANCE_CUSTOM.z > 0.35) {
		blade_color = mix(blade_color, vec3(0.20, 0.30, 0.66), bloom);
	}
	blade_color *= mix(1.0, 0.62, wetness);
	blade_color = mix(blade_color, SNOW_COLOR, buried * 0.5);
	NORMAL = normalize(vec3(side.x, 0.9, side.y));
	lit_pos = VERTEX;
	if (size <= 0.0) {
		VERTEX = vec3(root.x, -100.0, root.z);
	}
}

void fragment() {
	ALBEDO = blade_color;
	ROUGHNESS = mix(0.9, 0.5, wetness);
	SPECULAR = 0.2;
	BACKLIGHT = blade_color * vec3(0.75, 0.70, 0.32);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
