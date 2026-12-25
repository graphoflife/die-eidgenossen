shader_type canvas_item;
// Letters that turn from one colour above to another below.

uniform vec4 above : source_color = vec4(1.0);
uniform vec4 below : source_color = vec4(1.0);
uniform vec2 from_to = vec2(0.0, 100.0);  // pixels from the upper edge of the label

varying float down;

void vertex() {
	down = VERTEX.y;
}

void fragment() {
	COLOR.rgb = mix(above.rgb, below.rgb, smoothstep(from_to.x, from_to.y, down));
}
