shader_type spatial;
// A small waterfall seen from close by: a curtain of white threads that tears
// open on its way down. UV = -1 to 1 across, metres down; UV2 = share of the
// way, number of the curtain.
render_mode cull_disabled, depth_draw_never, specular_disabled;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

void fragment() {
	float down = sqrt(UV.y + 0.05);  // falls faster and faster: threads grow longer
	float t = TIME * 0.55 + UV2.y * 0.37;
	float threads = texture(noise_tex, vec2(UV.x * 0.55 + UV2.y * 0.31, down * 0.16 - t)).r;
	float fine = texture(noise_tex, vec2(UV.x * 1.9 + 0.2, down * 0.34 - t * 1.7)).r;
	float body = threads * 0.62 + fine * 0.38;
	float open = mix(0.30, 0.47, smoothstep(0.05, 0.8, UV2.x));
	float thick = smoothstep(open, open + 0.22, body + 0.10 * (1.0 - UV.x * UV.x));
	float side = smoothstep(1.0, 0.72 + 0.2 * fine, abs(UV.x));
	// Glassy green at the lip, white further down.
	float white = smoothstep(0.0, 0.30, UV2.x + (fine - 0.5) * 0.25);
	vec3 glass = vec3(0.10, 0.27, 0.27);
	ALBEDO = mix(glass, mix(vec3(0.42, 0.58, 0.62), vec3(0.86, 0.92, 0.95), smoothstep(0.35, 0.65, body)), white);
	ALPHA = side * mix(0.75, thick * 0.92, white);
	ROUGHNESS = 1.0;
	BACKLIGHT = vec3(0.35, 0.40, 0.42);
}
