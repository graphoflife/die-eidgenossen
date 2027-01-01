class_name LateTowns
extends Node3D
## Near things first: the towns kilometres away do not hold up a place that is built below somebody who flies
## or falls. Those the flier has brought along stand on around it, without the houses inside the place, and
## its own ones are built on one core when everything else is there.

## The ones brought along.
var brought: StreamTowns
var _own: Node3D
var _task: int = -1


## own: the FarTowns of the place, not built yet.
func _init(own: Node3D) -> void:
	name = "LateTowns"
	_own = own


## In the frame of the change, when both have the same numbers already.
func begin(towns: StreamTowns, land: TrueShape) -> void:
	brought = towns
	brought.reparent(self)
	brought.leave_out(land.half)
	_own.set(&"shape", land)


## Somebody leaves before the own ones stand: these go along again.
func give_back() -> StreamTowns:
	_stop()
	var towns: StreamTowns = brought
	brought = null
	return towns


func _process(_delta: float) -> void:
	if _task < 0 and _own != null:
		_task = Ahead.add(Ahead.build.bind(_own), false, "far towns of the place")
	if _task < 0 or not WorkerThreadPool.is_task_completed(_task):
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	add_sibling(_own)
	_own = null
	# Some of those brought along may still be in work: the picture must not wait for them.
	name = "LateTownsGone"
	GentleEnd.let_go(self)


func _exit_tree() -> void:
	_stop()


func _stop() -> void:
	if _own != null:
		_own.set(&"stops", true)
	if _task >= 0:
		Ahead.wait_for(_task)
		_task = -1
	if _own != null:
		_own.free()
		_own = null
