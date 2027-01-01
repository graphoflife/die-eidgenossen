class_name SkillSounds
extends RefCounted
## Plays one sound at a place, for tools. Everything comes from sounds that
## already exist; pitch and volume make wood, straw and steel out of them. seconds: let a
## long sound fade away after so long, 0 = play it to its end. from: leave out so much of its
## beginning; the rest then comes up quickly instead of with a click.

const COMES_UP: float = 0.02


## Sounds that stay in memory, so that nothing is read from the disk at the
## moment they are heard.
static var _held: Array[AudioStream] = []


## Call it while a place is built: it waits for the disk. In the middle of the game take
## Sounds.prepare(), which reads in the background.
static func prepare(ids: Array[StringName]) -> void:
	for id: StringName in ids:
		if Sounds.variants(id) == 0:
			_held.append(Sounds.load_sound(id))
		for i: int in Sounds.variants(id):
			_held.append(Sounds.load_sound("%s_%d" % [id, i + 1]))


## null and silence if it is still being read: the picture must never wait for a sound.
static func play(parent: Node, id: StringName, at: Vector3, volume_db: float = 0.0, pitch: float = 1.0,
		seconds: float = 0.0, from: float = 0.0) -> AudioStreamPlayer3D:
	var stream: AudioStream = null
	if Sounds.variants(id) > 0:
		stream = Sounds.pick_ready(id)
	elif Sounds.is_read(id):
		stream = Sounds.load_sound(id)
	if stream == null:
		return null
	Sounds.make_buses()
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch * randf_range(0.95, 1.05)
	player.unit_size = 5.0
	player.bus = Sounds.NEAR
	var root: Node = parent.get_tree().current_scene if parent.get_tree().current_scene != null else parent
	root.add_child(player)
	player.global_position = at
	player.play(from)
	if from > 0.0:
		player.volume_db = volume_db - 24.0
		player.create_tween().tween_property(player, "volume_db", volume_db, COMES_UP)
	player.set_meta(&"from", from)
	player.finished.connect(player.queue_free)
	if seconds > 0.0:
		var fade: Tween = player.create_tween()
		fade.tween_property(player, "volume_db", -50.0, seconds).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		fade.tween_callback(player.queue_free)
	return player


## Dies away at once, without a click. Whoever has already ended may be handed over, too.
static func hush(player: AudioStreamPlayer3D, seconds: float) -> void:
	if player == null or not is_instance_valid(player) or player.is_queued_for_deletion():
		return
	var fade: Tween = player.create_tween()
	fade.tween_property(player, "volume_db", player.volume_db - 40.0, seconds)
	fade.tween_callback(player.queue_free)
