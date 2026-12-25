extends Node
## Open tools/view_test_pilatus.tscn or view_test_rigi.tscn and press F6.
## Compares the view from a place on the big map with the real one: do known
## summits stand in the right direction and at the right height above the horizon?

@export var place: StringName = &"pilatus"
## Largest error allowed, degrees. The moon is half a degree wide.
@export var allowed_degrees: float = 0.3

## Swiss coordinates LV03, worked out from the published latitude and longitude, and heights.
const TOPS: Dictionary = {"Jungfrau": [640195, 154076, 4158], "Titlis": [676291, 180570, 3238], "Rigi": [679518, 212267, 1797],
	"Pilatus": [661075, 202850, 2128], "Stanserhorn": [668664, 198050, 1898], "Saentis": [744180, 234915, 2502]}
## Points in lakes, and points on land beside them.
const WATER: Array[Vector2] = [Vector2(670000, 209200), Vector2(680500, 217000), Vector2(659300, 191000), Vector2(622000, 172000)]
const LAND: Array[Vector2] = [Vector2(666000, 211000), Vector2(702400, 219600), Vector2(666150, 157550), Vector2(655000, 230000)]

var _failures: int = 0
var _shape: TrueShape


func _ready() -> void:
	TerrainShape.use(place)
	_shape = TerrainShape.shared()
	var eye: Vector3 = _shape.on_ground(_shape.lookout, 1.6)
	var net := FarLand.new()
	for top: String in TOPS:
		var it: Array = TOPS[top]
		var real: Vector2 = _shape.from_swiss(Vector2(it[0], it[1])) - Vector2(eye.x, eye.z)
		var far: float = real.length()
		if far < 1000.0:
			continue
		var best := Vector3(0, -INF, 0)
		var cell: float = net.finest_cell
		while maxf(absf(real.x), absf(real.y)) > net.cells * cell * 0.5:
			cell *= 2.0
		# The highest point of the drawn net near the summit.
		var middle: Vector2 = ((real + Vector2(eye.x, eye.z)) / cell).round()
		var around: int = ceili(600.0 / cell)
		for dz: int in range(-around, around + 1):
			for dx: int in range(-around, around + 1):
				var at: Vector2 = (middle + Vector2(dx, dz)) * cell
				var y: float = _shape.land.height_at(_shape.zero.x + at.x, _shape.zero.y - at.y)
				if y > best.y:
					best = Vector3(at.x, y, at.y)
		var there := Vector2(best.x - eye.x, best.z - eye.z)
		var sea: float = eye.y + TrueShape.SEA_LEVEL_OF_ZERO
		var angle: float = _above(best.y - sea, there.length())
		var true_angle: float = _above(it[2] - sea, far)
		var aside: float = rad_to_deg(absf(there.angle_to(real)))
		_check("%s stands where it should" % top, absf(angle - true_angle) < allowed_degrees and aside < allowed_degrees + rad_to_deg(cell / far),
				"%.2f° too %s, %.2f° aside, %.0f km away" % [absf(angle - true_angle), "high" if angle > true_angle else "low", aside, far / 1000.0])
	for at: Vector2 in WATER:
		_check("water at %s" % at, _shape.land.is_lake(at.x, at.y), "")
	for at: Vector2 in LAND:
		_check("land at %s" % at, not _shape.land.is_lake(at.x, at.y), "")
	_test_seam()
	net.free()
	print("view test %s: %d failure(s)" % [place, _failures])
	get_tree().quit(1 if _failures > 0 else 0)


## The ground of the place and the far land must meet at the border.
func _test_seam() -> void:
	var worst: float = 0.0
	var where := Vector2.ZERO
	for i: int in 257:
		var t: float = i * 4.0 - TerrainShape.HALF
		for at: Vector2 in [Vector2(t, -512), Vector2(t, 512), Vector2(-512, t), Vector2(512, t)]:
			# The bed of a lake is dug out on purpose, nobody sees it.
			if _shape.shores.has_lake and _shape.shores.lake_distance(at.x, at.y) < 5.0:
				continue
			var gap: float = absf(_shape.height_at(at.x, at.y) + TrueShape.SEA_LEVEL_OF_ZERO - _shape.land.smooth_height_at(_shape.zero.x + at.x, _shape.zero.y - at.y))
			if gap > worst:
				worst = gap
				where = at
	_check("no gap at the border", worst < 0.5, "at most %.2f m, at %s" % [worst, where])


func _above(high: float, far: float) -> float:
	return rad_to_deg(atan2(high - far * far * TrueShape.DROP, far))


func _check(what: String, passed: bool, detail: String) -> void:
	if not passed:
		_failures += 1
	print("%s  %s (%s)" % ["ok  " if passed else "FAIL", what, detail])
