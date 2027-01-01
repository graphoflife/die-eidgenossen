extends "res://tools/wield_test.gd"
## Open tools/swing_air_test.tscn and press F6. Hears by numbers: the loudest moment of the woosh
## (measured in the WAV file) against the fastest moment of the tip of the blade, for every weapon,
## into the air, into a man, with all force, at work and in the hands of others; and the sound of
## the hit against the hit-stop.

const MOST: float = 0.04
const HIT_MOST: float = 0.02
const WINDOW: float = 0.03

## One blow of one fencer: what has been seen of it so far.
class Blow:
	var play: SwordPlay
	var model: Node3D
	var long: float
	## The figure as it is seen: between two steps of the physics.
	var body: Node3D
	var number: int = 0
	var fastest: float = 0.0
	var at: float = -1.0
	var stopped: float = -1.0
	var last := Vector3.INF

## Ids of weapons, work, others; empty = all.
@export var only: Array[StringName] = []

var _watched: Blow
## [when the loudest moment of a woosh comes], and when a hit was heard.
var _wooshes: Array[float] = []
var _hits: Array[float] = []
## Counted at the end of each part, so that one that breaks off is noticed.
var _parts: int = 1
var _peaks: Dictionary[String, float] = {}


func _ready() -> void:
	process_priority = 100
	get_tree().node_added.connect(_added)
	_world = (load("res://scenes/dev_world.tscn") as PackedScene).instantiate()
	add_child(_world)
	_player = _world.get_node("Player")
	_shape = TerrainShape.shared()
	await _wait(1.0)
	for id: StringName in Gear.ALL:
		if (only.is_empty() or id in only) and Gear.INFO[id].kind not in [&"bow", &"hook", &"bomb", &"boomerang", &"hoist"]:
			await _swings(id)
	if only.is_empty() or &"work" in only:
		await _work()
	if only.is_empty() or &"others" in only:
		await _others()
	_check("all parts have been measured", _parts == 3 or not only.is_empty(), "%d of 3" % _parts)
	print("swing air test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _swings(id: StringName) -> void:
	await _ready_with(id)
	# The whole row: each blow of it has a curve of its own.
	for i: int in 3:
		_watch(_wield().play, _wield()._model, _wield().figure)
		await _tap(&"use")
		await _judged("%s, blow %d, into the air" % [id, i + 1], false, 0.45)
	await _ready_with(id)
	await _held()
	await _judged("%s, held, into the air" % id)
	# Close by, and so far away that a step has to bring the blade there.
	for far: float in [1.4, 2.6] as Array[float]:
		await _ready_with(id)
		var man: Figure = await _person(Vector2(-13, 30.0 - far), 1.0)
		man.wake().stays = true
		await _tap(&"use")
		await _judged("%s, a man at %.1f m" % [id, far], true)
		man.queue_free()
	await _ready_with(id)
	var one: Figure = await _person(Vector2(-13, 28.6), 1.0)
	one.wake().stays = true
	await _held()
	await _judged("%s, held, a man" % id, true)
	one.queue_free()


func _work() -> void:
	await _ready_with(&"pickaxe")
	var rock := StruckRock.new(LyingRocks.single(_shape.on_ground(Vector2(-13, 28.5)) + Vector3.UP * 0.4, 0.8, 0, 0.3))
	_world.add_child(rock)
	await _wait(0.3)
	await _tap(&"use")
	await _judged("pickaxe, a boulder", true)
	rock.queue_free()
	await _ready_with(&"axe")
	var tree := StandingTrees.One.new()
	tree.kind = "larch"
	tree.place = Transform3D(Basis.IDENTITY, _shape.on_ground(Vector2(-13, 28.6)))
	tree.custom = Color(1, 1, 0.5, TreeKinds.KINDS[tree.kind][1])
	var stands := StruckTree.new(tree)
	_world.add_child(stands)
	await _wait(0.3)
	await _tap(&"use")
	await _judged("axe, a tree", true)
	stands.queue_free()
	_parts += 1


func _others() -> void:
	for id: StringName in [&"sword", &"halberd", &"cudgel"] as Array[StringName]:
		await _stand(Vector2(-13, 30))
		_player.put_away()
		_player.life.left = 5.0
		var man: Figure = await _person(Vector2(-13, 28.4), 0.0, true)
		man.wake().weapon = id
		man.wake().fight(_player)
		var will: FigureWill = man.blow.will
		_watch(will.play, will._model, man)
		for i: int in 600:
			await get_tree().process_frame
			if will.play != null and will.play.met:
				break
		await _judged("somebody with a %s" % id)
		man.queue_free()
	_parts += 1


func _ready_with(id: StringName) -> void:
	await _stand(Vector2(-13, 30))
	_player.life.left = 5.0
	_player.gear.choose(id)
	_player.gear.draw()
	await _wait(0.5)
	_watch(_wield().play, _wield()._model, _wield().figure)


func _held() -> void:
	Input.action_press(&"use")
	await _wait(1.0)
	Input.action_release(&"use")
	await get_tree().process_frame


func _watch(play: SwordPlay, model: Node3D, body: Node3D) -> void:
	_watched = Blow.new()
	_watched.play = play
	_watched.model = model
	_watched.body = body
	# A fist has no blade: the knuckles count.
	_watched.long = Wielding._measure(model) if not model.find_children("*", "MeshInstance3D", true, false).is_empty() else 0.0
	_watched.number = play.blows
	_wooshes.clear()
	_hits.clear()


func _process(delta: float) -> void:
	super(delta)
	if _watched == null or not is_instance_valid(_watched.model) or not is_instance_valid(_watched.body):
		return
	var it: Blow = _watched
	if it.play.frozen > 0.0 and it.stopped < 0.0:
		it.stopped = _seconds
	var tip: Vector3 = it.model.global_transform * Vector3(0, it.long, 0) - Smooth.seen(it.body).origin
	var pace: float = tip.distance_to(it.last) / maxf(delta, 0.001) if it.last != Vector3.INF else 0.0
	it.last = tip
	# Only while it falls: lifting may be quick, too.
	if it.play.blows > it.number and it.play.striking() and not it.play.held_back and it.play.seconds_to_hit() - it.play.time < it.play.seconds_of_fall() and pace > it.fastest and it.stopped < 0.0:
		it.fastest = pace
		it.at = _seconds - delta * 0.5


func _judged(what: String, meets: bool = false, seconds: float = 0.95) -> void:
	await _wait(seconds)
	var it: Blow = _watched
	_watched = null
	var off: float = (_wooshes[0] - it.at) if not _wooshes.is_empty() else INF
	_check("%s: woosh and blade" % what, _wooshes.size() == 1 and absf(off) <= MOST, "%+.3f s, %d wooshes, the tip at %.0f m/s" % [off, _wooshes.size(), it.fastest])
	if meets:
		var heard: float = (_hits[0] - it.stopped) if not _hits.is_empty() and it.stopped >= 0.0 else INF
		_check("%s: hit and hit-stop" % what, absf(heard) <= HIT_MOST, "%+.3f s" % heard)


func _added(node: Node) -> void:
	var player := node as AudioStreamPlayer3D
	if player == null or player.stream == null or _watched == null:
		return
	var path: String = player.stream.resource_path
	if path.contains("/swish"):
		await get_tree().process_frame
		if is_instance_valid(player):
			_wooshes.append(_seconds - get_process_delta_time() + (_peak(path) - float(player.get_meta(&"from", 0.0))) / player.pitch_scale)
	elif path.contains("/gathers"):
		return
	elif path.contains("/arms/") or path.contains("/tools/") or path.contains("fight_"):
		_hits.append(_seconds)


## Where a file is loudest, seconds. The game hears a pressed copy, so the WAV itself is read.
func _peak(path: String) -> float:
	if not _peaks.has(path):
		var data: PackedByteArray = FileAccess.get_file_as_bytes(path).slice(44)
		var piece: int = int(WINDOW * 44100.0)
		var most: float = 0.0
		for from: int in range(0, data.size() / 2 - piece, 88):
			var sum: float = 0.0
			for i: int in range(from, from + piece, 8):
				sum += pow(data.decode_s16(i * 2) / 32768.0, 2.0)
			if sum > most:
				most = sum
				_peaks[path] = (from + piece * 0.5) / 44100.0
	return _peaks[path]
