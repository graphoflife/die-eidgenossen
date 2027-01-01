extends "res://tools/blows_valley.gd"
## Open tools/family_valley.tscn and press F6. One short piece of every other weapon and tool in the
## real valley, each into a file of its own (.godot/steps/clip_*.wav), for the player's ear: blows,
## shots, hook and boomerang, a tree that falls, a boulder that bursts, a fish. only: ids as below.

const BLOWS: Array[StringName] = [&"two_hander", &"halberd", &"spear", &"cudgel", &"axe", &"dagger", &"fist"]
const SHORE_AROUND: int = 240
const MOST_BLOWS: int = 26


func _record() -> void:
	for id: StringName in BLOWS:
		if _wanted(id):
			await _short(id)
	for id: StringName in [&"bow", &"crossbow"] as Array[StringName]:
		if _wanted(id):
			await _shots(id)
	if _wanted(&"hook"):
		await _throws_hook()
	if _wanted(&"boomerang"):
		await _throws_boomerang()
	if _wanted(&"tree"):
		await _fells()
	if _wanted(&"pickaxe"):
		await _breaks()
	if _wanted(&"fishing"):
		await _fishes()


## One swing in the air, two blows and a strong one on a man.
func _short(id: StringName) -> void:
	await _take(id)
	(_player.skill as Wielding).landed.connect(_met)
	_right = 0
	_wrong = 0
	_wants = &""
	_begin()
	_part(id)
	await _tap(&"use")
	await _wait(0.95)
	_back()
	_wants = &"flesh"
	var man: Figure = _man(1.6)
	await _wait(0.2)
	await _row(2)
	await _wait(0.3)
	await _hold(&"use", 0.8)
	await _wait(1.0)
	_done(id)
	_check(_wrong == 0 and _right >= 3, "%s: %d blows met the man, %d something else" % [id, _right, _wrong])
	man.queue_free()


## Into wood and into a man.
func _shots(id: StringName) -> void:
	var post: StaticBody3D = _post(&"wood")
	await _take(id)
	_begin()
	_part(id)
	for turn: int in 2:
		if turn == 1:
			post.global_position.y -= 30.0
		else:
			post.global_position = _ground(0.0, 9.0) + Vector3.UP
		var man: Figure = _man(8.0) if turn == 1 else null
		await _wait(0.3)
		await _hold(&"use", 1.4)
		await _wait(0.2)
		if id == &"crossbow":
			await _tap(&"use")
		await _wait(1.5)
		if man != null:
			man.queue_free()
	_done(id)
	post.queue_free()


## Over an edge five metres up, and once into nothing.
func _throws_hook() -> void:
	var wall := StaticBody3D.new()
	var form := CollisionShape3D.new()
	form.shape = BoxShape3D.new()
	(form.shape as BoxShape3D).size = Vector3(6.0, 5.0, 4.0)
	wall.add_child(form)
	add_child(wall)
	await _take(&"hook")
	wall.global_position = _ground(0.0, 9.0) + Vector3.UP * 2.5
	_look_up(0.42)
	await _wait(0.6)
	_begin()
	_part("hook, it holds")
	await _tap(&"use")
	await _wait(3.2)
	_check(_player.global_position.y > _place.y + 1.5, "the hook has pulled: %.1f m up" % (_player.global_position.y - _place.y))
	_done(&"hook")
	wall.queue_free()
	await _take(&"hook")
	_look_up(-0.6)
	await _wait(0.4)
	_begin()
	_part("hook, it misses")
	await _tap(&"use")
	await _wait(1.6)
	_done(&"hook_misses")


func _throws_boomerang() -> void:
	await _take(&"boomerang")
	var man: Figure = _man(7.0)
	await _wait(0.4)
	_begin()
	_part("boomerang")
	await _tap(&"use")
	await _wait(3.0)
	_done(&"boomerang")
	man.queue_free()


