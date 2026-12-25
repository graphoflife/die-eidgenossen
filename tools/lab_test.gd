extends Node
## Five tests in one script, each short and on its own, all work headless:
##   lab_test.tscn         through every lane as a player does: arrive, step on
##                         each plate, put back, next lane. New lanes by themselves.
##   lab_test_moves.tscn   what one does in the lanes of `tries`: water, hill, throwing
##   lab_test_crafts.tscn  the same for the crafts
##   lab_test_rides.tscn   the same for riding a log
##   lab_test_fight.tscn   the same for the people who fight back
## In a window it also takes pictures into
## .godot/lab/ and measures how fast the hall opens and runs.

## Only measures, in a window: tools/lab_speed.tscn. Alone on a quiet computer.
@export var measures: bool = false
## Only this lane, for pictures: a window may not stay open for long. Empty = all.
@export var only: StringName = &""
## Tries what one does in these lanes, instead of walking through all of them.
@export var tries: Array[StringName] = []

const FOLDER: String = "res://.godot/lab/"

var _failures: int = 0
var _errors := ErrorCount.new()
var _hall: LabHall
var _has_window: bool = DisplayServer.get_name() != "headless"


func _ready() -> void:
	OS.add_logger(_errors)
	Options.for_tools = true
	HowTo.at_boards = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	var began: int = Time.get_ticks_msec()
	get_tree().change_scene_to_file(Journey.SCENES[&"lab"])
	while get_tree().get_first_node_in_group(&"lab") == null:
		await get_tree().process_frame
	for i: int in 3:
		await get_tree().process_frame
	print("      opens in %.1f s, with starting the game %.1f s" % [(Time.get_ticks_msec() - began) / 1000.0, Time.get_ticks_msec() / 1000.0])
	_hall = get_tree().get_first_node_in_group(&"lab")
	var later: int = _hall._waiting.size()
	# Jump at once to one that is not built yet: the hall must neither hang nor leave it out.
	_hall.go_to(&"sword")
	_check(_hall.lane(&"sword").is_inside_tree(), "a lane one jumps to stands at once")
	# And to one that is just coming in piece by piece.
	while _hall._entry == null and not _hall._waiting.is_empty():
		await get_tree().process_frame
	if _hall._entry != null:
		var half: LabLane = _hall._entry.lane
		var pieces: Array = _hall._entry._pieces.map(func(piece: Array) -> Node: return piece[1])
		_hall.go_to(half.id)
		_check(half not in _hall._waiting and not pieces.is_empty() and pieces.all(func(piece: Node) -> bool: return piece.is_inside_tree()), "%s: a lane half way in stands at once, %d pieces" % [half.id, pieces.size()])
	var asked: int = Time.get_ticks_msec()
	# However slow the computer is: it fails only when no further lane comes for long.
	var left: int = later
	var last: int = asked
	var frames: int = 0
	while not _hall._waiting.is_empty() and (frames < 600 or Time.get_ticks_msec() - last < 60000):
		await get_tree().process_frame
		frames += 1
		if _hall._waiting.size() < left:
			left = _hall._waiting.size()
			last = Time.get_ticks_msec()
			frames = 0
	_check(later > 0 and _hall._waiting.is_empty(), "%d far lanes join by themselves, after %.1f s" % [later, (Time.get_ticks_msec() - asked) / 1000.0])
	await _wait(1.0)
	_errors_of("opening")
	await _picture("hall")
	if _has_window:
		var rig: Node3D = _player().get_node(^"CameraRig")
		_player().put_at(Vector3(-2, 0.05, 8), deg_to_rad(-52.0))
		await _wait(0.8)
		await _picture("way")
		rig.set("pitch", 0.0)
		_player().put_at(Vector3(0, 0.05, 8), 0.0)
		await _wait(0.3)
	if measures and _has_window:
		await _measure()
		get_tree().quit()
		return
	_player().put_at(Vector3(0, 0.05, 8), 0.0)
	await _wait(0.4)
	_check(_hall.current == &"" and _player().is_on_floor(), "one stands on the way")
	_check(TerrainShape.shared().places().size() == _hall.lanes.size(), "the maps know every lane")
	var seen: Array[StringName] = []
	_hall.lane_changed.connect(func(id: StringName) -> void: seen.append(id))
	var more: Dictionary[StringName, Callable] = {&"swim": _try_basin, &"snow": _try_hill, &"carry": _try_throwing, &"fishing": _try_fishing, &"music": _try_music, &"smithing": _try_smithing, &"log": _try_log, &"fight": _try_fight}
	for info: Dictionary in _hall.lanes:
		if tries.is_empty() and only in [&"", info.id]:
			await _try(info)
	var now: Array[StringName] = tries if only == &"" else [only]
	for id: StringName in now:
		_check(more.has(id) or only != &"", "%s: there is something to try" % id)
		if id == &"carry":
			await _try_signs()
		if more.has(id):
			await more[id].call()
	if only != &"" or not tries.is_empty():
		print("lab test: %d failure(s)" % _failures)
		get_tree().quit(_failures)
		return
	_hall.go_to(_hall.lanes[0].id)
	await _wait(0.3)
	_check(_hall.lanes.all(func(info: Dictionary) -> bool: return seen.has(info.id)), "every lane says that one has come")
	_hall.step(-1)
	await _wait(0.3)
	_check(_hall.current == _hall.lanes[-1].id, "one step back from the first is the last")
	print("lab test: %d failure(s)" % _failures)
	get_tree().quit(_failures)


