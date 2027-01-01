shader_type spatial;
// A line of the net over the land, see net_lines.gd: equally wide on the screen from any distance, with a dark edge.
// NORMAL = direction, UV.x = half the width in pixels at 1080 lines, UV.y = side. Behind a ridge it shows faintly.
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled, skip_vertex_transform;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
global uniform sampler2D cloud_veil : repeat_disable, filter_linear;
uniform float strength = 0.0;
uniform vec3 edge : source_color = vec3(0.10, 0.08, 0.07);
const float DROP = 0.87 / (2.0 * 6371000.0);  // as in far_land.gdshader
const vec2 REACH = vec2(30000.0, 65000.0);    // metres in which it fades

varying float side;
varying flat float half_wide;
varying float away;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 off = world.xz - MAIN_CAM_INV_VIEW_MATRIX[3].xz;
	world.y -= dot(off, off) * DROP;
	vec4 here = VIEW_MATRIX * vec4(world, 1.0);
	vec3 ahead = mat3(VIEW_MATRIX) * NORMAL;
	away = max(-here.z, 1.0);
	half_wide = UV.x + 1.6;   // the dark edge
	// To the side in the space of the eye: right also for a piece that begins behind it.
	vec3 aside = cross(ahead, here.xyz);
	aside = length(aside) > 0.0001 ? normalize(aside) : vec3(1.0, 0.0, 0.0);
	here.xyz += aside * UV.y * half_wide * away / (540.0 * abs(PROJECTION_MATRIX[1][1]));
	side = UV.y;
	POSITION = PROJECTION_MATRIX * here;
	VERTEX = here.xyz;
}

void fragment() {
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 land = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, max(depth, 0.0000001), 1.0);
	float behind = away + land.z / land.w;
	float seen = depth <= 0.0000001 ? 1.0 : mix(1.0, 0.10, smoothstep(60.0 + away * 0.012, 160.0 + away * 0.03, behind));
	vec2 clouded = textureLod(cloud_veil, SCREEN_UV, 0.0).rg;
	seen *= 1.0 - 0.65 * clouded.r * step(clouded.g, away);
	float pixels = abs(side) * half_wide;
	float core = 1.0 - smoothstep(half_wide - 2.4, half_wide - 1.2, pixels);
	float all = 1.0 - smoothstep(half_wide - 1.0, half_wide, pixels);
	ALBEDO = mix(edge, COLOR.rgb, core);
	ALPHA = mix(0.55, 0.95, core) * all * seen * COLOR.a * strength * (1.0 - smoothstep(REACH.x, REACH.y, away));
}
