class_name Trodden
extends RefCounted
## Picture of all trodden ground: lanes, yards and the path to the pass.
## Red: 1 = bare, 0 = REACH or more metres away. Green: 1 = paved street.
## Two pixels per metre, so that both wheel tracks and the grass between them
## show. Painted row by row on all cores.

const REACH: float = 6.0
## Beside a way only this much is painted; nobody asks further.
const BESIDE: float = 3.7
const PER_METRE: int = 2
## Kept in step with TerrainShape.SIZE by TerrainShape.use().
static var HALF: float = TerrainShape.USUAL_SIZE * 0.5
static var PIXELS: int = int(TerrainShape.USUAL_SIZE) * PER_METRE

var _ways: Array[GradedWay]
## Metres to the nearest wall or yard, inside a rectangle.
var _yard: Callable
var _yard_area: Rect2
var _pieces: Array[PackedInt32Array] = []
var _rows: Array[PackedByteArray] = []


func paint(ways: Array[GradedWay], yard: Callable, yard_area: Rect2) -> Image:
	_ways = ways
	_yard = yard
	_yard_area = yard_area
	_rows.resize(PIXELS)
	for row: int in PIXELS:
		_pieces.append(PackedInt32Array())
	for w: int in ways.size():
		var line: PackedVector2Array = ways[w].line
		var reach: float = BESIDE + ways[w].tread
		for i: int in line.size() - 1:
			var low: int = maxi(int((minf(line[i].y, line[i + 1].y) - reach + HALF) * PER_METRE), 0)
			var high: int = mini(int((maxf(line[i].y, line[i + 1].y) + reach + HALF) * PER_METRE), PIXELS - 1)
			for row: int in range(low, high + 1):
				_pieces[row].append_array([w, i])
	@warning_ignore("integer_division")
	var task: int = WorkerThreadPool.add_group_task(_paint_two_rows, PIXELS / 2)
	WorkerThreadPool.wait_for_group_task_completion(task)
	var bytes := PackedByteArray()
	for row: PackedByteArray in _rows:
		bytes.append_array(row)
	return Image.create_from_data(PIXELS, PIXELS, false, Image.FORMAT_RG8, bytes)


## Yards are smooth, so one line of them serves two rows of pixels.
func _paint_two_rows(pair: int) -> void:
	var bytes := PackedByteArray()
	bytes.resize(PIXELS * 2)
	var z: float = (pair * 2 + 1.0) / PER_METRE - HALF
	if _yard_area.has_point(Vector2(_yard_area.position.x, z)):
		for px: int in range(int((_yard_area.position.x + HALF) * PER_METRE), int((_yard_area.end.x + HALF) * PER_METRE), 2):
			var away: float = _yard.call((px + 1.0) / PER_METRE - HALF, z)
			if away < REACH:
				var value: int = int((1.0 - maxf(away, 0.0) / REACH) * 255.0)
				bytes[px * 2] = value
				bytes[px * 2 + 2] = value
	_paint_ways(pair * 2, bytes.duplicate())
	_paint_ways(pair * 2 + 1, bytes)


func _paint_ways(row: int, bytes: PackedByteArray) -> void:
	var z: float = (row + 0.5) / PER_METRE - HALF
	var pieces: PackedInt32Array = _pieces[row]
	for k: int in range(0, pieces.size(), 2):
		var way: GradedWay = _ways[pieces[k]]
		var a: Vector2 = way.line[pieces[k + 1]]
		var b: Vector2 = way.line[pieces[k + 1] + 1]
		var along: Vector2 = b - a
		var inverse: float = 1.0 / maxf(along.length_squared(), 0.0001)
		var reach: float = BESIDE + way.tread
		var reach_squared: float = reach * reach
		var dz: float = z - a.y
		for px: int in range(maxi(int((minf(a.x, b.x) - reach + HALF) * PER_METRE), 0), mini(int((maxf(a.x, b.x) + reach + HALF) * PER_METRE), PIXELS - 1) + 1):
			var dx: float = (px + 0.5) / PER_METRE - HALF - a.x
			var part: float = clampf((dx * along.x + dz * along.y) * inverse, 0.0, 1.0)
			var ox: float = dx - along.x * part
			var oz: float = dz - along.y * part
			var away: float = ox * ox + oz * oz
			if away >= reach_squared:
				continue
			away = sqrt(away)
			if way.track > 0.0 and away < way.track:
				# Between the wheels some grass survives. Hoofs keep it short.
				away = clampf((way.track - 0.06 - away) * 2.9, 0.0, 1.9)
			else:
				away = maxf(away - way.tread, 0.0)
			if away < REACH:
				bytes[px * 2] = maxi(bytes[px * 2], int((1.0 - away / REACH) * 255.0))
				if way.kind == GradedWay.Kind.STREET:
					bytes[px * 2 + 1] = maxi(bytes[px * 2 + 1], int(clampf(1.0 - away * 0.7, 0.0, 1.0) * 255.0))
	_rows[row] = bytes
