extends Node
## Open tools/legs_test.tscn, _2 or _3 (other tools) _4 (stairs and slope), _5 or _6 (other ways of fighting), run with --fixed-fps 60. No leg may be pulled long: with every weapon and tool in
## hand, holding a blow and striking, while one walks, runs, turns, in the flat, on a slope and on stairs.
## A leg counts as pulled when the foot is meant to be further away than the bones are long, or when it
## stays stretched and trails along the ground. Also works with --headless.

@export var tools: Array[StringName] = [&"sword", &"two_hander", &"halberd", &"spear", &"dagger", &"cudgel", &"axe", &"pickaxe", &"fist"]
## In the flat: middle of the free floor of the hall.
@export var start := Vector3(14.0, 0.05, 8.0)
@export var also_empty: bool = true
## Which way of fighting, one of FightWay.ALL: not what the player has chosen.
@export var fight_way: StringName = &"free"
## Up and down the stairs and the first ramp of the lane "Walking and jumping" instead of the flat floor.
@export var on_stairs: bool = false
## The foot may be so far beside its goal, metres; a leg may be stretched so long without a pause, seconds; and a
## foot may slide so far in one go, metres: at the end of a step it turns on its ball.
@export var beside_limit: float = 0.02
@export var stretched_limit: float = 0.30
@export var slides_limit: float = 0.35
## With --headless there is time to look at every picture.
@export var seconds: float = 1.6
## Nothing else, for a quick look.
@export var only: Array[StringName] = []

## Seen from that lane: where one starts, and which way leads over the steps or the slope.
const HILLS: Array[Dictionary] = [
	{"what": "up the stairs", "at": Vector3(-4.6, 0.05, -14.2), "way": &"move_forward"},
	{"what": "down the stairs", "at": Vector3(-4.6, 1.85, -18.7), "way": &"move_back"},
	{"what": "up the slope", "at": Vector3(4.9, 0.05, -14.4), "way": &"move_forward"},
	{"what": "down the slope", "at": Vector3(4.9, 1.85, -20.3), "way": &"move_back"}]

var _failures: int = 0
## The most it was higher or lower than the start in the last measurement, metres.
var _climbed: float = 0.0
## How deep a swinging ankle came below its height over the ground, metres. Only told, not judged:
## the usual steps belong to figure_feet.gd.
var _dips: float = 0.0
var _player: Player
var _rig: Node3D
var _hall: LabHall


func _ready() -> void:
	Options.for_tools = true
	Options.fight_way = fight_way
	HowTo.at_boards = false
	Device.kind = Device.Kind.PAD
	var lab: Node = (load("res://scenes/lab.tscn") as PackedScene).instantiate()
	add_child(lab)
	_player = lab.get_node(^"Player")
	_rig = _player.get_node(^"CameraRig")
	await _wait(2.0)
	_hall = get_tree().get_first_node_in_group(&"lab")
	if on_stairs:
		var lane := _hall.find_child("Moves", true, false) as Node3D
		for id: StringName in ([&""] as Array[StringName]) + tools:
			for hill: Dictionary in HILLS:
				var from: Vector3 = lane.global_transform * (hill.at as Vector3)
				await _measure(id, from, "walks %s" % hill.what, [hill.way], false, 0.0)
				await _measure(id, from, "holds a blow, walks %s" % hill.what, [hill.way], true, 0.0)
				if _climbed < 0.4:
					_failures += 1
					print("FAIL  %s: did not get over it, only %.2f m higher or lower" % [hill.what, _climbed])
		print("legs test: %d failure(s), a swinging foot dips up to %.3f m" % [_failures, _dips])
		get_tree().quit(1 if _failures > 0 else 0)
		return
	if also_empty:
		await _all(&"", start)
	for id: StringName in tools if only.is_empty() else only:
		await _all(id, start)
	print("legs test: %d failure(s), a swinging foot dips up to %.3f m" % [_failures, _dips])
	get_tree().quit(1 if _failures > 0 else 0)


func _all(id: StringName, at: Vector3) -> void:
	await _measure(id, at, "walks", [&"move_left"], false, 0.0)
	await _measure(id, at, "runs and turns", [&"move_left", &"run"], false, 1.5)
	if id == &"":
		return
	# The user's own case: the button first, then the stick.
	for way: StringName in [&"move_forward", &"move_back", &"move_left", &"move_right"]:
		await _measure(id, at, "holds a blow, then %s" % way, [way], true, 0.0)
	await _measure(id, at, "holds a blow, runs and turns", [&"move_forward", &"run"], true, 1.5)


