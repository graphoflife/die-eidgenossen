class_name BlastWork
extends Node
## What a burst has to do, spread over a few pictures: the nearest first, so it
## runs outwards like a wave, and no picture has to wait for all of it.

## At least one thing each picture, then only as long as this, milliseconds.
const BUDGET: float = 5.0

var _jobs: Array[Callable] = []


func add(job: Callable) -> void:
	_jobs.append(job)


func _process(_delta: float) -> void:
	run()


func run() -> void:
	var start: int = Time.get_ticks_usec()
	while not _jobs.is_empty():
		(_jobs.pop_front() as Callable).call()
		if Time.get_ticks_usec() - start > BUDGET * 1000.0:
			break
	if _jobs.is_empty():
		queue_free()
