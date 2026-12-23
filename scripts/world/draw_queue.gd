class_name DrawQueue
extends RefCounted
## Meshes that take several milliseconds to calculate are drawn on another
## processor core, one after the other. The old picture stays until the new one
## is ready, a few frames later. The owner calls step() in every frame.

class Job:
	var slot: StringName
	var work: Callable
	var show: Callable
	## Filled by the other core.
	var result: Array = []


var _waiting: Array[Job] = []
var _now: Job
var _task: int = -1


## work: returns the finished thing and must not touch the scene. show: gets it.
## A job that still waits is replaced by a newer one of the same slot.
func add(slot: StringName, work: Callable, show: Callable) -> void:
	drop(slot)
	var job := Job.new()
	job.slot = slot
	job.work = work
	job.show = show
	_waiting.append(job)
	_start()


func drop(slot: StringName) -> void:
	_waiting = _waiting.filter(func(it: Job) -> bool: return it.slot != slot)


func busy() -> bool:
	return _now != null or not _waiting.is_empty()


func step() -> void:
	if _now != null and WorkerThreadPool.is_task_completed(_task):
		_finish()


## The owner goes: nothing is shown any more.
func close() -> void:
	_waiting.clear()
	if _now != null:
		WorkerThreadPool.wait_for_task_completion(_task)
		_now = null


func _finish() -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	var done: Job = _now
	_now = null
	_start()
	done.show.call(done.result[0])


func _start() -> void:
	if _now != null or _waiting.is_empty():
		return
	_now = _waiting.pop_front()
	var job: Job = _now
	_task = WorkerThreadPool.add_task(func() -> void: job.result.append(job.work.call()), true, "draw tree")
