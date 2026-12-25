shader_type spatial;
// A line of light around a heavy thing that one can take hold of: the thing
// once more, a little larger, seen from inside.
render_mode unshaded, cull_front, shadows_disabled, depth_draw_never, blend_mix;

uniform vec4 tint : source_color = vec4(1.0, 0.72, 0.25, 0.9);
// Metres at arm's length; it grows with the distance, so that it is always as thick to the eye.
uniform float thick = 0.016;

void vertex() {
	float away = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += normalize(VERTEX + NORMAL * 0.35 * length(VERTEX)) * thick * clamp(away * 0.4, 1.0, 5.0);
}

void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = tint.a * (0.82 + 0.18 * sin(TIME * 5.0));
}
