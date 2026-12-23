shader_type spatial;
// Snowflakes in a box that wraps around the camera. Storm wind draws them out.
// Instance custom: xyz = place in the box 0-1, w = order 0-1.
render_mode unshaded, world_vertex_coords, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "include/room.gdshaderinc"

uniform float amount = 0.0;
uniform vec3 box = vec3(24.0, 14.0, 24.0);
uniform vec3 fallen;
uniform vec3 velocity;
uniform vec3 flake_color = vec3(0.8);
uniform float flake_size = 0.017;

varying float fade;

void vertex() {
	vec3 center = CAMERA_POSITION_WORLD;
	float speed = mix(0.75, 1.2, INSTANCE_CUSTOM.w);
	vec3 p = INSTANCE_CUSTOM.xyz * box + fallen * speed;
	float phase = INSTANCE_CUSTOM.x * 40.0;
	p += vec3(sin(TIME * 1.7 + phase), 0.0, cos(TIME * 1.3 + phase * 1.7)) * 0.22;
	p = mod(p - center + box * 0.5, box) - box * 0.5 + center;
	vec3 to_camera = normalize(center - p);
	vec3 along = velocity * 0.009;
	vec3 stretch = along + normalize(velocity + vec3(0.0001)) * flake_size;
	vec3 across = normalize(cross(stretch, to_camera)) * flake_size;
	float show = step(INSTANCE_CUSTOM.w, amount) * (in_room(p) ? 0.0 : 1.0);
	VERTEX = p + (stretch * (UV.y - 0.5) * 2.0 + across * (UV.x - 0.5) * 2.0) * show;
	float dist = distance(p, center);
	fade = smoothstep(0.7, 2.2, dist) * smoothstep(box.x * 0.5, box.x * 0.32, dist);
}

void fragment() {
	float round_edge = 1.0 - smoothstep(0.4, 1.0, length(UV * 2.0 - 1.0));
	ALBEDO = flake_color;
	ALPHA = fade * round_edge * 0.85;
}