func _try(info: Dictionary) -> void:
	var id: StringName = info.id
	_hall.go_to(id)
	await _wait(0.6)
	_check(_hall.current == id, "%s: one arrives" % id)
	await _picture(id)
	var lane: LabLane = _hall.lane(id)
	var before: StringName = _hall.chosen(id)
	for version: Dictionary in info.versions:
		await _step_on(lane, version.id)
		_check(_hall.chosen(id) == StringName(version.id) and (lane._pads[StringName(version.id)] as LabPad).is_chosen, "%s: plate %s chooses" % [id, version.id])
	if before != &"":
		_hall.choose(id, before)
	for one: Array in _hall.numbers(id):
		_check(one.size() == 2 and one[1] is String, "%s: number %s = %s" % [id, one[0], one[1]])
	var loose: Node3D = lane._loose
	await _step_on(lane, &"put_back")
	await _wait(0.2)
	_check(not is_instance_valid(loose) and lane._loose.is_inside_tree(), "%s: all is put back" % id)
	for pad: StringName in lane._pads:
		if pad in [&"put_back", &"next"] or info.versions.any(func(one: Dictionary) -> bool: return StringName(one.id) == pad):
			continue
		await _step_on(lane, pad)
		await _wait(1.5)
		await _picture("%s_%s" % [id, pad])
	await _step_on(lane, &"next")
	await _wait(0.3)
	var number: int = _hall.lanes.find(info)
	_check(_hall.current == _hall.lanes[(number + 1) % _hall.lanes.size()].id, "%s: and on to the next" % id)
	_errors_of(String(id))


## Into the basin: does the water carry, and is all dry beside it?
func _try_basin() -> void:
	var lane: LabLane = _hall.lane(&"swim")
	if lane == null:
		return
	_hall.go_to(&"swim")
	await _wait(0.5)
	await _step_on(lane, &"up")
	await _wait(0.4)
	var player: Player = _player()
	_check(player.is_on_floor() and absf(player.global_position.y - LabBasin.RIM) < 0.2, "swim: one stands beside the water (%.2f m)" % player.global_position.y)
	await _picture("swim_edge")
	var shape: TerrainShape = TerrainShape.shared()
	var near := lane.global_position + Vector3(-1.3, 0, -8.0)
	_check(is_equal_approx(shape.water_depth_at(near.x, near.z - 10.0), LabBasin.LEVEL) and shape.water_depth_at(near.x, near.z + 2.0) == 0.0, "swim: deep inside, dry outside")
	player.put_at(near + Vector3(0, LabBasin.LEVEL + 0.5, -10.0), PI)
	await _wait(2.0)
	_check(player.global_position.y > LabBasin.LEVEL - 2.5 and player.global_position.y < LabBasin.LEVEL + 0.3, "swim: the water carries (%.2f m)" % player.global_position.y)
	await _picture("swim_in")
	Input.action_press(&"sneak")
	await _wait(1.6)
	Input.action_release(&"sneak")
	_check(player.global_position.y < LabBasin.LEVEL - 1.5, "swim: one dives (%.2f m)" % player.global_position.y)
	await _picture("swim_under")
	player.on_foot()
	# On foot along the bottom of the far end: bodies and heights agree.
	for from_near: float in [46.0, 48.5, 51.5]:
		player.put_at(near + Vector3(0, LabBasin.bottom(from_near) + 0.3, -from_near), 0.0)
		await _wait(0.6)
		_check(player.global_position.y > LabBasin.bottom(from_near) - 0.15, "swim: firm ground at %.1f m" % from_near)
	player.put_at(near + Vector3(LabBasin.WIDE * 0.5 + 1.4, 0.05, 1.0), 0.0)
	await _wait(0.2)
	Input.action_press(&"move_forward")
	await _wait(8.0)
	Input.action_release(&"move_forward")
	_check(player.global_position.y > LabBasin.RIM - 0.2, "swim: the stairs lead up (%.2f m)" % player.global_position.y)
	_errors_of("basin")


## A sign between camera and figure becomes a breath, and comes back.
func _try_signs() -> void:
	var lane: LabLane = _hall.lane(&"carry")
	_hall.go_to(&"carry")
	var sign_of: LabPad = lane.get("_pads")[&"put_back"]
	var player: Player = _player()
	player.get_node(^"CameraRig").set("pitch", deg_to_rad(-6.0))
	player.put_at(lane.to_global(Vector3(4.4, 0.05, -5.0)), 0.0)
	await _wait(1.0)
	await _picture("sign_faded")
	var eye: Vector3 = get_viewport().get_camera_3d().global_position
	_check(sign_of._fade.is_faded() and sign_of._board.transparency > 0.6, "signs: one that hides the figure fades (camera at %s)" % lane.to_local(eye))
	player.put_at(lane.to_global(Vector3(0, 0.05, -0.8)), 0.0)
	await _wait(1.0)
	_check(is_zero_approx(sign_of._board.transparency), "signs: and comes back")


