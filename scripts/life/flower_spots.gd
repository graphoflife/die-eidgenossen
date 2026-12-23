class_name FlowerSpots
extends RefCounted
## Heads of real flowers near the viewer, read from the Flowers node, so that
## butterflies and bees sit on what one can see.

const REACH: float = 42.0
## Looks again after so many metres, or when new flowers were planted.
const LOOK_AGAIN: float = 12.0
const PAUSE_MSEC: int = 700

var heads := PackedVector3Array()
var _read_at := Vector3.INF
var _read_cells: int = -1
var _next_look: int = 0
var _flowers: Node


func _init(flowers: Node) -> void:
	_flowers = flowers


func refresh(eye: Vector3) -> void:
	if _flowers == null or Time.get_ticks_msec() < _next_look:
		return
	var cells: Dictionary[int, PackedVector3Array] = _flowers.blossoms
	if cells.size() == _read_cells and eye.distance_squared_to(_read_at) < LOOK_AGAIN * LOOK_AGAIN:
		return
	_next_look = Time.get_ticks_msec() + PAUSE_MSEC
	_read_at = eye
	_read_cells = cells.size()
	heads.clear()
	for places: PackedVector3Array in cells.values():
		if places[0].distance_squared_to(eye) > (REACH + 46.0) * (REACH + 46.0):
			continue
		for head: Vector3 in places:
			if head.distance_squared_to(eye) < REACH * REACH:
				heads.append(head)


## A flower at most `reach` metres away, or INF.
func near(at: Vector3, reach: float) -> Vector3:
	if heads.is_empty():
		return Vector3.INF
	for i: int in 12:
		var head: Vector3 = heads[randi() % heads.size()]
		if head.distance_squared_to(at) < reach * reach:
			return head
	return Vector3.INF
