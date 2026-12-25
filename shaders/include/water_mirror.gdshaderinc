// What the water mirrors: the picture itself, then the height map, then the
// sky. Needs sky_gradient, sun_light and the uniforms of water.gdshader.
uniform int reflection_steps = 30;
const float GLASSY = 0.006;     // smear below which water counts as a still mirror
const float HORIZON = 60000.0;

// Of the air of the place, as in distance_fog.gdshader; see TerrainShape.air().
uniform float air_share = 1.0;
uniform float air_thins_over = 1000000.0;  // metres of height

// Reflected land gets the same haze as the land itself.
vec3 through_air(vec3 color, vec3 from, vec3 dir, float dist) {
	float low = exp(-max(from.y, 0.0) / air_thins_over);
	float high = exp(-max(from.y + dir.y * dist, 0.0) / air_thins_over);
	float haze = air_density.x * air_share * (low + high) * 0.5 * dist * 0.85;
	float fog = air_density.y * dist * 0.7;
	vec3 air = (sky_gradient(normalize(vec3(dir.x, 0.05, dir.z)), sun_dir) * haze + sky_ambient * 2.0 * fog) / max(haze + fog, 0.00001);
	return mix(color, air, 1.0 - exp(-haze - fog));
}

float view_depth(vec2 uv, mat4 inv_projection) {
	// Only the two rows that matter for depth.
	float d = max(textureLod(depth_tex, uv, 0.0).r, 0.0000001);
	return -(inv_projection[2].z * d + inv_projection[3].z) / (inv_projection[2].w * d + inv_projection[3].w);
}

// ray = mirrored direction in the world, blur = height of the smear that
// waves too small to see draw out, as a share of the picture. rough = the same
// for clouds outside the picture, as a slope; 0 = sharp.
vec3 mirror_image(vec3 from, vec3 view_from, vec3 ray, vec2 screen_uv, vec2 pixel, float blur, float strength, float rough, mat4 view, mat4 projection, mat4 inv_projection) {
	vec3 view_ray = (view * vec4(ray, 0.0)).xyz;
	float jitter = fract(52.9829189 * fract(dot(pixel, vec2(0.06711056, 0.00583715))));
	float stride = 0.35;
	float along = stride * (0.4 + jitter);
	bool found = false;
	vec2 last_uv = screen_uv;
	// Looking steeply down there is hardly any reflection, so no search is needed.
	int steps = strength > 0.035 ? reflection_steps : 0;
	float growth = 1.33 * pow(30.0 / float(max(reflection_steps, 1)), 0.75);
	// In water like glass one sees every step: twice as many, half as long.
	if (steps > 0 && blur < GLASSY) {
		steps *= 2;
		growth = sqrt(growth);
		stride = 0.25;
	}
	for (int i = 0; i < steps; i++) {
		vec3 p = view_from + view_ray * along;
		vec4 clip = projection * vec4(p, 1.0);
		vec2 uv = clip.xy / clip.w * 0.5 + 0.5;
		if (p.z > -0.1 || uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
			break;
		}
		last_uv = uv;
		float behind = -p.z - view_depth(uv, inv_projection);
		if (behind > 0.0 && behind < stride * 1.6 + 0.3) {
			float low = along - stride;
			float high = along;
			for (int k = 0; k < 5; k++) {
				float mid = (low + high) * 0.5;
				vec3 q = view_from + view_ray * mid;
				vec4 c = projection * vec4(q, 1.0);
				vec2 quv = c.xy / c.w * 0.5 + 0.5;
				if (-q.z > view_depth(quv, inv_projection)) {
					high = mid;
					uv = quv;
				} else {
					low = mid;
				}
			}
			last_uv = uv;
			found = true;
			break;
		}
		stride *= growth;
		along += stride;
	}
	bool open_sky = false;
	if (!found && steps > 0) {
		// Mountains far beyond the last step stand in the picture where the ray points to.
		vec3 p = view_from + view_ray * HORIZON;
		vec4 clip = projection * vec4(p, 1.0);
		vec2 uv = clip.xy / clip.w * 0.5 + 0.5;
		if (p.z < 0.0 && uv.x > 0.0 && uv.x < 1.0 && uv.y > 0.0 && uv.y < 1.0) {
			float there = textureLod(depth_tex, uv, 0.0).r;
			float away = there <= 0.0000001 ? HORIZON : view_depth(uv, inv_projection);
			if (away > max(along * 0.4, 400.0)) {
				last_uv = uv;
				found = there > 0.0000001;
				open_sky = !found;
				along = away;
			}
		}
	}
	float border = smoothstep(0.0, 0.08, last_uv.x) * smoothstep(1.0, 0.92, last_uv.x) * smoothstep(0.0, 0.10, last_uv.y) * smoothstep(1.0, 0.90, last_uv.y);
	// A ray that left the picture shows nothing of it: what stood at its last step
	// would lie on the lake in terraces, seen from high above.

	vec3 mirrored = with_clouds(sky_gradient(ray, sun_dir), from, ray, rough, jitter);
	// Outside the picture: does the ray meet a mountain in the height map?
	float hill = 0.0;
	float hill_dist = 0.0;
	float d = 30.0;
	int hill_steps = (found || open_sky) && border > 0.99 ? 0 : 14;
	for (int i = 0; i < hill_steps; i++) {
		vec3 p = from + ray * d;
		float ground = textureLod(mountain_heights, p.xz / mountain_shadow_reach * 0.5 + 0.5, 0.0).r;
		float hit = smoothstep(-6.0, 6.0, ground - p.y);
		hill_dist += max(hit - hill, 0.0) * d;
		hill = max(hill, hit);
		d *= 1.36;
	}
	mirrored = mix(mirrored, through_air(by_season(vec3(0.060, 0.085, 0.045), vec3(0.052, 0.080, 0.036), vec3(0.092, 0.078, 0.036), vec3(0.46, 0.50, 0.56)) * (sky_ambient + sky_horizon * 0.8), from, ray, hill_dist / max(hill, 0.01)), hill);
	if (found || open_sky) {
		vec3 seen = textureLod(screen_tex, last_uv, 0.0).rgb;
		if (blur > 0.0015) {
			// Upwards only: below the find lies the bed, not the shore.
			// A far, even lake needs more looks, or the copies of a slope show.
			int looks = rough > 0.0 ? 12 : 4;
			for (int i = 1; i < looks; i++) {
				vec2 uv = last_uv - vec2(0.0, blur * (float(i) - 0.6 + jitter * 0.6) / float(looks - 1));
				seen += textureLod(screen_tex, max(uv, vec2(0.002)), 0.0).rgb;
			}
			seen /= float(looks);
		}
		mirrored = mix(mirrored, found ? through_air(seen, from, ray, along) : seen, border);
	}
	return mirrored;
}
