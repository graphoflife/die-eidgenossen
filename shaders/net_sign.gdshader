shader_type spatial;
// The sign of a knot of the net, see net_lines.gd: ring = town, diamond = pass, triangle = mountain, drop = mouth of a river.
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled, skip_vertex_transform;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform float strength = 0.0;
uniform float pixels = 13.0;      // half the width at 1080 lines
const float DROP = 0.87 / (2.0 * 6371000.0);
const vec2 REACH = vec2(25000.0, 55000.0);

varying float away;
varying flat int kind;

void vertex() {
	vec3 world = MODEL_MATRIX[3].xyz;
	vec2 off = world.xz - MAIN_CAM_INV_VIEW_MATRIX[3].xz;
	world.y -= dot(off, off) * DROP;
	vec4 here = VIEW_MATRIX * vec4(world, 1.0);
	away = max(-here.z, 1.0);
	vec4 a = PROJECTION_MATRIX * here;
	a.xy += VERTEX.xy * 2.0 * pixels / 540.0 * vec2(VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, 1.0) * a.w;
	kind = int(INSTANCE_CUSTOM.r + 0.5);
	POSITION = a;
	VERTEX = here.xyz;
}

float shape(vec2 p) {
	if (kind == 1) {
		return abs(p.x) + abs(p.y) - 0.80;
	}
	if (kind == 2) {
		return max(abs(p.x) * 0.87 + p.y * 0.5 - 0.36, -p.y - 0.62);
	}
	return length(p) - 0.62;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = shape(p);
	float soft = 1.0 / pixels;
	float all = 1.0 - smoothstep(0.12, 0.12 + soft, d);
	float inner = 1.0 - smoothstep(-soft, 0.0, d);
	// A town is a ring.
	inner *= kind == 0 ? smoothstep(-0.32, -0.32 + soft, d) : 1.0;
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 land = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, max(depth, 0.0000001), 1.0);
	float seen = depth <= 0.0000001 ? 1.0 : mix(1.0, 0.0, smoothstep(100.0 + away * 0.012, 260.0 + away * 0.03, away + land.z / land.w));
	ALBEDO = mix(vec3(0.02, 0.015, 0.012), COLOR.rgb, inner);
	ALPHA = mix(0.8, 1.0, inner) * all * seen * strength * (1.0 - smoothstep(REACH.x, REACH.y, away));
}
