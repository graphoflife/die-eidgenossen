class_name LogPiece
extends Node3D
## A length of a felled trunk that can be dragged and slides. It stands along
## its own y axis, with the thick end at the origin.

const GROUP: StringName = &"logs"

var length: float = 4.0
var thick: float = 0.25
var thin: float = 0.2
## Somebody or something moves it now.
var moving: bool = false

## What is needed to put it here again, see LandTraces; empty = not kept.
var memory: Dictionary = {}

var _body := StaticBody3D.new()


## picture: the wood, already in its place in the world.
func _init(picture: Node3D, from: Vector3, to: Vector3, radius_butt: float, radius_end: float) -> void:
	add_to_group(GROUP)
	length = from.distance_to(to)
	thick = radius_butt
	thin = radius_end
	transform = frame(from, to)
	picture.transform = transform.affine_inverse() * picture.transform
	add_child(picture)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = (thick + thin) * 0.5
	capsule.height = length
	shape.shape = capsule
	shape.position.y = length * 0.5
	_body.add_child(shape)
	add_child(_body)


## The same log again. Its wood is drawn anew from the tree it came from.
static func from_memory(data: Dictionary) -> LogPiece:
	var cuts: Array[CutTrunk.Cut] = []
	for cut: Array in data.cuts:
		cuts.append(CutTrunk.Cut.from_data(cut))
	var picture := MultiMeshInstance3D.new()
	FallingTree.show_wood(picture, CutTrunk.new(TreeKinds.near_arrays(data.kind)).draw(data.from, data.to, cuts, 0, 4), data.custom)
	var at: Transform3D = data.at
	var piece := LogPiece.new(picture, at.origin, at * Vector3(0, data.length, 0), data.thick, data.thin)
	piece.transform = at
	picture.transform = data.picture
	piece.memory = data
	return piece


## A log on its way counts as lying where it was before.
func _exit_tree() -> void:
	if not moving and not memory.is_empty():
		memory.at = global_transform


static func frame(from: Vector3, to: Vector3) -> Transform3D:
	var y: Vector3 = (to - from).normalized()
	var x: Vector3 = y.cross(Vector3.UP).normalized() if absf(y.y) < 0.98 else Vector3.RIGHT
	return Transform3D(Basis(x, y, x.cross(y)), from)


## Lays the log from here to there; its length stays.
func lay(from: Vector3, to: Vector3) -> void:
	global_transform = frame(from, to)


func butt() -> Vector3:
	return global_position


func end() -> Vector3:
	return global_position + global_basis.y * length


func set_moving(now: bool) -> void:
	if now and not moving and not memory.is_empty():
		memory.at = global_transform
	moving = now
	(_body.get_child(0) as CollisionShape3D).set_deferred(&"disabled", now)


func body() -> StaticBody3D:
	return _body
