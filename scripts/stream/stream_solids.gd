class_name StreamSolids
extends StaticBody3D
## The simple houses and trunks close to whoever walks, drives or flies low where no place
## stands: as boxes and posts, so that nobody and no camera goes through them.
## Hangs below WorldStream and goes in the moment the real place is seen.

## So far around, metres; looked for anew after so many metres.
@export var houses_within: float = 110.0
@export var trees_within: float = 60.0
@export var renews_after: float = 14.0
## Nobody higher than this needs any.
@export var low: float = 70.0

## Shares of the height of a house, see _house() in far_towns.gd.
const EAVES: float = 0.58
const LOW: float = 0.53
## Key of the roof beside that of its house.
const ROOF := Vector2i(0, 1 << 24)
const TRUNK := Vector2(0.35, 9.0)  # radius, height

var _shapes: Dictionary[Vector2i, CollisionShape3D] = {}
var _looked_at := Vector2.INF
var _trunk := CylinderShape3D.new()


func _init() -> void:
	_trunk.radius = TRUNK.x
	_trunk.height = TRUNK.y


func follow(at: Vector3, land: TrueShape, squares: StreamSquares, towns: Array[Transform3D]) -> void:
	_looked_at = Vector2(at.x, at.z)
	var wanted: Dictionary[Vector2i, bool] = {}
	for house: Transform3D in towns:
		var size := house.basis.get_scale()
		# Walls up to the eaves, and the roof as far_towns.gd draws it.
		var box: Vector2i = _key(Vector2(house.origin.x, house.origin.z))
		var roof: Vector2i = box + ROOF
		wanted[box] = true
		wanted[roof] = true
		if not _shapes.has(box):
			var form := BoxShape3D.new()
			form.size = Vector3(size.x, size.y * EAVES, size.z)
			_put(box, form, Transform3D(house.basis.orthonormalized(), house.origin + Vector3.UP * size.y * EAVES * 0.5))
			var gable := ConvexPolygonShape3D.new()
			var corners := PackedVector3Array()
			for end: float in [-0.56, 0.56]:
				corners.append_array([Vector3(-0.56, LOW, end) * size, Vector3(0.56, LOW, end) * size, Vector3(0.0, 1.02, end) * size])
			gable.points = corners
			_put(roof, gable, Transform3D(house.basis.orthonormalized(), house.origin))
	for tree: Vector2 in squares.trees_near(_looked_at, trees_within):
		var post: Vector2i = _key(tree)
		wanted[post] = true
		if not _shapes.has(post):
			_put(post, _trunk, Transform3D(Basis.IDENTITY, Vector3(tree.x, land.height_at(tree.x, tree.y) + TRUNK.y * 0.5 - 1.0, tree.y)))
	for old: Vector2i in _shapes.keys():
		if not wanted.has(old):
			_shapes[old].queue_free()
			_shapes.erase(old)


func is_due(at: Vector3, over: float) -> bool:
	return over < low and Vector2(at.x, at.z).distance_to(_looked_at) > renews_after


## Zero has moved: everything goes, and is found again.
func clear() -> void:
	_looked_at = Vector2.INF
	for one: Vector2i in _shapes:
		_shapes[one].queue_free()
	_shapes.clear()


func _put(key: Vector2i, form: Shape3D, where: Transform3D) -> void:
	var solid := CollisionShape3D.new()
	solid.shape = form
	solid.transform = where
	add_child(solid)
	_shapes[key] = solid


static func _key(at: Vector2) -> Vector2i:
	return Vector2i((at * 4.0).round())
