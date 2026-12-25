shader_type spatial;
// Many dark birds far enough away to need no feathers, see scripts/life/bird_burst.gd.
render_mode cull_disabled, shadows_disabled;

varying float wing;

void vertex() {
	float id = float(INSTANCE_ID);
	float own = fract(sin(id * 12.99) * 43758.5);
	wing = smoothstep(0.05, 0.38, abs(VERTEX.x));
	// Quick beats with short pauses in which it sails.
	float beats = smoothstep(-0.55, 0.0, sin(TIME * mix(1.1, 1.9, own) + own * 40.0));
	float beat = sin(TIME * mix(22.0, 29.0, own) + own * 60.0) * mix(0.15, 1.0, beats);
	VERTEX.y += abs(VERTEX.x) * beat * 0.95;
	VERTEX.x *= 1.0 - 0.22 * abs(beat);
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	ALBEDO = mix(vec3(0.030, 0.032, 0.040), vec3(0.055, 0.056, 0.066), wing);
	ROUGHNESS = 0.75;
}
