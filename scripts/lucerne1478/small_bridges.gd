extends Node3D
## Wooden bridges wherever a street or road crosses a ditch or the brook. The
## places are found by walking along every way; the bridges come from the building kit.

@export var shortest: float = 2.5
@export var narrowest: float = 2.6
## The deck ends where the land is so far from the water, behind the paving of the walls.
@export var on_land: float = 2.0
@export var farthest: float = 7.0

var _shape: Lucerne1478Shape = TerrainShape.shared()


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	for way: GradedWay in _shape.ways:
		var first: int = -1
		for i: int in way.line.size():
			var wet: bool = _dryness(way.line[i]) < 0.7
			if wet and first < 0:
				first = i
			elif not wet and first >= 0:
				_cross(way, maxi(first, 1), i)
				first = -1
		# A way may begin or end at the edge of a ditch.
		if first >= 0:
			_cross(way, maxi(first, 1), way.line.size() - 1)


func _dryness(at: Vector2) -> float:
	return minf(_shape.lake_distance(at.x, at.y), _shape.shores.river_at(at.x, at.y).x)


func _cross(way: GradedWay, first: int, last: int) -> void:
	var from: Vector2 = way.line[first - 1]
	var to: Vector2 = way.line[last]
	if from.distance_to(to) < shortest:
		return
	var start: Vector2 = _firm(from, (from - way.line[first]).normalized())
	var end: Vector2 = _firm(to, (to - way.line[last - 1]).normalized())
	# A street that only touches the bank of the river needs no bridge.
	if minf(_dryness(start), _dryness(end)) < on_land * 0.5:
		return
	var course := PackedVector2Array([start])
	course.append_array(way.line.slice(first - 1, last + 1))
	course.append(end)
	var bridge := KitBridge.new(course, maxf(way.half * 2.0 + 0.6, narrowest), func(at: Vector2) -> float: return _shape.height_at(at.x, at.y))
	var middle: Vector2 = (from + to) * 0.5
	var piece := KitPiece.new(Vector3(middle.x, 0.0, middle.y))
	bridge.draw(piece)
	for node: Node3D in piece.nodes():
		add_child(node)


func _firm(at: Vector2, out: Vector2) -> Vector2:
	var walked: float = 0.0
	while _dryness(at) < on_land and walked < farthest:
		at += out * 0.25
		walked += 0.25
	return at
