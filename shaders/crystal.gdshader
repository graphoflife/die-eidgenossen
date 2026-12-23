shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Rock crystal without a look at the screen behind it: the ray of the eye is
// bent into the six-sided prism, followed to the side where it leaves, and a
// simple picture of the hollow (dark walls, bright mouth) says what it meets.
// Mesh: radius 1, axis +y, see quartz.gd. COLOR.r = height along the crystal.
const float GLASS = 1.54;
// Direction of the mouth of the hollow in the world.
uniform vec3 mouth = vec3(0.0, 0.0, 1.0);
// 1 = in the hollow, 0 = in the open.
uniform float inside : hint_range(0.0, 1.0) = 1.0;

varying vec3 lit_pos;
varying vec3 own_pos;
varying vec3 own_eye;
varying vec3 own_normal;
varying flat vec3 axis_x;
varying flat vec3 axis_y;
varying flat vec3 axis_z;
varying flat float luck;
#include "include/surface_light.gdshaderinc"

void vertex() {
	lit_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	own_pos = VERTEX;
	own_normal = NORMAL;
	own_eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	axis_x = normalize(MODEL_MATRIX[0].xyz);
	axis_y = normalize(MODEL_MATRIX[1].xyz);
	axis_z = normalize(MODEL_MATRIX[2].xyz);
	luck = fract(dot(MODEL_MATRIX[3].xyz, vec3(17.3, 31.7, 23.1)));
}

vec3 around(vec3 way) {
	float open = dot(way, normalize(mouth)) ;
	vec3 sky = mix(vec3(0.95, 0.96, 0.88), vec3(1.25, 1.36, 1.45), smoothstep(-0.2, 0.6, way.y));
	vec3 wall = vec3(0.40, 0.37, 0.33) * (0.75 + 0.6 * sin(way.x * 9.0 + way.y * 7.0 + luck * 6.0));
	return mix(wall, sky, mix(smoothstep(-0.25, 0.4, way.y), smoothstep(0.05, 0.60, open), inside));
}

void fragment() {
	vec3 n = normalize(own_normal);
	vec3 eye = normalize(own_pos - own_eye);
	vec3 ray = refract(eye, n, 1.0 / GLASS);
	// The side where the ray leaves: six walls, the foot and the point.
	float far = 1e6;
	vec3 side = vec3(0.0, 1.0, 0.0);
	for (int i = 0; i < 6; i++) {
		float turn = (float(i) + 0.5) * PI / 3.0;
		vec3 wall = vec3(cos(turn), 0.0, sin(turn));
		float towards = dot(ray, wall);
		if (towards > 0.001) {
			float d = max((0.866 - dot(own_pos, wall)) / towards, 0.0);
			if (d < far) {
				far = d;
				side = wall;
			}
		}
	}
	vec3 leaves = refract(ray, -side, GLASS);
	if (dot(leaves, leaves) < 0.01) {
		// Thrown back inside, as in every cut stone.
		leaves = reflect(ray, side);
	}
	vec3 world = normalize(axis_x * leaves.x + axis_y * leaves.y + axis_z * leaves.z);
	vec3 seen = around(world);
	// A breath of colour at the edges.
	seen.r = mix(seen.r, around(normalize(world + axis_y * 0.06)).r, 0.4);
	seen.b = mix(seen.b, around(normalize(world - axis_y * 0.06)).b, 0.4);
	// Milky foot and veils.
	float veil = smoothstep(0.42 + 0.2 * luck, 0.02, COLOR.r) * 0.85;
	veil = max(veil, 0.35 * smoothstep(0.93, 1.0, sin(own_pos.y * 2.3 + own_pos.x * 1.7 + luck * 9.0)));
	ALBEDO = mix(seen, vec3(0.74, 0.74, 0.71), veil) * COLOR.g;
	BACKLIGHT = vec3(0.35, 0.38, 0.40) * COLOR.g;
	ROUGHNESS = mix(0.06, 0.30, veil);
	SPECULAR = 0.5;
}
