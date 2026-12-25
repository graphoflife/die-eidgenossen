shader_type canvas_item;
render_mode unshaded;
// A copied picture that melts away, see picture_melt.gd.
uniform float share = 1.0;

void fragment() {
	COLOR = vec4(texture(TEXTURE, UV).rgb, share);
}
