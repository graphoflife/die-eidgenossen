class_name CheckCorners
extends RefCounted
## Houses that float or are sunk, and solid things that hang in the air.

const HANGS: float = 0.25
const SUNK: float = 0.45               ## ground above the doorstep at a front corner
const HIGH_DOOR: float = 0.45          ## doorstep above the street
const TALLEST: float = 2.2             ## higher up nobody bumps into it

var _check: Node
var _shape: TerrainShape


func _init(check: Node) -> void:
	_check = check
	_shape = check.shape()


func run() -> void:
	var houses: Array[Dictionary] = _shape.houses()
	for house: Dictionary in houses:
		_house(house)
	print("%d houses looked at" % houses.size())
	var boxes: int = 0
	for body: Node in _check.world().find_children("*", "StaticBody3D", true, false):
		if (body as StaticBody3D).collision_layer & 1 and not body.get_parent().name in [&"Terrain", &"Forest", &"Rocks"]:
			boxes += _boxes(body)
	print("%d solid boxes looked at" % boxes)


func _house(house: Dictionary) -> void:
	var size: Vector2 = house.size
	var turn := Basis(Vector3.UP, house.facing)
	var middle := Vector3(house.at.x, 0, house.at.y)
	for side: int in 4:
		if house.sides[side] == LucernePlan.Side.COVERED:
			continue
		var out: Vector3 = turn * [Vector3.BACK, Vector3.FORWARD, Vector3.LEFT, Vector3.RIGHT][side]
		var along: Vector3 = out.cross(Vector3.UP)
		var half := Vector2(size.x, size.y) * 0.5 if side < 2 else Vector2(size.y, size.x) * 0.5
		for part: float in [-0.92, -0.45, 0.0, 0.45, 0.92]:
			var spot: Vector3 = middle + along * half.x * part + out * half.y
			var outside: Vector3 = spot + out * 0.7
			var ground: float = _shape.height_at(outside.x, outside.z)
			if _check.is_wet(Vector2(outside.x, outside.z)):
				continue
			var from := Vector3(outside.x, ground + 0.12, outside.z)
			for seen: bool in [true, false]:
				if _check.ray(from, from - out * (3.2 if house.arcade else 1.3), seen).is_empty() and not _check.is_inside(from):
					_check.found().add("house floats, %s" % ("seen" if seen else "one walks below"), "houses", spot + Vector3.UP * ground)
	var ground_at: PackedFloat32Array = house.ground
	if maxf(ground_at[0], ground_at[1]) > SUNK:
		_check.found().add("front is sunk", "houses", middle, maxf(ground_at[0], ground_at[1]))
	var before: Vector3 = middle + turn.z * (size.y * 0.5 + 1.2)
	var door: float = house.foot if house.has("foot") else _shape.height_at(before.x, before.z)
	if door - _shape.height_at(before.x, before.z) > HIGH_DOOR:
		_check.found().add("door too high", "houses", middle, door - _shape.height_at(before.x, before.z))


## Nothing below a solid box although it is low enough to be bumped into.
func _boxes(body: StaticBody3D) -> int:
	var count: int = 0
	for holder: int in body.get_shape_owners():
		var stands: Transform3D = body.global_transform * body.shape_owner_get_transform(holder)
		for i: int in body.shape_owner_get_shape_count(holder):
			var box := body.shape_owner_get_shape(holder, i) as BoxShape3D
			if box == null:
				continue
			count += 1
			var bottom: float = INF
			var top: float = -INF
			var hangs: float = INF
			for k: int in 8:
				var corner: Vector3 = stands * (box.size * 0.5 * Vector3(1 if k & 1 else -1, 1 if k & 2 else -1, 1 if k & 4 else -1))
				bottom = minf(bottom, corner.y)
				top = maxf(top, corner.y)
				hangs = minf(hangs, corner.y - _shape.height_at(corner.x, corner.z))
			var middle: Vector3 = stands.origin
			var ground: float = _shape.height_at(middle.x, middle.z)
			hangs = minf(hangs, bottom - ground)
			if hangs > HANGS and bottom - ground < TALLEST and not _check.is_wet(Vector2(middle.x, middle.z)):
				var below: Dictionary = _check.ray(Vector3(middle.x, bottom + 0.05, middle.z), Vector3(middle.x, bottom - HANGS, middle.z), false)
				if below.is_empty():
					_check.found().add("hangs in the air", VisibleCopy.owner_of(body), middle, hangs)
	return count
