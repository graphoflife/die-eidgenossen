shader_type spatial;
// The cloud one flies through at the beginning and the end of a journey: torn
// wisps that rush past, the land always between them. Only for the moment in
// which the places change it closes.
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float thick = 0.0;     // 0 = clear, 1 = many wisps
uniform float closed = 0.0;    // 1 = nothing else to be seen
uniform float way = 0.0;       // how far one has flown into it; grows as the camera moves
uniform vec3 bright;
uniform vec3 shade;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float wisps(vec2 at) {
	return textureLod(noise_tex, at * 0.40, 0.0).r * 0.55 + textureLod(noise_tex, at * 1.10 + 0.37, 0.0).r * 0.30 + textureLod(noise_tex, at * 3.10 + 0.71, 0.0).r * 0.15;
}

void fragment() {
	vec2 at = (SCREEN_UV - 0.5) * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
	// Four sheets, one behind the other. Each grows as it comes nearer and fades past the eye.
	float open = 1.0;
	float light = 0.0;
	float weights = 0.001;
	for (int i = 0; i < 4; i++) {
		float along = way + float(i) * 0.25;
		float t = fract(along);
		float number = floor(along) + float(i) * 7.0;
		float shown = smoothstep(0.0, 0.35, t) * smoothstep(1.0, 0.70, t);
		vec2 uv = at / exp2(t * 2.4 - 0.6) + fract(vec2(number * 0.37, number * 0.61));
		float body = wisps(uv);
		float veil = smoothstep(0.50, 0.74, body + 0.10 * thick) * shown * thick * 0.85;
		open *= 1.0 - veil;
		light += smoothstep(0.52, 0.80, body) * veil;
		weights += veil;
	}
	float body = wisps(at * 0.8 + 0.2);
	float cover = max(1.0 - open, smoothstep(0.0, 1.0, closed * 1.5 - 0.5 * body));
	vec3 torn = mix(shade, bright, 0.35 + 0.65 * light / weights);
	ALBEDO = mix(torn, mix(shade, bright, body), closed);
	ALPHA = clamp(cover, 0.0, 1.0);
}
