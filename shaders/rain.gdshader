shader_type spatial;
// Rain streaks in a box that wraps around the camera.
// Instance custom: xyz = place in the box 0-1, w = order 0-1.
render_mode unshaded, world_vertex_coords, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "include/room.gdshaderinc"
#include "include/dry_places.gdshaderinc"
uniform float amount = 0.0;
uniform vec3 box = vec3(26.0, 16.0, 26.0);
uniform vec3 fallen;     // distance fallen so far
uniform vec3 velocity;   // current fall direction, m/s
uniform vec3 rain_color = vec3(0.6);
uniform float streak_seconds = 0.045;
uniform float streak_width = 0.011;

varying float fade;

void vertex() {
	vec3 center = CAMERA_POSITION_WORLD;
	vec3 p = INSTANCE_CUSTOM.xyz * box + fallen * mix(0.85, 1.15, INSTANCE_CUSTOM.w);
	p = mod(p - center + box * 0.5, box) - box * 0.5 + center;
	vec3 along = velocity * streak_seconds;
	vec3 to_camera = normalize(center - p);
	vec3 across = normalize(cross(along, to_camera)) * streak_width;
	float show = step(INSTANCE_CUSTOM.w, amount) * (in_room(p) || in_room(p + along * 0.6) ? 0.0 : 1.0);
	show *= below_roof(p) ? 0.0 : 1.0;
	VERTEX = p + (along * (UV.y - 0.5) + across * (UV.x - 0.5) * 2.0) * show;
	float dist = distance(p, center);
	fade = smoothstep(1.2, 4.5, dist) * smoothstep(box.x * 0.5, box.x * 0.3, dist);
}

void fragment() {
	ALBEDO = rain_color;
	ALPHA = fade * 0.34 * sin(UV.y * PI) * (1.0 - abs(UV.x - 0.5) * 2.0);
}
