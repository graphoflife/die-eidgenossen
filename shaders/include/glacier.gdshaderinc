// The ice of a valley glacier as seen from a kilometre and more. Its flow lines
// and shores come from tools/make_ice.py. Needs noise_tex.
uniform float ice_share = 0.0;  // 1 = ice_map counts; fades out when one leaves its place
uniform sampler2D ice_map : repeat_disable, filter_linear;

struct Ice {
	float cover;   // 1 = ice
	float bare;    // the band above it that was ice not long ago
	float across;  // 0 = right-hand shore, 1 = left-hand shore
	float along;   // metres down to the tongue
};

Ice ice_at(vec2 uv) {
	Ice ice = Ice(0.0, 0.0, 0.0, 0.0);
	vec4 found = textureLod(ice_map, uv, 0.0);
	ice.cover = smoothstep(0.62, 0.76, found.r);
	ice.bare = smoothstep(0.04, 0.40, found.r) * (1.0 - ice.cover);
	if (ice.cover <= 0.0) {
		return ice;
	}
	ice.across = found.g;
	// The way along is spread over two channels, so it is mixed by hand.
	vec2 at = uv * vec2(textureSize(ice_map, 0)) - 0.5;
	ivec2 first = ivec2(floor(at));
	vec2 t = smoothstep(0.0, 1.0, fract(at));
	float far[4];
	for (int i = 0; i < 4; i++) {
		vec2 parts = texelFetch(ice_map, first + ivec2(i % 2, i / 2), 0).ba;
		far[i] = parts.x * 255.0 + (1.0 - parts.y) * 255.0 * 256.0;
	}
	ice.along = mix(mix(far[0], far[1], t.x), mix(far[2], far[3], t.x), t.y);
	return ice;
}

// seen = metres of land per pixel. steep = slope of the ice. cleft: 1 = down in a crevasse.
vec3 ice_color(Ice ice, vec2 land, float seen, float steep, float high, out float cleft, out float dirt) {
	float shore = min(ice.across, 1.0 - ice.across);
	float soft = textureLod(noise_tex, land * 0.0016, 1.0).r;
	float grain = textureLod(noise_tex, land * 0.021, log2(max(seen * 5.4, 1.0))).r;
	// Threads that flow with the ice.
	float bend = (soft - 0.5) * 0.030;
	float threads = textureLod(noise_tex, vec2((ice.across + bend * 0.4) * 5.0, ice.along * 0.00023), 1.0).r;
	float fine_threads = textureLod(noise_tex, vec2((ice.across + bend * 0.4) * 17.0 + 0.3, ice.along * 0.0007), 1.0).r;
	// Two middle moraines, and rubble along the shores and towards the tongue.
	float broader = mix(0.026, 0.011, smoothstep(1000.0, 12000.0, ice.along));
	float edges = (fine_threads - 0.5) * 0.6 + (grain - 0.5) * 0.5;
	float west = smoothstep(1.0, 0.45, abs(ice.across - 0.36 + bend) / broader + edges);
	float east = smoothstep(1.0, 0.45, abs(ice.across - 0.64 + bend) / (broader * 0.8) + edges);
	float rim = smoothstep(0.060, 0.012, shore + (grain - 0.5) * 0.05 + (soft - 0.5) * 0.05);
	float low = smoothstep(2600.0, 300.0, ice.along + (threads - 0.5) * 2200.0) * 0.6;
	dirt = clamp(max(max(west, east * 0.85), max(rim * 0.9, low)), 0.0, 1.0);
	// Crevasses gape across the flow, in fields: where the ice bends down and near the shores.
	float strain = smoothstep(0.42, 0.66, textureLod(noise_tex, land * 0.0011 + 0.7, 1.0).r * 0.7 + smoothstep(0.05, 0.22, steep) * 0.42 + smoothstep(0.22, 0.05, shore) * 0.16);
	float slant = (0.5 - shore) * (0.5 - shore) * 1400.0;   // they bend up the valley towards the shore
	float at = ice.along + slant + (soft - 0.5) * 60.0;
	float wide = textureLod(noise_tex, vec2(at * 0.0085, ice.across * 1.3 + 0.1), log2(max(seen * 2.2, 1.0))).r;
	float thin = textureLod(noise_tex, vec2(at * 0.0310 + 0.2, ice.across * 3.1), log2(max(seen * 8.0, 1.0))).r;
	cleft = strain * clamp(smoothstep(0.50, 0.34, wide) * 0.75 + smoothstep(0.48, 0.34, thin) * 0.75, 0.0, 1.0);
	vec3 clean = mix(vec3(0.215, 0.310, 0.385), vec3(0.480, 0.560, 0.610), clamp(0.5 + (threads - 0.5) * 1.3 + (grain - 0.5) * 0.7 + (fine_threads - 0.5) * 0.5, 0.0, 1.0));
	clean = mix(clean, vec3(0.66, 0.69, 0.72), smoothstep(2850.0, 3150.0, high + (soft - 0.5) * 300.0));  // last winter's snow
	vec3 rubble = mix(vec3(0.072, 0.074, 0.076), vec3(0.178, 0.178, 0.176), grain);
	vec3 color = mix(clean, rubble, dirt * 0.88);
	return mix(color, vec3(0.045, 0.130, 0.195), cleft * (1.0 - dirt * 0.6) * 0.88);
}
