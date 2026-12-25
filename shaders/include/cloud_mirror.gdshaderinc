// Clouds for mirror images that look outside the picture, one texture read.
// Needs sun_light.gdshaderinc and sky_gradient.gdshaderinc. The blue channel of
// the shadow map holds the clouds over a wider square, see cloud_shadow.gdshader.
const float MIRROR_CLOUD_HEIGHT = 1700.0;
const float MIRROR_SKY_WIDER = 4.0;

// sky = colour of the open sky along this ray, from = a spot on the water.
// rough = slope of the waves nobody sees, which blur the clouds; jitter = 0-1.
vec3 with_clouds(vec3 sky, vec3 from, vec3 ray, float rough, float jitter) {
	float cloud = 0.0;
	int looks = rough > 0.0 ? 6 : 1;
	for (int i = 0; i < looks; i++) {
		vec2 lean = vec2(0.0);
		if (looks > 1) {
			// Round spots, the outer ones further away.
			float turn = (float(i) + jitter) * 2.39996;
			lean = vec2(cos(turn), sin(turn)) * sqrt((float(i) + 0.5 * jitter + 0.25) / 6.0) * rough * 2.6;
		}
		vec2 side = vec2(-ray.z, ray.x) * lean.x;
		vec2 at = from.xz + (ray.xz + side) / (max(ray.y + lean.y * 0.8, 0.0) + 0.055) * MIRROR_CLOUD_HEIGHT;
		cloud += textureLod(mountain_shadow, at / (mountain_shadow_reach * MIRROR_SKY_WIDER) * 0.5 + 0.5, 0.0).b;
	}
	cloud /= float(looks);
	vec3 white = mix(sky_horizon * 1.45, vec3(1.02, 0.74, 0.72) * sky_pastel_light, sky_pastel * 0.8);
	vec3 below = white;
	set_on_fire(white, below, 4.0, ray, sun_dir);
	return mix(sky, white, cloud * smoothstep(0.03, 0.16, ray.y) * 0.8);
}
