shader_type spatial;
// The cap of cloud that sits on a single mountain: a smooth lens draped over
// the summit, with a frayed tail downwind. A box in which the ray walks.
render_mode unshaded, cull_front, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "include/sky_gradient.gdshaderinc"

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 cloud_light;
uniform vec3 cloud_shadow;
uniform float amount = 0.0;
uniform float haze_share = 1.0;
uniform vec2 drift;            // way of the wind, in widths of the cap
global uniform vec3 sun_dir;
global uniform vec2 air_density;

const int STEPS = 22;

varying vec3 local_pos;
varying vec3 local_eye;

void vertex() {
	local_pos = VERTEX;
	local_eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

// How deep inside the cap, in box units (-0.5 to 0.5), x = downwind.
float body(vec3 p, bool fine) {
	vec2 flat_way = vec2(p.x - 0.02, p.z);
	// Leeward the cap is drawn out into a tail that sinks and frays.
	float tail = smoothstep(0.0, 0.55, flat_way.x);
	flat_way.x *= mix(1.0, 0.62, tail);
	float r = length(flat_way) / (0.33 * mix(0.45, 1.0, amount));
	// Draped over the summit: the rim hangs lower than the middle.
	float y = (p.y - 0.02 + 0.13 * r * r) / mix(0.24, 0.15, tail);
	float d = 1.0 - r * r - y * y;
	vec2 at = p.xz * vec2(0.45, 0.9) - vec2(drift.x, 0.0) + p.y * vec2(0.5, 0.8);
	d -= (textureLod(noise_tex, at, 0.0).r - 0.35) * mix(0.55, 1.5, tail);
	if (fine) {
		d -= (textureLod(noise_tex, at * 3.3 + 0.4, 0.0).r - 0.4) * mix(0.35, 1.0, tail);
	}
	return d;
}

void fragment() {
	vec3 dir = normalize(local_pos - local_eye);
	vec3 inv = 1.0 / (dir + vec3(0.000001));
	vec3 a = (vec3(-0.5) - local_eye) * inv;
	vec3 b = (vec3(0.5) - local_eye) * inv;
	vec3 lo = min(a, b);
	vec3 hi = max(a, b);
	float start = max(max(lo.x, max(lo.y, lo.z)), 0.0);
	float end = min(hi.x, min(hi.y, hi.z));
	// The land stops the ray.
	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, max(depth, 0.0000001), 1.0);
	vec3 land = (INV_VIEW_MATRIX * vec4(behind.xyz / behind.w, 1.0)).xyz;
	land = (inverse(MODEL_MATRIX) * vec4(land, 1.0)).xyz;
	if (depth > 0.0000001) {
		end = min(end, distance(land, local_eye));
	}
	if (end <= start) {
		discard;
	}
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	vec3 to_sun = normalize(inverse(mat3(MODEL_MATRIX)) * sun_dir) * 0.09;
	vec3 lit_color = mix(cloud_light, vec3(1.85, 1.04, 0.86) * sky_pastel_light, sky_pastel * 0.9);
	vec3 shade_color = mix(cloud_shadow, vec3(0.52, 0.41, 0.70) * sky_pastel_light, sky_pastel * 0.9);
	set_on_fire(lit_color, shade_color, 2.4, normalize((MODEL_MATRIX * vec4(dir, 0.0)).xyz), sun_dir);
	float jitter = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	float hop = (end - start) / float(STEPS);
	vec3 sum = vec3(0.0);
	float through = 1.0;
	for (int i = 0; i < STEPS && through > 0.03; i++) {
		vec3 p = local_eye + dir * (start + hop * (float(i) + jitter));
		float d = body(p, true);
		if (d <= 0.0) {
			continue;
		}
		float lit = exp(-max(body(p + to_sun, false), 0.0) * 1.5) * mix(0.75, 1.1, smoothstep(-0.12, 0.14, p.y));
		float alpha = 1.0 - exp(-min(d * 2.2, 1.0) * hop * 46.0);
		sum += mix(shade_color, lit_color, clamp(lit, 0.0, 1.0)) * alpha * through;
		through *= 1.0 - alpha;
	}
	float cover = 1.0 - through;
	if (cover < 0.004) {
		discard;
	}
	vec3 way = local_eye + dir * start;
	float dist = distance((MODEL_MATRIX * vec4(way, 1.0)).xyz, CAMERA_POSITION_WORLD);
	vec3 world_dir = normalize((MODEL_MATRIX * vec4(way, 1.0)).xyz - CAMERA_POSITION_WORLD);
	float haze = 1.0 - exp(-air_density.x * haze_share * dist * 0.8);
	vec3 color = mix(sum / cover, sky_gradient(normalize(vec3(world_dir.x, clamp(world_dir.y, 0.0, 0.1), world_dir.z)), sun_dir), haze);
	ALBEDO = color;
	ALPHA = cover * smoothstep(0.0, 0.25, amount) * smoothstep(size.x * 0.25, size.x * 0.55, distance(CAMERA_POSITION_WORLD, MODEL_MATRIX[3].xyz));
}
