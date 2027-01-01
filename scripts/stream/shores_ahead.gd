class_name ShoresAhead
extends RefCounted
## Works out the lakes and rivers around the next zero on another core. Near a lake that takes
## 20 to 30 milliseconds, more than a whole picture has.

var _land: SwissLand
var _zero := Vector2.INF
var _task: int = -1
var _shores: ShoreMap


## The shores of this land around zero, or null while they are being worked out: ask again in a moment.
func ask(land: SwissLand, zero: Vector2) -> ShoreMap:
	if land != _land or zero != _zero:
		forget()
		_land = land
		_zero = zero
		if Ahead.side_by_side:
			_task = WorkerThreadPool.add_task(_work.bind(land, zero), false, "shores ahead")
		else:
			_work(land, zero)
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return null
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	return _shores


## Also before the end of the game: no core may still be at work.
func forget() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	_zero = Vector2.INF
	_shores = null


func _work(land: SwissLand, zero: Vector2) -> void:
	_shores = ShoreMap.new(land, zero)
