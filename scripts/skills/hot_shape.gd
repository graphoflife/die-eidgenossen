class_name HotShape
extends RefCounted
## What becomes of a hot bar under the hammer: any step between the bar and the
## finished weapon. Stands along y with the grip below 0, like Smithing's knife.

## Each: height, width to the left and to the right, half thickness, metres.
const BAR: Array[Vector4] = [Vector4(-0.10, 0.020, 0.020, 0.020), Vector4(-0.06, 0.022, 0.022, 0.022), Vector4(-0.02, 0.024, 0.024, 0.024), Vector4(0.03, 0.026, 0.026, 0.026),
	Vector4(0.08, 0.027, 0.027, 0.027), Vector4(0.13, 0.027, 0.027, 0.027), Vector4(0.18, 0.027, 0.027, 0.027), Vector4(0.22, 0.026, 0.026, 0.026), Vector4(0.25, 0.024, 0.024, 0.024), Vector4(0.27, 0.020, 0.020, 0.020)]
const TARGETS: Dictionary = {
	&"sword": [Vector4(-0.16, 0.009, 0.009, 0.007), Vector4(-0.03, 0.011, 0.011, 0.007), Vector4(-0.02, 0.095, 0.095, 0.012), Vector4(0.005, 0.095, 0.095, 0.012),
		Vector4(0.02, 0.027, 0.027, 0.007), Vector4(0.25, 0.026, 0.026, 0.006), Vector4(0.45, 0.024, 0.024, 0.006), Vector4(0.62, 0.021, 0.021, 0.005), Vector4(0.73, 0.016, 0.016, 0.004), Vector4(0.80, 0.001, 0.001, 0.002)],
	&"axe": [Vector4(-0.10, 0.024, 0.030, 0.020), Vector4(-0.05, 0.028, 0.035, 0.022), Vector4(-0.01, 0.028, 0.17, 0.018), Vector4(0.02, 0.028, 0.20, 0.015),
		Vector4(0.06, 0.030, 0.205, 0.014), Vector4(0.10, 0.030, 0.205, 0.014), Vector4(0.14, 0.030, 0.19, 0.014), Vector4(0.17, 0.028, 0.10, 0.017), Vector4(0.20, 0.026, 0.032, 0.020), Vector4(0.22, 0.020, 0.022, 0.018)],
	&"halberd": [Vector4(-0.14, 0.020, 0.020, 0.016), Vector4(-0.05, 0.022, 0.024, 0.016), Vector4(-0.02, 0.026, 0.15, 0.009), Vector4(0.06, 0.13, 0.17, 0.008),
		Vector4(0.10, 0.030, 0.175, 0.008), Vector4(0.18, 0.026, 0.15, 0.008), Vector4(0.21, 0.018, 0.022, 0.010), Vector4(0.30, 0.016, 0.016, 0.010), Vector4(0.45, 0.011, 0.011, 0.007), Vector4(0.58, 0.001, 0.001, 0.002)],
	&"dagger": [Vector4(-0.12, 0.008, 0.008, 0.007), Vector4(-0.03, 0.010, 0.010, 0.007), Vector4(-0.02, 0.050, 0.050, 0.010), Vector4(0.0, 0.050, 0.050, 0.010),
		Vector4(0.01, 0.020, 0.020, 0.006), Vector4(0.10, 0.019, 0.019, 0.005), Vector4(0.18, 0.017, 0.017, 0.005), Vector4(0.24, 0.013, 0.013, 0.004), Vector4(0.29, 0.008, 0.008, 0.003), Vector4(0.33, 0.001, 0.001, 0.002)],
}


## done: 0 the bar, 1 the weapon; a little over 1 is allowed, for the give of a blow.
static func mesh(what: StringName, done: float) -> ArrayMesh:
	var goal: Array = TARGETS[what]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var rings: Array[PackedVector3Array] = []
	for i: int in BAR.size():
		var s: Vector4 = BAR[i].lerp(goal[i], done)
		# A raw bar has a square section, a blade a flat one with edges.
		var edge: float = s.w * lerpf(1.0, 0.12, clampf(done, 0.0, 1.0))
		rings.append(PackedVector3Array([Vector3(-edge, s.x, -s.y), Vector3(s.w, s.x, (s.z - s.y) * 0.5), Vector3(edge, s.x, s.z), Vector3(edge * -1.0, s.x, s.z), Vector3(-s.w, s.x, (s.z - s.y) * 0.5), Vector3(-edge, s.x, -s.y)]))
	for i: int in rings.size() - 1:
		for k: int in rings[i].size():
			var n: int = (k + 1) % rings[i].size()
			for p: Vector3 in [rings[i][k], rings[i + 1][k], rings[i + 1][n], rings[i][k], rings[i + 1][n], rings[i][n]]:
				tool.add_vertex(p)
	for end: Array in [[rings[0], false], [rings[-1], true]]:
		var ring: PackedVector3Array = end[0]
		for k: int in range(1, ring.size() - 1):
			tool.add_vertex(ring[0])
			tool.add_vertex(ring[k + 1] if end[1] else ring[k])
			tool.add_vertex(ring[k] if end[1] else ring[k + 1])
	tool.generate_normals()
	return tool.commit()


static func length(what: StringName, done: float) -> float:
	return lerpf(BAR[-1].x, (TARGETS[what] as Array)[-1].x, done)
