// Old walls bulge and lean. The same sum of waves as MeshSketch.bent_by().
vec3 bent_by(vec3 p, float up) {
	float share = 0.25 + 0.75 * smoothstep(0.3, 5.0, up);
	return vec3(sin(p.z * 0.74 + p.y * 0.62 + 1.0) + 0.45 * sin(p.z * 1.31 - p.y * 0.83 + 2.0),
			0.8 * sin(p.x * 0.52 + p.z * 0.47 + 0.6) * smoothstep(0.3, 3.0, up),
			sin(p.x * 0.68 - p.y * 0.57 + 3.0) + 0.45 * sin(p.x * 1.24 + p.y * 0.91)) * 0.052 * share;
}
