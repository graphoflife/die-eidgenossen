extends Node
## Open tools/work_land.tscn, run with --fixed-fps 60, best in a real window: axe and pickaxe at trees and
## rocks that stand in the land by themselves, not in the lab. Checks that the iron ends where it shall and that
## the blow bites; with a window also pictures, output_folder/<tree or rock>_<which>_<number>.png

@export var output_folder: String = "res://.godot/work_land"
## So many of each kind, looked for around points along the road.
@export var of_each: int = 3
@export var looks_around: float = 25.0
@export var pictures: int = 18
@export var every: int = 4
## The iron may end so far from its place, metres.
@export var off_limit: float = 0.03
@export var stands_off: float = 1.35

var _failures: int = 0
var _player: Player
var _rig: Node3D
var _shape: ValleyShape
var _side := Camera3D.new()
## Half its width, of the one found last.
var _thick: float = 0.3


func _ready() -> void:
	Options.for_tools = true
	HowTo.at_boards = false
	Device.kind = Device.Kind.PAD
	get_window().size = Vector2i(640, 640)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_folder))
	var world: Node = (load("res://scenes/valley.tscn") as PackedScene).instantiate()
	add_child(world)
	add_child(_side)
	_side.fov = 40.0
	_player = world.get_node(^"Player")
	_rig = _player.get_node(^"CameraRig")
	_shape = TerrainShape.shared() as ValleyShape
	await _wait(1.0)
	await _work_at("tree", &"axe")
	await _work_at("rock", &"pickaxe")
	print("work land: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _work_at(what: String, tool: StringName) -> void:
	var last: Array = ValleyPlan.FILE.data.lines["road"][-1]
	var line: PackedVector2Array = []
	for one: GradedWay in _shape.ways:
		if one.line[-1].distance_to(Vector2(last[0], last[1])) < 0.1:
			line = one.line
	var done: int = 0
	for i: int in line.size():
		if done >= of_each:
			break
		var on := Vector3(line[i].x, _shape.height_at(line[i].x, line[i].y), line[i].y)
		var goal: Vector3 = _nearest(what, on)
		if goal == Vector3.INF:
			continue
		var way: Vector3 = (on - goal) * Vector3(1, 0, 1)
		if way.length() < 1.5:
			continue
		way = way.normalized()
		var from: Vector3 = goal + way * (stands_off + _thick)
		from.y = _shape.height_at(from.x, from.z) + 0.05
		_player.put_at(from, atan2(way.x, way.z))
		_rig.set("yaw", atan2(way.x, way.z))
		_player.gear.choose(tool)
		_player.gear.draw()
		# Trunks and rocks around a new place become solid one after the other.
		await _wait(1.0)
		await _strike("%s_%d" % [what, done], goal, way)
		_player.put_away()
		done += 1
	_check("%s: enough found" % what, done == of_each, str(done))


func _nearest(what: String, around: Vector3) -> Vector3:
	var best := Vector3.INF
	var all: Array = StandingTrees.around(around, looks_around) if what == "tree" else LyingRocks.around(around, looks_around)
	for one: Variant in all:
		var foot: Vector3 = one.foot()
		var thick: float = StruckTree.radius_of(one) if what == "tree" else one.radius()
		if what == "rock" and (thick < 0.4 or thick > 1.4):
			continue
		if foot.distance_to(around) < best.distance_to(around):
			best = foot
			_thick = thick
	return best


func _strike(id: String, goal: Vector3, way: Vector3) -> void:
	var skill := _player.skill as Wielding
	if skill == null:
		_check("%s: tool in hand" % id, false, "")
		return
	var middle: Vector3 = _player.global_position - way * 0.5 + Vector3.UP * 1.05
	_side.global_position = middle + way.cross(Vector3.UP) * 3.6 - way * 1.4 + Vector3.UP * 0.4
	_side.look_at(middle)
	_side.make_current()
	for canvas: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(canvas as CanvasLayer).visible = false
	var bitten: Array[bool] = [false]
	var heard: Callable = func(_what: Object, _of: StringName) -> void: bitten[0] = true
	skill.landed.connect(heard)
	var least: float = INF
	Input.action_press(&"use")
	for i: int in pictures * every:
		await get_tree().process_frame
		if i == every:
			Input.action_release(&"use")
		var job := skill.get(&"_job") as WorkSwing
		if job != null and skill.play.striking():
			var edge: Vector2 = job.get(&"_edge")
			var iron: Vector3 = (skill.get(&"_model") as Node3D).global_transform * Vector3(0, edge.x, WorkSwing.BITES - edge.y)
			least = minf(least, iron.distance_to(job.at))
		if i % every == 0 and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%02d.png" % [output_folder, id, i / every])
	skill.landed.disconnect(heard)
	_check("%s: the iron goes in where it shall" % id, least < off_limit, "%.3f m off" % least)
	_check("%s: it bites" % id, bitten[0], "%s, %.1f m away" % [goal, _player.global_position.distance_to(goal)])


func _check(what: String, fine: bool, more: String) -> void:
	_failures += int(not fine)
	print("%s  %s   %s" % ["ok  " if fine else "FAIL", what, more])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
