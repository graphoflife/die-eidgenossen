class_name Spare
extends RefCounted
## Something that takes long to make (a car, a person): one of it always lies
## ready, made on another core, so that "put back" does not halt the picture.
## In a lane: `var _cars := Spare.new(func() -> Node: return Car.new())`,
## `_cars.make()` in furnish(), `_cars.take()` where it is put up, and
## `_cars.drop()` on NOTIFICATION_PREDELETE.

var _how: Callable
var _ready_one: Node
var _task: int = -1


func _init(how: Callable) -> void:
	_how = how


## On whichever core one is.
func make() -> void:
	if is_instance_valid(_ready_one):
		return
	var made: Node = _how.call()
	Ahead.build(made)
	_ready_one = made


## Main thread only. The next one is begun at once.
func take() -> Node:
	_wait()
	make()
	var given: Node = _ready_one
	_ready_one = null
	_task = WorkerThreadPool.add_task(make, false, "spare of the lab")
	return given


func drop() -> void:
	_wait()
	if is_instance_valid(_ready_one):
		_ready_one.free()
	_ready_one = null


func _wait() -> void:
	if _task >= 0:
		Ahead.wait_for(_task)
		_task = -1