## With the real button: a barrel against the tower, a stone, a snowball, a jug, a hen.
func _try_throwing() -> void:
	var lane: LabLane = _hall.lane(&"carry")
	_hall.go_to(&"carry")
	_hall.choose(&"carry", &"throw")
	await _wait(0.6)
	var player: Player = _player()
	var rig: Node3D = player.get_node(^"CameraRig")
	var boxes: Array = lane.get("_boxes")
	var down: Callable = func() -> int: return (lane.get("_boxes") as Array).filter(func(box: LabBox) -> bool: return box.is_down()).size()
	await _wait(1.5)
	_check(down.call() == 0, "throw: the tower stands by itself (%d down)" % down.call())
	var arrived_with: float = rig.get("pitch")
	var from: Vector3 = lane.to_global(Vector3(0, 0.05, -6.8))
	for one: String in ["barrel", "stone", "snowball", "jug", "hen"]:
		var place: int = lane.get("PLACES").find_custom(func(it: Array) -> bool: return it[0] == one)
		if one != "barrel":
			# A heap that still settles is no goal to measure by.
			_hall.put_back(&"carry")
		await _wait(1.3)
		player.put_at(from, 0.0)
		# As one arrives, without touching the mouse.
		rig.set("pitch", arrived_with)
		await _wait(0.3)
		var thing: Carried = lane.get("_on_place")[place]
		_check(player.hands.take(thing), "throw: %s in the hand" % one)
		await _wait(0.5)
		if one == "barrel":
			await _picture("carry_held")
		# Timers end after the nodes have looked at the keys of this frame.
		await get_tree().physics_frame
		Input.action_press(&"use")
		await _wait(0.45)
		var arc: ThrowArc = player.hands.get("_arc")
		_check(arc.visible and arc._ring.visible and arc._ring.global_position.distance_to(arc.end) < 0.1, "throw: %s, arc and ring show" % one)
		if one == "barrel":
			await _picture("carry_aim")
		var goal: Vector3 = (player.hands.get("_arc") as ThrowArc).end
		print("      %s: ends at %s in the lane" % [one, lane.to_local(goal)])
		Input.action_release(&"use")
		var nearest: float = INF
		for i: int in 150:
			await get_tree().physics_frame
			if is_instance_valid(thing):
				nearest = minf(nearest, thing.global_position.distance_to(goal))
			if one == "barrel" and i == 34:
				await _picture("carry_hit")
		_check(player.hands.free_hands() == 2, "throw: %s has left the hand" % one)
		if one != "hen":
			_check(nearest < 0.75, "throw: %s comes down where the arc ends (%.2f m)" % [one, nearest])
		if one == "barrel":
			await _wait(1.5)
			await _picture("carry_after")
			_check(down.call() >= 8, "throw: the barrel knocks the tower over (%d of %d boxes down)" % [down.call(), boxes.size()])
	_check((lane.get("_on_place") as Array).size() == 11, "throw: all places are known")
	await _wait(1.5)
	_check((lane.get("_on_place") as Array).all(func(it: Variant) -> bool: return is_instance_valid(it) and it.state == Carried.State.STANDS), "throw: the tables have filled up again")
	_hall.put_back(&"carry")
	await _wait(0.6)
	_check(down.call() == 0, "throw: put back, the tower stands")
	# The quick one: a tap is enough.
	_hall.choose(&"carry", &"quick")
	player.put_at(from, 0.0)
	await _wait(0.3)
	var stone: Carried = lane.get("_on_place")[3]
	player.hands.take(stone)
	await _wait(0.4)
	# Timers end after the nodes have looked at the keys of this frame.
	await get_tree().physics_frame
	Input.action_press(&"use")
	await _wait(0.06)
	Input.action_release(&"use")
	await _wait(0.12)
	_check(stone.thrown, "throw at once: a tap throws")
	_hall.choose(&"carry", &"throw")
	player.hands.take(lane.get("_on_place")[0])
	await _wait(0.3)
	_hall.go_to(&"bow")
	await _wait(0.4)
	_check(player.hands.free_hands() == 2 and is_nan(player.facing), "throw: empty hands on leaving")
	_errors_of("throwing")


