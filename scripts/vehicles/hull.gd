class_name Hull
extends RefCounted
## A rounded body through ribs, for aeroplanes and helicopters.
## Rib: z, height of the middle, half width, half height, how square (2 = round).

const ROUND: int = 40


static func skin(ribs: Array[Array], finer: int = 4) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	var stops := PackedFloat32Array()
	for i: int in ribs.size() - 1:
		for k: int in finer:
			stops.append(lerpf(ribs[i][0], ribs[i + 1][0], float(k) / finer))
	stops.append(ribs[-1][0])
	for i: int in stops.size() - 1:
		var a: PackedVector3Array = ring(ribs, stops[i])
		var b: PackedVector3Array = ring(ribs, stops[i + 1])
		for k: int in ROUND:
			for corner: Vector3 in [a[k], b[k], b[k + 1], a[k], b[k + 1], a[k + 1]]:
				tool.add_vertex(corner)
	# Closed at both ends.
	for last: bool in [false, true]:
		var rim: PackedVector3Array = ring(ribs, stops[-1] if last else stops[0])
		var heart := Vector3(0, ribs[-1 if last else 0][1], rim[0].z)
		for k: int in ROUND:
			for corner: Vector3 in ([heart, rim[k + 1], rim[k]] if last else [heart, rim[k], rim[k + 1]]):
				tool.add_vertex(corner)
	tool.index()
	tool.generate_normals()
	return tool.commit()


static func ring(ribs: Array[Array], z: float) -> PackedVector3Array:
	var i: int = 0
	while i < ribs.size() - 2 and z > ribs[i + 1][0]:
		i += 1
	var t: float = clampf(inverse_lerp(ribs[i][0], ribs[i + 1][0], z), 0.0, 1.0)
	var now := PackedFloat32Array()
	for n: int in range(1, 5):
		var a: float = ribs[i][n]
		var b: float = ribs[i + 1][n]
		var step: float = ribs[i + 1][0] - ribs[i][0]
		var before: float = a - (a - float(ribs[i - 1][n])) / (ribs[i][0] - ribs[i - 1][0]) * step if i > 0 else a * 2.0 - b
		var after: float = b + (float(ribs[i + 2][n]) - b) / (ribs[i + 2][0] - ribs[i + 1][0]) * step if i + 2 < ribs.size() else b * 2.0 - a
		now.append(lerpf(cubic_interpolate(a, b, before, after, t), lerpf(a, b, t), 0.5))
	var made := PackedVector3Array()
	for k: int in ROUND + 1:
		var angle: float = TAU * k / ROUND
		var c: float = cos(angle)
		var s: float = sin(angle)
		made.append(Vector3(signf(c) * pow(absf(c), 2.0 / now[3]) * now[1], now[0] + signf(s) * pow(absf(s), 2.0 / now[3]) * now[2], z))
	return made


## A round rod between two points.
static func rod(to: Node3D, a: Vector3, b: Vector3, radius: float, stuff: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = a.distance_to(b)
	mesh.radial_segments = 10
	var made: MeshInstance3D = CarBody._add(to, mesh, (a + b) * 0.5, stuff)
	made.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized()))
	return made
