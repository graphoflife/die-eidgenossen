shader_type spatial;
// Tall flames of a burning roof. Each instance turns to the camera about its
// upright axis. Instance custom: x = moment, y = random.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform float brightness = 2.1;
global uniform vec2 wind_vector;

varying float seed;

void vertex() {
	seed = INSTANCE_CUSTOM.x;
	vec3 at = MODEL_MATRIX[3].xyz;
	float wide = length(MODEL_MATRIX[0].xyz);
	float high = length(MODEL_MATRIX[1].xyz);
	vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	float grow = 0.85 + 0.25 * sin(TIME * (1.6 + INSTANCE_CUSTOM.y) + seed * 40.0);
	vec3 p = at + right * VERTEX.x * wide + vec3(0.0, VERTEX.y * high * grow, 0.0);
	p.xz += wind_vector * 0.10 * VERTEX.y * VERTEX.y * high;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
}

void fragment() {
	float up = 1.0 - UV.y;
	float t = TIME * (0.75 + 0.2 * seed) + seed * 17.0;
	float n = texture(noise_tex, vec2(UV.x * 0.30 + seed * 3.1, UV.y * 0.28 + t * 0.55)).r;
	n = mix(n, texture(noise_tex, vec2(UV.x * 0.8 + seed * 5.7, UV.y * 0.6 + t * 1.1)).r, 0.45);
	float width = mix(0.44, 0.04, pow(up, 0.9));
	float body = 1.0 - smoothstep(width * 0.3, width, abs(UV.x - 0.5 + (n - 0.5) * 0.65 * up));
	float heat = body * smoothstep(1.05, 0.1, up + (0.5 - n) * 1.6) * smoothstep(0.0, 0.12, up);
	vec3 color = mix(vec3(0.70, 0.07, 0.01), vec3(1.0, 0.36, 0.05), smoothstep(0.05, 0.55, heat));
	color = mix(color, vec3(1.0, 0.78, 0.34), smoothstep(0.55, 1.0, heat));
	ALBEDO = color * smoothstep(0.0, 0.35, heat) * heat * brightness;
}