func _measure(id: StringName, at: Vector3, what: String, keys: Array, holds: bool, turns: float) -> void:
	_player.put_away()
	_player.put_at(at, 0.0)
	_rig.set("yaw", 0.0)
	if id != &"":
		_player.gear.choose(id)
		_player.gear.draw()
	await _wait(0.5)
	if holds:
		Input.action_press(&"use")
		await _wait(0.3)
	for key: StringName in keys:
		Input.action_press(key)
	var found: Dictionary = {"beside": 0.0, "long": 0.0, "slides": 0.0}
	var runs: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
	var before: Array[Vector3] = [Vector3.INF, Vector3.INF]
	var left: float = seconds
	var let_go: bool = false
	_climbed = 0.0
	while left > 0.0:
		await get_tree().process_frame
		var delta: float = get_process_delta_time()
		left -= delta
		if holds and not let_go and left < seconds * 0.35:
			let_go = true
			Input.action_release(&"use")
		if turns != 0.0:
			_rig.set("yaw", float(_rig.get("yaw")) + turns * delta)
		_look(found, runs, before, delta)
		_climbed = maxf(_climbed, absf(_player.global_position.y - at.y))
	for key: StringName in keys:
		Input.action_release(key)
	Input.action_release(&"use")
	var fine: bool = found.beside < beside_limit and found.long < stretched_limit and found.slides < slides_limit
	_failures += int(not fine)
	print("%s  %s %s: foot %.3f m beside its goal, stretched for %.2f s, slides %.2f m" % ["ok  " if fine else "FAIL", id if id != &"" else &"empty hands", what, found.beside, found.long, found.slides])
	await _wait(0.4)


## runs: seconds stretched and metres slid without a pause, for each leg.
func _look(found: Dictionary, runs: Array[Vector2], before: Array[Vector3], delta: float) -> void:
	var body := _player.get_node(^"Body") as Figure
	var bones: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	for i: int in 2:
		var thigh: int = FigureRig.THIGH_L if i == 0 else FigureRig.THIGH_R
		var hip: Vector3 = bones.get_bone_global_pose(thigh).origin
		var ankle: Vector3 = bones.get_bone_global_pose(thigh + 2).origin
		# Only too far away counts: on a high step a folded knee may keep the foot a little lower than planned.
		var goal: Vector3 = body.motion.leg_goals[i]
		var off: float = ankle.distance_to(goal) if hip.distance_to(goal) > hip.distance_to(ankle) else 0.0
		if off > beside_limit and off > found.beside:
			print("      foot %d: %.3f m off, the leg %.3f m long, the goal %.3f m from the hip, mode %d" % [i, off, hip.distance_to(ankle), hip.distance_to(goal), body.motion.feet.feet[i].mode])
		found.beside = maxf(found.beside, off)
		var world: Vector3 = Smooth.seen(body) * bones.transform * ankle
		var stretched: bool = hip.distance_to(ankle) > (FigureFeet.THIGH + FigureFeet.SHIN) * 0.985
		var low: bool = ankle.y - body.motion.feet.floor_at(ankle) < FigureFeet.ANKLE + 0.05
		runs[i].x = runs[i].x + delta if stretched else 0.0
		var went: float = ((world - before[i]) * Vector3(1, 0, 1)).length() if before[i] != Vector3.INF else 0.0
		# A leg that swings in a usual step does not stand; it must not dip into the ground, see dips.
		var swings: bool = body.motion.feet.feet[i].mode == FigureFeet.Mode.SWING and body.motion.lunge.share <= 0.0
		if swings:
			_dips = maxf(_dips, body.motion.feet.floor_at(ankle) + FigureFeet.ANKLE - ankle.y)
		runs[i].y = runs[i].y + went if stretched and low and not swings and went > 0.3 * delta else 0.0
		before[i] = world
		found.long = maxf(found.long, runs[i].x)
		found.slides = maxf(found.slides, runs[i].y)


func _wait(how_long: float) -> void:
	var left: float = how_long
	while left > 0.0:
		await get_tree().process_frame
		left -= get_process_delta_time()
