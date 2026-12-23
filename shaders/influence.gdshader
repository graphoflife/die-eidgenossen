shader_type canvas_item;
render_mode unshaded;
// The picture through the eyes of someone who has had too much.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float drunk = 0.0;
uniform float numb = 0.0;
uniform float dream = 0.0;
uniform float ill = 0.0;
uniform float seconds = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 middle = uv - 0.5;
	float edge = smoothstep(0.08, 0.62, length(middle));
	// Slow waves; stronger with henbane.
	float wave = 0.0035 * drunk + 0.011 * dream + 0.004 * ill;
	uv += wave * vec2(sin(uv.y * 9.0 + seconds * 1.3) + 0.5 * sin(uv.y * 21.0 - seconds * 1.9), cos(uv.x * 7.0 + seconds * 1.1)) * (0.35 + edge);
	uv += middle * (0.012 * sin(seconds * 0.9) * (drunk + dream) + 0.02 * dream * edge);
	// Two pictures drift apart and find each other again.
	float apart = 0.013 * smoothstep(0.35, 1.2, drunk) * (0.55 + 0.45 * sin(seconds * 0.7)) + 0.006 * dream;
	vec2 aside = vec2(apart, apart * 0.25 * sin(seconds * 0.5));
	float soft = 2.6 * edge * (0.7 * drunk + numb + 0.5 * dream) + 0.8 * numb;
	vec3 one = textureLod(screen, uv + aside, soft).rgb;
	vec3 two = textureLod(screen, uv - aside, soft).rgb;
	vec3 color = mix(one, two, 0.5);
	float grey = dot(color, vec3(0.3, 0.59, 0.11));
	color = mix(color, vec3(grey) * vec3(1.08, 1.0, 0.88) + 0.03, 0.38 * clamp(numb, 0.0, 1.0));
	// Colours breathe.
	vec3 turned = vec3(color.g * 0.4 + color.r * 0.7, color.b * 0.3 + color.g * 0.8, color.r * 0.5 + color.b * 0.75);
	color = mix(color, turned, clamp(dream, 0.0, 1.0) * (0.35 + 0.25 * sin(seconds * 0.8 + edge * 5.0)));
	color = mix(color, color * vec3(0.86, 1.02, 0.72), 0.6 * clamp(ill, 0.0, 1.0));
	color *= 1.0 - edge * (0.28 * drunk + 0.45 * numb + 0.40 * dream + 0.35 * ill);
	COLOR = vec4(color, 1.0);
}
