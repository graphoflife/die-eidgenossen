// Clouds for mirror images that look outside the picture, one texture read.
// Needs sun_light.gdshaderinc and sky_gradient.gdshaderinc. The blue channel of
// the shadow map holds the clouds over a wider square, see cloud_shadow.gdshader.
global uniform float cloud_height;   // of the bases of the clouds around the eye, m
global uniform vec4 sky_cover;       // closed cover of grey days: colour of its heavy places, and how closed
const float COVER_THIN = 1.9;        // its thin places are so much lighter, as in sky_controller.gd
const float MIRROR_ABOVE_BASE = 230.0;
const int CLOUD_LOOKS = 3;  // for blurred clouds
const float MIRROR_SKY_WIDER = 4.0;
const float MIRROR_SKY_WIDE = 60000.0;  // half the side of the square in the wide map, as SKY_REACH in mountain_shadow.gd

// 0 = open sky, 1 = cloud, at a place in the height of the clouds. The near map ends some kilometres away, and
// while one flies there is only the wide one.
float cloud_seen_at(vec2 at) {
	float near = mountain_shadow_reach * MIRROR_SKY_WIDER;
	if (mountain_shadow_wide_reach > 0.0 && max(abs(at.x), abs(at.y)) > near * 0.99) {
		float ends = smoothstep(1.0, 0.8, max(abs(at.x), abs(at.y)) / MIRROR_SKY_WIDE);
		return ends > 0.0 ? textureLod(mountain_shadow_wide, at / MIRROR_SKY_WIDE * 0.5 + 0.5, 0.0).b * ends : 0.0;
	}
	return textureLod(mountain_shadow, at / near * 0.5 + 0.5, 0.0).b;
}

// Under a closed cover no white cloud and no bright gap: heavy overhead, lighter towards the horizon.
vec3 under_cover(vec3 seen, vec3 ray, float cloud) {
	float heavy = smoothstep(0.02, 0.30, ray.y) * (0.35 + 0.35 * cloud);
	return mix(seen, sky_cover.rgb * mix(COVER_THIN, 1.0, heavy), sky_cover.a);
}

// sky = colour of the open sky along this ray, from = a spot on the water.
// rough = slope of the waves nobody sees, which blur the clouds; jitter = 0-1.
vec3 with_clouds(vec3 sky, vec3 from, vec3 ray, float rough, float jitter) {
	float cloud = 0.0;
	int looks = rough > 0.01 ? CLOUD_LOOKS : 1;
	for (int i = 0; i < looks; i++) {
		vec2 lean = vec2(0.0);
		if (looks > 1) {
			// Round spots, the outer ones further away.
			float turn = (float(i) + jitter) * 2.39996;
			lean = vec2(cos(turn), sin(turn)) * sqrt((float(i) + 0.5 * jitter + 0.25) / float(CLOUD_LOOKS)) * rough * 2.6;
		}
		vec2 side = vec2(-ray.z, ray.x) * lean.x;
		vec2 at = from.xz + (ray.xz + side) / (max(ray.y + lean.y * 0.8, 0.0) + 0.055) * max(cloud_height + MIRROR_ABOVE_BASE - from.y, 100.0);
		cloud += cloud_seen_at(at);
	}
	cloud /= float(looks);
	vec3 white = mix(sky_horizon * 1.45, vec3(1.02, 0.74, 0.72) * sky_pastel_light, sky_pastel * 0.8);
	vec3 below = white;
	set_on_fire(white, below, 4.0, ray, sun_dir);
	vec3 seen = mix(sky, white, cloud * smoothstep(0.03, 0.16, ray.y) * 0.8);
	return under_cover(seen, ray, cloud);
}
