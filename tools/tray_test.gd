extends Node
## Open tools/tray_test.tscn and press F6. Tests the tray by itself: what the
## board bears, what makes it spill, catching, serving, the door, the elbows.
## tray_test_walks and tray_test_round play the way through the room as a person would.

## 0 = small things, 1 = walks, 2 = a whole round.
@export var part: int = 0

var _player: Player
var _rig: Node3D
var _yard: TrayYard
var _failures: int = 0


func _ready() -> void:
	var world: Node = (load("res://scenes/dev_world.tscn") as PackedScene).instantiate()
	add_child(world)
	_player = world.get_node("Player")
	_rig = _player.get_node("CameraRig")
	_yard = world.find_children("*", "TrayYard", true, false)[0]
	await _wait(1.0)
	if part == 1:
		await _test_walks()
	elif part == 2:
		await _test_round()
	else:
		await _test_loading()
		await _test_catch()
		await _test_steady()
		await _test_door()
		await _test_spin()
		await _test_elbow()
		await _test_letting_go()
	print("tray test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


# --- Small things ---------------------------------------------------------------------

func _test_loading() -> void:
	await _at_store(false)
	await get_tree().process_frame
	var pressed: int = Engine.get_physics_frames()
	Input.action_press(&"interact")
	while _player.hands.things[0] == null and Engine.get_physics_frames() < pressed + 30:
		await get_tree().process_frame
	Input.action_release(&"interact")
	_check("the tray comes into the left hand", _player.hands.things[0] == _yard.tray and _player.hands.is_free(1), "%d frames" % (Engine.get_physics_frames() - pressed))
	await _stand(Vector2(TrayYard.STORE.x - 0.1, TrayYard.STORE.z + 0.85))
	Input.action_press(&"interact")
	await _wait(2.4)
	Input.action_release(&"interact")
	_check("holding the key loads six, not seven", _yard.tray.board.pieces.size() == 6, "%d" % _yard.tray.board.pieces.size())
	await _wait(1.0)
	var closest: float = INF
	for a: TrayLoad.Piece in _yard.tray.board.pieces:
		for b: TrayLoad.Piece in _yard.tray.board.pieces:
			if a != b:
				closest = minf(closest, a.at.distance_to(b.at) - a.size - b.size)
	_check("they stand beside each other, and nothing falls while one stands", closest > -0.006 and _yard.broken == 0 and _yard.tray.board.sliding() < 0.02, "gap %.3f m" % closest)
	_check("six full jugs make slow legs", _player.hands.pace() < 0.80, "%.2f" % _player.hands.pace())


func _test_catch() -> void:
	await _with_jugs(4)
	await _stand(Vector2(0.0, 13.0))
	var saved: Array[int] = [0]
	_yard.tray.saved.connect(func(_thing: Carried) -> void: saved[0] += 1)
	var piece: TrayLoad.Piece = _yard.tray.board.pieces[0]
	piece.at = Vector2(_yard.tray.board.radius - piece.size, 0)
	piece.over = 0.7
	piece.worst = 0.7
	await get_tree().process_frame
	await _tap(&"use")
	await _wait(0.3)
	_check("a jug on the rim is caught", saved[0] == 1 and piece.over == 0.0 and _yard.tray.board.pieces.size() == 4, "")
	await _wait(0.4)
	piece.over = 1.2
	await _wait(0.10)
	var fell: bool = _yard.tray.board.pieces.size() == 3
	await _tap(&"use")
	await _wait(0.3)
	_check("and even one that has just gone", fell and _yard.tray.board.pieces.size() == 4 and saved[0] == 2, "")
	await _wait(0.4)
	piece = _yard.tray.board.pieces[0]
	piece.over = 1.2
	await _wait(1.6)
	_check("but too late is too late", _yard.tray.board.pieces.size() == 3 and piece.thing.state == Carried.State.GONE and _yard.broken >= 1, "")


func _test_steady() -> void:
	await _with_jugs(3)
	var yaw: float = _rig.get("yaw")
	Input.action_press(&"aim")
	Input.action_press(&"look_right")
	var frames: int = 0
	while _yard.tray.lean.x < 0.01 and frames < 60:
		await get_tree().process_frame
		frames += 1
	await _wait(0.35)
	var lean: float = _yard.tray.lean.x
	_check("held, the right stick leans the board and not the camera", lean > 0.12 and absf(angle_difference(yaw, _rig.get("yaw"))) < 0.02, "%.2f rad, first seen after %d frames" % [lean, frames])
	_check("both hands are on it", (_player.get_node("Body") as Figure).motion.grip_weight == Vector2.ONE, "")
	Input.action_release(&"look_right")
	Input.action_release(&"aim")
	await _wait(0.8)
	Input.action_press(&"look_right")
	await _wait(0.3)
	Input.action_release(&"look_right")
	_check("let go, the stick turns the camera again", absf(angle_difference(yaw, _rig.get("yaw"))) > 0.2 and absf(_yard.tray.lean.x) < 0.06, "")


func _test_door() -> void:
	for bows: bool in [false, true]:
		await _with_jugs(2)
		await _stand(Vector2(TrayYard.DOOR_X, 5.0))
		Input.action_press(&"move_forward")
		await _wait(0.42)
		if bows:
			await _tap(&"sneak")
		var most: float = 0.0
		for i: int in 60:
			await get_tree().physics_frame
			most = maxf(most, _yard.tray.lean.length())
		Input.action_release(&"move_forward")
		var here: Vector3 = _yard.to_local(_player.global_position)
		_check("the low door, %s" % ("with a bow" if bows else "head first"), (most < 0.12) == bows and (here.z < TrayYard.ROOM.y or not bows), "lean %.2f, %.1f m inside" % [most, TrayYard.ROOM.y - here.z])


func _test_spin() -> void:
	await _with_jugs(5)
	await _stand(Vector2(0.0, 0.0))
	Input.action_press(&"move_forward")
	await _wait(0.8)
	var from: Vector3 = _player.global_position
	var body: Node3D = _player.get_node("Body")
	var turned: float = 0.0
	var before: float = body.rotation.y
	await _tap(&"roll")
	var high: float = 0.0
	for i: int in 34:
		await get_tree().physics_frame
		turned += angle_difference(before, body.rotation.y)
		before = body.rotation.y
		high = maxf(high, _yard.tray.global_position.y - _player.global_position.y)
	Input.action_release(&"move_forward")
	_check("a spin goes once round, over the heads, and spills nothing", absf(absf(turned) - TAU) < 0.9 and high > 1.6 and _yard.tray.board.pieces.size() == 5 and _player.global_position.distance_to(from) > 1.2, "%.0f°, %.2f m high, %.1f m on" % [rad_to_deg(turned), high, _player.global_position.distance_to(from)])


func _test_elbow() -> void:
	var guest: SeatedGuest = _yard.tables[0].guests[0]
	var bumps: Array[int] = [0]
	guest.bumped.connect(func(_who: Player) -> void: bumps[0] += 1)
	# Leaning by chance he would be measured in the wrong place, out of reach of his elbow.
	guest.start_again()
	while guest.state != SeatedGuest.Lean.NONE or guest.is_leaning():
		await get_tree().process_frame
	var back: Vector3 = _yard.to_local(guest.back_place())
	for how: String in ["hesitates", "comes fast", "spins"]:
		await _with_jugs(3)
		bumps[0] = 0
		guest.start_again()
		var out: float = signf(back.x + 2.0)
		if how == "hesitates":
			await _stand(Vector2(back.x + out * 0.55, back.z + 0.1))
			guest.lean_back()
			await _wait(1.6)
			_check("whoever hesitates gets the elbow", bumps[0] == 1, "")
			continue
		await _stand(Vector2(back.x + out * 0.50, back.z + 2.3))
		guest.lean_back()
		if how == "spins":
			guest.sure_speed = 99.0
		Input.action_press(&"move_forward")
		await _wait(0.45 if how == "spins" else 1.5)
		if how == "spins":
			await _tap(&"roll")
			await _wait(1.0)
		Input.action_release(&"move_forward")
		_check("whoever %s gets past" % how, bumps[0] == 0 and _yard.tray.board.pieces.size() == 3, "")
	guest.sure_speed = 1.9


func _test_letting_go() -> void:
	await _with_jugs(4)
	Input.action_press(&"aim")
	await _wait(0.3)
	_player.put_at(_yard.to_global(Vector3(-2.6, 0.1, 9.0)), 0.0)
	await _wait(0.3)
	Input.action_release(&"aim")
	await _wait(0.6)
	_check("put elsewhere, everything comes along", _yard.tray.board.pieces.size() == 4 and _yard.tray.global_position.distance_to(_player.global_position) < 2.0, "")
	await _stand(Vector2(TrayYard.STORE.x - 0.95, TrayYard.STORE.z + 0.95))
	await _tap(&"put_away")
	await _wait(0.9)
	var motion: FigureMotion = (_player.get_node("Body") as Figure).motion
	_check("the tray can be put down with all that is on it", _yard.tray.state == Carried.State.STANDS and _yard.tray.board.pieces.size() == 4 and motion.grip_weight == Vector2.ZERO and not _player.rooted, "")
	await _tap(&"interact")
	await _wait(0.5)
	_player.hands.drop(0)
	await _wait(1.5)
	_check("dropped, everything goes", _yard.tray.board.pieces.is_empty() and _yard.jugs.filter(func(one: WineJug) -> bool: return one.state == Carried.State.GONE).size() >= 3 and _player.hands.free_hands() == 2, "")


# --- As a person plays ------------------------------------------------------------------

## The same corner at three speeds and loads: how much falls?
func _test_walks() -> void:
	var lost: Dictionary[String, int] = {}
	for how: String in ["walks, 2", "walks, 6", "runs, 3", "runs, 6", "runs steadied, 6"]:
		var count: int = int(how.right(1))
		var most: float = 0.0
		lost[how] = 0
		for round: int in 2:
			await _with_jugs(count)
			_yard.broken = 0
			await _stand(Vector2(0.0, 14.0))
			if how.begins_with("runs"):
				Input.action_press(&"run")
			if "steadied" in how:
				Input.action_press(&"aim")
			for action: StringName in [&"move_forward", &"move_right" if round == 0 else &"move_left", &"move_back"]:
				Input.action_press(action)
				for i: int in 66:
					await get_tree().physics_frame
					most = maxf(most, _yard.tray.board.danger())
				Input.action_release(action)
			_release()
			await _wait(0.8)
			lost[how] += count - _yard.tray.board.pieces.size()
		print("      %-18s lost %d of %d, nearest to falling %.2f" % [how, lost[how], count * 2, most])
	_check("walking is safe with two", lost["walks, 2"] == 0, "")
	_check("walking with six does not spill by itself", lost["walks, 6"] <= 1, "")
	_check("running round sharp corners with six does", lost["runs, 6"] >= 1, "")
	_check("steadying helps", lost["runs steadied, 6"] < lost["runs, 6"], "")


## Six jugs from the barrel to whoever wants them, and the empty ones back.
func _test_round() -> void:
	seed(4)
	await _with_jugs(4)
	for table: GuestTable in _yard.tables:
		for guest: SeatedGuest in table.guests:
			guest.wants_jug = true
	_player.led = Vector3.ZERO
	await _stand(Vector2(TrayYard.DOOR_X, 5.2))
	Input.action_press(&"interact")
	for at: Vector2 in [Vector2(TrayYard.DOOR_X, 2.6), Vector2(-0.6, 0.0), Vector2(-0.55, -1.6), Vector2(0.5, -2.2), Vector2(0.4, 0.0)]:
		await _walk_to(at)
	await _wait(0.4)
	Input.action_release(&"interact")
	_check("jugs are set down in passing", _yard.served >= 3 and _yard.broken == 0 and _yard.served + _yard.tray.board.pieces.size() == 4, "%d served, %d broken, %d still on the board" % [_yard.served, _yard.broken, _yard.tray.board.pieces.size()])
	var drinkers: Array = []
	for table: GuestTable in _yard.tables:
		for guest: SeatedGuest in table.guests:
			if guest.jug != null:
				drinkers.append(guest)
				if not guest.abstains:
					guest.jug.full = 0.2
					guest._next_sip = 0.1
	await _wait(3.5)
	var empty: int = _yard.jugs.filter(func(one: WineJug) -> bool: return one.full < 0.05 and one.can_be_taken()).size()
	_check("they drink up and let go of the empty ones", empty >= 3, "%d of %d" % [empty, drinkers.size()])
	Input.action_press(&"interact")
	for at: Vector2 in [Vector2(0.5, -2.2), Vector2(-0.55, -1.6), Vector2(-0.6, 0.0), Vector2(TrayYard.DOOR_X, 2.6)]:
		await _walk_to(at)
	var back: int = _yard.tray.board.pieces.size()
	for at: Vector2 in [Vector2(TrayYard.DOOR_X, 5.0), Vector2(0.4, 6.4)]:
		await _walk_to(at)
	await _wait(1.6)
	Input.action_release(&"interact")
	_check("empty ones come back and are filled at the barrel", back >= 2 and _yard.tray.things().all(func(one: Carried) -> bool: return (one as WineJug).full > 0.9), "%d" % back)


func _walk_to(at: Vector2) -> void:
	for i: int in 420:
		var to: Vector3 = _yard.to_global(Vector3(at.x, 0, at.y)) - _player.global_position
		to.y = 0.0
		if to.length() < 0.22:
			break
		_player.led = to.normalized() * clampf(to.length() * 2.0, 0.35, 1.0)
		if absf(_yard.to_local(_player.global_position).z - TrayYard.ROOM.y) < 0.9:
			Input.action_press(&"sneak")
		else:
			Input.action_release(&"sneak")
		await get_tree().physics_frame
	_player.led = Vector3.ZERO


# --- Tools --------------------------------------------------------------------------------

func _at_store(again: bool = true) -> void:
	_release()
	_yard.begin_again()
	if again:
		_player.hands.take(_yard.tray)
	await _stand(Vector2(TrayYard.STORE.x - 0.95, TrayYard.STORE.z + 0.85))


func _with_jugs(count: int) -> void:
	await _at_store()
	for i: int in count:
		_yard.tray.call("_take", _yard.jugs[i])
		await get_tree().process_frame
	await _wait(0.5)


func _stand(at: Vector2) -> void:
	_player.put_at(_yard.to_global(Vector3(at.x, 0.05, at.y)), 0.0)
	await _wait(0.4)


## A key counts in the picture in which it goes down, so before the others look.
func _tap(action: StringName) -> void:
	await get_tree().physics_frame
	await get_tree().process_frame
	Input.action_press(action)
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().process_frame
	Input.action_release(action)


func _release() -> void:
	for action: StringName in [&"move_forward", &"move_back", &"move_left", &"move_right", &"run", &"sneak", &"use", &"aim", &"interact"]:
		Input.action_release(action)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(what: String, good: bool, detail: String) -> void:
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, detail])
	if not good:
		_failures += 1
