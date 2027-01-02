// What the water mirrors: the picture itself, then mountains and sky by water_look.gdshaderinc.
// Needs that and the uniforms of water.gdshader.
uniform int reflection_steps = 30;
const float GLASSY = 0.006;     // smear below which water counts as a still mirror
const float HORIZON = 60000.0;

float view_depth(vec2 uv, mat4 inv_projection) {
	// Only the two rows that matter for depth.
	float d = max(textureLod(depth_tex, uv, 0.0).r, 0.0000001);
	return -(inv_projection[2].z * d + inv_projection[3].z) / (inv_projection[2].w * d + inv_projection[3].w);
}

// ray = mirrored direction in the world, blur = height of the smear that
// waves too small to see draw out, as a share of the picture. rough = the same
// for clouds outside the picture, as a slope; 0 = sharp. spread, covered, melts and sunlit: see land_and_sky().
vec3 mirror_image(vec3 from, vec3 view_from, vec3 ray, vec2 screen_uv, vec2 pixel, float blur, float strength, float rough, float spread, float covered, float melts, out vec3 sunlit, mat4 view, mat4 projection, mat4 inv_projection) {
	vec3 view_ray = (view * vec4(ray, 0.0)).xyz;
	float jitter = fract(52.9829189 * fract(dot(pixel, vec2(0.06711056, 0.00583715))));
	float stride = 0.35;
	float along = stride * (0.4 + jitter);
	bool found = false;
	vec2 last_uv = screen_uv;
	// Looking steeply down there is hardly any reflection, so no search is needed.
	int steps = strength > 0.035 && melts < 0.99 ? reflection_steps : 0;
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

	// What the picture does not show: mountains and sky out of the maps.
	bool in_picture = (found || open_sky) && border > 0.99 && melts < 0.01;
	vec3 mirrored = vec3(0.0);
	sunlit = vec3(0.0);
	if (!in_picture) {
		mirrored = land_and_sky(from, ray, spread, covered, length(view_from), strength, rough, jitter, melts, sunlit);
	}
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
		border = (in_picture ? 1.0 : border) * (1.0 - melts);
		mirrored = mix(mirrored, found ? through_air(seen, from, ray, along) : seen, border);
		sunlit *= 1.0 - border;
	}
	return mirrored;
}
