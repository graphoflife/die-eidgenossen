shader_type spatial;
// Flames in a few flat colour steps, on crossed quads. UV.y = 0 at the tip.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform float pixels = 26.0;
uniform float brightness = 1.5;

void fragment() {
	vec2 uv = (floor(UV * pixels) + 0.5) / pixels;
	float up = 1.0 - uv.y;
	float n = texture(noise_tex, vec2(uv.x * 0.35 + 0.1, uv.y * 0.30 + TIME * 0.55)).r;
	n = mix(n, texture(noise_tex, vec2(uv.x * 0.8 + 0.6, uv.y * 0.7 + TIME * 1.1)).r, 0.4);
	float width = mix(0.42, 0.05, pow(up, 0.8));
	float body = 1.0 - smoothstep(width * 0.35, width, abs(uv.x - 0.5 + (n - 0.5) * 0.45 * up));
	float heat = body * smoothstep(1.05, 0.15, up + (0.5 - n) * 1.5) * smoothstep(0.0, 0.08, up);
	heat = floor(heat * 5.0) / 5.0;
	vec3 color = mix(vec3(0.75, 0.10, 0.015), vec3(1.0, 0.42, 0.07), smoothstep(0.1, 0.6, heat));
	color = mix(color, vec3(1.0, 0.80, 0.36), smoothstep(0.6, 1.0, heat));
	ALBEDO = color * heat * brightness;
}
