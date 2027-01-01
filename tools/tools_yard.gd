extends "res://tools/arms_yard.gd"
## Open tools/tools_yard.tscn and press F6. Tools, wood, stone, iron and the horse for the ear:
## fells a tree, breaks a boulder, strikes the anvil, fishes, throws the hook, rides over all
## grounds, and records each of it into .godot/steps/. Real time, never with --fixed-fps.
## Tree, boulder and horse are those of the game. Smithy, fishing and hook are only played
## from ROWS, at the times and volumes of their scripts, because they need a place of their own.

const PACES: Array[float] = [1.6, 4.0, 11.0]
## name: [seconds until the next one, sound, dB, pitch]
const ROWS: Dictionary[String, Array] = {
	"tools_smithy": [[0.25, &"arms/swish_heavy", -14.0, 1.2], [0.6, &"tools/anvil", 0.0, 0.90], [0.25, &"arms/swish_heavy", -14.0, 1.2], [0.6, &"tools/anvil", 0.0, 1.0],
		[0.25, &"arms/swish_heavy", -14.0, 1.2], [1.2, &"tools/anvil", 3.0, 1.12], [1.5, &"tools/bellows", -2.0, 1.0], [0.0, &"tools/fish", -2.0, 1.15], [1.6, &"rain_roof", 10.0, 1.6]],
	"tools_fishing": [[0.8, &"arms/swish_light", -8.0, 1.05], [1.4, &"tools/plop", -5.0, 1.0], [0.9, &"tools/plop", -16.0, 1.2], [0.7, &"tools/plop", 1.0, 0.8],
		[0.0, &"tools/fish", 0.0, 1.1], [1.2, &"tools/rod_bends", -6.0, 1.1], [1.0, &"tools/fish", 3.0, 0.88], [1.2, &"tools/fish", 4.0, 1.0]],
	"tools_hook": [[0.4, &"tools/hook_throw", -4.0, 1.0], [0.0, &"tools/hook_bites", 2.0, 1.0], [1.6, &"rope", -6.0, 1.0], [0.4, &"tools/hook_throw", -4.0, 1.0], [1.2, &"tools/hook_misses", -8.0, 1.0]],
}

var _horse: Horse


func _tour() -> void:
	StepsYardShape.strips = [&"grass"]
	_player.put_at(PLACE, 0.0)
	await _wait(1.0)
	await _fells()
	await _breaks()
	for id: String in ROWS:
		await _rows(id, ROWS[id])
	await _rides()


func _fells() -> void:
	var one := StandingTrees.One.new()
	one.kind = "larch"
	one.place = Transform3D(Basis.IDENTITY, PLACE + Vector3(0, 0, -1.6))
	one.custom = Color(1, 1, 0.5, TreeKinds.KINDS[one.kind][1])
	var tree := StruckTree.new(one)
	add_child(tree)
	await _wait(1.5)
	_begin()
	var blows: int = 0
	while tree.still_stands() and blows < 20:
		blows += 1
		_strike(tree, &"axe", tree.stands_at() + Vector3(0, 0.9, 0.3))
		await _wait(0.9)
	await _wait(5.0)
	_loud("tools_tree", blows + 1)
	_check(not tree.still_stands(), "the tree is down after %d blows" % blows)
	tree.queue_free()


func _breaks() -> void:
	var rock := StruckRock.new(LyingRocks.single(PLACE + Vector3(0, 0.4, -1.8), 0.8, 0, 0.3))
	add_child(rock)
	await _wait(1.0)
	_begin()
	var burst: Array[bool] = [false]
	rock.burst.connect(func() -> void: burst[0] = true)
	for i: int in 20:
		_strike(rock, &"pickaxe", PLACE + Vector3(0, 0.9, -1.2))
		await _wait(0.9)
		if burst[0]:
			break
	await _wait(1.6)
	_loud("tools_rock", 3)
	_check(burst[0], "the boulder bursts")


func _strike(what: Object, tool: StringName, at: Vector3) -> void:
	var hit: Hit = Hit.make(tool, 1.0, Vector3.FORWARD, at)
	hit.by = _player
	var material: StringName = what.call(&"take_hit", hit)
	if material != Hit.SILENT:
		HitFeel.show(self, hit, material)


func _rows(id: String, rows: Array) -> void:
	_begin()
	await _wait(0.4)
	var begins: int = 0
	for row: Array in rows:
		SkillSounds.play(self, row[1], _player.global_position + Vector3(0, 1.0, -1.2), row[2], row[3], 1.4 if row[1] == &"rain_roof" else 0.0)
		begins += 1 if float(row[0]) > 0.5 else 0
		await _wait(row[0])
	_loud(id, begins / 2)


## Over every ground in a walk, a trot and a gallop, then its voices.
func _rides() -> void:
	StepsYardShape.strips = [&"grass", &"dirt", &"cobbles", &"bridge", &"snow", &"water"]
	_horse = Horse.new()
	add_child(_horse)
	for i: int in PACES.size():
		_horse.global_position = Vector3(0, 0.1, 0.5)
		_horse.rotation.y = 0.0
		await _wait(0.6)
		_begin()
		while _horse.global_position.z > -StepsYardShape.LONG * StepsYardShape.strips.size() + 1.0 and _now() < 50.0:
			_horse.wish = PACES[i]
			_player.put_at(_horse.global_position + Vector3(2.0, 0, 1.0), 0.0)
			await get_tree().physics_frame
		_horse.wish = 0.0
		await _wait(0.8)
		_loud("horse_" + ["walk", "trot", "gallop"][i], 12)
	_begin()
	for voice: StringName in [&"horse/snort", &"horse/snort", &"horse/snort", &"horse/snort", &"horse/breath", &"horse/breath", &"horse/neigh", &"horse/neigh", &"horse/neigh", &"horse/saddle"] as Array[StringName]:
		HorseSounds.voice(_horse, voice, 0.0)
		await _wait(1.8)
	HorseSounds.lands(_horse)
	await _wait(1.0)
	_loud("horse_voices", 6)
	_horse.queue_free()
