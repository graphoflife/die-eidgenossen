class_name LaneEntry
extends RefCounted
## A finished lane comes into the scene piece by piece, a few milliseconds in every
## frame, so that nobody feels it who is trying something else meanwhile.

## Milliseconds of one frame. A single piece may take longer.
const BUDGET: float = 3.0

var lane: LabLane

## [parent, piece], in their order.
var _pieces: Array[Array] = []
var _entered: bool = false
var _worked: Array[bool] = []
## What the lane puts up by itself on entering, with the mode it had: it rests until all is there.
var _resting: Dictionary[Node, Node.ProcessMode] = {}


## The lane is built, and not in the scene yet.
func _init(what: LabLane) -> void:
	lane = what
	var loose: Node3D = lane._loose
	for piece: Node in lane.get_children():
		if piece != loose:
			_take_off(lane, piece)
	for piece: Node in loose.get_children():
		_take_off(loose, piece)


func _take_off(from: Node, piece: Node) -> void:
	from.remove_child(piece)
	_pieces.append([from, piece])


## One frame's share. True when the whole lane stands.
func go_on(hall: Node) -> bool:
	if not _entered:
		_enter(hall)
		return _pieces.is_empty()
	var began: int = Time.get_ticks_usec()
	while not _pieces.is_empty() and Time.get_ticks_usec() - began < BUDGET * 1000.0:
		_put_next()
	if _pieces.is_empty():
		_wake()
	return _pieces.is_empty()


## All the rest now: somebody goes there.
func finish(hall: Node) -> void:
	if not _entered:
		_enter(hall)
	while not _pieces.is_empty():
		_put_next()
	_wake()


## The hall goes away while pieces still lie about. The lane itself, once it is in the scene, goes with the hall.
func drop() -> void:
	for piece: Array in _pieces:
		(piece[1] as Node).free()
	_pieces.clear()


func _enter(hall: Node) -> void:
	_entered = true
	hall.add_child(lane)
	# It must not look for its things before they are there.
	_worked = [lane.is_processing(), lane.is_physics_processing()]
	lane.set_process(false)
	lane.set_physics_process(false)
	for one: Node in lane.get_children() + lane._loose.get_children():
		if one != lane._loose:
			_resting[one] = one.process_mode
			one.process_mode = Node.PROCESS_MODE_DISABLED


func _put_next() -> void:
	var piece: Array = _pieces.pop_front()
	(piece[0] as Node).add_child(piece[1] as Node)


func _wake() -> void:
	for one: Node in _resting:
		one.process_mode = _resting[one]
	_resting.clear()
	lane.set_process(_worked[0])
	lane.set_physics_process(_worked[1])
