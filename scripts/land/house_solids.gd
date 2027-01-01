class_name HouseSolids
extends StaticBody3D
## The real houses close to whoever walks, drives or flies low, as boxes with their roofs: nobody and no camera goes
## through them. Hangs below HouseTiles.

## So far around, metres; looked for anew after so many metres.
@export var within: float = 110.0
@export var renews_after: float = 14.0
## Nobody higher over the ground than this needs any.
@export var low: float = 90.0

## [tile, number] would make a poor key: the spot in quarters of a metre.
var _shapes: Dictionary[Vector2i, Array] = {}
var _looked_at := Vector3.INF
var _wait: int = 0


func follow(at: Vector3, tiles: HouseTiles) -> void:
	_wait += 1
	var here: Vector3 = at - tiles.global_position
	# Now and then again: a square may have been built meanwhile.
	if here.distance_to(_looked_at) < renews_after and _wait < 60:
		return
	_wait = 0
	_looked_at = here
	var wanted: Dictionary[Vector2i, bool] = {}
	if at.y - tiles.shape.height_at(here.x, here.z) < low:
		var who: Array[Array] = []
		var places: Array[Transform3D] = tiles.near(Vector2(at.x, at.z), within, who)
		for i: int in places.size():
			var spot := Vector2i((Vector2(places[i].origin.x - tiles.global_position.x, places[i].origin.z - tiles.global_position.z) * 4.0).round())
			wanted[spot] = true
			if not _shapes.has(spot):
				places[i].origin -= tiles.global_position
				_put(spot, places[i], HouseLooks.look_of(who[i][0], who[i][1]))
	for old: Vector2i in _shapes.keys():
		if not wanted.has(old):
			for one: CollisionShape3D in _shapes[old]:
				one.queue_free()
			_shapes.erase(old)


func _put(spot: Vector2i, house: Transform3D, look: HouseLooks.Look) -> void:
	var size: Vector3 = house.basis.get_scale()
	var eaves: float = HouseLooks.EAVES[look]
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, size.y * eaves, size.z)
	var turn: Basis = house.basis.orthonormalized()
	_shapes[spot] = [_solid(box, Transform3D(turn, house.origin + Vector3.UP * size.y * eaves * 0.5))]
	if eaves < 1.0:
		var roof := ConvexPolygonShape3D.new()
		var corners := PackedVector3Array()
		for end: float in [-0.5, 0.5]:
			for side: float in [-0.5, 0.5]:
				corners.append(Vector3(side, eaves, end) * size)
			corners.append(Vector3(0.0, 1.0, 0.0 if look == HouseLooks.Look.SPIRE else end) * size)
		roof.points = corners
		_shapes[spot].append(_solid(roof, Transform3D(turn, house.origin)))


func _solid(form: Shape3D, where: Transform3D) -> CollisionShape3D:
	var solid := CollisionShape3D.new()
	solid.shape = form
	solid.transform = where
	add_child(solid)
	return solid
