// Where roofs keep the rain off, filled in by rain.gd.
// Pieces of roof: ends at the height of the eaves; w of the first = half width.
uniform vec4 roof_from[8];
uniform vec4 roof_to[8];

bool below_roof(vec3 p) {
	for (int i = 0; i < 8; i++) {
		if (roof_from[i].w <= 0.0) {
			continue;
		}
		vec2 along = roof_to[i].xz - roof_from[i].xz;
		float t = clamp(dot(p.xz - roof_from[i].xz, along) / dot(along, along), 0.0, 1.0);
		if (p.y < mix(roof_from[i].y, roof_to[i].y, t) && distance(p.xz, roof_from[i].xz + along * t) < roof_from[i].w) {
			return true;
		}
	}
	return false;
}