## A small fish and a big one: cast, bite, pull, hold, and it flies into the hands.
func _try_fishing() -> void:
	var lane: LabLane = _hall.lane(&"fishing")
	if lane == null:
		return
	_hall.go_to(&"fishing")
	await _wait(0.4)
	var player: Player = _player()
	_check(player.skill is QuickFishing, "fishing: the rod is in the hand at once")
	await _step_on(lane, &"rod")
	await _wait(0.8)
	var rig: Node3D = player.get_node(^"CameraRig")
	rig.set("yaw", 0.0)
	rig.set("pitch", deg_to_rad(-24.0))
	await _wait(1.5)
	await _picture("fishing_ready")
	for big: bool in [false, true]:
		var skill := player.skill as QuickFishing
		_check(skill != null and skill.state == QuickFishing.State.READY, "fishing: ready to cast")
		if skill == null:
			return
		# Taking a picture lasts longer than a bite.
		skill.holds_on = 60.0
		await get_tree().physics_frame
		Input.action_press(&"use")
		await _wait(0.5)
		_check(skill.state == QuickFishing.State.AIM and skill._ring.visible, "fishing: a ring on the water")
		# The wished one at the mark, all others out of its way.
		var wished: PondFish = null
		for one: PondFish in skill._pond.fish:
			if wished == null and one.is_big() == big:
				wished = one
				one.global_position = Vector3(skill._spot.x, one.global_position.y, skill._spot.z)
			else:
				one.global_position += Vector3(0, 0, -8.0)
		await get_tree().process_frame
		await get_tree().process_frame
		await _picture("fishing_aim")
		Input.action_release(&"use")
		var seconds: float = 0.0
		while skill.state != QuickFishing.State.BITE and seconds < 5.0:
			await get_tree().physics_frame
			seconds += 1.0 / 60.0
		_check(seconds < 2.6, "fishing: it bites %.1f s after the cast" % seconds)
		if skill.fish == null:
			return
		_check(skill.fish.is_big() == big and skill.fish.global_position.distance_to(skill._spot) < 1.5, "fishing: the %s fish, %.1f kg, is at the float" % ["big" if big else "small", skill.fish.kilos])
		await _picture("fishing_bite")
		await get_tree().physics_frame
		Input.action_press(&"use")
		await get_tree().physics_frame
		await get_tree().process_frame
		seconds = 0.0
		var pictured: int = 0
		while is_instance_valid(skill) and player.skill == skill and seconds < 40.0:
			await get_tree().physics_frame
			seconds += 1.0 / 60.0
			if not is_instance_valid(skill):
				break
			if skill.state == QuickFishing.State.REEL:
				if skill.running:
					Input.action_release(&"use")
				else:
					Input.action_press(&"use")
				if pictured == 0 and (skill.running or not big) and skill._time > 0.2:
					pictured = 1
					await _picture("fishing_fight_%s" % ("big" if big else "small"))
			elif skill.state == QuickFishing.State.LEAP_OUT and pictured < 2 and skill._time > 0.4:
				pictured = 2
				await _picture("fishing_air_%s" % ("big" if big else "small"))
		Input.action_release(&"use")
		_check(seconds > 0.8 and seconds < (4.0 if not big else 16.0), "fishing: from bite to hand in %.1f s" % seconds)
		var thing: Carried = player.hands.things[1]
		_check(thing is CaughtFish, "fishing: it is in the hand")
		if not thing is CaughtFish:
			return
		await _wait(0.6)
		await _picture("fishing_held_%s" % ("big" if big else "small"))
		await get_tree().physics_frame
		Input.action_press(&"use")
		await _wait(0.6)
		_check((player.hands.get("_arc") as ThrowArc).visible, "fishing: one can aim with it")
		await _picture("fishing_throw_%s" % ("big" if big else "small"))
		Input.action_release(&"use")
		await _wait(2.5)
		_check(player.hands.free_hands() == 2 and player.skill is QuickFishing, "fishing: thrown, and the rod is back")
	_check(lane.numbers()[0][1] == "2", "fishing: two are counted")
	# Letting it bite in vain costs nothing: it comes again.
	var again := player.skill as QuickFishing
	await get_tree().physics_frame
	Input.action_press(&"use")
	await _wait(0.3)
	Input.action_release(&"use")
	var bites: int = 0
	var was: int = -1
	for i: int in 420:
		await get_tree().physics_frame
		if again.state != was and again.state == QuickFishing.State.BITE:
			bites += 1
		was = again.state
	_check(bites >= 2, "fishing: missed, it bites again (%d bites in 7 s)" % bites)
	_hall.choose(&"fishing", &"real")
	await _wait(0.3)
	_check(player.skill is Fishing, "fishing: B is the careful way")
	_hall.choose(&"fishing", &"quick")
	_hall.go_to(&"bow")
	await _wait(0.4)
	_check(not player.skill is QuickFishing and player.hands.free_hands() == 2 and get_tree().get_nodes_in_group(CaughtFish.GROUP_CAUGHT).is_empty(), "fishing: rod and fish stay behind")
	_errors_of("fishing")


## Every instrument: the first key sounds and lifts its pillar; lively music makes them dance.
func _try_music() -> void:
	var lane: LabLane = _hall.lane(&"music")
	if lane == null:
		return
	var player: Player = _player()
	var pillars: NotePillars = lane.get("_pillars")
	_hall.go_to(&"music")
	await _wait(0.5)
	_check(player.skill is Playing, "music: an instrument is in the hand at once")
	await _picture("music_people")
	for id: StringName in [&"oergeli", &"alphorn", &"truempi", &"fife"]:
		lane.call(&"play_on", id)
		await _wait(0.5)
		var skill := player.skill as Playing
		_check(skill != null and skill.instrument.id == id, "music: %s" % id)
		if skill == null:
			return
		var highest: float = 0.0
		for note: int in [2, 4, 7]:
			await _key(KEY_1 + note, true)
			for i: int in 8:
				await get_tree().physics_frame
				highest = maxf(highest, pillars.ball_height(note))
			_check(skill.voice.note() == note, "music: %s, key %d sounds" % [id, note + 1])
			if note == 7:
				await _picture("music_%s" % id)
			await _key(KEY_1 + note, false)
			await _wait(0.1)
		_check(highest > 0.3, "music: %s, the ball leaps %.1f m" % [id, highest])
	var dancers: Dancers = lane.get("_dancers")
	var danced: bool = false
	for i: int in 60:
		await _key(KEY_1 + i % 7, true)
		await _wait(0.16)
		await _key(KEY_1 + i % 7, false)
		await _wait(0.05)
		danced = danced or dancers.state == Dancers.State.DANCE
		if i == 55:
			await _picture("music_dance")
	_check(danced, "music: they dance")
	await _wait(5.0)
	_check(dancers.coins > 0, "music: and throw a coin")
	var walks: InputEventKey = null
	for event: InputEvent in InputMap.action_get_events(&"move_forward"):
		if event is InputEventKey:
			walks = event.duplicate()
	walks.pressed = true
	Input.parse_input_event(walks)
	await _wait(0.3)
	_check(player.skill == null, "music: whoever walks off puts it away")
	walks = walks.duplicate()
	walks.pressed = false
	Input.parse_input_event(walks)
	_hall.go_to(&"bow")
	await _wait(0.4)
	_check(not player.skill is Playing, "music: the instrument stays behind")
	_errors_of("music")


