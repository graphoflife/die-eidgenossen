extends "res://tools/steps_yard.gd"
## Open tools/arms_yard.tscn and press F6. Weapons, bow and crossbow for the ear: takes them in
## hand, swings, strikes wood, stone, iron and a man, parries, shoots, and records each of it
## into .godot/steps/. Real time, never with --fixed-fps.

const WEAPONS: Array[StringName] = [&"sword", &"dagger", &"two_hander", &"halberd", &"spear", &"cudgel"]
const STRIKES: Array[StringName] = [&"sword", &"axe", &"halberd", &"cudgel"]
## Softer than this nobody hears a weapon, dB.
const HEARD: float = -36.0
const PIECE: float = 0.05
const TARGETS: Dictionary[StringName, float] = {&"wood": -3.0, &"stone": 0.0}
## The place, clear of the pool and the slope.
const PLACE := Vector3(0, 0.02, 40.0)


func _tour() -> void:
	StepsYardShape.strips = [&"grass"]
	_targets()
	_player.gear.owned.assign(Gear.INFO.keys())
	_player.put_at(PLACE, 0.0)
	await _wait(1.0)
	await _airs()
	await _meets()
	await _men()
	await _parries()
	await _shoots()


func _targets() -> void:
	for made_of: StringName in TARGETS:
		LabParts.box(self, PLACE + Vector3(TARGETS[made_of], 0, -9.0), Vector3(2.0, 3.0, 0.4)).set_meta(&"made_of", made_of)


## In hand, three times through the air, and away.
func _airs() -> void:
	_begin()
	for id: StringName in WEAPONS:
		_player.gear.choose(id)
		_player.gear.draw()
		await _wait(0.9)
		for i: int in 3:
			await _tap(&"use")
			await _wait(0.65)
		await _wait(0.5)
		await _tap(&"put_away")
		await _wait(0.8)
	_loud("arms_air", 12)


func _meets() -> void:
	_begin()
	for tool: StringName in STRIKES:
		for made_of: StringName in [&"wood", &"stone", &"iron", &"flesh"] as Array[StringName]:
			for i: int in 2:
				HitFeel.show(self, Hit.make(tool, 1.0, Vector3.FORWARD, _player.global_position + Vector3(0, 1.2, -1.4)), made_of)
				await _wait(0.75)
	_loud("arms_hits", 32)


## Three blows at a man who takes them.
func _men() -> void:
	_begin()
	for id: StringName in [&"sword", &"halberd", &"cudgel"] as Array[StringName]:
		_player.gear.choose(id)
		_player.gear.draw()
		var man: Figure = _man(1.5)
		await _wait(0.9)
		for i: int in 3:
			await _tap(&"use")
			await _wait(0.8)
		await _wait(1.0)
		man.queue_free()
	_loud("arms_men", 9)


## Somebody strikes, the sword is held against it: at once and late.
func _parries() -> void:
	_player.gear.choose(&"sword")
	_player.gear.draw()
	await _wait(1.0)
	_begin()
	for late: float in [0.1, 0.8, 0.1, 0.8] as Array[float]:
		await get_tree().process_frame
		Input.action_press(&"aim")
		await _wait(late)
		(_player.skill as Wielding).defend(Hit.make(&"sword", 1.0, _player.get_node("Body").global_basis.z, _player.global_position + Vector3.UP))
		await _wait(0.6)
		Input.action_release(&"aim")
		await _wait(0.8)
	_loud("arms_parry", 4)


func _shoots() -> void:
	for id: StringName in [&"bow", &"crossbow"] as Array[StringName]:
		_player.gear.choose(id)
		_player.gear.draw()
		await _wait(0.8)
		var man: Figure = null
		_begin()
		for aside: float in [TARGETS[&"wood"], TARGETS[&"stone"], 3.0, 8.0] as Array[float]:
			_player.put_at(PLACE + Vector3(aside, 0, 0), 0.0)
			_player.get_node("CameraRig").set("yaw", 0.0)
			_player.get_node("CameraRig").set("pitch", 0.0 if aside < 8.0 else -0.2)
			if aside == 3.0:
				man = _man(8.0)
			await _wait(0.6)
			await get_tree().process_frame
			Input.action_press(&"use")
			await _wait(1.5)
			Input.action_release(&"use")
			await _wait(0.3)
			if id == &"crossbow":
				await _tap(&"use")
			await _wait(1.3)
		man.queue_free()
		_loud("arms_" + id, 6)


func _man(away: float) -> Figure:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var man: Figure = Fighters.make(Fighters.Kind.MERCENARY, rng)
	man.position = Vector3(_player.global_position.x, 0, _player.global_position.z - away)
	man.rotation.y = PI
	add_child(man)
	man.wake().stays = true
	return man


## Pressed at the beginning of a picture, or nobody sees it as "just pressed".
func _tap(key: StringName) -> void:
	await get_tree().process_frame
	await super(key)


## Ends the recording and counts how often something clearly begins in it.
func _loud(id: String, least: int) -> void:
	_end(id)
	var wav := AudioStreamWAV.load_from_file(ProjectSettings.globalize_path("%s%s_%s.wav" % [FOLDER, TAG, id]))
	var data: PackedByteArray = wav.data
	var frame: int = 4 if wav.stereo else 2
	var piece: int = roundi(wav.mix_rate * PIECE) * frame
	var begins: int = 0
	var before: float = -90.0
	for at: int in range(0, data.size() - piece + 1, piece):
		var sum: float = 0.0
		for i: int in range(at, at + piece, frame * 4):
			sum += pow(data.decode_s16(i) / 32768.0, 2.0)
		var now: float = linear_to_db(sqrt(sum / (piece / (frame * 4.0))) + 1e-9)
		if now > HEARD and now > before + 6.0:
			begins += 1
		before = now
	_check(begins >= least, "%s: %d sounds begin in %.1f s, at least %d expected" % [id, begins, data.size() / float(frame * wav.mix_rate), least])
