class_name DrawnShores
extends ShoreMap
## Shores drawn as lines, exact to the metre, instead of the marks 25 metres
## apart. A town fills in `_water` (outline of the water) and notes its banks,
## then calls _sort_pieces(). Level 0 everywhere.

const CELL_SIZE: float = 32.0
const EXACT: float = 48.0             ## nearer than this the distance is exact

## Pieces of shore near each cell: from x, z, to x, z, half width (0 = a bank).
var _near: Dictionary[Vector2i, Array] = {}
## Signed distance at the corners of the cells.
var _broad := PackedFloat32Array()
var _count: int = 0
var _water := PackedVector2Array()
var _shore_pieces: Array[PackedFloat32Array] = []


func _init(land: SwissLand, zero: Vector2) -> void:
	super(land, zero)
	has_lake = true
	rivers.clear()
	_pieces.clear()


func lake_level(_x: float, _z: float) -> float:
	return 0.0


func lake_distance(x: float, z: float) -> float:
	var here := Vector2(x, z)
	var key := Vector2i((here / CELL_SIZE).floor())
	if not _near.has(key):
		return _far(x, z)
	var bank: float = 1000.0
	var ditch: float = 1000.0
	for piece: PackedFloat32Array in _near[key]:
		var ax: float = x - piece[0]
		var az: float = z - piece[1]
		var bx: float = piece[2] - piece[0]
		var bz: float = piece[3] - piece[1]
		var t: float = clampf((ax * bx + az * bz) / (bx * bx + bz * bz), 0.0, 1.0)
		ax -= bx * t
		az -= bz * t
		var away: float = sqrt(ax * ax + az * az)
		if piece[4] > 0.0:
			ditch = minf(ditch, away - piece[4])
		else:
			bank = minf(bank, away)
	if bank > EXACT:
		bank = absf(_far(x, z))
	return minf(ditch, -bank if Geometry2D.is_point_in_polygon(here, _water) else bank)


## Metres to the bank of lake or Reuss, without the ditches.
func bank_distance(x: float, z: float) -> float:
	var here := Vector2(x, z)
	var nearest: float = 1000.0
	for piece: PackedFloat32Array in _near.get(Vector2i((here / CELL_SIZE).floor()), []):
		if piece[4] == 0.0:
			nearest = minf(nearest, here.distance_to(Geometry2D.get_closest_point_to_segment(here, Vector2(piece[0], piece[1]), Vector2(piece[2], piece[3]))))
	return nearest


func _note(line: PackedVector2Array, half: float) -> void:
	for i: int in line.size() - 1:
		_shore_pieces.append(PackedFloat32Array([line[i].x, line[i].y, line[i + 1].x, line[i + 1].y, half]))


func _sort_pieces() -> void:
	for piece: PackedFloat32Array in _shore_pieces:
		var around: Rect2 = Rect2(Vector2(piece[0], piece[1]), Vector2.ZERO).expand(Vector2(piece[2], piece[3])).grow(EXACT)
		var first := Vector2i((around.position / CELL_SIZE).floor())
		var last := Vector2i((around.end / CELL_SIZE).floor())
		for row: int in range(first.y, last.y + 1):
			for column: int in range(first.x, last.x + 1):
				var cell := Vector2i(column, row)
				if not _near.has(cell):
					_near[cell] = []
				_near[cell].append(piece)
	# Everything else between corners 32 metres apart.
	_count = int(REACH * 2.0 / CELL_SIZE) + 2
	_broad.resize(_count * _count)
	for row: int in _count:
		for column: int in _count:
			var at := Vector2(column, row) * CELL_SIZE - Vector2.ONE * REACH
			var nearest: float = 1000.0
			for piece: PackedFloat32Array in _shore_pieces:
				if piece[4] == 0.0:
					nearest = minf(nearest, at.distance_to(Geometry2D.get_closest_point_to_segment(at, Vector2(piece[0], piece[1]), Vector2(piece[2], piece[3]))))
			_broad[row * _count + column] = -nearest if Geometry2D.is_point_in_polygon(at, _water) else nearest


func _far(x: float, z: float) -> float:
	var column: float = clampf((x + REACH) / CELL_SIZE, 0.0, _count - 1.001)
	var row: float = clampf((z + REACH) / CELL_SIZE, 0.0, _count - 1.001)
	var i: int = int(row) * _count + int(column)
	var part: float = column - int(column)
	return lerpf(lerpf(_broad[i], _broad[i + 1], part), lerpf(_broad[i + _count], _broad[i + _count + 1], part), row - int(row))