## Four weapons: each blow throws sparks and changes the shape, and then it is in the hand.
## Three rounds in both versions, fought with the buttons: they wait, take turns,
## keep apart, fall or run; whoever falls has the same round again.
func _try_fight() -> void:
	var lane: LabLane = _hall.lane(&"fight")
	var player: Player = _player()
	_hall.go_to(&"fight")
	for way: StringName in [&"hard", &"weak"]:
		player.put_at(lane.to_global(Vector3(0, 0.05, -1.5)), 0.0)
		_hall.choose(&"fight", way)
		await _wait(1.8)
		var first: int = lane.ROUNDS[way][0][0]
		_check(player.gear.drawn and lane._standing.size() == first, "fight %s: %d wait, the weapon is in the hand" % [way, first])
		_check(lane.state == lane.State.WAITS and lane._standing.all(func(one: Figure) -> bool: return not one.blow.busy()), "fight %s: nobody begins before one comes" % way)
		await _picture("fight_%s_wait" % way)
		player.life.hearts = 1000.0
		player.life.left = 1000.0
		var most: int = 0
		var turns: int = 0
		var close: float = 0.0
		var looked: int = 0
		var least_warning: float = INF
		var warned: Dictionary = {}
		var ran: int = 0
		var known: int = lane._slot
		var nearest: float = INF
		var pictured: Array[int] = []
		var time: float = 0.0
		var next_blow: float = 0.0
		while lane.state != lane.State.OVER and time < 150.0:
			await get_tree().physics_frame
			var step: float = get_physics_process_delta_time()
			time += step
			var all: Array = lane._standing.filter(func(one: Figure) -> bool: return one.blow.will.is_against())
			most = maxi(most, all.size())
			nearest = minf(nearest, INF if all.is_empty() or lane._slot == known else all[-1].global_position.distance_to(player.global_position))
			known = lane._slot
			var strikes: Array = all.filter(func(one: Figure) -> bool: return one.blow.will.threat > 0.0)
			turns = maxi(turns, strikes.size())
			for one: Figure in all:
				if one.blow.will.threat > 0.0:
					warned[one] = float(warned.get(one, 0.0)) + step
				elif warned.has(one):
					if one.blow.state == FigureBlow.State.WELL and one.blow.will.play.striking():
						least_warning = minf(least_warning, warned[one])
					warned.erase(one)
			if all.size() > 2:
				var pairs: Array[float] = []
				for one: Figure in all:
					for other: Figure in all:
						if one != other:
							pairs.append(one.blow.held().origin.distance_to(other.blow.held().origin))
				looked += 1
				close += float(pairs.min() < 0.6)
			ran = maxi(ran, lane._lost.keys().filter(func(one: Figure) -> bool: return one.blow.will.wish == FigureWill.Wish.FLEE).size())
			if lane.round_now not in pictured and lane.seconds > 0.0 and all.size() > 0 and all[0].blow.held().origin.distance_to(player.global_position) < 2.6:
				pictured.append(lane.round_now)
				await _picture("fight_%s_%d" % [way, lane.round_now + 1])
			next_blow -= step
			Input.action_release(&"use")
			var goal: Vector3 = lane.to_global(lane.RING)
			if not lane._standing.is_empty():
				goal = lane._standing.map(func(one: Figure) -> Vector3: return one.blow.held().origin).reduce(func(best: Vector3, at: Vector3) -> Vector3: return at if at.distance_to(player.global_position) < best.distance_to(player.global_position) else best)
			var to: Vector3 = goal - player.global_position
			player.get_node(^"CameraRig").set("yaw", atan2(-to.x, -to.z))
			if to.length() > 2.4:
				Input.action_press(&"move_forward")
			else:
				Input.action_release(&"move_forward")
				if next_blow <= 0.0 and not lane._standing.is_empty():
					next_blow = 0.30
					Input.action_press(&"use")
		Input.action_release(&"use")
		Input.action_release(&"move_forward")
		var number: int = 0
		for round_of: Array in lane.ROUNDS[way]:
			for group: int in round_of:
				number += group
		_check(lane.state == lane.State.OVER and lane.beaten == number, "fight %s: all three rounds, %d of %d beaten, in %.0f s" % [way, lane.beaten, number, lane.seconds])
		_check(turns == 1, "fight %s: of up to %d only one strikes at a time (%d)" % [way, most, turns])
		_check(least_warning > 0.3, "fight %s: one sees every blow coming, %.2f s at least" % [way, least_warning])
		_check(close / maxf(looked, 1.0) < 0.15, "fight %s: they stand on one another %.0f %% of the time" % [way, 100.0 * close / maxf(looked, 1.0)])
		_check(nearest > 5.0, "fight %s: nobody appears beside one, %.1f m at least" % [way, nearest])
		if way == &"hard":
			_check(player.life.left < 998.5, "fight hard: whoever only strikes and never guards loses hearts, %.1f" % (1000.0 - player.life.left))
		print("      fight %s: %d ran at once, hearts lost %.1f" % [way, ran, 1000.0 - player.life.left])
		await _picture("fight_%s_after" % way)
		await _wait(4.0)
		_check(lane._lost.size() <= lane.MOST_LYING, "fight %s: %d lie there" % [way, lane._lost.size()])
	player.life.hearts = 5.0
	# A fall: the same round again, in the same lane.
	player.put_at(lane.to_global(Vector3(0, 0.05, -1.5)), 0.0)
	lane.begin(1)
	await _wait(1.6)
	player.life.left = 0.1
	player.life._since = 100.0
	Hit.strike(player, &"sword", 2.0, Vector3.FORWARD, player.global_position + Vector3.UP, lane._standing[0])
	_check(player.life.is_down(), "fight: the player can fall")
	await _wait(4.5)
	_check(_hall.current == &"fight" and not player.life.is_down() and player.gear.drawn and lane.round_now == 1 and lane.state == lane.State.WAITS, "fight: whoever falls stands before the same round, armed")
	_hall.go_to(&"bow")
	await _wait(0.6)
	_check(lane._standing.is_empty() and lane._loose.get_child_count() == 0, "fight: nobody stays when one leaves")
	_errors_of("fight")


