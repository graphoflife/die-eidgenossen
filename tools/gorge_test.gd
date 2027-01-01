extends Node
## Open tools/gorge_test.tscn and press F6; also with --headless --fixed-fps 60.
## Plays the quest "The closed road" with the keys, from the first word to the other
## side, and once falls into the gorge. tools/gorge_look.tscn does the same in a
## window and keeps pictures from the player's own camera in user://gorge_look/.

@export var pictures: bool = false
## In parts, so that each is quick: to the bridge; the spruce and over the gorge
## (tools/gorge_test_over.tscn); the powder store and both ways home
## (tools/gorge_test_home.tscn); the fall into the gorge (tools/gorge_test_fall.tscn).
@export var way_out: bool = true
@export var way_over: bool = false
@export var ways_home: bool = false
@export var fall: bool = false

const FOLDER: String = "user://gorge_look/"
const NEAR: float = 2.0

var _failures: int = 0
var _player: Player
var _rig: Node3D
var _run: QuestRun
var _shots: int = 0


func _ready() -> void:
	get_parent().remove_child.call_deferred(self)
	await get_tree().process_frame
	_play.call_deferred(Engine.get_main_loop() as SceneTree)


func _check(what: String, good: bool, details: String = "") -> void:
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, details])
	_failures += 0 if good else 1


func _play(tree: SceneTree) -> void:
	tree.root.add_child(self)
	var card: Dictionary = Cards.find("closed_road/road")
	_check("the quest can be begun", card.get("status", 0) == 1, str(card.get("text", "")))
	Journey.play(card)
	await Journey.started
	# Loading does not count.
	var begun: int = Engine.get_physics_frames()
	_run = tree.current_scene.get_node(^"Quest")
	_player = tree.get_first_node_in_group(&"player")
	_rig = _player.get_node(^"CameraRig")
	await _wait(1.5)
	_check("one stands before the inn, and nobody says what to do", _off("inn_out") < 2.5 and _off("inn_door") < 12.0 and Prompt.task.is_empty(), "%.1f m" % _off("inn_door"))
	if way_out:
		await _go_out()
	if way_over:
		if not way_out:
			_run.learn(["worms", "bridge_was_sawn"])
			_player.put_at(TerrainShape.shared().on_ground(Vector2(196, -30), 0.1))
			await _wait(1.0)
		await _go_over()
	if ways_home:
		if not way_over:
			_player.put_at(TerrainShape.shared().on_ground(_at("over"), 0.1))
			await _wait(1.0)
		await _look_around()
		await _walk_back()
		await _ring()
		await _mend_the_bridge()
		await _ride_home()
	if fall:
		await _fall_in()
	print("took %.0f s of play" % ((Engine.get_physics_frames() - begun) / 60.0))
	print("gorge test: %d failure(s)" % _failures)
	tree.quit(1 if _failures > 0 else 0)


func _go_out() -> void:
	var rock: ValleyRock = ValleyRock.here(get_tree())
	_check("the road is closed in the quest too, and may not be broken yet", rock.wall.share() == 0.0 and rock.wall.locked, "")
	await _hear("innkeeper", 1)
	_check("the first word is said", not _run.is_at("morning"), "")
	# On foot all the way, as a player would.
	await _travel([Vector2(-8, 6), Vector2(0, 7)] + _line("east_road").slice(1), 90.0)
	await _hear("carpenter", 0)
	_check("the carpenter tells of the worms", _run.facts.has("worms"), str(_run.facts))
	await _travel(_line("gorge_way"), 90.0)
	_check("one can run to the bridge", _off("gorge_way_end") < 4.0, "%.1f m" % _off("gorge_way_end"))
	_look_to(_at("far_path_start"), -0.32)
	await _wait(1.0)
	await _shot("bridge")
	await _press(&"interact")
	_check("the cut has been seen", _run.facts.has("bridge_was_sawn"), str(_run.facts))
	_check("now the carpenter has more to say", _run.is_at("carpenter_again") and _run.cast.carpenter.talker().errand.size() == 1, str(_run.steps.keys()))


