class_name CloudFloor
extends RefCounted
## How high above the sea the flat bases of the clouds lie, for every spot of the land: level over
## the lowland, higher over the Alps, as in nature, so that nobody in a high valley stands above the
## rain. Made once from the heights of the whole Alps. Invented places have one height everywhere.

## Bases over the lowland, kilometres above the sea.
const LOWEST: float = 1.90
## Bases lie so much above the mean height of the land around, kilometres.
const ABOVE_LAND: float = 1.05
## In invented places, kilometres above the level zero of the place.
const ABOVE_INVENTED: float = 1.45
## One value for so many metres, and so far the land around is mixed.
const STEP: float = 4000.0
const MIXED: int = 3

static var _country: CloudFloor
static var _invented: CloudFloor
static var _lock := Mutex.new()

var texture: ImageTexture
## In Swiss kilometres (x = east, y = -north): corner of the map and 1 / its size. See cloud_field.gdshaderinc.
var frame := Vector4(0.0, 0.0, 1.0, 1.0)

var _values := PackedFloat32Array()
var _size := Vector2i.ONE


static func shared(shape: TerrainShape) -> CloudFloor:
	_lock.lock()
	var found: CloudFloor
	if shape is TrueShape:
		if _country == null:
			_country = _over_country((shape as TrueShape).land)
		found = _country
	else:
		if _invented == null:
			_invented = _level(ABOVE_INVENTED + TrueShape.SEA_LEVEL_OF_ZERO * 0.001)
		found = _invented
	_lock.unlock()
	return found


## Kilometres above the sea at this place in Swiss kilometres.
func at(place: Vector2) -> float:
	var spot := Vector2((place.x - frame.x) * frame.z * _size.x, (place.y - frame.y) * frame.w * _size.y) - Vector2(0.5, 0.5)
	spot = spot.clamp(Vector2.ZERO, Vector2(_size) - Vector2.ONE)
	var low := Vector2i(spot)
	var high := (low + Vector2i.ONE).min(_size - Vector2i.ONE)
	var part: Vector2 = spot - Vector2(low)
	return lerpf(lerpf(_values[low.y * _size.x + low.x], _values[low.y * _size.x + high.x], part.x),
			lerpf(_values[high.y * _size.x + low.x], _values[high.y * _size.x + high.x], part.x), part.y)


static func _level(height: float) -> CloudFloor:
	var made := CloudFloor.new()
	made._values = PackedFloat32Array([height])
	made._paint()
	return made


static func _over_country(land: SwissLand) -> CloudFloor:
	var made := CloudFloor.new()
	var all: Rect2 = AlpsLand.area()
	made._size = Vector2i((all.size / STEP).ceil())
	var corner := Vector2(all.position.x, -all.end.y)
	made.frame = Vector4(corner.x * 0.001, corner.y * 0.001, 1000.0 / (made._size.x * STEP), 1000.0 / (made._size.y * STEP))
	var heights := PackedFloat32Array()
	heights.resize(made._size.x * made._size.y)
	for row: int in made._size.y:
		for column: int in made._size.x:
			heights[row * made._size.x + column] = land.wide_height_at(corner.x + (column + 0.5) * STEP, -corner.y - (row + 0.5) * STEP, false)
	# Three times the mean of the neighbours is nearly a soft bell.
	for i: int in 3:
		heights = _mean(_mean(heights, made._size, Vector2i.RIGHT), made._size, Vector2i.DOWN)
	made._values.resize(heights.size())
	for i: int in heights.size():
		# Without an edge where the Alps begin.
		var over: float = heights[i] * 0.001 + ABOVE_LAND - LOWEST
		made._values[i] = LOWEST + 0.5 * (over + sqrt(over * over + 0.02))
	made._paint()
	return made


static func _mean(of: PackedFloat32Array, size: Vector2i, along: Vector2i) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	result.resize(of.size())
	for row: int in size.y:
		for column: int in size.x:
			var sum: float = 0.0
			for off: int in range(-MIXED, MIXED + 1):
				var from: Vector2i = (Vector2i(column, row) + along * off).clamp(Vector2i.ZERO, size - Vector2i.ONE)
				sum += of[from.y * size.x + from.x]
			result[row * size.x + column] = sum / (MIXED * 2 + 1)
	return result


func _paint() -> void:
	texture = ImageTexture.create_from_image(Image.create_from_data(_size.x, _size.y, false, Image.FORMAT_RF, _values.to_byte_array()))
