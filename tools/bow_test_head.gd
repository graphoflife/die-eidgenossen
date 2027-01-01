extends "res://tools/bow_test.gd"
## Open tools/bow_test_head.tscn and press F6; also with --headless --fixed-fps 60. Hand, forearm, arrow and string
## of the bow, hand and stock of the crossbow never go into head, neck, hair or hat: while drawing, held, loosed and
## after it; level, up and down; standing, walking, aside and turning; man and woman with different things on the head.

@export var clear_by: float = 0.0
@export var every: int = 4
## Degrees.
@export var pitches: Array[float] = [0.0, 32.0, -32.0]
@export var weapons: Array[StringName] = [&"bow", &"crossbow"]
## Tells the outline of the head, for whoever sets the pose.
@export var tells_outline: bool = true

var _room: HeadRoom
var _figure: Figure
var _least: Dictionary = {}
var _when: Dictionary = {}


func _ready() -> void:
	Options.for_tools = true
	Options.bow_way = &"steady"
	HowTo.at_boards = false
	Device.kind = Device.Kind.PAD
	var lab: Node = (load("res://scenes/lab.tscn") as PackedScene).instantiate()
	add_child(lab)
	_player = lab.get_node(^"Player")
	_figure = _player.get_node(^"Body")
	await _wait(1.0)
	for who: Array in _people():
		_figure.wear(who[1])
		await _wait(0.3)
		_room = HeadRoom.new(_figure)
		if tells_outline:
			_tell(who[0])
		for id: StringName in weapons:
			await _person(who[0], id)
	print("bow test head: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _people() -> Array:
	var all: Array = []
	for one: Array in [["man with a hat", false, FigureLook.Headwear.FELT_HAT, 0.11], ["man with a hood", false, FigureLook.Headwear.HOOD, 0.11], ["man with an iron hat", false, FigureLook.Headwear.IRON_HAT, 0.05],
			["woman with long hair", true, FigureLook.Headwear.NONE, 0.45], ["woman with a veil", true, FigureLook.Headwear.VEIL, 0.3]]:
		var look: FigureLook = _figure.look.duplicate()
		look.woman = one[1]
		look.headwear = one[2]
		look.hair_length = one[3]
		all.append([one[0], look])
	return all


func _tell(who: String) -> void:
	for height: float in [1.50, 1.53, 1.56, 1.59, 1.62, 1.65]:
		print("      %s, height %.2f: neck to the right %.3f, behind %.3f; head to the right %.3f, half ahead %.3f, ahead %.3f, half back %.3f" % [who, height,
				_room.radius(FigureRig.NECK, height, 1, 0), _room.radius(FigureRig.NECK, height, 0, 1), _room.radius(FigureRig.HEAD, height, 1, 0),
				_room.radius(FigureRig.HEAD, height, 1, -1), _room.radius(FigureRig.HEAD, height, 0, -1), _room.radius(FigureRig.HEAD, height, 1, 1)])


func _person(who: String, id: StringName) -> void:
	_least = {}
	_when = {}
	for pitch: float in pitches:
		await _shot(id, "at %.0f degrees" % pitch, pitch, [], 0.0)
	await _shot(id, "walking", 0.0, [&"move_forward"], 0.0)
	await _shot(id, "aside", 0.0, [&"move_right"], 0.0)
	await _shot(id, "turning", 0.0, [], 1.6)
	for part: String in _least:
		_check("%s, %s: %s beside the head" % [who, id, part], _least[part] > clear_by, "%.3f m, least %s" % [_least[part], _when[part]])


func _shot(id: StringName, what: String, pitch: float, keys: Array, turns: float) -> void:
	var rig: Node3D = _player.get_node(^"CameraRig")
	_player.put_at(Vector3(14.0, 0.05, 8.0), 0.0)
	rig.set("yaw", 0.0)
	_player.gear.choose(id)
	if not _player.gear.drawn:
		_player.gear.draw()
	await _wait(0.4)
	for key: StringName in keys:
		Input.action_press(key)
	Input.action_press(&"use")
	var draws: int = 66 if id == &"bow" else 110
	for i: int in draws + (45 if id == &"bow" else 90):
		if i == draws:
			Input.action_release(&"use")
		rig.set("pitch", deg_to_rad(pitch))
		rig.set("yaw", float(rig.get("yaw")) + turns / 60.0)
		await get_tree().process_frame
		if i % every == 0:
			_look("%s, picture %d%s" % [what, i, " after the loose" if i >= draws else ""])
	Input.action_release(&"use")
	if id == &"crossbow":
		# The bolt must leave, or the next one starts wound.
		await _wait(0.1)
		Input.action_press(&"use")
		await _wait(0.1)
		Input.action_release(&"use")
	for key: StringName in keys:
		Input.action_release(key)
	await _wait(0.3)


func _look(when: String) -> void:
	var skill := _player.skill as Archery
	if skill == null:
		return
	_note("hand", _room.outside_all(_room.hand), when)
	_note("forearm", _room.outside_all(_room.forearm), when)
	for line: Array in skill.lines():
		_note(line[0], _room.outside_line(line[1], line[2], line[3]), when)


func _note(part: String, far: float, when: String) -> void:
	if far < _least.get(part, INF):
		_least[part] = far
		_when[part] = when