func _go_over() -> void:
	await _go([Vector2(199, -34), Vector2(204, -56), _at("stump") + Vector2(0.4, 9.0)], 40.0, true, 0.6)
	_look_to(_at("in_the_gorge") + Vector2(-5, -3), -0.16)
	await _wait(1.0)
	await _shot("spruce")
	await _go([_at("stump") + Vector2(-1.75, 0.2)], 8.0, false, 0.4)
	await _fell()
	if not pictures:
		# As after going on later: everything is built anew from the facts.
		_run._put_things()
		await _until(func() -> bool: return _tree().state == StruckTree.State.LIES, 6.0)
		_check("it still lies there on the next visit", _tree().state == StruckTree.State.LIES and _run.find_children("*", "BirdBurst", true, false).is_empty(), "")
	await _cross()


# --- Parts of the way ---------------------------------------------------------------------

func _fell() -> void:
	_player.gear.choose(&"axe")
	var tree: CrossingTree = _tree()
	var blows: int = 0
	while tree.state == StruckTree.State.STANDS and blows < 14:
		_look_to(_at("stump"), 0.05)
		await _press(&"use")
		await _wait(0.75)
		blows += 1
	_check("a few blows with the axe fell it", tree.state != StruckTree.State.STANDS, "%d presses" % blows)
	# From here the camera looks after itself.
	await _until(func() -> bool: return tree._angle > 0.6, 8.0)
	await _shot("falling")
	await _until(func() -> bool: return tree.state == StruckTree.State.LANDS, 8.0)
	await _wait(0.15)
	await _shot("crash")
	await _wait(2.0)
	await _shot("birds")
	_check("it lies, and the birds are up", tree.state == StruckTree.State.LIES and _run.facts.has("spruce_down") and _run.find_children("*", "BirdBurst", true, false).size() == 1, str(_run.facts))
	var way: Vector2 = (_at("over") - _at("stump")).normalized()
	_check("it lies across", Vector2(tree.way.x, tree.way.z).dot(way) > 0.99, str(tree.way))
	var lowest: float = INF
	for i: int in 9:
		var on: Vector3 = tree._point(lerpf(tree._split, tree._top, 0.1 + i * 0.1))
		lowest = minf(lowest, on.y)
	_check("high over the water", lowest > TerrainShape.shared().height_at(215.0, -80.0) + 9.0, "%.1f m" % (lowest - TerrainShape.shared().height_at(215.0, -80.0)))


## Beside the stump, up on the trunk, over it, down on the other side.
func _cross() -> void:
	await _press(&"put_away")
	var tree: CrossingTree = _tree()
	var on: Vector3 = tree._point(lerpf(tree._split, tree._top, 0.07))
	var start := Vector2(on.x, on.z)
	await _go([_at("stump") + Vector2(-2.5, 2.0), start + Vector2(-0.6, 2.4)], 12.0, false, 0.6)
	_look_to(start, -0.1)
	Input.action_press(&"move_forward")
	await _until(func() -> bool: return _player.global_position.y > on.y + 0.2 and absf(_flat().y - start.y) < 0.15, 5.0)
	Input.action_release(&"move_forward")
	_check("one gets up on the trunk", _player.global_position.y > on.y and absf(_flat().y - start.y) < 0.35, "%.2f over its middle, %.2f m off" % [_player.global_position.y - on.y, _flat().distance_to(start)])
	await _wait(0.6)
	var half: Vector3 = tree._point(lerpf(tree._split, tree._top, 0.45))
	await _go([Vector2(half.x, half.z)], 12.0, false, 0.5)
	_check("half way one still stands on it", _player.global_position.y > half.y - 0.2, "%.2f" % (_player.global_position.y - half.y))
	_look_to(_at("over"), -0.30)
	await _wait(0.6)
	await _shot("middle")
	# Right down from the trunk: beside its end the rim falls away.
	await _go([_at("over")], 18.0, false, 1.0)
	await _until(func() -> bool: return _run.facts.has("was_across"), 3.0)
	_check("on the other side", _run.facts.has("was_across"), "%.1f m" % _off("over"))
	_look_to(_at("powder_store"), -0.05)
	await _wait(1.0)
	await _shot("other_side")


