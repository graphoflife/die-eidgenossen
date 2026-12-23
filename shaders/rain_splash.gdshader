shader_type spatial;
// Small crowns where drops hit the ground.
render_mode unshaded, world_vertex_coords, cull_disabled, depth_draw_never, shadows_disabled;
#include "include/dry_places.gdshaderinc"

uniform float amount = 0.0;
uniform sampler2D height_tex : repeat_disable, filter_linear;
uniform vec3 rain_color = vec3(0.6);
uniform float reach = 13.0;
uniform float land_size = 1024.0;
uniform float land_pixels = 513.0;

varying float life;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	float clock = TIME * 3.4 + INSTANCE_CUSTOM.z * 10.0;
	life = fract(clock);
	float turn = floor(clock);
	vec2 place = vec2(hash(vec2(INSTANCE_CUSTOM.x, turn)), hash(vec2(turn, INSTANCE_CUSTOM.y))) * 2.0 - 1.0;
	vec2 xz = CAMERA_POSITION_WORLD.xz + place * reach;
	float ground = textureLod(height_tex, ((xz / land_size + 0.5) * (land_pixels - 1.0) + 0.5) / land_pixels, 0.0).r;
	float size = mix(0.02, 0.075, life) * step(INSTANCE_CUSTOM.w, amount);
	size *= below_roof(vec3(xz.x, ground, xz.y)) ? 0.0 : 1.0;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	VERTEX = vec3(xz.x, ground, xz.y) + right * (UV.x - 0.5) * 2.0 * size + vec3(0.0, (1.0 - UV.y) * size * 1.3, 0.0);
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * 2.0, 1.0 - UV.y);
	float crown = smoothstep(0.25, 0.0, abs(p.y - p.x * p.x * 0.9));
	ALBEDO = rain_color;
	ALPHA = crown * (1.0 - life) * 0.42;
}
