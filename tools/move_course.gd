class_name MoveCourse
extends Node
## A course high above the lab with floor, slopes, stairs, kerb, wall and drop, and a list of
## everything one does on foot. tools/move_film.tscn films it, tools/move_test.tscn measures it.
## Run both with --fixed-fps 60: then every run is the same.

const HIGH: float = 80.0
const STEP := Vector2(0.30, 0.17)
const WALL: float = 1.9
const GREY := Color(0.62, 0.64, 0.66)
const DARK := Color(0.40, 0.44, 0.50)

## Name -> [where it begins, direction the camera looks (yaw), seconds before the film, its length, [[second, keys], ...]].
## Seconds count from the first key. "-key" lets go, "key:0.5" is a stick
## pushed half way.
var clips: Dictionary[String, Array] = {
	"start_walk": [Vector3(0, 0, 0), 0.0, -0.1, 1.3, [[0.0, "move_forward"]]],
	"start_run": [Vector3(0, 0, 0), 0.0, -0.1, 1.3, [[0.0, "run move_forward"]]],
	"stroll": [Vector3(0, 0, 8), 0.0, 3.0, 1.3, [[0.0, "move_forward:0.5"]]],
	"stroll_brisk": [Vector3(0, 0, 10), 0.0, 3.0, 1.2, [[0.0, "move_forward:0.75"]]],
	"walk": [Vector3(0, 0, 10), 0.0, 2.6, 1.2, [[0.0, "move_forward"]]],
	"run": [Vector3(0, 0, 14), 0.0, 1.6, 0.9, [[0.0, "run move_forward"]]],
	"stop_walk": [Vector3(0, 0, 6), 0.0, 1.4, 1.1, [[0.0, "move_forward"], [1.5, "-move_forward"]]],
	"stop_run": [Vector3(0, 0, 10), 0.0, 1.4, 1.2, [[0.0, "run move_forward"], [1.5, "-move_forward -run"]]],
	"turn_standing": [Vector3(0, 0, 0), 0.0, -0.05, 1.2, [[0.0, "move_back"], [0.12, "-move_back"]]],
	"turn_round_walk": [Vector3(0, 0, 6), 0.0, 1.4, 1.2, [[0.0, "move_forward"], [1.5, "-move_forward move_back"]]],
	"turn_round_run": [Vector3(0, 0, 10), 0.0, 1.4, 1.2, [[0.0, "run move_forward"], [1.5, "-move_forward move_back"]]],
	"corner_run": [Vector3(0, 0, 10), 0.0, 1.4, 1.1, [[0.0, "run move_forward"], [1.5, "-move_forward move_left"]]],
	"diagonal_run": [Vector3(-6, 0, 10), 0.0, 1.4, 1.1, [[0.0, "run move_forward"], [1.5, "move_right"]]],
	"slope_up": [Vector3(20, 0, 2), 0.0, 1.6, 1.0, [[0.0, "run move_forward"]]],
	"slope_down": [Vector3(20, 4.0, -24), PI, 1.6, 1.0, [[0.0, "run move_forward"]]],
	"stairs_up": [Vector3(30, 0, 3), 0.0, 1.0, 1.6, [[0.0, "move_forward"]]],
	"stairs_down": [Vector3(30, 2.04, -7.6), PI, 1.0, 1.6, [[0.0, "move_forward"]]],
	"jump_standing": [Vector3(0, 0, 0), 0.0, -0.05, 1.2, [[0.0, "jump"], [0.4, "-jump"]]],
	"jump_run": [Vector3(0, 0, 10), 0.0, 1.0, 1.3, [[0.0, "run move_forward"], [1.1, "jump"], [1.5, "-jump"]]],
	"land_stop": [Vector3(0, 0, 10), 0.0, 1.5, 1.3, [[0.0, "run move_forward"], [1.1, "jump"], [1.4, "-jump -move_forward -run"]]],
	"sneak": [Vector3(0, 0, 4), 0.0, 1.2, 1.2, [[0.0, "sneak move_forward"]]],
	"sneak_start_stop": [Vector3(0, 0, 4), 0.0, -0.1, 1.4, [[0.0, "sneak move_forward"], [0.8, "-move_forward"]]],
	"roll": [Vector3(0, 0, 10), 0.0, 1.0, 1.1, [[0.0, "run move_forward"], [1.1, "roll"]]],
	"roll_standing": [Vector3(0, 0, 4), 0.0, -0.05, 1.1, [[0.0, "roll"]]],
	"climb": [Vector3(-20, 0, 3.0), 0.0, 0.5, 1.4, [[0.0, "move_forward"], [0.72, "jump"], [1.6, "-jump"]]],
	"down_10": [_on_hill(0, 2.0), PI, 1.5, 1.2, [[0.0, "run move_forward"]]],
	"down_20": [_on_hill(1, 2.0), PI, 1.5, 1.2, [[0.0, "run move_forward"]]],
	"down_30": [_on_hill(2, 2.0), PI, 1.5, 1.2, [[0.0, "run move_forward"]]],
	"down_20_stroll": [_on_hill(1, 2.0), PI, 1.8, 1.2, [[0.0, "move_forward:0.5"]]],
	"down_20_walk": [_on_hill(1, 2.0), PI, 1.8, 1.2, [[0.0, "move_forward"]]],
	"down_30_stroll": [_on_hill(2, 2.0), PI, 1.8, 1.2, [[0.0, "move_forward:0.5"]]],
	"down_20_across": [_on_hill(1, 3.0, 9.0), PI - 1.13, 1.5, 1.0, [[0.0, "run move_forward"]]],
	"down_30_across": [_on_hill(2, 3.0, 9.0), PI - 1.13, 1.5, 1.0, [[0.0, "run move_forward"]]],
	"fall_edge": [Vector3(-30, 2.0, 3.0), 0.0, 0.3, 1.2, [[0.0, "run move_forward"]]],
}

