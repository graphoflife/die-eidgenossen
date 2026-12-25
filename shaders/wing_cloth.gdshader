shader_type spatial;
render_mode cull_disabled;
// Cloth full of air: it trembles towards its free edge. COLOR.a: how much.

instance uniform float flutter = 0.3;

// Of the rim, where UV2.x is 0 or 1.
uniform vec3 rim_a = vec3(0.93, 0.90, 0.82);
uniform vec3 rim_b = vec3(0.86, 0.24, 0.03);

void vertex() {
	float wave = sin(TIME * 47.0 + UV.x * 9.0 + UV.y * 13.0) + 0.6 * sin(TIME * 71.0 + UV.y * 21.0);
	VERTEX.z += wave * 0.012 * COLOR.a * flutter;
}

void fragment() {
	// Seams along the ribs of the wing.
	float rib = abs(fract(UV.x * 5.0) - 0.5);
	float seam = smoothstep(0.03, 0.07, rib);
	vec3 tone = mix(COLOR.rgb, mix(rim_a, rim_b, step(0.5, UV2.x)), smoothstep(0.735, 0.75, UV.y));
	ALBEDO = tone * mix(0.72, 1.0, seam);
	ROUGHNESS = 0.7;
	BACKLIGHT = tone * 0.25;
}
