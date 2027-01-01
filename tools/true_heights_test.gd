extends Node
## Checks the thinned heights against numbers written by tools/alti/check_points.py, and how long a tile
## takes. Also works with --headless. Without the files there is nothing to check.

const POINTS_FILE: String = "res://.godot/geo/check_points.json"
@export var tolerance: float = 4.55       ## the largest the tool allows on the steepest slopes, metres
## A spot high in the rocks, without mapped water.
@export var rocks := Vector2(677600, 167100)

var _bad: int = 0


func _ready() -> void:
	var heights: TrueHeights = TrueHeights.shared()
	if heights == null:
		print("ok   no thinned heights here: the game uses the coarser ones")
		_end()
		return
	var tile := Vector3i(200, 141, 0)
	var times: Array[float] = []
	for i: int in 16:
		var next: Vector3i = tile + Vector3i(i % 4, i / 4, 0)
		if not heights.has_tile(next):
			continue
		var began: int = Time.get_ticks_usec()
		heights.raster(next)
		times.append((Time.get_ticks_usec() - began) / 1000.0)
	print("tiles: ", times.map(func(ms: float) -> String: return "%.0f" % ms), " ms")
	if FileAccess.file_exists(POINTS_FILE):
		var worst: float = 0.0
		var sum: float = 0.0
		var points: Array = JSON.parse_string(FileAccess.get_file_as_string(POINTS_FILE))
		var outside: int = 0
		var holes: int = 0
		for point: Array in points:
			if not heights.has(point[0], point[1]):
				outside += 1
				continue
			var off: float = absf(heights.height_at(point[0], point[1]) - float(point[2]))
			if is_nan(off):
				holes += 1
				continue
			if off > tolerance:
				print("      %.2f m off at %.0f / %.0f" % [off, point[0], point[1]])
			worst = maxf(worst, off)
			sum += off
		var read: int = points.size() - outside - holes
		_check(read > 0 and holes == 0, "%d points read, %d without a height, %d where no block is built" % [read, holes, outside])
		_check(worst <= tolerance, "largest error %.2f m, mean %.2f m" % [worst, sum / maxi(read, 1)])
	var began: int = Time.get_ticks_usec()
	for i: int in 100000:
		heights.height_at(676000.0 + i % 300, 166000.0 + i * 0.001)
	print("height_at: %.1f us" % ((Time.get_ticks_usec() - began) / 100000.0))
	var gap: float = 0.0
	for i: int in 200:
		# Both tiles know the points along their common edge.
		var north: float = 166020.0 + i * 4.0
		var a: Vector3i = TrueHeights.tile_at(675990.0, north, 0)
		var b: Vector3i = a + Vector3i(1, 0, 0)
		gap = maxf(gap, absf(TrueHeights.read(heights.raster(a), a, 675999.5, north) - TrueHeights.read(heights.raster(b), b, 675999.5, north)))
	_check(gap < 0.01, "neighbours meet, largest gap %.4f m" % gap)
	_test_place(heights)
	_end()


func _check(good: bool, what: String) -> void:
	print("ok   " if good else "FAIL ", what)
	_bad += 0 if good else 1


func _end() -> void:
	print("%d failure(s)" % _bad)
	get_tree().quit(_bad)


## Who lands stands on the same land as seen from the air, and it meets the land around it.
func _test_place(heights: TrueHeights) -> void:
	OpenShape.choose(rocks)
	TerrainShape.use(&"open")
	var place := TerrainShape.shared() as OpenShape
	var worst: float = 0.0
	var border: float = 0.0
	for i: int in 400:
		var x: float = (i % 20 - 9.5) * 40.0
		@warning_ignore("integer_division")
		var z: float = (i / 20 - 9.5) * 40.0
		worst = maxf(worst, absf(place.height_at(x, z) + TrueShape.SEA_LEVEL_OF_ZERO - heights.height_at(place.zero.x + x, place.zero.y - z)))
		var along: float = (i - 200) * 2.5
		var from: float = floorf(along / 8.0) * 8.0
		var a: float = heights.height_at(place.zero.x + from, place.zero.y + TerrainShape.HALF, 2)
		var b: float = heights.height_at(place.zero.x + from + 8.0, place.zero.y + TerrainShape.HALF, 2)
		border = maxf(border, absf(lerpf(a, b, (along - from) / 8.0) - TrueShape.SEA_LEVEL_OF_ZERO - place.height_at(along, -TerrainShape.HALF)))
	_check(place.known != null and worst < 1.5, "a place stands on the measured land, largest difference %.2f m" % worst)
	_check(border < 0.6, "it meets the net of the land around it, largest gap %.2f m" % border)
