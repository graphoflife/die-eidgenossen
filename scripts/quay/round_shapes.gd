class_name RoundShapes
extends RefCounted
## Skins with soft light over rows of points: hulls, bonnets, wings, wheels.


## rows = lines of points beside one another, all the same length; tints = one colour for each point of a row
## or a single one. Seen from the side where rows go right and points go up.
static func skin(sketch: MeshSketch, rows: Array[PackedVector3Array], tints: Array[Color], place := Transform3D.IDENTITY, turned: bool = false) -> void:
	var long: int = rows[0].size()
	var normals: Array[PackedVector3Array] = []
	for r: int in rows.size():
		var line := PackedVector3Array()
		for k: int in long:
			var across: Vector3 = rows[mini(r + 1, rows.size() - 1)][k] - rows[maxi(r - 1, 0)][k]
			var up: Vector3 = rows[r][mini(k + 1, long - 1)] - rows[r][maxi(k - 1, 0)]
			var n: Vector3 = across.cross(up)
			# Where the rows meet in one point: like the row beside it.
			if n.length() < 0.00001:
				var beside: int = r + 1 if r == 0 else r - 1
				n = (rows[maxi(beside, r)][k] - rows[mini(beside, r)][k]).cross(up + Vector3(0.0, 0.0001, 0.0))
			line.append((-n if turned else n).normalized())
		normals.append(line)
	for r: int in rows.size() - 1:
		for k: int in long - 1:
			var tint: Color = tints[mini(k, tints.size() - 1)]
			var at: Array[Vector2i] = [Vector2i(r, k), Vector2i(r, k + 1), Vector2i(r + 1, k + 1), Vector2i(r + 1, k)]
			if turned:
				at.reverse()
			for part: Array in [[0, 1, 2], [0, 2, 3]]:
				var p: Array[Vector3] = []
				var n: Array[Vector3] = []
				for i: int in part:
					p.append(place * rows[at[i].x][at[i].y])
					n.append(place.basis * normals[at[i].x][at[i].y])
				if (p[1] - p[0]).cross(p[2] - p[0]).length_squared() > 0.0000000001:
					sketch.triangle(p[0], p[1], p[2], n, [tint, tint, tint])


## A closed body along z: each section is (z, middle height, half width, half height). square = 2 round, 4 boxy.
static func body(sketch: MeshSketch, sections: Array[Vector4], square: float, color: Color, place := Transform3D.IDENTITY, sides: int = 20) -> void:
	var rows: Array[PackedVector3Array] = []
	for section: Vector4 in sections:
		var line := PackedVector3Array()
		for i: int in sides + 1:
			var a: float = TAU * i / sides
			var x: float = signf(cos(a)) * pow(absf(cos(a)), 2.0 / square)
			var y: float = signf(sin(a)) * pow(absf(sin(a)), 2.0 / square)
			line.append(Vector3(x * section.z, section.y + y * section.w, section.x))
		rows.append(line)
	rows.reverse()
	skin(sketch, rows, [color] as Array[Color], place)


## Upright or lying ring, such as a tyre: middle, axis, radius, thickness.
static func ring(sketch: MeshSketch, middle: Vector3, axis: Vector3, radius: float, thick: float, color: Color, sides: int = 16) -> void:
	var side: Vector3 = axis.cross(Vector3.UP if absf(axis.y) < 0.8 else Vector3.RIGHT).normalized()
	var other: Vector3 = axis.cross(side).normalized()
	for i: int in sides:
		var a: float = TAU * i / sides
		var b: float = TAU * (i + 1) / sides
		sketch.stick(middle + (side * cos(a) + other * sin(a)) * radius, middle + (side * cos(b) + other * sin(b)) * radius, thick, thick, 5, color)
