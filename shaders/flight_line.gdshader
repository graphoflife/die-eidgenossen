shader_type spatial;
// The way of a journey, seen from high above: a thread of warm light with a
// soft dark edge. NORMAL holds the direction of the way, UV.x metres from the
// start, UV.y the side. Behind a ridge it shows faintly.
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled, skip_vertex_transform;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float grown = 0.0;       // metres
uniform float strength = 1.0;
uniform float pixels = 12.5;      // half the width with the dark edge, at 1080 lines
uniform vec3 thread : source_color = vec3(1.0, 0.80, 0.44);
uniform vec3 fresh : source_color = vec3(1.0, 0.95, 0.80);
uniform vec3 edge : source_color = vec3(0.13, 0.07, 0.03);

varying vec2 mark;
varying float away;

void vertex() {
	mark = UV;
	vec4 here = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 ahead = mat3(MODELVIEW_MATRIX) * NORMAL;
	away = max(-here.z, 1.0);
	// Direction on the screen.
	vec4 a = PROJECTION_MATRIX * here;
	vec4 b = PROJECTION_MATRIX * (here + vec4(ahead * away * 0.01, 0.0));
	vec2 along = (b.xy / b.w - a.xy / a.w) * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
	along = length(along) > 0.000001 ? normalize(along) : vec2(0.0, 1.0);
	vec2 aside = vec2(-along.y, along.x) * UV.y * pixels / 540.0;
	a.xy += aside * vec2(VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, 1.0) * a.w;
	POSITION = a;
	VERTEX = here.xyz;
}

void fragment() {
	if (mark.x > grown) {
		discard;
	}
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 land = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, max(depth, 0.0000001), 1.0);
	float behind = away - -land.z / land.w;
	float seen = depth <= 0.0000001 ? 1.0 : mix(1.0, 0.22, smoothstep(away * 0.010, away * 0.022, behind));
	// Drawn by hand: never quite the same width.
	float metres = away * 0.0011;
	float uneven = textureLod(noise_tex, vec2(mark.x / (metres * 900.0), 0.3), 0.0).r - 0.5;
	float side = abs(mark.y) * (1.0 + uneven * 0.35);
	float soft = fwidth(mark.y) * 1.2;
	float core = 1.0 - smoothstep(0.30 - soft, 0.30 + soft, side);
	float dark = 1.0 - smoothstep(0.30, 1.0, side);
	float newest = exp(-(grown - mark.x) / (metres * 90.0));
	ALBEDO = mix(edge, mix(thread * 1.15, fresh * 2.2, newest), core);
	ALPHA = max(core * 0.98, dark * dark * 0.68) * seen * strength;
}
