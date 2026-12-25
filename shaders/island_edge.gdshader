shader_type spatial;
#include "include/snow.gdshaderinc"
// The cut through the ground of a platform: turf, dark humus, brown earth with
// stones, and layers of pale rock at the bottom. UV = metres along, metres deep.

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float soil = 1.0;  // how much of it lies on the rock

varying float height;

void vertex() {
	height = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y + UV.y;
}

vec2 random2(vec2 cell) {
	return fract(sin(vec2(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)))) * 43758.5453);
}

// Distance to the edge of the nearest stone, above 0 = inside; y = its own number.
vec2 stones(vec2 p, float share) {
	vec2 cell = floor(p);
	vec2 best = vec2(-1.0, 0.0);
	for (int i = 0; i < 9; i++) {
		vec2 here = cell + vec2(float(i % 3 - 1), float(i / 3 - 1));
		vec2 luck = random2(here);
		if (luck.x > share) {
			continue;
		}
		vec2 off = (p - here - 0.5 - (luck.yx - 0.5) * 0.5) / vec2(0.46, 0.30) / (0.45 + 0.55 * luck.y);
		float inside = 1.0 - pow(pow(abs(off.x), 2.6) + pow(abs(off.y), 2.6), 1.0 / 2.6);
		best = inside > best.x ? vec2(inside, luck.y) : best;
	}
	return best;
}

void fragment() {
	vec2 p = UV;
	float soft = texture(noise_tex, p * vec2(0.045, 0.12)).r;
	float grain = texture(noise_tex, p * 0.55).r;
	float fine = texture(noise_tex, p * 2.3 + 0.3).r;
	float deep = p.y / soil + (soft - 0.5) * 0.7;
	vec3 color = mix(vec3(0.044, 0.030, 0.018), vec3(0.070, 0.046, 0.026), grain);
	vec3 earth = mix(vec3(0.150, 0.094, 0.046), vec3(0.235, 0.155, 0.080), grain * 0.7 + fine * 0.3);
	color = mix(color, earth, smoothstep(0.35, 0.75, deep));
	float bed = smoothstep(1.75, 1.95, deep + (grain - 0.5) * 0.5);
	// Tilted layers of rock with thin dark joints.
	float layer = (p.y + p.x * 0.10 + (soft - 0.5) * 0.35) * 2.4;
	float number = floor(layer);
	float joint = smoothstep(0.0, 0.10, fract(layer)) * smoothstep(1.0, 0.93, fract(layer));
	vec3 rock = mix(vec3(0.235, 0.225, 0.200), vec3(0.350, 0.335, 0.300), random2(vec2(number, 3.0)).x * 0.6 + grain * 0.4) * mix(0.45, 1.0, joint);
	color = mix(color, rock, bed);
	// More stones the deeper one digs.
	vec2 stone = stones(p * 3.1, 0.55 * smoothstep(0.5, 1.7, deep) * (1.0 - bed));
	float is_stone = smoothstep(0.0, 0.12, stone.x);
	color = mix(color, mix(vec3(0.20, 0.19, 0.17), vec3(0.36, 0.34, 0.30), stone.y) * (0.75 + 0.5 * grain), is_stone);
	// Roots hang out of the turf.
	float roots = smoothstep(0.56, 0.66, texture(noise_tex, vec2(p.x * 1.9, p.y * 0.22)).r) * smoothstep(0.75, 0.1, p.y);
	color = mix(color, vec3(0.200, 0.150, 0.085), roots * 0.6 * (1.0 - COLOR.r));
	// Under water lie silt and pebbles instead of turf.
	color = mix(mix(vec3(0.060, 0.090, 0.022), vec3(0.100, 0.088, 0.062) * (0.6 + 0.8 * grain), COLOR.r), color, smoothstep(0.02, 0.09 + 0.08 * fine, p.y));
	// Snow lies on top as a white band.
	color = mix(color, SNOW_COLOR, smoothstep(0.45, 0.8, fresh_snow(height)) * smoothstep(0.02, 0.0, p.y - 0.16 - 0.10 * soft));
	ALBEDO = color;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
}
