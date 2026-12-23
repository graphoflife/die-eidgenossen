shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Wood ants on their hill and on their roads around it. Each instance walks
// its own endless way; nothing is computed in scripts.
// Instance custom: x, y, z = random numbers.
/** Radius and height of the hill, as in trace_meshes.gd. */
uniform vec2 hill = vec2(0.62, 0.52);
/** 0 = cold, nobody out; 1 = warm and busy. */
uniform float busy = 1.0;
uniform float reach = 7.0;

varying vec3 lit_pos;
#include "include/surface_light.gdshaderinc"

vec3 on_hill(vec2 at) {
	float share = clamp(1.0 - dot(at, at) / (hill.x * hill.x), 0.0, 1.0);
	return vec3(at.x, 0.024 + hill.y * pow(share, 0.9) * step(0.0001, share), at.y);
}

vec2 way(float time, vec4 dice) {
	if (dice.x < 0.34) {
		// Three roads lead away; up and down in both directions.
		float road = floor(dice.y * 3.0) * 2.1 + 0.6;
		float share = abs(fract(time * 0.022 + dice.z) * 2.0 - 1.0);
		float away = mix(0.1, hill.x * 2.3, share);
		return vec2(sin(road + sin(away * 2.6 + road) * 0.16), cos(road + sin(away * 2.6 + road) * 0.16)) * away + vec2(dice.w - 0.5, dice.z - 0.5) * 0.05;
	}
	float angle = dice.y * TAU + time * (dice.z - 0.5) * 0.16 + sin(time * 0.43 + dice.z * 30.0) * 0.35;
	float away = hill.x * (0.50 + 0.46 * sin(time * (0.10 + 0.10 * dice.w) + dice.x * 40.0));
	return vec2(sin(angle), cos(angle)) * away;
}

void vertex() {
	vec4 dice = vec4(INSTANCE_CUSTOM.xyz, fract(INSTANCE_CUSTOM.x * 17.3));
	float time = TIME * mix(0.35, 1.0, busy);
	vec2 at = way(time, dice);
	vec3 here = on_hill(at);
	vec3 ahead = normalize(on_hill(way(time + 0.12, dice)) - here + vec3(1e-5, 0.0, 0.0));
	vec3 side = normalize(cross(ahead, vec3(0.0, 1.0, 0.0)));
	vec3 up = cross(side, ahead);
	float away = distance((MODEL_MATRIX * vec4(here, 1.0)).xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	float size = (1.0 - smoothstep(reach * 0.7, reach, away)) * step(INSTANCE_CUSTOM.z, busy) * (0.85 + 0.35 * dice.w);
	mat3 turn = mat3(side, up, -ahead);
	NORMAL = turn * NORMAL;
	VERTEX = here + turn * VERTEX * size;
	lit_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.45;
	SPECULAR = 0.4;
}
