extends "res://tools/hook_test.gd"
## Open tools/work_test_head.tscn and press F6; also with --headless --fixed-fps 60. While felling and at the rock
## neither shaft nor iron nor hands go into head, hair or hat: lifting, striking, coming free, resting.

@export var blows: int = 2
## Lane, tool, where one stands.
@export var scenes: Array[Array] = [[&"felling", &"axe", Vector3(0.0, 0, -8.6)], [&"rock", &"pickaxe", Vector3(-1.8, 0, -6.2)]]
## The outline of what the tool consists of: from, to, radius.
const LINES: Dictionary[StringName, Array] = {
	&"axe": [["shaft", Vector3(0, -0.20, 0), Vector3(0, 0.76, 0), 0.018], ["iron", Vector3(0, 0.462, -0.232), Vector3(0, 0.642, -0.282), 0.002], ["iron", Vector3(0, 0.642, -0.282), Vector3(0, 0.822, -0.232), 0.002],
		["iron", Vector3(0, 0.606, -0.035), Vector3(0, 0.462, -0.232), 0.012], ["iron", Vector3(0, 0.66, 0), Vector3(0, 0.66, 0.085), 0.040]],
	&"pickaxe": [["shaft", Vector3(0, -0.20, 0), Vector3(0, 0.71, 0), 0.020], ["iron", Vector3(0, 0.626, 0), Vector3(0, 0.590, -0.240), 0.030], ["iron", Vector3(0, 0.590, -0.240), Vector3(0, 0.510, -0.380), 0.010],
		["iron", Vector3(0, 0.626, 0), Vector3(0, 0.592, 0.215), 0.030], ["iron", Vector3(0, 0.592, 0.215), Vector3(0, 0.556, 0.285), 0.010]]}

var _room: HeadRoom
var _tool: StringName
var _measures: bool = false
var _picture: int = 0
var _least: Dictionary = {}
var _when: Dictionary = {}


func _run() -> void:
	# After everybody else in the same picture.
	process_priority = 1000
	var figure: Figure = _player.get_node(^"Body")
	for one: Array in scenes:
		_hall.go_to(one[0])
		await _wait(1.2)
		_lane = _hall.lane(one[0])
		_lane.put_back()
		await _wait(0.5)
		_player.put_at(_lane.to_global(one[2]), 0.0)
		_rig.set("yaw", 0.0)
		_player.gear.draw()
		await _wait(1.0)
		_room = HeadRoom.new(figure)
		_tool = one[1]
		_least = {}
		_measures = true
		for blow: int in blows:
			_picture = 0
			Input.action_press(&"use")
			await _wait(0.1)
			Input.action_release(&"use")
			await _wait(1.6)
		_measures = false
		for part: String in _least:
			_check("%s: %s beside the head" % [_tool, part], _least[part] > 0.0, "%.3f m, least in picture %d" % [_least[part], _when[part]])
		_player.put_away()
		await _wait(0.3)


func _process(_delta: float) -> void:
	if not _measures:
		return
	_picture += 1
	var into: Transform3D = Smooth.seen(_player.get_node(^"Body")).affine_inverse() * (_player.skill.get(&"_model") as Node3D).global_transform
	for line: Array in LINES[_tool]:
		_note(line[0], _room.outside_line(into * (line[1] as Vector3), into * (line[2] as Vector3), line[3]))
	_note("right hand", _room.outside_all(_room.hand, 3))
	_note("left hand", _room.outside_all(_room.left_hand, 3))


func _note(part: String, far: float) -> void:
	if far < _least.get(part, INF):
		_least[part] = far
		_when[part] = _picture
