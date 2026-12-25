extends "res://tools/wield_test.gd"
## Open tools/wield_strip.tscn, run with --fixed-fps 60, in a real window: three
## blows against somebody and his fall, a guard and a shot, picture by picture.
## Pictures: output_folder/<scene>_<number>.png

@export var output_folder: String = "res://.godot/wield"
@export var weapon: StringName = &"sword"
@export var scenes: Array[String] = ["row", "own", "after", "bow", "beam"]

var _eye := Camera3D.new()


func _ready() -> void:
	get_window().size = Vector2i(960, 640)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_folder))
	_world = (load("res://scenes/dev_world.tscn") as PackedScene).instantiate()
	add_child(_world)
	_player = _world.get_node("Player")
	_shape = TerrainShape.shared()
	_eye.fov = 36.0
	add_child(_eye)
	DayClock.running = false
	DayClock.set_hours(10.5)
	seed(4)
	await _wait(1.0)
	# Another window may hold the mouse; then the buttons would not count.
	if not Gear.listens():
		Device.kind = Device.Kind.PAD
	_player.gear.choose(weapon)
	for one: String in scenes:
		await call("_film_" + one, one)
	get_tree().quit()


func _beside(at: Vector3, from: Vector3) -> void:
	_eye.global_position = at + from
	_eye.look_at(at)
	_eye.make_current()


func _own_camera() -> void:
	(_player.get_node("CameraRig/Arm/Camera") as Camera3D).make_current()


func _shoot(id: String, number: int) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(output_folder.path_join("%s_%02d.png" % [id, number]))


func _row(id: String, own: bool) -> void:
	_player.gear.choose(weapon)
	await _stand(Vector2(-12, 50))
	_player.gear.draw()
	var man: Figure = await _person(Vector2(-12, 48.0), 1.0, false)
	man.rotation.y = PI
	await _wait(0.6)
	if own:
		_own_camera()
	else:
		_beside(_player.global_position + Vector3(0, 0.95, -1.3), Vector3(-4.6, 0.6, 0.5))
	for i: int in 84:
		if i in [0, 20, 40]:
			Input.action_press(&"use")
		elif i in [3, 23, 43]:
			Input.action_release(&"use")
		if man.blow != null and i == 38:
			man.blow.life = minf(man.blow.life, 1.0)
		if i in [4, 7, 10, 13, 17, 24, 27, 30, 34, 44, 47, 50, 54, 62, 70, 82]:
			await _shoot(id, [4, 7, 10, 13, 17, 24, 27, 30, 34, 44, 47, 50, 54, 62, 70, 82].find(i))
		await get_tree().process_frame


func _film_row(id: String) -> void:
	await _row(id, false)


func _film_own(id: String) -> void:
	await _row(id, true)


## The dead one, some seconds later.
func _film_after(id: String) -> void:
	await _wait(5.0)
	_beside(_player.global_position + Vector3(0, 0.3, -2.4), Vector3(2.6, 1.9, 0.8))
	await _shoot(id, 0)
	_own_camera()
	await _shoot(id, 1)


func _film_bow(id: String) -> void:
	await _stand(Vector2(20, -10))
	_player.gear.choose(&"bow")
	_player.gear.draw()
	_own_camera()
	Input.action_press(&"use")
	await _wait(1.0)
	await _shoot(id, 0)
	Input.action_release(&"use")
	for i: int in 24:
		await get_tree().process_frame
		if i in [2, 8, 16, 22]:
			await _shoot(id, 1 + [2, 8, 16, 22].find(i))


func _film_beam(id: String) -> void:
	_beside(_shape.on_ground(Vector2(22, -26), 1.8), Vector3(1.0, 0.4, 9.0))
	await _wait(0.3)
	await _shoot(id, 0)


