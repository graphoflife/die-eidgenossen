// Cloth, leather and skin, shared by figure, head and cloak shaders.
// From one line of the twill to the next, metres.
const float TWILL = 0.0042;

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

// Small folds where cloth gathers. gathered: 0-1. Returns a slope; hollows get darker.
vec2 wrinkles(inout vec3 color, vec2 uv, float gathered, sampler2D noise) {
	vec2 lie = vec2(uv.x * 3.0, uv.y * 13.0 + uv.x * 4.0);
	float high = texture(noise, lie).r;
	color *= 1.0 + gathered * clamp((high - 0.52) * 0.9, -0.26, 0.14);
	return noise_slope(noise, uv + vec2(0.0, uv.x * 0.3), vec2(3.0, 13.0), 0.011 * gathered);
}

// A sewn seam where the cloth meets, at u = 0: a dark line, stitches beside it.
vec3 seam(vec3 color, vec2 uv, float near) {
	float gap = smoothstep(0.0022, 0.0006, uv.x);
	float stitch = smoothstep(0.0012, 0.0004, abs(uv.x - 0.0050)) * step(0.35, fract(uv.y / 0.0085));
	return color * (1.0 - (0.55 * gap + 0.30 * stitch) * near);
}

// Uneven dye, rubbed places and the weave seen from close. wicker: 0 = cloth, 1 = straw, -1 = felt without threads.
vec3 cloth(vec3 color, vec2 uv, float near, sampler2D noise, float wicker) {
	float stain = texture(noise, uv * vec2(1.1, 0.8) + 0.17).r;
	float worn = texture(noise, uv * 3.7 + 0.6).r;
	vec2 thread = sin(uv * 260.0);
	float weave = thread.x * thread.y * 0.55 * max(wicker, 0.0);
	if (wicker > -0.5 && wicker < 0.5) {
		// Hand-spun yarn: thick and thin threads both ways, and the slanting lines of twill from close.
		float warp = texture(noise, uv * vec2(46.0, 1.7)).r;
		float weft = texture(noise, uv * vec2(1.9, 41.0) + 0.4).r;
		weave = (warp + weft - 1.0) * 0.30 * near;
		float slant = (uv.x + uv.y) / TWILL;
		weave += (abs(fract(slant) - 0.5) - 0.25) * 0.42 * smoothstep(0.55, 0.20, fwidth(slant));
	}
	color *= 0.93 + 0.14 * stain + weave;
	return mix(color, color * 1.16 + 0.003, smoothstep(0.45, 0.80, worn) * 0.5);
}

// Long slits in the sleeve that show the linen shirt; the edges are turned in.
vec3 slashes(vec2 uv, vec3 color) {
	vec2 cell = vec2(uv.x / 0.074, uv.y / 0.150);
	cell.x += floor(cell.y) * 0.5;
	vec2 in_cell = fract(cell) - 0.5;
	float open = abs(in_cell.x) - 0.13 * (1.0 - pow(abs(in_cell.y) * 2.25, 2.0));
	vec3 linen = vec3(0.60, 0.51, 0.37) * (0.42 + 0.50 * smoothstep(0.0, -0.10, open)) * (0.9 + 0.1 * sin(uv.y * 420.0));
	color *= mix(0.55, 1.0, smoothstep(0.0, 0.09, open));
	return mix(linen, color, smoothstep(-0.02, 0.01, open));
}

// Dirt on skin and cloth. much: 0-1; place: metres on the surface.
void soiled(inout vec3 color, vec2 place, float much, sampler2D noise) {
	float broad = texture(noise, place * 4.1 + 0.37).r;
	float fine = texture(noise, place * vec2(23.0, 13.0)).r;
	float mud = clamp(much * 1.3 - 0.75 + broad * 0.9 + (fine - 0.5) * 0.5, 0.0, 1.0) * min(much * 2.0, 1.0);
	color = mix(color, color * 0.35 + vec3(0.050, 0.034, 0.020), mud * 0.75);
}

// Colour of skin with more or less blood in it, 0.4 = usual.
vec3 blood(vec3 skin, float red) {
	vec3 pale = skin * vec3(1.03, 1.13, 1.20);
	vec3 full = skin * vec3(1.05, 0.68, 0.62);
	return mix(pale, full, clamp(red, 0.0, 1.0));
}
