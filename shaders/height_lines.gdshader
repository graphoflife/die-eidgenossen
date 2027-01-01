shader_type spatial;
// Lines of equal height over everything one sees, as on a map: every 100 metres, stronger every 500. See net_lines.gd.
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
global uniform sampler2D cloud_veil : repeat_disable, filter_linear;  // clouds before this spot: how much, how far
uniform float strength = 0.0;
uniform vec3 ink : source_color = vec3(0.22, 0.12, 0.06);
const float SEA = 434.0;                      // TrueShape.SEA_LEVEL_OF_ZERO
const float DROP = 0.87 / (2.0 * 6371000.0);
const vec2 NEAR = vec2(150.0, 500.0);         // close by houses and trees would get stripes
const vec2 FAR = vec2(18000.0, 45000.0);

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

// How much of a line this pixel has; per_pixel: metres of height from one pixel to the next.
float line(float height, float every, float per_pixel, float pixels) {
	float off = abs(fract(height / every + 0.5) - 0.5) * every;
	float wide = per_pixel * pixels;
	// Too close together they would only make a grey field; on flat ground they would spread over all of it.
	return (1.0 - smoothstep(wide * 0.5, wide * 0.5 + per_pixel, off)) * (1.0 - smoothstep(every * 0.10, every * 0.26, per_pixel)) * smoothstep(0.004, 0.02, per_pixel);
}

void fragment() {
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, max(depth, 0.0000001), 1.0);
	view.xyz /= view.w;
	vec3 world = (INV_VIEW_MATRIX * vec4(view.xyz, 1.0)).xyz;
	vec2 off = world.xz - CAMERA_POSITION_WORLD.xz;
	float height = world.y + dot(off, off) * DROP + SEA;
	float per_pixel = max(fwidth(height), 0.0001);
	float away = length(view.xyz);
	float lines = max(line(height, 100.0, per_pixel, 0.7) * 0.42, line(height, 500.0, per_pixel, 1.6) * 0.75);
	vec2 clouded = textureLod(cloud_veil, SCREEN_UV, 0.0).rg;
	lines *= 1.0 - clouded.r * step(clouded.g, away);
	ALBEDO = ink;
	ALPHA = depth <= 0.0 ? 0.0 : lines * strength * smoothstep(NEAR.x, NEAR.y, away) * (1.0 - smoothstep(FAR.x, FAR.y, away));
}