## Three who fight, seen by the player: guard, step at the last moment, answer.
func _film_three(id: String) -> void:
	await _stand(Vector2(-12, 55))
	_player.life.left = 5.0
	_own_camera()
	(_world.find_children("*", "BrawlYard", true, false)[0] as BrawlYard).call("_try", &"guard")
	Input.action_press(&"aim")
	var shot: int = 0
	for i: int in 420:
		await get_tree().process_frame
		if i % 60 == 30 and shot < 6:
			await _shoot(id, shot)
			shot += 1
		var one: Figure = _wield().target.thing as Figure if _wield() != null and _wield().target != null else null
		if one != null and one.blow.will.threat > 0.95 and _player.is_on_floor() and i > 90:
			Input.action_press(&"move_right")
			await _tap(&"jump")
			Input.action_release(&"move_right")
			await _shoot(id, 6)
			await _tap(&"use")
			await _wait(0.12)
			await _shoot(id, 7)
			break
	Input.action_release(&"aim")
	await _wait(1.5)


func _film_free(id: String) -> void:
	await _stand(Vector2(-12, 56))
	_player.life.left = 5.0
	_own_camera()
	(_world.find_children("*", "BrawlYard", true, false)[0] as BrawlYard).call("_try", &"free")
	for i: int in 100:
		if i % 22 == 0:
			Input.action_press(&"use")
		elif i % 22 == 3:
			Input.action_release(&"use")
		await get_tree().process_frame
		if i % 12 == 6 and i / 12 < 8:
			await _shoot(id, i / 12)
	FightWay.choose(&"guard")


func _film_arc(id: String) -> void:
	for which: StringName in [&"strong", &"quick"]:
		BowWay.choose(which)
		await _stand(Vector2(20, -12.5))
		_player.gear.choose(&"bow")
		_player.gear.draw()
		_own_camera()
		_player.get_node("CameraRig").set("pitch", 0.06)
		Input.action_press(&"use")
		await _wait(1.6)
		await _shoot(id, 0 if which == &"strong" else 1)
		Input.action_release(&"use")
		await _wait(0.4)
	BowWay.choose(&"steady")


## C against somebody, then each weapon at the moment of its blow.
func _film_heavy(id: String) -> void:
	FightWay.choose(&"heavy")
	await _row(id, false)
	FightWay.choose(&"guard")


func _film_all(id: String) -> void:
	var number: int = 0
	for which: StringName in [&"fist", &"two_hander", &"halberd", &"spear", &"dagger", &"axe", &"pickaxe", &"cudgel"]:
		_player.gear.choose(which)
		await _stand(Vector2(-12, 50))
		_player.gear.draw()
		var man: Figure = await _person(Vector2(-12, 48.2), 1.0, false)
		man.rotation.y = PI
		await _wait(0.5)
		_beside(_player.global_position + Vector3(0, 1.1, -0.8), Vector3(-3.6, 0.6, 1.6))
		await _tap(&"use")
		var next: int = 0
		for i: int in 80:
			var u: float = _wield().play.swung()
			if u > [-0.6, 0.6][next]:
				await _shoot(id, number + next)
				next += 1
				if next == 2:
					break
			await get_tree().process_frame
		number += 2
		await _wait(0.4)
		man.queue_free()
	_player.gear.choose(weapon)


## Each fighter close by.
func _film_who(id: String) -> void:
	await _stand(Vector2(-12, 56))
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i: int in 6:
		var one: Figure = Fighters.make(i / 2 as Fighters.Kind, rng)
		_world.add_child(one)
		one.global_position = _shape.on_ground(Vector2(-14.5 + i, 50))
		one.rotation.y = PI
	await _wait(0.8)
	_player.put_at(_shape.on_ground(Vector2(-12, 60), 0.05), 0.0)
	_beside(_shape.on_ground(Vector2(-12, 50), 1.0), Vector3(0, 0.4, 7.5))
	await _shoot(id, 0)


