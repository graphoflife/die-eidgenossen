extends Node
## Open tools/bench_view_test.tscn and press F6; also works with --headless.
## For one bench (or all with the word "peaks" in their card): does the skyline
## of our land show the known peaks where docs/BENCHES.md calculated them, is
## the water in sight, and is the seat at the right place? Prints the skyline.

@export var place: StringName = &"gruebi_2025"
## The list is rounded to a degree and our heights are 25 metres apart.
@export var allowed_up: float = 1.3
@export var allowed_aside: float = 2.0
## Eyes above the ground, as in the calculation of the list.
@export var eyes: float = 1.2
@export var reach: float = 45000.0

var _failures: int = 0
var _shape: BenchShape
var _eye: Vector3


func _ready() -> void:
	TerrainShape.use(place)
	_shape = TerrainShape.shared()
	var card: BenchCard = _shape.card
	_eye = _shape.on_ground(card.bench, eyes)
	print("eye at %.0f m" % (_eye.y + TrueShape.SEA_LEVEL_OF_ZERO))
	for peak: Array in card.each("peaks"):
		var best := Vector3(0.0, -90.0, 0.0)
		var turn: float = float(peak[1]) - allowed_aside
		while turn <= float(peak[1]) + allowed_aside:
			var seen: Vector2 = _skyline(turn)
			if absf(seen.y / 1000.0 - float(peak[4])) < 0.25 * float(peak[4]) + 0.6 and seen.x > best.y:
				best = Vector3(turn, seen.x, seen.y)
			turn += 0.25
		_check(peak[0], absf(best.y - float(peak[2])) < allowed_up, "listed %s and %s up, here %.1f and %.1f up, %.1f km away" % [peak[1], peak[2], best.x, best.y, best.z / 1000.0])
	for span: Array in card.each("water"):
		var wet: int = 0
		var turns: int = 0
		for turn: int in range(span[0], int(span[1]) + 1, 5):
			turns += 1
			wet += int(_sees_water(turn))
		_check("water between %s and %s" % span, wet >= turns - 1, "%d of %d directions" % [wet, turns])
	var seam: float = 0.0
	for i: int in int(TerrainShape.SIZE / 4.0) + 1:
		var t: float = i * 4.0 - TerrainShape.HALF
		for at: Vector2 in [Vector2(t, -TerrainShape.HALF), Vector2(t, TerrainShape.HALF), Vector2(-TerrainShape.HALF, t), Vector2(TerrainShape.HALF, t)]:
			if _shape.shores.has_lake and _shape.shores.lake_distance(at.x, at.y) < 5.0:
				continue
			seam = maxf(seam, absf(_shape.height_at(at.x, at.y) + TrueShape.SEA_LEVEL_OF_ZERO - _shape.land.smooth_height_at(_shape.zero.x + at.x, _shape.zero.y - at.y)))
	_check("no gap at the border", seam < 0.5, "%.2f m" % seam)
	var way: GradedWay = _shape.ways[0]
	var steepest: float = 0.0
	var steepest_at := Vector2.ZERO
	for i: int in way.line.size() - 1:
		var rise: float = absf(way.heights[i + 1] - way.heights[i]) / maxf(way.line[i].distance_to(way.line[i + 1]), 0.1)
		if rise > steepest:
			steepest = rise
			steepest_at = way.line[i]
	_check("the path can be walked", steepest < 0.6, "steepest %.0f %% at %.0f, %.0f" % [steepest * 100.0, steepest_at.x, steepest_at.y])
	print("bench view test %s: %d failure(s)" % [place, _failures])
	get_tree().quit(1 if _failures > 0 else 0)


## Degrees up and metres away of the highest land in this direction.
func _skyline(turn: float) -> Vector2:
	var way: Vector2 = BenchCard.towards(turn)
	var best := Vector2(-90.0, 0.0)
	var far: float = 40.0
	while far < reach:
		var up: float = _up(way, far)
		if up > best.x:
			best = Vector2(up, far)
		far += maxf(6.0, far * 0.002)
	return best


func _up(way: Vector2, far: float) -> float:
	return rad_to_deg(atan2(_shape.compute_height(_eye.x + way.x * far, _eye.z + way.y * far) - _eye.y - far * far * TrueShape.DROP, far))


func _sees_water(turn: float) -> bool:
	var way: Vector2 = BenchCard.towards(turn)
	var highest: float = -90.0
	var far: float = 20.0
	while far < 9000.0:
		var up: float = _up(way, far)
		var at: Vector2 = _shape.to_swiss(_eye.x + way.x * far, _eye.z + way.y * far)
		if up >= highest and _shape.land.is_lake(at.x, at.y):
			return true
		highest = maxf(highest, up)
		far += maxf(5.0, far * 0.004)
	return false


func _check(what: String, passed: bool, detail: String) -> void:
	_failures += int(not passed)
	print("%s  %s: %s" % ["ok  " if passed else "FAIL", what, detail])
