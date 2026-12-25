// Height of the ground as it is really drawn: the triangles of terrain.gd,
// which get coarser with the distance. Plants that stand on the exact height
// would sink in or float, and flicker where both nearly meet. Must follow
// vertex() in terrain.gdshader. The table comes from scripts/world/drawn_ground.gd.
uniform sampler2D height_tex : repeat_disable, filter_nearest;
// Height of the middle of each piece of the ground.
uniform sampler2D pieces_tex : repeat_disable, filter_nearest;
// Up to here the points lie 1 m and 2 m apart, further away 4 m.
uniform vec2 reaches = vec2(125.0, 300.0);
// One point per metre, and one more at the end.
#define LAND_SIZE float(textureSize(height_tex, 0).x - 1)

float stored_height(ivec2 point) {
	return texelFetch(height_tex, clamp(point, ivec2(0), ivec2(int(LAND_SIZE))), 0).r;
}

// The exact height between four stored points, as height_at() in terrain_shape.gd.
float smooth_height(vec2 xz) {
	vec2 at = xz + LAND_SIZE * 0.5;
	ivec2 p = ivec2(floor(at));
	vec2 f = fract(at);
	return mix(mix(stored_height(p), stored_height(p + ivec2(1, 0)), f.x), mix(stored_height(p + ivec2(0, 1)), stored_height(p + ivec2(1, 1)), f.x), f.y);
}

// Before a coarser net takes over, points it lacks slide onto its lines.
float net_point(ivec2 at, int gap, float slide) {
	float height = stored_height(at);
	ivec2 between = (at / gap) % 2;
	if (slide > 0.0 && between.x + between.y > 0) {
		ivec2 aside = ivec2(between.x, -between.y) * gap;
		height = mix(height, (stored_height(at - aside) + stored_height(at + aside)) * 0.5, slide);
	}
	return height;
}

float drawn_height(vec2 xz, vec3 viewer) {
	float size = LAND_SIZE / float(textureSize(pieces_tex, 0).x);
	vec2 at = clamp(xz + LAND_SIZE * 0.5, vec2(0.0), vec2(LAND_SIZE - 0.01));
	ivec2 piece = ivec2(at / size);
	vec2 centre = (vec2(piece) + 0.5) * size - LAND_SIZE * 0.5;
	float away = distance(viewer, vec3(centre.x, texelFetch(pieces_tex, piece, 0).r, centre.y));
	int gap = away < reaches.x ? 1 : (away < reaches.y ? 2 : 4);
	float slide = gap == 4 ? 0.0 : smoothstep(0.80, 0.97, away / (gap == 1 ? reaches.x : reaches.y));
	vec2 grid = at / float(gap);
	ivec2 p = ivec2(floor(grid)) * gap;
	vec2 f = fract(grid);
	// Two triangles for every square, cut from the upper right to the lower left.
	float right = net_point(p + ivec2(gap, 0), gap, slide);
	float below = net_point(p + ivec2(0, gap), gap, slide);
	if (f.x + f.y < 1.0) {
		float corner = net_point(p, gap, slide);
		return corner + (right - corner) * f.x + (below - corner) * f.y;
	}
	float far_corner = net_point(p + ivec2(gap), gap, slide);
	return far_corner + (below - far_corner) * (1.0 - f.x) + (right - far_corner) * (1.0 - f.y);
}

// The same close to the viewer, where the points always lie 1 m apart and rest:
// all four heights around the spot in one read.
float drawn_height_near(vec2 xz) {
	vec2 at = clamp(xz + LAND_SIZE * 0.5, vec2(0.0), vec2(LAND_SIZE - 0.01));
	vec2 p = floor(at);
	vec2 f = at - p;
	// x = below left, y = below right, z = upper right, w = upper left
	vec4 four = textureGather(height_tex, (p + 1.0) / (LAND_SIZE + 1.0));
	if (f.x + f.y < 1.0) {
		return four.w + (four.z - four.w) * f.x + (four.x - four.w) * f.y;
	}
	return four.y + (four.x - four.y) * (1.0 - f.x) + (four.z - four.y) * (1.0 - f.y);
}