func _fells() -> void:
	await _take(&"axe")
	var one := StandingTrees.One.new()
	one.kind = "larch"
	one.place = Transform3D(Basis.IDENTITY, _ground(0.0, 1.6))
	one.custom = Color(1, 1, 0.5, TreeKinds.KINDS[one.kind][1])
	var tree := StruckTree.new(one)
	add_child(tree)
	await _wait(1.0)
	_begin()
	_part("woodaxe, the tree")
	for i: int in MOST_BLOWS:
		await _tap(&"use")
		await _wait(0.95)
		if not tree.still_stands():
			break
	print("  %5.1f s  it falls" % _now())
	await _wait(5.0)
	_check(not tree.still_stands(), "the tree is down")
	_done(&"tree")
	tree.queue_free()


func _breaks() -> void:
	await _take(&"pickaxe")
	var rock := StruckRock.new(LyingRocks.single(_ground(0.0, 1.5) + Vector3.UP * 0.4, 1.1, 0, 0.3))
	add_child(rock)
	await _wait(1.0)
	var burst: Array[bool] = [false]
	rock.burst.connect(func() -> void: burst[0] = true)
	_begin()
	_part("pickaxe, the boulder")
	for i: int in MOST_BLOWS:
		await _tap(&"use")
		await _wait(0.95)
		if burst[0]:
			break
	print("  %5.1f s  it has burst" % _now())
	await _wait(1.8)
	_check(burst[0], "the boulder bursts")
	_done(&"pickaxe")


## Cast, bite, reel in and out of the water, at the next shore.
func _fishes() -> void:
	var shore: Vector3 = _shore()
	_check(shore != Vector3.INF, "there is water to fish in: %s" % shore)
	if shore == Vector3.INF:
		return
	_place = shore
	_stand()
	_player.take_up(QuickFishing.new())
	var skill := _player.skill as QuickFishing
	_look_up(-0.35)
	await _wait(2.0)
	skill.holds_on = 60.0
	var state: Array[int] = [0]
	skill.landed.connect(func(_kind: FishKind, _kilos: float) -> void: state[0] = 1)
	_begin()
	_part("fishing")
	await _hold(&"use", 0.7)
	await _until(func() -> bool: return skill.state == QuickFishing.State.BITE, 6.0)
	await _wait(0.3)
	await get_tree().process_frame
	Input.action_press(&"use")
	await _until(func() -> bool:
		var now := _player.skill as QuickFishing
		if now != null and now.state == QuickFishing.State.REEL:
			if now.running:
				Input.action_release(&"use")
			else:
				Input.action_press(&"use")
		return state[0] == 1, 20.0)
	Input.action_release(&"use")
	_check(state[0] == 1, "a fish is caught")
	await _wait(1.2)
	_done(&"fishing")


## Dry ground with deep water five to eight metres north of it.
func _shore() -> Vector3:
	var best := Vector3.INF
	var least: float = INF
	for x: int in range(-SHORE_AROUND, SHORE_AROUND, 3):
		for z: int in range(-SHORE_AROUND, SHORE_AROUND, 3):
			var at := Vector2(_place.x + x, _place.z + z)
			if _shape.water_depth_at(at.x, at.y) > 0.0 or _shape.water_depth_at(at.x, at.y - 5.0) < 0.5 or _shape.water_depth_at(at.x, at.y - 8.0) < 0.5:
				continue
			var high: float = _shape.height_at(at.x, at.y)
			var over: float = high - _shape.water_level_at(at.x, at.y - 5.0)
			var worst: float = absf(over - 0.5) + absf(_shape.height_at(at.x, at.y + 1.0) - high)
			if worst < least:
				least = worst
				best = Vector3(at.x, high, at.y)
	return best


func _look_up(pitch: float) -> void:
	_player.get_node("CameraRig").set("pitch", pitch)


func _until(done: Callable, most: float) -> void:
	var end: float = _now() + most
	while not done.call() and _now() < end:
		await get_tree().process_frame


func _now() -> float:
	return (Time.get_ticks_msec() - _began) / 1000.0


func _done(id: StringName) -> void:
	_loud("clip_" + id, 1)