## Wide hills far from the floor, degrees; they fall towards +z.
const HILLS: Array[float] = [10.0, 20.0, 30.0]
const HILL_LONG: float = 30.0
## Not above the lanes of the lab: they put things into the hands of whoever comes by. One hill
## stands above the other, so that all have the same weather.
const HILLS_AT: float = 330.0
const HILLS_APART: float = 40.0

var player: Player
var body: Figure
var rig: Node3D
var _events: Array = []
var _clock: float = 0.0


func open() -> void:
	Options.for_tools = true
	Options.remembers = false
	HowTo.at_boards = false
	var lab: Node = (load("res://scenes/lab.tscn") as PackedScene).instantiate()
	add_child(lab)
	player = lab.get_node(^"Player")
	body = player.get_node(^"Body")
	rig = player.get_node(^"CameraRig")
	rig.set("follows_ways", false)
	rig.set("breathes", false)
	_build()
	await steps(60)


## Puts the player to the start of a clip and gives its keys from now on.
func begin(id: String) -> void:
	release()
	var clip: Array = clips[id]
	player.put_at(clip[0] + Vector3.UP * (HIGH + 0.02), clip[1])
	rig.set("pitch", -0.16)
	await steps(50)
	_events = (clip[4] as Array).duplicate()
	_clock = 0.0


## One step of the physics later; the keys of the clip are pressed when their time has come.
func step_on() -> void:
	while not _events.is_empty() and _clock >= float(_events[0][0]) - 0.001:
		for key: String in (_events.pop_front()[1] as String).split(" "):
			if key.begins_with("-"):
				Input.action_release(key.substr(1))
			else:
				Input.action_press(key.get_slice(":", 0), key.get_slice(":", 1).to_float() if ":" in key else 1.0)
				if key in ["sneak", "roll"]:
					_let_go_soon(key)
	_clock += 1.0 / 60.0
	await get_tree().physics_frame


func _let_go_soon(key: String) -> void:
	await steps(3)
	Input.action_release(key)


func release() -> void:
	_events.clear()
	for key: String in ["move_forward", "move_back", "move_left", "move_right", "run", "jump", "sneak", "roll"]:
		Input.action_release(key)


func steps(many: int) -> void:
	for i: int in many:
		await get_tree().physics_frame


# ---- the course ----

func _build() -> void:
	_box(Vector3(0, -0.5, 0), Vector3(90, 1, 60), GREY)
	for i: int in 12:  # a line every five metres, to see feet that slide
		_mark(Vector3(0, 0.003, -27.5 + i * 5.0), Vector3(90, 0.004, 0.06))
	for i: int in 60:
		_mark(Vector3(0, 0.003, -29.5 + i), Vector3(1.6, 0.004, 0.025))
	# Fourteen metres of slope, 16 degrees, and a platform.
	var slope: MeshInstance3D = _box(Vector3(20, 1.5, -10), Vector3(6, 1, 15.0), GREY)
	slope.get_parent().rotation.x = atan(4.0 / 14.0)
	(slope.get_parent() as Node3D).position = Vector3(20, HIGH + 2.0, -10) - (slope.get_parent() as Node3D).basis.y * 0.5
	_box(Vector3(20, 3.5, -23.0), Vector3(6, 1, 12.2), GREY)
	for i: int in 12:
		var top: float = STEP.y * (i + 1)
		_box(Vector3(30, top * 0.5, -i * STEP.x - 1.0), Vector3(3, top, STEP.x), GREY if i % 2 == 0 else DARK)
	_box(Vector3(30, 1.02, -1.0 - 12 * STEP.x - 4.0 + STEP.x * 0.5), Vector3(3, 2.04, 8), GREY)
	_box(Vector3(-20, WALL * 0.5, -2.0), Vector3(1.2, WALL, 5), DARK)
	for i: int in HILLS.size():
		var hill := _box(Vector3.ZERO, Vector3(26, 1, HILL_LONG), GREY).get_parent() as Node3D
		hill.rotation.x = deg_to_rad(HILLS[i])
		hill.position = _on_hill(i, HILL_LONG * 0.5) + Vector3.UP * HIGH - hill.basis.y * 0.5
	_box(Vector3(-30, 1.0, 1.5), Vector3(4, 2.0, 5), DARK)


## A place on a hill: metres down from its top edge, metres aside. Without HIGH.
static func _on_hill(which: int, along: float, aside: float = 0.0) -> Vector3:
	var fall: float = deg_to_rad(HILLS[which])
	return Vector3(HILLS_AT + aside, HILLS_APART * which + (HILL_LONG - along) * sin(fall), (along - HILL_LONG * 0.5) * cos(fall))


func _box(at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var solid := StaticBody3D.new()
	add_child(solid)
	solid.global_position = at + Vector3.UP * HIGH
	var form := CollisionShape3D.new()
	form.shape = BoxShape3D.new()
	(form.shape as BoxShape3D).size = size
	solid.add_child(form)
	return _show(solid, size, color)


func _mark(at: Vector3, size: Vector3) -> void:
	var here := Node3D.new()
	add_child(here)
	here.global_position = at + Vector3.UP * HIGH
	_show(here, size, Color(0.20, 0.24, 0.30))


func _show(on: Node3D, size: Vector3, color: Color) -> MeshInstance3D:
	var seen := MeshInstance3D.new()
	seen.mesh = BoxMesh.new()
	(seen.mesh as BoxMesh).size = size
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = 1.0
	seen.material_override = paint
	on.add_child(seen)
	return seen
