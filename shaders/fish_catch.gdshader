shader_type spatial;
// A caught fish: wet scales, the pattern of its kind, and it bends while it
// is alive. UV.x = head to tail, UV.y = back to belly. Colour alpha 0 = fin.
render_mode cull_disabled;

uniform vec3 back : source_color;
uniform vec3 flank : source_color;
uniform vec3 belly : source_color;
uniform vec3 fins : source_color;
uniform int pattern = 0;
uniform float bend = 0.0;
// 1 = seen from above through the water: only a dark shape.
uniform float under = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	float t = UV.x;
	// The head stays, the tail swings.
	VERTEX.x += bend * t * t * 0.34;
}

// Soft dots on a loose grid, larger than 0 inside.
float dots(vec2 p, float chance, float size) {
	vec2 cell = floor(p);
	vec2 at = fract(p) - 0.5 - (vec2(hash(cell), hash(cell + 7.0)) - 0.5) * 0.5;
	return step(hash(cell + 3.0), chance) * smoothstep(size, size * 0.6, length(at));
}

void fragment() {
	float down = UV.y;
	vec3 body = mix(back, flank, smoothstep(0.16, 0.46, down));
	body = mix(body, belly, smoothstep(0.60, 0.86, down));
	float scales = 0.92 + 0.16 * hash(floor(vec2(UV.x * 90.0 + mod(floor(down * 34.0), 2.0) * 0.5, down * 34.0)));
	body *= mix(1.0, scales, smoothstep(0.16, 0.22, UV.x));
	if (pattern == 1) {
		vec2 p = vec2(UV.x * 30.0, down * 11.0);
		body = mix(body, back * 0.35, dots(p, 0.62, 0.30) * smoothstep(0.72, 0.5, down) * smoothstep(0.03, 0.1, UV.x));
		body = mix(body, vec3(0.62, 0.10, 0.03), dots(p * 0.8 + 11.0, 0.22, 0.26) * smoothstep(0.35, 0.45, down) * smoothstep(0.7, 0.6, down));
	} else if (pattern == 2) {
		float bars = smoothstep(0.30, 0.62, sin(UV.x * 42.0 + 0.8 * sin(down * 7.0)) * 0.5 + 0.5);
		body = mix(body, back * 0.55, bars * smoothstep(0.74, 0.42, down) * smoothstep(0.24, 0.30, UV.x) * smoothstep(0.93, 0.85, UV.x));
	} else if (pattern == 3) {
		body = mix(body, belly * 0.95, 0.75 * dots(vec2(UV.x * 26.0, down * 9.0), 0.75, 0.32) * smoothstep(0.18, 0.3, down) * smoothstep(0.24, 0.3, UV.x));
	}
	// Gill cover.
	body *= 1.0 - 0.35 * smoothstep(0.012, 0.0, abs(UV.x - 0.215 - 0.05 * (0.5 - abs(down - 0.5))));
	// Mouth.
	body *= 1.0 - 0.6 * smoothstep(0.02, 0.0, abs(down - 0.60 + UV.x * 0.8)) * smoothstep(0.075, 0.055, UV.x);
	float ray = 0.82 + 0.18 * sin(UV.x * 260.0 + down * 60.0);
	vec3 color = COLOR.a < 0.5 ? fins * ray : body;
	// Eye: dark with a golden ring.
	if (COLOR.r < 0.5) {
		color = COLOR.g > 0.5 ? vec3(0.72, 0.52, 0.16) : vec3(0.008);
	}
	ALBEDO = mix(color, vec3(0.018, 0.030, 0.022), under);
	ROUGHNESS = mix(0.44, 1.0, under);
	SPECULAR = mix(0.5, 0.0, under);
}