## With the keys down the whole stream, through the gates, and once without steering.
func _try_log() -> void:
	var lane: LabLane = _hall.lane(&"log")
	if lane == null:
		return
	var player: Player = _player()
	_hall.go_to(&"log")
	await _wait(0.6)
	var land: TerrainShape = TerrainShape.shared()
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var worst: float = 0.0
	var worst_at := Vector2.ZERO
	for x: int in range(-20, 21, 2):
		for z: int in range(-199, -9, 3):
			var from: Vector3 = lane.position + Vector3(x, 6.0, z + 0.4)
			var near_rock: bool = LabStream.ROCKS.any(func(rock: Vector3) -> bool: return Vector2(x - LabStream.middle(rock.x) - rock.y, -z - 8.4 - rock.x).length() < 1.4)
			var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 14.0, 1, [player.get_rid()]))
			if near_rock or not hit.is_empty() and not hit.collider.get_parent() is LabStream:
				continue
			var off: float = absf(hit.position.y - land.height_at(from.x, from.z)) if not hit.is_empty() else 99.0
			if off > worst:
				worst = off
				worst_at = Vector2(x, z)
	_check(worst < 0.25, "log: the ground is where the numbers say, %.2f m off at %s" % [worst, worst_at])
	for steers: bool in [true, false]:
		var log_: FloatLog = lane.get("log_")
		player.put_at(lane.to_global(Vector3(-1.4, 0.05, -10.0)), 0.0)
		await _wait(0.4)
		if steers:
			await _picture("log_quay")
		await get_tree().physics_frame
		Input.action_press(&"interact")
		await _wait(0.1)
		Input.action_release(&"interact")
		await _wait(0.2)
		_check(player.other_way is LogRide, "log: one stands on it")
		if not player.other_way is LogRide:
			return
		var race: Race = lane.get("_race")
		var others: Dictionary = {}
		for one: Race in get_tree().get_nodes_in_group(Race.GROUP):
			others[one] = one.seconds
		# A lane may put up its race late and deep below itself, as the wingsuit does. This one lies in our way.
		var holder := Node3D.new()
		var late := Race.new()
		late.middle = race.middle
		late.from = 30.0
		late.to = 60.0
		holder.add_child(late)
		_hall.lane(&"boat").add_child(holder)
		var seconds: float = 0.0
		var shots: Array[float] = [22.0, 40.0, 107.0, 113.0, 146.0]
		var stuck: float = 0.0
		var hopped: bool = false
		while seconds < 60.0 and player.other_way is LogRide:
			var ride := player.other_way as LogRide
			var down: float = -(log_.global_position.z + 8.0)
			if down > 160.0:
				break
			if steers:
				var goal: float = 0.0
				for gate: Vector2 in lane.get("GATES"):
					if gate.x > down - 0.5 and gate.x < down + 14.0:
						goal = gate.y
						break
				var off: float = log_.global_position.x - lane.position.x - LabStream.middle(down) - goal
				Input.action_release(&"move_left")
				Input.action_release(&"move_right")
				if absf(off) > 0.25:
					Input.action_press(&"move_left" if off > 0.0 else &"move_right", clampf(absf(off), 0.3, 1.0))
				if down > 50.0 and not hopped:
					hopped = true
					Input.action_press(&"jump")
				elif hopped:
					Input.action_release(&"jump")
				if not shots.is_empty() and down > shots[0]:
					await _picture("log_%d" % shots.pop_front())
			stuck = maxf(stuck, 0.0 if ride.speed > 0.5 else stuck + get_process_delta_time())
			seconds += get_process_delta_time()
			await get_tree().process_frame
		Input.action_release(&"move_left")
		Input.action_release(&"move_right")
		var how: String = "with steering" if steers else "without"
		_check(player.other_way is LogRide and stuck < 1.0, "log: %s one comes to the pool, %.1f s, stuck %.1f s, %s bumps" % [how, seconds, stuck, lane.get("_bumps")])
		holder.queue_free()
		if steers:
			_check(late.seconds == 0.0, "log: a race that comes late to another lane does not run")
			_check(get_tree().get_nodes_in_group(Race.GROUP).all(func(one: Race) -> bool: return one == race or one.process_mode == Node.PROCESS_MODE_DISABLED and one.seconds == others.get(one, 0.0)), "log: no other race has run")
			_check(not race.running and race.missed == 0 and race.seconds > 12.0 and race.seconds < 40.0, "log: all gates in %.1f s, %d missed" % [race.seconds, race.missed])
			await _picture("log_pool")
			await _wait(1.0)
			await get_tree().physics_frame
			Input.action_press(&"interact")
			await _wait(0.1)
			Input.action_release(&"interact")
			await _wait(1.0)
			_check(player.other_way == null or player.other_way is Swimmer, "log: one steps off")
			lane.call(&"back_to_the_quay")
			await _wait(0.6)
			var fresh: FloatLog = lane.get("log_")
			_check(fresh != log_ and absf(fresh.position.z + 10.3) < 0.5 and player.global_position.z > -8.0, "log: once more: a new log lies at the quay")
	_hall.go_to(&"boat")
	await _wait(0.4)
	_check(player.other_way == null, "log: whoever leaves stands on their feet")


