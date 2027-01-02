shader_type spatial;
// One falling drop where it hits: a little crown of water, a short jet and a few
// droplets that fly apart and fall back. Only on bare ground, stone and water: grass swallows them.
render_mode unshaded, world_vertex_coords, cull_disabled, depth_draw_never, shadows_disabled;
#include "include/dry_places.gdshaderinc"

uniform float amount = 0.0;
uniform sampler2D height_tex : repeat_disable, filter_linear;
uniform sampler2D water_tex : repeat_disable, filter_linear;
uniform sampler2D trodden_tex : repeat_disable, filter_linear;  // 1 on lanes, 0 from 6 m away
uniform vec3 rain_color = vec3(0.6);
uniform float reach = 11.0;
uniform float land_size = 1024.0;
uniform float land_pixels = 513.0;

const float HIGH = 0.15;        // metres, how high and wide the droplets fly at most
const float DROPLET = 0.0042;    // metres, half the size of a droplet
const float BARE_WITHIN = 0.9;   // metres from the middle of a lane that is trodden bare

varying flat vec3 fate;          // age 0-1, a random number, size of the quad in metres
varying flat float thin;         // half a pixel here, metres

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	float clock = TIME * 3.1 + INSTANCE_CUSTOM.z * 10.0;
	float turn = floor(clock);
	vec2 place = vec2(hash(vec2(INSTANCE_CUSTOM.x, turn)), hash(vec2(turn, INSTANCE_CUSTOM.y))) * 2.0 - 1.0;
	// More of them close to the eye, where one can see them.
	vec2 xz = CAMERA_POSITION_WORLD.xz + place * abs(place) * reach;
	vec2 uv = ((xz / land_size + 0.5) * (land_pixels - 1.0) + 0.5) / land_pixels;
	float ground = textureLod(height_tex, uv, 0.0).r;
	float water = textureLod(water_tex, uv, 0.0).r;
	float to_lane = (1.0 - textureLod(trodden_tex, xz / land_size + 0.5, 0.0).r) * 6.0;
	bool wet = water > ground + 0.03;
	vec3 at = vec3(xz.x, max(ground, water > ground ? water : ground) + 0.002, xz.y);
	float away = distance(at, CAMERA_POSITION_WORLD);
	float size = HIGH * mix(0.45, 1.0, hash(vec2(turn, INSTANCE_CUSTOM.w))) * step(INSTANCE_CUSTOM.w, amount);
	size *= (wet || to_lane < BARE_WITHIN) && away > 0.7 && !below_roof(at) ? 1.0 : 0.0;
	fate = vec3(fract(clock), hash(vec2(INSTANCE_CUSTOM.y, turn + 3.0)), size);
	thin = away / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	VERTEX = at + INV_VIEW_MATRIX[0].xyz * (UV.x - 0.5) * 2.0 * size + vec3(0.0, (1.0 - UV.y) * size * 1.2, 0.0);
}

void fragment() {
	float age = fate.x;
	vec2 p = vec2((UV.x - 0.5) * 2.0, (1.0 - UV.y) * 1.2) * fate.z;
	// Never thinner than a pixel, but fainter instead.
	float wide = max(DROPLET, thin);
	float seen = min(DROPLET / thin, 1.0);
	float shape = 0.0;
	for (int i = 0; i < 5; i++) {
		float luck = fract(fate.y * 7.13 + float(i) * 0.618);
		float aside = (float(i) - 2.0) * 0.42 + (luck - 0.5) * 0.3;
		float up = mix(0.55, 1.0, fract(luck * 5.7));
		// Each has its own time in the air and is gone before it lands: never a row of dots.
		float t = age / mix(0.55, 1.0, fract(luck * 3.1));
		vec2 drop = vec2(aside * t, up * 4.0 * t * (1.0 - t)) * fate.z * 0.92;
		shape = max(shape, smoothstep(wide * 1.5, wide * 0.4, length(p - drop)) * smoothstep(0.02, 0.14, t) * smoothstep(0.92, 0.66, t));
	}
	// The jet in the middle, only for a blink.
	float jet = smoothstep(wide * 1.2, 0.0, abs(p.x)) * smoothstep(fate.z * 0.5, 0.0, p.y) * smoothstep(0.34, 0.0, age);
	// The crown opens like a cup, thin at its rim, and sinks back.
	float open = age / 0.45;
	float jagged = 0.55 + 0.45 * sin(p.x / fate.z * 21.0 + fate.y * 40.0) * sin(p.x / fate.z * 34.0 + fate.y * 17.0);
	float tall = fate.z * 0.40 * sin(min(open, 1.0) * PI) * (0.6 + 0.4 * jagged) + 0.0001;
	float up_it = p.y / tall;
	float side = fate.z * (0.05 + 0.26 * open) * (0.35 + 0.65 * up_it * up_it);
	float crown = smoothstep(wide * 2.0, wide * 0.3, abs(abs(p.x) - side)) * 0.7 + 0.16 * smoothstep(side, side * 0.6, abs(p.x));
	crown *= step(open, 1.0) * smoothstep(1.0, 0.25, up_it);
	shape = max(shape, crown * 0.75);
	ALBEDO = rain_color * 1.35;
	ALPHA = max(shape * (1.0 - age * 0.6), jet * 0.8) * mix(0.35, 0.75, seen) * seen;
}
