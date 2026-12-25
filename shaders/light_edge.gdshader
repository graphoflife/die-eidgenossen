shader_type canvas_item;
// A light line around whatever a picture shows, and
// cool metal: what has little colour of its own becomes grey-blue, wood stays.
// Shapes without a picture stay as they are.
uniform vec3 edge_color : source_color = vec3(0.957, 0.945, 0.905);
/** Points of the picture: width of the line, and how far one point of the screen reaches. */
uniform float wide = 5.0;
uniform float reach = 2.4;
uniform float lift = 1.0;
uniform vec3 metal : source_color = vec3(0.80, 0.90, 1.0);
/** Dark iron becomes at least so light. */
uniform float darkest = 0.20;

// In fragment() COLOR has the picture in it already and would cut the line off.
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 pixel = TEXTURE_PIXEL_SIZE * reach;
	vec4 own = texture(TEXTURE, UV);
	if (TEXTURE_PIXEL_SIZE.x < 0.02) {
		float around = 0.0;
		// First the spot itself, then twelve on a ring around it. The picture is read here and
		// not in a function: the engine complains when it is handed on.
		for (int i = 0; i < 13; i++) {
			float turn = float(i) * TAU / 12.0;
			vec2 at = i == 0 ? UV : UV + vec2(cos(turn), sin(turn)) * wide * TEXTURE_PIXEL_SIZE;
			// The picture is larger than it is shown: the middle of nine spots is smooth.
			vec4 all = vec4(0.0);
			for (int k = 0; k < 9; k++) {
				vec4 spot = texture(TEXTURE, at + pixel * vec2(float(k % 3) - 1.0, float(k / 3) - 1.0) * 0.34);
				all += vec4(spot.rgb * spot.a, spot.a) / 9.0;
			}
			if (i == 0) {
				own = vec4(all.rgb / max(all.a, 0.001), all.a);
			}
			around = max(around, all.a);
		}
		float most = max(own.r, max(own.g, own.b));
		float least = min(own.r, min(own.g, own.b));
		float colourless = 1.0 - smoothstep(0.13, 0.19, (most - least) / max(most, 0.02));
		own.rgb = mix(pow(own.rgb, vec3(1.45)) * 1.1, metal * mix(darkest, 1.0, most), colourless) * lift;
		own = vec4(mix(edge_color, own.rgb, own.a), around);
	}
	COLOR = own * tint;
}