func _try_smithing() -> void:
	var lane: LabLane = _hall.lane(&"smithing")
	if lane == null:
		return
	var player: Player = _player()
	_hall.go_to(&"smithing")
	await _wait(1.2)
	var made: Array[StringName] = []
	for round_of: int in QuickSmithing.ORDER.size():
		var skill := player.skill as QuickSmithing
		_check(skill != null and skill.state == QuickSmithing.State.FORGE, "smithing: iron on the anvil")
		if skill == null:
			return
		var what: StringName = skill.what
		if round_of == 0:
			await _picture("smithing_start")
		var seconds: float = 0.0
		var iron: MeshInstance3D = skill.get("_iron")
		var changed: bool = true
		if round_of < 2:
			for blow: int in skill.blows_needed:
				var before: AABB = iron.mesh.get_aabb()
				await get_tree().physics_frame
				Input.action_press(&"use")
				await _wait(0.05)
				Input.action_release(&"use")
				await _wait(0.12)
				if blow in [0, 3, 5]:
					await _picture("smithing_%s_%d" % [what, blow + 1])
				if blow < skill.blows_needed - 1:
					await _wait(0.25)
				changed = changed and (iron.mesh.get_aabb().size - before.size).length() > 0.005
				_check(skill.blows == blow + 1, "smithing: %s, blow %d" % [what, blow + 1])
			_check(changed, "smithing: %s, every blow changes the shape" % what)
		else:
			await get_tree().physics_frame
			Input.action_press(&"use")
		var pictured: int = 0
		while is_instance_valid(skill) and player.skill == skill and seconds < 12.0:
			await get_tree().physics_frame
			seconds += 1.0 / 60.0
			if is_instance_valid(skill) and pictured == 0 and skill.state == QuickSmithing.State.QUENCH and skill._time > 0.6:
				pictured = 1
				await _picture("smithing_%s_water" % what)
			elif is_instance_valid(skill) and pictured == 1 and skill.state == QuickSmithing.State.FLY and skill._time > 0.3:
				pictured = 2
				await _picture("smithing_%s_flies" % what)
		Input.action_release(&"use")
		_check(player.gear.drawn and player.gear.chosen == what, "smithing: the %s is in the hand, %.1f s later" % [what, seconds])
		made.append(what)
		await _wait(0.5)
		await _picture("smithing_%s" % what)
		if round_of < QuickSmithing.ORDER.size() - 1:
			await _step_on(lane, &"forge")
			await _wait(0.5)
	_check(made.size() == 4 and lane.numbers()[1][1] == "4", "smithing: four are counted")
	_hall.choose(&"smithing", &"real")
	await _wait(0.3)
	_check(player.skill is Smithing, "smithing: B is the careful way")
	_hall.choose(&"smithing", &"quick")
	_hall.go_to(&"carry")
	await _wait(0.4)
	_check(player.skill == null and not player.gear.drawn, "smithing: all stays behind")
	_errors_of("smithing")


