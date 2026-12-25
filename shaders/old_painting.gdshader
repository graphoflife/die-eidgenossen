shader_type spatial;
// A small devotional picture on wood, about 1470: one standing figure with a
// halo, painted by hand, darkened by candle smoke and worn at the edges.
// Everything is calculated, no picture is copied.

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 ground = vec3(0.35, 0.25, 0.10);
uniform vec3 robe = vec3(0.35, 0.10, 0.08);
uniform vec3 cloak = vec3(0.12, 0.18, 0.30);
uniform float tall = 2.0;   // height divided by width
uniform float luck = 0.0;   // moves the brush, so no two are alike
uniform float leans = 0.0;  // the head bends to one side

float brush(vec2 p) {
	return texture(noise_tex, p + luck).r - 0.5;
}

// 1 inside an ellipse, with an edge as soft as a brush
float spot(vec2 p, vec2 middle, vec2 size, float soft) {
	return 1.0 - smoothstep(1.0 - soft, 1.0 + soft, length((p - middle) / size));
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * 2.0, (1.0 - UV.y) * tall * 2.0);  // x -1..1, y upwards
	vec2 q = p + vec2(brush(UV * 0.31), brush(UV.yx * 0.31 + 0.4)) * 0.16;  // an unsteady hand
	float top = tall * 2.0;
	vec2 head = vec2(leans * 0.12, top * 0.72);

	// Ground: worn gold or blue, darker towards the edge; a strip of earth below.
	vec3 color = ground * (0.82 + 0.5 * brush(UV * vec2(0.9, 0.25)) + 0.25 * UV.y);
	color = mix(color, vec3(0.10, 0.11, 0.045), smoothstep(0.50, 0.38, q.y));

	// Halo: beaten gold with a scratched ring.
	float away = length(q - head);
	float halo = 1.0 - smoothstep(0.50, 0.53, away);
	color = mix(color, vec3(0.62, 0.43, 0.13) * (0.85 + 0.6 * brush(UV * 1.7)), halo);
	color *= 1.0 - 0.45 * halo * smoothstep(0.03, 0.0, abs(away - 0.45));

	// Cloak from the shoulders to the ground, wider below, with folds.
	float down = clamp((head.y - 0.30 - q.y) / (head.y - 0.45), 0.0, 1.0);
	float wide = mix(0.30, 0.62, pow(down, 0.55));
	float body = smoothstep(wide + 0.03, wide - 0.03, abs(q.x - leans * 0.05 * (1.0 - down))) * step(q.y, head.y - 0.24) * smoothstep(0.16, 0.22, q.y);
	float folds = sin(q.x * 13.0 / (0.55 + down) + brush(UV * 0.4) * 7.0 + down * 1.5);
	color = mix(color, cloak * (0.80 + 0.32 * folds), body);
	// The robe shows between its edges.
	float open = smoothstep(0.03, -0.03, abs(q.x + 0.03) - mix(0.10, 0.27, down)) * body;
	color = mix(color, robe * (0.85 + 0.30 * sin(q.x * 21.0 + brush(UV * 0.5) * 6.0)), open);
	color = mix(color, vec3(0.60, 0.43, 0.15), body * (1.0 - open) * smoothstep(0.05, 0.0, abs(abs(q.x + 0.03) - mix(0.10, 0.27, down) - 0.03)) * 0.7);

	// Veil, neck, face: light from the left, eyes cast down, a small mouth.
	color = mix(color, cloak * 1.25 + 0.05, spot(q, head + vec2(0.0, -0.03), vec2(0.29, 0.37), 0.08));
	vec3 skin = vec3(0.62, 0.43, 0.30) * (1.02 - 0.55 * smoothstep(-0.10, 0.22, q.x - head.x));
	float face = spot(q, head + vec2(0.0, -0.01), vec2(0.185, 0.26), 0.09);
	color = mix(color, skin, face);
	vec2 f = q - head;
	float lines = max(spot(vec2(abs(f.x), f.y), vec2(0.080, 0.015), vec2(0.048, 0.013), 0.5), spot(f, vec2(0.0, -0.140), vec2(0.045, 0.012), 0.5));
	lines = max(lines, 0.7 * spot(vec2(abs(f.x), f.y), vec2(0.082, 0.070), vec2(0.058, 0.010), 0.5));
	lines = max(lines, 0.6 * spot(f, vec2(0.022, -0.045), vec2(0.010, 0.060), 0.6));
	color = mix(color, vec3(0.20, 0.10, 0.06), lines * face * 0.75);
	// Hands laid together before the breast.
	color = mix(color, vec3(0.56, 0.39, 0.27), spot(q, vec2(-0.02, head.y - 0.66), vec2(0.060, 0.17), 0.12));

	// Age: fine cracks, lost paint along the edges, brown varnish and smoke from below.
	float crack = smoothstep(0.018, 0.0, abs(brush(UV * vec2(2.3, 3.1)))) * 0.35;
	color *= 1.0 - crack;
	float edge = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y) * tall);
	float lost = smoothstep(0.10, 0.16, brush(UV * 0.8 + 0.3) * 0.9 - edge * 1.6 + 0.10);
	color = mix(color, vec3(0.20, 0.13, 0.075), lost * 0.85);
	color *= mix(vec3(0.62, 0.50, 0.36), vec3(0.95, 0.88, 0.74), smoothstep(0.0, 0.22, edge) * (0.75 + 0.25 * (1.0 - UV.y)));

	ALBEDO = pow(max(color, vec3(0.0)), vec3(1.5)) * 2.6;  // mixed as seen, handed on as light
	ROUGHNESS = mix(0.62, 0.38, halo);
	SPECULAR = 0.35;
}
