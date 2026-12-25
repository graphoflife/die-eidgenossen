shader_type canvas_item;
// Darkness for the writing on the left, a soft dark rim all round, and a little
// grain so that no steps show in the dark.
uniform vec3 ink : source_color = vec3(0.045, 0.075, 0.190);
uniform float strength = 0.60;
// In pixels of a picture 1080 high: full darkness up to here, gone there.
uniform float from = 180.0;
uniform float to = 1000.0;
uniform vec2 size = vec2(1920.0, 1080.0);
uniform float rim = 0.15;

float grain(vec2 p) {
	return fract(52.9829189 * fract(dot(floor(p), vec2(0.06711056, 0.00583715))));
}

void fragment() {
	float x = UV.x * size.x;
	float t = clamp((x - from) / (to - from), 0.0, 1.0);
	float veil = strength * (1.0 - t * t * t * (t * (t * 6.0 - 15.0) + 10.0));
	vec2 off = (UV - 0.5) * vec2(1.05, 1.15);
	float dark = rim * smoothstep(0.38, 0.82, length(off));
	COLOR = vec4(ink, clamp(1.0 - (1.0 - veil) * (1.0 - dark) + (grain(FRAGCOORD.xy) - 0.5) * 0.012, 0.0, 1.0));
}