func _key(code: int, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code as Key
	event.pressed = down
	Input.parse_input_event(event)
	for i: int in 3:
		await get_tree().process_frame


## Down the hill on everything that slides.
func _try_hill() -> void:
	var lane: LabLane = _hall.lane(&"snow")
	if lane == null:
		return
	var before: StringName = lane.chosen()
	var player: Player = _player()
	for version: Dictionary in lane.versions():
		_hall.go_to(&"snow")
		await _wait(0.6)
		_check(Weather.snow_cover_at(0.0) > 0.4, "snow: there is snow (%.2f)" % Weather.snow_cover_at(0.0))
		_hall.choose(&"snow", version.id)
		var start: float = LabHill.height(0.0, lane.call("start_at"))
		await _step_on(lane, &"up")
		var top: float = player.global_position.y
		_check(absf(top - start) < 1.5, "snow: %s begins up there (%.1f m)" % [version.id, top])
		await _picture("snow_%s_top" % version.id)
		Input.action_press(&"move_forward")
		var fastest: float = 0.0
		var sunk: float = 0.0
		var flown: float = 0.0
		var seconds: float = 0.0
		# Straight down until the flat end, then brake. In a window only for the picture.
		while seconds < (6.0 if _has_window else 40.0) and player.global_position.z < LabHill.z_of(345.0):
			await get_tree().physics_frame
			seconds += 1.0 / Engine.physics_ticks_per_second
			var at: Vector3 = player.global_position
			fastest = maxf(fastest, player.velocity.length())
			var over: float = at.y - TerrainShape.shared().height_at(at.x, at.z)
			sunk = maxf(sunk, -over)
			flown = maxf(flown, over)
			if is_equal_approx(snappedf(seconds, 0.001), 5.0):
				await _picture("snow_%s" % version.id)
		Input.action_release(&"move_forward")
		if _has_window:
			continue
		_check(player.global_position.y < top * 0.3 and fastest > 5.0, "snow: %s goes down (%.0f m lower in %.0f s, up to %.0f km/h, %.1f m over the ground)" % [version.id, top - player.global_position.y, seconds, fastest * 3.6, flown])
		_check(sunk < 0.4, "snow: %s stays on the snow (%.2f m)" % [version.id, sunk])
		Input.action_press(&"move_back")
		for i: int in 15 * Engine.physics_ticks_per_second:
			await get_tree().physics_frame
			if player.velocity.length() < 0.3:
				break
		Input.action_release(&"move_back")
		_check(player.global_position.z < 0.0 and player.velocity.length() < 0.5, "snow: %s stands still before the way (%.0f m from it)" % [version.id, -player.global_position.z])
	_hall.choose(&"snow", before)
	_hall.go_to(&"bow")
	await _wait(0.4)
	_check(Season.current == &"summer" and player.other_way == null, "snow: summer again and on foot elsewhere")
	_hall.go_to(&"swim")
	await _wait(0.4)
	_check(player.skill == null, "nothing in hand after leaving the bow")
	_errors_of("hill")


func _step_on(lane: LabLane, pad: StringName) -> void:
	var at: Vector3 = (lane._pads[pad] as LabPad).global_position
	_player().put_at(at + Vector3(0, 0.05, 1.4), 0.0)
	await _wait(0.15)
	_player().put_at(at + Vector3(0, 0.05, 0.0), 0.0)
	await _wait(0.15)


## Also what the hall really costs: with V-Sync a frame never takes less than 16.7 ms.
func _measure() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var view: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	for info: Dictionary in _hall.lanes:
		_hall.go_to(info.id)
		await _wait(1.5)
		await _time(info.id, view)
	# Load from outside changes all the time, so with and without in turn.
	var basin: LabLane = _hall.lane(&"swim")
	for turn: int in 2:
		basin.visible = false
		await _time("without the basin", view)
		basin.visible = true
		await _time("with the basin", view)


func _time(what: String, view: RID) -> void:
	for i: int in 20:
		await get_tree().process_frame
	var times: Array[float] = []
	var graphics: Array[float] = []
	var worked: float = Ahead.own_ms()
	var last: int = Time.get_ticks_usec()
	for i: int in 240:
		await get_tree().process_frame
		graphics.append(RenderingServer.viewport_get_measured_render_time_gpu(view))
		times.append((Time.get_ticks_usec() - last) / 1000.0)
		last = Time.get_ticks_usec()
	worked = (Ahead.own_ms() - worked) / 240.0
	times.sort()
	graphics.sort()
	print("      %s: %.1f ms in the middle, %.1f ms the slowest of 100, graphics card %.1f ms, main thread %.1f ms, %d draw calls, load %s" % [what, times[120], times[237], graphics[120], worked,
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), FileAccess.open("/proc/loadavg", FileAccess.READ).get_line().get_slice(" ", 0)])


func _player() -> Player:
	return get_tree().get_first_node_in_group(&"player")


func _wait(seconds: float) -> void:
	for i: int in ceili(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame


func _picture(title: String) -> void:
	if _has_window:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(FOLDER + title + ".jpg", 0.92)


func _errors_of(what: String) -> void:
	var found: Array[String] = _errors.take()
	_check(found.is_empty(), "%s: no errors%s" % [what, "" if found.is_empty() else ": %d, first %s" % [found.size(), found[0]]])


func _check(good: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if good else "FAIL", what])
	_failures += 0 if good else 1
