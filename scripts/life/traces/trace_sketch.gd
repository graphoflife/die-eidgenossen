class_name TraceSketch
extends RefCounted
## Builds the small still things animals leave behind: heaps, sticks, shells.
## Every corner has a colour; trace.gdshader adds grain, wet and snow.

var rng := RandomNumberGenerator.new()

var _tool := SurfaceTool.new()
var _count: int = 0


func _init(shape_seed: int = 1) -> void:
	rng.seed = shape_seed
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)


## Smooth sheet of rows x columns. fill(row, column) returns [Vector3, Color].
## ring: the last column joins the first.
func sheet(rows: int, columns: int, ring: bool, fill: Callable) -> void:
	for row: int in rows:
		for column: int in columns:
			var corner: Array = fill.call(row, column)
			_tool.set_color(corner[1])
			_tool.set_uv(Vector2(float(column) / maxi(columns - 1, 1), float(row) / maxi(rows - 1, 1)))
			_tool.add_vertex(corner[0])
	for row: int in rows - 1:
		for column: int in columns if ring else columns - 1:
			var a: int = _count + row * columns + column
			var b: int = _count + row * columns + (column + 1) % columns
			for index: int in [a, b, a + columns, b, b + columns, a + columns]:
				_tool.add_index(index)
	_count += rows * columns


## Round heap or bowl from its radii and heights, uneven by `rough`.
func heap(profile: Array[Vector2], sides: int, rough: float, colors: Array[Color]) -> void:
	var bumps := PackedFloat32Array()
	for i: int in profile.size() * sides:
		bumps.append(rng.randf_range(-1.0, 1.0))
	sheet(profile.size(), sides, true, func(row: int, column: int) -> Array:
		var angle: float = TAU * column / sides
		var bump: float = bumps[row * sides + column] * rough
		var away: float = profile[row].x * (1.0 + bump)
		var up: float = profile[row].y + bump * 0.25 * profile[row].x * float(row < profile.size() - 1)
		return [Vector3(sin(angle) * away, up, cos(angle) * away), colors[mini(row, colors.size() - 1)] * (1.0 + bump * 0.8)])


## Tube through points with a radius at each; closed ends when it is 0 there.
func tube(points: Array[Vector3], thick: Array[float], sides: int, colors: Array[Color]) -> void:
	sheet(points.size(), sides, true, func(row: int, column: int) -> Array:
		var along: Vector3 = (points[mini(row + 1, points.size() - 1)] - points[maxi(row - 1, 0)]).normalized()
		var side: Vector3 = along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
		var angle: float = TAU * column / sides
		var out: Vector3 = side * cos(angle) + side.cross(along) * sin(angle)
		return [points[row] + out * thick[row], colors[mini(row, colors.size() - 1)]])


## Drop-shaped body with rows of scales, pointing along a direction.
func heap_at(middle: Vector3, along: Vector3, thick: float, long: float, color: Color) -> void:
	var points: Array[Vector3] = []
	var wide: Array[float] = []
	var shades: Array[Color] = []
	for i: int in 9:
		var share: float = i / 8.0
		points.append(middle + along * (share - 0.5) * long)
		wide.append(thick * sqrt(maxf(sin(clampf(share * 0.95 + 0.05, 0.0, 1.0) * PI), 0.0)) * (1.0 if i % 2 == 0 else 0.84))
		shades.append(color * (1.25 if i % 2 == 0 else 0.6))
	tube(points, wide, 8, shades)


func stick(from: Vector3, to: Vector3, thick: float, thin: float, color: Color, sides: int = 4) -> void:
	tube([from, to], [thick, thin], sides, [color, color * 1.2])


func commit() -> ArrayMesh:
	_tool.generate_normals()
	return _tool.commit()