## Into the store in the rock, and nothing is where it should be.
func _look_around() -> void:
	await _travel(_line("far_path").slice(1) + [_at("powder_store") + Vector2(24, 0), _at("powder_store") + Vector2(29.5, 0.2)], 60.0)
	_look_to(_at("kegs"), -0.10)
	await _wait(1.0)
	await _shot("store")
	await _go([_at("kegs") + Vector2(-1.5, 0)], 6.0, false, 0.4)
	_look_to(_at("kegs"), -0.22)
	await _wait(0.8)
	await _press(&"interact")
	_check("the kegs are empty", _run.facts.has("kegs_empty"), "%.1f m" % _off("kegs"))
	await _shot("kegs")
	await _go([_at("rack") + Vector2(0, 1.7)], 6.0, false, 0.4)
	_look_to(_at("rack"), -0.10)
	await _wait(3.0)
	await _press(&"interact")
	_check("the drills are gone", _run.facts.has("drills_gone"), "%.1f m" % _off("rack"))
	await _wait(0.4)
	await _shot("rack")
	_check("now only the way back is left", _run.is_at("way_home"), str(_run.steps.keys()))


func _walk_back() -> void:
	await _travel([_at("powder_store") + Vector2(20, 0), _at("powder_store")] + _reversed(_line("far_path")).slice(0, -1) + [_at("far_path_start") + Vector2(6.5, 1.2)], 60.0)
	await _go([_at("bell") + Vector2(0.2, -1.3)], 5.0, false, 0.5)


## The bell of the old toll: the land answers, and somebody else.
func _ring() -> void:
	_look_to(_at("bell"), 0.0)
	await _wait(0.6)
	var knocks: KnockingThing = _run.find_children("*", "KnockingThing", true, false)[0]
	await _press(&"interact")
	await _wait(0.4)
	await _shot("bell")
	_look_to(_at("rock_face"), -0.02)
	await _wait(9.0)
	_check("by day the bell is answered with five strokes", _run.facts.has("bell_rang") and knocks.strokes == 5, "%d strokes" % knocks.strokes)
	await _shot("bell_answered")
	Hit.strike(_run.find_children("*", "BellThing", true, false)[0], &"sword", 1.0, Vector3.FORWARD, Vector3.INF, _player)
	_check("it rings at a blow too", _run.find_children("*", "BellThing", true, false)[0].strokes == 2, "")


## Two planks for two gaps, and back over the old bridge.
func _mend_the_bridge() -> void:
	await _go([_at("planks") + Vector2(-2, 2.5)], 10.0)
	var gaps: Array = _run.find_children("*", "PlankGap", true, false)
	_check("two gaps, two planks", gaps.size() == 2 and _run.find_children("*", "Plank", true, false).size() == 2, "%d gaps" % gaps.size())
	var far: PlankGap = gaps[1]
	var near: PlankGap = gaps[0]
	for gap: PlankGap in [far, near]:
		var edge: Vector3 = gap.from if gap == far else gap.to
		await _go([_at("far_path_start") + Vector2(1.5, 0.1), _at("planks") + Vector2(-0.5, 2.0)] if gap == near else [_at("planks") + Vector2(-0.5, 2.0)], 14.0, false, 0.6)
		await _press(&"interact")
		_check("a plank on the shoulder", _player.hands.things.any(func(thing: Carried) -> bool: return thing is Plank), "")
		var told: bool = str(Prompt._all_hints).contains("put the plank down") and Time.get_ticks_msec() < Prompt._hint_until
		_check("the first time a word says how to put it down, then no more", told == (gap == far), "")
		await _wait(0.6)
		if gap == far:
			await _shot("plank")
		var way: Array = [_at("far_path_start") + Vector2(2.5, 0.1)]
		if gap == near:
			way += [Vector2(far.from.x + 0.3, far.from.z), Vector2(far.to.x, far.to.z)]
		await _go(way + [Vector2(edge.x, edge.z).lerp(_at("far_path_start"), 0.06)], 20.0, false, 0.5)
		_look_to(Vector2(gap.to.x, gap.to.z) if gap == far else Vector2(gap.from.x, gap.from.z), -0.35)
		await _wait(0.3)
		await _press(&"interact")
		await _wait(1.1)
		_check("it lies over the gap", gap.is_laid and _run.facts.has("plank_far" if gap == far else "plank_near"), str(_player.global_position))
		await _shot("laid")
		if gap == far:
			# To the pier and back again.
			await _go([Vector2(far.from.x, far.from.z), Vector2(far.to.x, far.to.z), Vector2(far.from.x, far.from.z)], 16.0, false, 0.4)
	await _go([Vector2(near.to.x, near.to.z), Vector2(near.from.x, near.from.z), _at("gorge_way_end") + Vector2(-1.5, -0.4)], 14.0, false, 0.6)
	_check("back over the bridge with dry feet", _off("gorge_way_end") < 2.5 and _player.global_position.y > 43.0, str(_player.global_position))
	_run._put_things()
	await _wait(0.3)
	_check("both still lie there later", _run.find_children("*", "PlankGap", true, false).all(func(gap: PlankGap) -> bool: return gap.is_laid) and _run.find_children("*", "Plank", true, false).is_empty(), "")