## The row close by, from half in front, so that body and feet are seen.
func _film_close(id: String) -> void:
	await _stand(Vector2(-6, 44))
	_player.gear.choose(weapon)
	_player.gear.draw()
	var man: Figure = await _person(Vector2(-6, 42.0), 1.0, false)
	man.rotation.y = PI
	await _wait(0.6)
	_beside(_player.global_position + Vector3(0, 0.95, -1.5), Vector3(-5.2, 0.35, 0.9))
	for i: int in 96:
		if i in [0, 20, 40]:
			Input.action_press(&"use")
		elif i in [3, 23, 43]:
			Input.action_release(&"use")
		if man.blow != null and i == 38:
			man.blow.life = minf(man.blow.life, 1.0)
		if i % 6 == 3:
			await _shoot(id, i / 6)
		await get_tree().process_frame


## The fall close by, from three sides, and the dead one from above.
func _film_fall(id: String) -> void:
	var number: int = 0
	for way: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.RIGHT]:
		await _stand(Vector2(-6, 52))
		var man: Figure = await _person(Vector2(-6, 42.0), 1.0, false)
		man.rotation.y = PI
		await _wait(0.4)
		_beside(man.global_position + Vector3(0, 0.7, 0) + way * 0.8, Vector3(-4.0, 1.1, 1.0) if way.x == 0.0 else Vector3(0.6, 1.1, 4.0))
		man.blow.life = 0.5
		Hit.strike(man, &"sword", 1.2, way, man.global_position + Vector3.UP * 1.3 - way * 0.2, _player)
		for i: int in 80:
			await get_tree().process_frame
			if i in [4, 14, 24, 34, 75]:
				await _shoot(id, number)
				number += 1
		man.queue_free()


## The face of one who is hit, and of one who lies there.
func _film_face(id: String) -> void:
	var number: int = 0
	for last: bool in [false, true]:
		await _stand(Vector2(-6, 52))
		var man: Figure = await _person(Vector2(-6, 42.0), 1.0, false)
		man.rotation.y = PI
		man.look.armed = true
		await _wait(0.5)
		if last:
			man.wake()
			man.blow.life = 0.4
		_beside(man.global_position + Vector3(0, 1.58, 0.0), Vector3(0.35, 0.05, 0.95))
		await _shoot(id, number)
		number += 1
		Hit.strike(man, &"sword", 1.0, Vector3.FORWARD, man.global_position + Vector3(0, 1.3, 0.2), _player)
		for i: int in 150:
			await get_tree().process_frame
			var head: Vector3 = man.motion.chest.origin + Vector3.UP * 0.28
			var at: Vector3 = man.get_child(0).global_transform * head if not man.blow.is_down() else man.blow.held().origin + Vector3(0, 0.25, -1.5)
			_beside(at, Vector3(0.35, 0.05, 0.95) if not man.blow.is_down() else Vector3(0.6, 0.9, -0.15))
			if i in [8, 20, 34, 70, 145]:
				await _shoot(id, number)
				number += 1
		man.queue_free()


## Somebody else strikes with the same weapon, seen from the side.
func _film_them(id: String) -> void:
	await _stand(Vector2(-6, 44))
	var man: Figure = await _person(Vector2(-6, 41.6), 0.0, true)
	man.wake().weapon = weapon
	man.blow.will.fight(_player)
	var number: int = 0
	var since: int = -1
	for i: int in 900:
		await get_tree().process_frame
		_player.life.left = 5.0
		var play: SwordPlay = man.blow.will.play
		since = since + 1 if play != null and play.striking() and play.swung() > -0.98 else -1
		if since >= 0 and since % 3 == 0:
			_beside((_player.global_position + man.blow.held().origin) * 0.5 + Vector3(0, 1.0, 0), Vector3(-4.4, 0.3, 0.6))
			await _shoot(id, number)
			number += 1
			if number == 6:
				break


## The same with a sword for both hands.
func _film_both(id: String) -> void:
	weapon = &"two_hander"
	await _film_close(id)
	weapon = &"sword"
