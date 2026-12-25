class_name NearPart
extends Node3D
## Something that only exists while the player is about: built on another core
## when somebody comes, given back when they are far away.

var comes_at: float = 32.0
var goes_at: float = 48.0
## Makes the part, a Node3D that is not in the scene yet.
var make: Callable
var part: Node3D

const LOOK_EVERY: float = 0.25        ## seconds

var _task: int = -1
var _coming: Node3D
var _wait: float = 0.0


func _process(delta: float) -> void:
	if _task >= 0:
		if WorkerThreadPool.is_task_completed(_task):
			_take_in()
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = LOOK_EVERY
	var away: float = _nearest()
	if part == null and away < comes_at:
		_task = WorkerThreadPool.add_task(_build)
	elif part != null and away > goes_at:
		part.queue_free()
		part = null


## The player, or a camera that has gone ahead of them.
func _nearest() -> float:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	var camera: Camera3D = get_viewport().get_camera_3d()
	var away: float = INF
	if player != null:
		away = player.global_position.distance_to(global_position)
	if camera != null:
		away = minf(away, camera.global_position.distance_to(global_position))
	return away


func _build() -> void:
	_coming = make.call()
	Ahead.build(_coming)


func _take_in() -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	part = _coming
	_coming = null
	add_child(part)


func _exit_tree() -> void:
	if _task >= 0:
		Ahead.wait_for(_task)
		_task = -1
		_coming.free()
