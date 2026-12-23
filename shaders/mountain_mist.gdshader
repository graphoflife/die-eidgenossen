shader_type spatial;
// Soft cloud banks on far slopes. Each is one upright card that turns towards
// the camera and melts into the ground behind it.
// Instance custom: x = kind, y, z = random, w = share of the drift.
render_mode cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;
#include "include/sky_gradient.gdshaderinc"
#include "include/sun_light.gdshaderinc"
#include "include/fog_height.gdshaderinc"

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 amounts;             // valley, flank, summit, smoke of the hamlets
uniform float drift_range = 340.0; // metres a bank travels before it forms anew
uniform float fog_top = 40.0;      // of the valley fog
uniform float melt_depth = 70.0;
global uniform vec2 wind_travel;
global uniform vec2 air_density;
global uniform vec3 sun_dir;

varying vec3 world_pos;
varying flat vec4 seed;
varying flat float strength;
varying flat vec2 size;

void vertex() {
	seed = INSTANCE_CUSTOM;
	int kind = int(seed.x + 0.5);
	vec3 at = MODEL_MATRIX[3].xyz;
	size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	// The bank drifts with the wind, thins out at the end and forms again.
	vec2 wind = normalize(vec2(0.94, -0.34));
	float way = fract(seed.y + dot(wind_travel, wind) * 0.35 / drift_range);
	at.xz += wind * (way - 0.5) * drift_range * seed.w;
	strength = amounts[kind] * mix(1.0, smoothstep(0.0, 0.25, way) * smoothstep(1.0, 0.75, way), min(seed.w * 4.0, 1.0));
	// Never a wall right in front of the camera.
	float away = distance(at, CAMERA_POSITION_WORLD);
	strength *= smoothstep(size.x * 0.9, size.x * 1.7, away);
	vec3 towards = normalize(vec3(CAMERA_POSITION_WORLD.xz - at.xz, 0.0).xzy + vec3(0.0001, 0.0, 0.0));
	vec3 side = cross(vec3(0.0, 1.0, 0.0), towards);
	world_pos = at + side * VERTEX.x * size.x + vec3(0.0, VERTEX.y * size.y, 0.0);
	// Thrown out of the picture when invisible, so it costs nothing.
	VERTEX = strength > 0.004 ? (inverse(MODEL_MATRIX) * vec4(world_pos, 1.0)).xyz : vec3(0.0);
	NORMAL = normalize(towards);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	bool smoke = seed.x > 2.5;
	vec2 grid = smoke ? vec2(UV.x * 0.05, UV.y * 0.22 + wind_travel.x * 0.002) : UV * size * vec2(0.0008, 0.0026);
	vec2 flow = smoke ? vec2(0.0) : vec2(dot(wind_travel, vec2(0.0002)), 0.0);
	float big = textureLod(noise_tex, grid + seed.yz * 7.0 - flow, 0.0).r;
	float small = textureLod(noise_tex, grid * 3.7 + seed.zy * 5.0 - flow * 2.0, 0.0).r;
	float heap = big * 0.68 + small * 0.32;
	if (smoke) {
		// A thin thread that bends and widens as it rises.
		float up = 1.0 - UV.y;
		p.x = (p.x + (big - 0.5) * 1.3 * up - up * 0.5) / mix(0.05, 0.42, up);
		p.y = up * 1.7 - 0.8;
	} else {
		// Heaped above, frayed below.
		p.y = p.y < 0.0 ? p.y * 1.2 : p.y * (1.15 + big);
	}
	float body = 1.0 - dot(p, p);
	float density = smoothstep(0.0, 0.75, body + (heap - 0.5) * 2.4 * (smoke ? 0.5 : 1.0));
	density *= smoothstep(1.0, 0.72, abs(UV.x - 0.5) * 2.0) * smoothstep(1.0, 0.72, abs(UV.y - 0.5) * 2.0);

	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, max(depth, 0.0000001), 1.0);
	float gap = -behind.z / behind.w + VERTEX.z;
	density *= smoothstep(0.0, smoke ? 6.0 : melt_depth, gap);

	float dist = length(VERTEX);
	float valley_fog = air_density.y * fog_mean(CAMERA_POSITION_WORLD.y, world_pos.y, fog_top);
	float haze = 1.0 - exp(-air_density.x * dist * 0.75);
	vec3 dir = normalize(world_pos - CAMERA_POSITION_WORLD);
	ALBEDO = vec3(0.90, 0.92, 0.96) * (0.72 + 0.5 * small) * (1.0 - haze);
	EMISSION = sky_gradient(normalize(vec3(dir.x, clamp(dir.y, 0.0, 0.1), dir.z)), sun_dir) * haze;
	density *= smoke ? smoothstep(0.0, 0.7, UV.y) : 1.0;
	ALPHA = density * strength * exp(-valley_fog * dist);
}

void light() {
	// Cloud lets light through: almost as bright behind as in front.
	float reached = LIGHT_IS_DIRECTIONAL ? light_reaches(world_pos + vec3(0.0, 25.0, 0.0)) : 1.0;
	float wrapped = 0.55 + 0.35 * dot(NORMAL, LIGHT) + 0.12 * pow(max(dot(-VIEW, LIGHT), 0.0), 6.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * max(wrapped, 0.15) * 0.72 * reached / PI;
}
