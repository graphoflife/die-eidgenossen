extends SiteBuilder
## What people have put up on the land of a hamlet, see FarmRule: rail fences that keep the
## cattle out of the corn, and in summer the hay in heaps on the mown strips.

## So many of the points of a border from one post to the next: FieldMosaic.BORDER_STEP.
@export var points_per_rail: int = 2
## Share of the hay pieces where hay lies in heaps, and metres from one to the next.
@export var with_heaps: float = 0.55
@export var heap_gap: float = 6.5
## Free ground beside ways, houses and older fences, metres.
@export var beside_way: float = 1.5
@export var beside_house: float = 3.0
@export var beside_fence: float = 3.5

const SEED: int = 1478

var _mosaic: FieldMosaic
var _rng := RandomNumberGenerator.new()
var _heaps: Node3D


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	if _shape.hamlet == null or _shape.hamlet.mosaic == null:
		return
	_mosaic = _shape.hamlet.mosaic
	_rng.seed = SEED
	for pair: Vector2i in _mosaic.fenced:
		_fence(_mosaic.border_line(pair))
	show_all()
	_heaps = Node3D.new()
	add_child(_heaps)
	# Close by with loose stalks, from further away only the mound.
	var near_mesh: ArrayMesh = _heap_mesh(16)
	var far_mesh: ArrayMesh = _heap_mesh(0)
	for i: int in _mosaic.count():
		if _mosaic.kinds[i] == FieldMosaic.Kind.HAY and _rng.randf() < with_heaps:
			var heaps: Array[Transform3D] = _heap_up(i)
			if not heaps.is_empty():
				_show_heaps(i, heaps, near_mesh, 0.0, detail_reach)
				_show_heaps(i, heaps, far_mesh, detail_reach, reach)
	Ahead.listen(Season.changed, _show_for)
	_show_for(Season.current)


func _fence(line: PackedVector2Array) -> void:
	for k: int in range(0, line.size() - points_per_rail, points_per_rail):
		var from: Vector2 = line[k]
		var to: Vector2 = line[k + points_per_rail]
		# Ways go through; where two borders meet the next fence takes over.
		if from.distance_to(to) < points_per_rail * FieldMosaic.BORDER_STEP * 1.6 and _is_free(from, beside_way) and _is_free(to, beside_way) and _is_free((from + to) * 0.5, beside_way):
			YardParts.rails(at((from + to) * 0.5), from, to)


## Seen from the middle of the piece.
func _heap_up(piece: int) -> Array[Transform3D]:
	var heaps: Array[Transform3D] = []
	var middle: Vector3 = _shape.on_ground(_mosaic.spots[piece])
	var along: Vector2 = _mosaic.strips_along(piece)
	for row: int in range(-6, 7):
		for column: int in range(-6, 7):
			var spot: Vector2 = _mosaic.spots[piece] + (along * row + along.orthogonal() * column) * heap_gap + Vector2(_rng.randfn(0.0, 0.5), _rng.randfn(0.0, 0.5))
			var here: Vector3 = _mosaic.nearest_two(spot)
			var strip: Vector2 = _mosaic.hay_strip(piece, spot)
			var big: float = _rng.randf_range(0.55, 0.85)
			if int(here.x) == piece and here.z > 3.0 and strip.y > 1.6 and _mosaic.hay_tone(piece, strip.x) == 1.0 and _is_free(spot, 2.0):
				heaps.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * big), _shape.on_ground(spot) - middle))
	return heaps


func _heap_mesh(loose: int) -> ArrayMesh:
	var sketch := MeshSketch.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	StreetProps.hay(sketch, Transform3D.IDENTITY, rng, 1.0, loose)
	return sketch.commit()


func _show_heaps(piece: int, heaps: Array[Transform3D], mesh: ArrayMesh, from: float, to: float) -> void:
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.mesh = mesh
	all.instance_count = heaps.size()
	for i: int in heaps.size():
		all.set_instance_transform(i, heaps[i])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = all
	instance.material_override = BuildingParts.material()
	instance.position = _shape.on_ground(_mosaic.spots[piece])
	instance.visibility_range_begin = from
	instance.visibility_range_end = to
	_heaps.add_child(instance)


func _show_for(season: StringName) -> void:
	_heaps.visible = season == &"summer"


func _is_free(spot: Vector2, margin: float) -> bool:
	if maxf(absf(spot.x), absf(spot.y)) > TerrainShape.HALF - 6.0 or _shape.trodden_distance(spot.x, spot.y) < margin or _shape.building_distance(spot.x, spot.y) < beside_house \
			or _shape.is_wet(spot.x, spot.y, 0.6) or _shape.forest_at(spot.x, spot.y, _shape.height_at(spot.x, spot.y)) > 0.5:
		return false
	for fence: PackedVector2Array in _shape.hamlet.fences:
		for k: int in fence.size() - 1:
			if Geometry2D.get_closest_point_to_segment(spot, fence[k], fence[k + 1]).distance_to(spot) < beside_fence:
				return false
	return true
