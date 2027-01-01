// The Alps abroad, every 200 m, where the pictures of Switzerland end (AlpsLand, tools/cover/make_alps.py).
#ifndef ALPS_LAND
#define ALPS_LAND
uniform sampler2D alps_heights : repeat_disable, filter_linear;
uniform vec4 alps_frame = vec4(0.0, 0.0, 1.0, 1.0);   // x and z of its corner, width, depth; without it soft hills lie there
const float ALPS_METRES = 65535.0 * 0.25;

// 0 inside the frame of the Swiss heights, 1 outside. As SwissLand.abroad_share().
float beyond_frame(vec2 xz, vec4 around) {
	vec2 over = max(around.xy - xz, xz - around.xy - around.zw);
	return smoothstep(-2500.0, -200.0, max(over.x, over.y));
}

float alps_bent(float before, float from, float to, float after, float t) {
	return 0.5 * (from * 2.0 + (to - before) * t + (2.0 * before - 5.0 * from + 4.0 * to - after) * t * t + (3.0 * from - before - 3.0 * to + after) * t * t * t);
}

// Metres above the sea, rounded between the points: 200 m apart one would see the edges. As AlpsLand.height_at().
float alps_height(vec2 xz) {
	vec2 at = (xz - alps_frame.xy) / alps_frame.zw * vec2(textureSize(alps_heights, 0)) - 0.5;
	ivec2 most = textureSize(alps_heights, 0) - 1;
	ivec2 first = ivec2(floor(at)) - 1;
	vec2 t = fract(at);
	float lines[4];
	for (int j = 0; j < 4; j++) {
		lines[j] = alps_bent(texelFetch(alps_heights, clamp(first + ivec2(0, j), ivec2(0), most), 0).r, texelFetch(alps_heights, clamp(first + ivec2(1, j), ivec2(0), most), 0).r,
				texelFetch(alps_heights, clamp(first + ivec2(2, j), ivec2(0), most), 0).r, texelFetch(alps_heights, clamp(first + ivec2(3, j), ivec2(0), most), 0).r, t.x);
	}
	return alps_bent(lines[0], lines[1], lines[2], lines[3], t.y) * ALPS_METRES;
}
#endif
