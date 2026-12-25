shader_type spatial;
// Coloured panes seen from inside: the picture shines as bright as the light behind it.
// Uneven glass, so every pane flickers a little when one walks past. See church_glass.gd.
render_mode unshaded, fog_disabled, shadows_disabled;

uniform sampler2D picture : source_color, repeat_disable, filter_linear_mipmap;
uniform float bright = 0.0;

void fragment() {
	vec2 uneven = 0.004 * vec2(sin(UV.y * 90.0 + VIEW.x * 6.0), sin(UV.x * 70.0 + VIEW.y * 6.0));
	vec3 glass = texture(picture, UV + uneven).rgb;
	ALBEDO = glass * bright * (0.8 + 0.35 * sin(UV.x * 23.0 + VIEW.x * 3.0) * sin(UV.y * 17.0)) + vec3(0.004);
}
