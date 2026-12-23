class_name Ear
extends RefCounted
## What surrounds the listener: walls, a roof, trees. Felt with one short ray
## after the other and shared by all sounds of the soundscape.

## Seconds between two rays.
const PAUSE: float = 0.045
const WALL_REACH: float = 13.0
const ROOF_REACH: float = 9.0
const FEELERS: int = 6

var shape: TerrainShape = TerrainShape.shared()
var at := Vector3.ZERO
## 0 = under the open sky, 1 = in a room.
var inside: float = 0.0
## 1 = something keeps the rain off: eaves, a covered bridge, a room.
var cover: float = 0.0
## 1 = walls all around, as in a narrow street.
var walls: float = 0.0
## 0-1, how thick the forest stands here.
var woods: float = 0.0

var _wait: float = 0.0
var _turn: float = 0.0
var _feeler: int = 0
var _felt := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
var _covered: float = 0.0
var _walled: float = 0.0
var _query := PhysicsRayQueryParameters3D.new()


func listen(from: Node3D, delta: float) -> bool:
	var camera: Camera3D = from.get_viewport().get_camera_3d()
	if camera == null:
		return false
	at = camera.global_position
	_wait -= delta
	if _wait <= 0.0:
		_wait = PAUSE
		_feel(from.get_world_3d().direct_space_state)
	var blend: float = 1.0 - exp(-3.0 * delta)
	cover = lerpf(cover, maxf(_covered, inside), blend)
	walls = lerpf(walls, _walled, blend)
	return true


## One ray at a time, so no single frame has to wait for all of them.
func _feel(space: PhysicsDirectSpaceState3D) -> void:
	_feeler = (_feeler + 1) % (FEELERS + 1)
	if _feeler == FEELERS:
		woods = shape.forest_at(at.x, at.z, at.y)
		_covered = 1.0 if _hits(space, Vector3.UP * ROOF_REACH) else 0.0
		_turn += 0.4  # other directions next time
		return
	var angle: float = _turn + TAU * _feeler / FEELERS
	_felt[_feeler] = 1.0 if _hits(space, Vector3(cos(angle), 0.12, sin(angle)) * WALL_REACH) else 0.0
	_walled = 0.0
	for wall: float in _felt:
		_walled += wall / FEELERS


func _hits(space: PhysicsDirectSpaceState3D, way: Vector3) -> bool:
	_query.from = at
	_query.to = at + way
	return not space.intersect_ray(_query).is_empty()
