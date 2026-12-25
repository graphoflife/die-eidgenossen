shader_type spatial;
// Fine spray over the ground in heavy rain: wide soft veils that drift with the wind.
// Instance custom: x, y = place 0-1, z = random, w = order 0-1.
render_mode unshaded, world_vertex_coords, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
#include "include/room.gdshaderinc"
#include "include/dry_places.gdshaderinc"

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D height_tex : repeat_disable, filter_linear;
uniform sampler2D water_tex : repeat_disable, filter_linear;
uniform float amount = 0.0;
uniform vec3 fallen;
uniform vec3 rain_color = vec3(0.6);
uniform float land_size = 1024.0;
uniform float land_pixels = 513.0;
uniform float box = 64.0;                     // metres, the veils wrap round the camera in it
uniform vec2 veil = vec2(7.0, 1.7);           // metres wide and high
uniform float thickness = 0.20;

const vec2 HEAVY = vec2(0.45, 1.0);           // rain from which it begins, and full

varying float strength;
varying vec2 drift;

void vertex() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec2 xz = INSTANCE_CUSTOM.xy * box + fallen.xz * mix(0.35, 0.6, INSTANCE_CUSTOM.z);
	xz = mod(xz - eye.xz + box * 0.5, box) - box * 0.5 + eye.xz;
	vec2 uv = ((xz / land_size + 0.5) * (land_pixels - 1.0) + 0.5) / land_pixels;
	float ground = textureLod(height_tex, uv, 0.0).r;
	float level = textureLod(water_tex, uv, 0.0).r;
	vec3 at = vec3(xz.x, max(ground, level > ground ? level : ground), xz.y);
	float away = distance(xz, eye.xz);
	strength = smoothstep(HEAVY.x, HEAVY.y, amount) * smoothstep(3.0, 9.0, away) * smoothstep(box * 0.5, box * 0.34, away);
	strength *= in_room(eye) || below_roof(at + vec3(0.0, 0.5, 0.0)) ? 0.0 : 1.0;
	float size = strength > 0.0 ? 1.0 : 0.0;
	drift = vec2(INSTANCE_CUSTOM.z * 7.0, INSTANCE_CUSTOM.w * 3.0);
	vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	VERTEX = at + (right * (UV.x - 0.5) * veil.x + vec3(0.0, (0.86 - UV.y) * veil.y, 0.0)) * size;
}

void fragment() {
	float d = max(textureLod(depth_tex, SCREEN_UV, 0.0).r, 0.0000001);
	float behind = -(INV_PROJECTION_MATRIX[2].z * d + INV_PROJECTION_MATRIX[3].z) / (INV_PROJECTION_MATRIX[2].w * d + INV_PROJECTION_MATRIX[3].w);
	float soft = smoothstep(0.0, 1.6, behind + VERTEX.z);
	float torn = textureLod(noise_tex, UV * vec2(0.22, 0.07) + drift - vec2(TIME * 0.02, 0.0), 1.0).r;
	float shape = smoothstep(0.5, 0.12, abs(UV.x - 0.5)) * smoothstep(0.0, 0.75, UV.y) * smoothstep(1.0, 0.86, UV.y);
	ALBEDO = rain_color;
	ALPHA = shape * soft * strength * thickness * smoothstep(0.28, 0.72, torn) * 2.0;
}