## Down from the broken bridge into the water, and home on a log.
func _ride_home() -> void:
	_look_to(_at("drift"), -0.6)
	await _wait(0.8)
	await _shot("log_below")
	await _go([_at("gorge_way_end") + Vector2(0, 6), _at("drift") + Vector2(0, 1)], 5.0, true, 1.5)
	await _wait(2.5)
	await _go([_at("drift")], 20.0, false, 1.6)
	await _press(&"interact")
	_check("one stands on the log", _player.other_way is LogRide, "%.1f m off, %s" % [_off("drift"), _player.global_position])
	if not _player.other_way is LogRide:
		return
	var ride: LogRide = _player.other_way
	var knocks: Array[int] = [0]
	ride.did.connect(func(what: StringName) -> void: knocks[0] += 1 if what == &"knock" else 0)
	Input.action_press(&"move_forward")
	# Here the bank is low, just above the mill.
	var bank := Vector2(111, 13)
	var spent: float = 0.0
	var fastest: float = 0.0
	var worst: float = INF
	var shots: int = 0
	while spent < 70.0 and _player.other_way == ride and _flat().distance_to(bank) > 5.0:
		await get_tree().physics_frame
		spent += get_physics_process_delta_time()
		fastest = maxf(fastest, ride.speed)
		var at: Vector3 = ride.log_.global_position
		worst = minf(worst, ride._depth(at))
		if shots == 0 and spent > 5.0:
			await _press(&"jump")
			await _shot("ride")
			shots = 1
		elif shots == 1 and spent > 11.0:
			await _shot("ride_out")
			shots = 2
	Input.action_release(&"move_forward")
	_check("the stream carries it to the mill", _flat().distance_to(bank) < 6.0, "%.0f s, up to %.1f m/s, %d knocks, least water %.2f m, %.1f m from the mill" % [spent, fastest, knocks[0], worst, _off("home")])
	Input.action_press(&"move_back")
	await _wait(0.4)
	Input.action_release(&"move_back")
	await _press(&"interact")
	_check("one steps off", _player.other_way == null or not _player.other_way is LogRide, "")
	await _go([Vector2(110, 7), _at("home")], 16.0, false, 4.0)
	await _until(func() -> bool: return _run.is_at("evening"), 3.0)
	_check("back at the mill, and the day goes by", _run.is_at("evening"), "%.1f m" % _off("home"))
	await _shot("home")


func _reversed(way: Array) -> Array:
	var back: Array = way.duplicate()
	back.reverse()
	return back


## Whoever falls in must come out again.
func _fall_in() -> void:
	_player.put_at(TerrainShape.shared().on_ground(Vector2(215.2, -60), 14.0), 0.0)
	await _wait(3.5)
	_check("one survives the fall", _player.global_position.y < TerrainShape.shared().height_at(207, -60) - 8.0, str(_player.global_position))
	var way: Array = _line("brook").slice(4, 7)
	await _go(way + [_at("gorge_end") + Vector2(-9, -6)], 90.0, true, 4.0)
	_check("and gets out at the end of the gorge", _off("gorge_end") < 16.0, "%.1f m from it, %s" % [_off("gorge_end"), _player.global_position])


