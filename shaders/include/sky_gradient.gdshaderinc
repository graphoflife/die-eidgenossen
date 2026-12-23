// Cloudless sky colour, shared by the sky and the distance fog so that
// far mountains fade into exactly the sky behind them.
#include "burning_sky.gdshaderinc"
global uniform vec3 sky_zenith;
global uniform vec3 sky_horizon;
global uniform float sky_pastel;        // 0 = plain sky, 1 = full dawn / dusk colours
global uniform float sky_pastel_light;  // brightness of those colours

// Towards the sun: apricot, rose, lilac, pale blue.
const vec3 SUN_LOW = vec3(1.18, 0.70, 0.50);
const vec3 SUN_MID = vec3(1.08, 0.50, 0.54);
const vec3 SUN_HIGH = vec3(0.62, 0.45, 0.82);
// Away from the sun: blue-grey earth shadow with a pink belt above it.
const vec3 FAR_LOW = vec3(0.30, 0.44, 0.72);
const vec3 FAR_MID = vec3(0.98, 0.54, 0.70);
const vec3 FAR_HIGH = vec3(0.48, 0.50, 0.88);
const vec3 TOP = vec3(0.18, 0.36, 0.78);

vec3 sky_gradient(vec3 dir, vec3 sun_dir) {
	float up = max(dir.y, 0.0);
	vec3 plain = mix(sky_horizon, sky_zenith, 1.0 - exp(-up * 4.2));
	if (sky_pastel <= 0.001) {
		return plain;
	}
	float facing = dot(normalize(dir.xz + 0.0001), normalize(sun_dir.xz + 0.0001)) * 0.5 + 0.5;
	facing = smoothstep(0.1, 0.95, facing);
	vec3 low = mix(FAR_LOW, SUN_LOW, facing);
	vec3 mid = mix(FAR_MID, SUN_MID, facing);
	vec3 high = mix(FAR_HIGH, SUN_HIGH, facing);
	vec3 bands = mix(low, mid, smoothstep(0.0, 0.17, up));
	bands = mix(bands, high, smoothstep(0.12, 0.40, up));
	bands = mix(bands, TOP, smoothstep(0.32, 0.85, up));
	if (sky_fire.x > 0.001) {
		// A burning evening: red gold on the horizon, clear turquoise above it.
		float burns = sky_fire.x * smoothstep(5.0, 0.5, sky_fire.y) * facing;
		vec3 rim = mix(vec3(1.25, 0.24, 0.10), vec3(1.55, 0.58, 0.16), smoothstep(-5.0, 0.5, sky_fire.y));
		bands = mix(bands, rim, burns * exp(-up * 8.5) * 0.95);
		bands = mix(bands, vec3(0.40, 0.56, 0.72), burns * smoothstep(0.10, 0.24, up) * smoothstep(0.62, 0.30, up) * 0.50);
	}
	return mix(plain, bands * sky_pastel_light, sky_pastel);
}
