extends Node3D
## Wooden bridges wherever a street or road crosses a ditch or the brook. The
## places are found by walking along every way.

@export var beyond: float = 1.6       ## the deck reaches so far over the bank
@export var shortest: float = 2.5
@export var reach: float = 260.0

var _shape: Lucerne1478Shape = TerrainShape.shared()
var _sketch := MeshSketch.new()
var _rng := RandomNumberGenerator.new()
var _body := StaticBody3D.new()


func _ready() -> void:
	_rng.seed = 11
	add_child(_body)
	for way: GradedWay in _shape.ways:
		var first: int = -1
		for i: int in way.line.size():
			var wet: bool = _is_wet(way.line[i])
			if wet and first < 0:
				first = i
			elif not wet and first >= 0:
				_cross_if_long(way, maxi(first, 1), i)
				first = -1
		# A way may begin or end at the edge of a ditch.
		if first >= 0:
			_cross_if_long(way, maxi(first, 1), way.line.size() - 1)
	BuildingParts.add_mesh(self, _sketch).visibility_range_end = reach


func _is_wet(at: Vector2) -> bool:
	return minf(_shape.lake_distance(at.x, at.y), _shape.shores.river_at(at.x, at.y).x) < 0.7


func _cross_if_long(way: GradedWay, first: int, last: int) -> void:
	if way.line[first - 1].distance_to(way.line[last]) > shortest:
		_cross(way, first, last)


func _cross(way: GradedWay, first: int, last: int) -> void:
	var out: Vector2 = (way.line[last] - way.line[first - 1]).normalized()
	var from: Vector2 = way.line[first - 1] - out * beyond
	var to: Vector2 = way.line[last] + out * beyond
	var a: Vector3 = _shape.on_ground(from, 0.06)
	var b: Vector3 = _shape.on_ground(to, 0.06)
	var turn := Basis.looking_at(b - a)
	var long: float = a.distance_to(b)
	var wide: float = maxf(way.half * 2.0, 2.6)
	var boards: int = int(long / 0.34)
	for i: int in boards:
		_sketch.box(a.lerp(b, (i + 0.5) / boards) - Vector3.UP * 0.05, Vector3(wide, 0.10, long / boards - 0.02), BuildingParts.shade(BuildingParts.OLD_LOG, _rng, 0.25), turn)
	BuildingParts.add_box(_body, (a + b) * 0.5 - Vector3.UP * 0.15, Vector3(wide, 0.3, long), turn)
	for end: Array in [[a, a - b], [b, b - a]]:
		var ramp: Array = CoveredBridge.ramp_down(end[0], end[1], wide)
		BuildingParts.add_box(_body, (ramp[0] as Transform3D).origin, ramp[1], (ramp[0] as Transform3D).basis)
	for side: float in [-1.0, 1.0]:
		var edge: Vector3 = turn.x * side * (wide * 0.5 - 0.05)
		_sketch.box((a + b) * 0.5 + edge - Vector3.UP * 0.26, Vector3(0.26, 0.3, long), TownParts.BEAM * 1.4, turn)
		_sketch.box((a + b) * 0.5 + edge + Vector3.UP * 1.0, Vector3(0.11, 0.11, long), BuildingParts.shade(BuildingParts.OLD_LOG, _rng), turn)
		BuildingParts.add_box(_body, (a + b) * 0.5 + edge + Vector3.UP * 0.55, Vector3(0.14, 1.1, long), turn)
		var posts: int = maxi(roundi(long / 2.2), 1)
		for i: int in posts + 1:
			var foot: Vector3 = a.lerp(b, float(i) / posts) + edge
			_sketch.stick(foot - Vector3.UP * 0.2, foot + Vector3.UP * 1.05, 0.07, 0.06, 5, BuildingParts.OLD_LOG)
			var bed: float = _shape.height_at(foot.x, foot.z)
			if bed < foot.y - 0.9:
				_sketch.stick(Vector3(foot.x, bed - 0.5, foot.z), foot - Vector3.UP * 0.3, 0.16, 0.14, 7, BuildingParts.shade(BuildingParts.OLD_LOG * 0.7, _rng))