# --- Hands and feet -----------------------------------------------------------------------

func _tree() -> CrossingTree:
	return _run.find_children("*", "CrossingTree", true, false)[0]


func _at(name: String) -> Vector2:
	return QuestFile.vector(_run.quest.points[name])


func _line(name: String) -> Array:
	return Array(ValleyPlan.line(name))


func _flat() -> Vector2:
	return Vector2(_player.global_position.x, _player.global_position.z)


func _off(name: String) -> float:
	return _flat().distance_to(_at(name))


func _look_to(at: Vector2, pitch: float) -> void:
	var out: Vector2 = at - _flat()
	_rig.set(&"yaw", atan2(-out.x, -out.y))
	_rig.set(&"pitch", pitch)


## The long ways. For pictures only their last metres: a window may not stand open for long.
func _travel(way: Array, most: float) -> void:
	if pictures:
		_player.put_at(TerrainShape.shared().on_ground((way[-1] as Vector2).move_toward(way[-2], 6.0), 0.1), 0.0)
		await _wait(0.5)
		way = way.slice(-1)
	await _go(way, most)


func _go(way: Array, most: float, runs: bool = true, near: float = NEAR) -> void:
	Input.action_press(&"move_forward")
	if runs:
		Input.action_press(&"run")
	var left: float = most
	for at: Vector2 in way:
		while left > 0.0 and _flat().distance_to(at) > near:
			_look_to(at, -0.12)
			await get_tree().physics_frame
			left -= get_physics_process_delta_time()
		if left <= 0.0:
			var here := _player.global_position
			print("      stuck at %s on the way to %s, ground %.2f, water %.2f" % [here, at, TerrainShape.shared().height_at(here.x, here.z), TerrainShape.shared().water_level_at(here.x, here.z)])
			for i: int in _player.get_slide_collision_count():
				var hit: KinematicCollision3D = _player.get_slide_collision(i)
				print("      against %s at %s, leaning %s" % [(hit.get_collider() as Node).get_path(), hit.get_position(), hit.get_normal()])
			break
	Input.action_release(&"move_forward")
	Input.action_release(&"run")
	await _wait(0.4)


func _hear(name: String, answer: int) -> void:
	var one: Talker = _run.cast[name].talker()
	var talking: Talking = _player.get_node(^"Talking")
	var at := Vector2(one.figure.global_position.x, one.figure.global_position.z)
	await _go([at], 12.0, false, 1.9)
	_look_to(at, -0.08)
	await _wait(0.3)
	await _press(&"interact")
	await _wait(2.4)
	_check("they speak when asked", talking.who == one, name)
	await _shot(name)
	for i: int in 2400:
		await get_tree().process_frame
		if talking._answers != null:
			await _wait(0.8)
			await _shot("answers")
			talking._answers.pick(answer)
		elif talking.who == null:
			break
		elif i % 60 == 59:
			await _press(&"interact")
	await _wait(0.3)


## Reads everything that waits, as a player would.
func _read_all() -> void:
	for i: int in 40:
		if Prompt.reading.is_empty():
			return
		await _push(&"interact")


func _press(action: StringName) -> void:
	if action == &"interact":
		await _read_all()
	await _push(action)


func _push(action: StringName) -> void:
	# At the beginning of a frame, or nobody sees it.
	await get_tree().process_frame
	Input.action_press(action)
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release(action)
	await _wait(0.2)


func _shot(name: String) -> void:
	if not pictures:
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_shots += 1
	get_viewport().get_texture().get_image().save_jpg("%s%d_%s.jpg" % [FOLDER, _shots, name], 0.92)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _until(done: Callable, most: float) -> void:
	var left: float = most
	while left > 0.0 and not done.call():
		await get_tree().process_frame
		left -= get_process_delta_time()
