// Cloth, leather and skin, shared by figure, head and cloak shaders.

// Tilts the normal by a slope along u and v (metres per metre).
vec3 bumped(vec3 n, vec3 position, vec2 uv, vec2 slope) {
	vec3 across = cross(dFdy(position), n);
	vec3 down = cross(n, dFdx(position));
	vec3 u_way = across * dFdx(uv.x) + down * dFdy(uv.x);
	vec3 v_way = across * dFdx(uv.y) + down * dFdy(uv.y);
	float longest = max(dot(u_way, u_way), dot(v_way, v_way));
	if (!(longest > 1e-18)) {
		return n;  // the whole surface has one colour
	}
	float size = inversesqrt(longest);
	float side = sign(dot(dFdx(position), across));
	return normalize(n - side * size * (u_way * slope.x + v_way * slope.y));
}

// Slope of a noise pattern, measured over a few millimetres so that it stays soft.
vec2 noise_slope(sampler2D noise, vec2 uv, vec2 scale, float height) {
	const float WAY = 0.012;
	float here = texture(noise, uv * scale).r;
	return vec2(texture(noise, (uv + vec2(WAY, 0.0)) * scale).r - here, texture(noise, (uv + vec2(0.0, WAY)) * scale).r - here) * height / WAY;
}

// Plaited straw and wicker.
vec3 straw(vec3 color, vec2 uv, sampler2D noise) {
	vec2 thread = sin(uv * 260.0);
	color *= 0.93 + 0.14 * texture(noise, uv * vec2(1.1, 0.8) + 0.17).r + thread.x * thread.y * 0.55;
	return mix(color, color * 1.16 + 0.003, smoothstep(0.45, 0.80, texture(noise, uv * 3.7 + 0.6).r) * 0.5);
}

// Dirt on skin and cloth. much: 0-1; place: metres on the surface.
void soiled(inout vec3 color, vec2 place, float much, sampler2D noise) {
	float broad = texture(noise, place * 4.1 + 0.37).r;
	float fine = texture(noise, place * vec2(23.0, 13.0)).r;
	float mud = clamp(much * 1.3 - 0.75 + broad * 0.9 + (fine - 0.5) * 0.5, 0.0, 1.0) * min(much * 2.0, 1.0);
	color = mix(color, color * 0.35 + vec3(0.050, 0.034, 0.020), mud * 0.75);
}
