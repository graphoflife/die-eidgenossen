class_name SkillSounds
extends RefCounted
## Plays one sound at a place, for tools. Everything comes from sounds that
## already exist; pitch and volume make wood, straw and steel out of them. seconds: let a
## long sound fade away after so long, 0 = play it to its end.


## Sounds that stay in memory, so that nothing is read from the disk at the
## moment they are heard.
static var _held: Array[AudioStream] = []


## Call it while a place is built.
static func prepare(ids: Array[StringName]) -> void:
	for id: StringName in ids:
		if Sounds.variants(id) == 0:
			_held.append(Sounds.load_sound(id))
		for i: int in Sounds.variants(id):
			_held.append(Sounds.load_sound("%s_%d" % [id, i + 1]))


static func play(parent: Node, id: StringName, at: Vector3, volume_db: float = 0.0, pitch: float = 1.0,
		seconds: float = 0.0) -> void:
	Sounds.make_buses()
	var player := AudioStreamPlayer3D.new()
	player.stream = Sounds.pick(id) if Sounds.variants(id) > 0 else Sounds.load_sound(id)
	player.volume_db = volume_db
	player.pitch_scale = pitch * randf_range(0.95, 1.05)
	player.unit_size = 5.0
	player.bus = Sounds.NEAR
	var root: Node = parent.get_tree().current_scene if parent.get_tree().current_scene != null else parent
	root.add_child(player)
	player.global_position = at
	player.play()
	player.finished.connect(player.queue_free)
	if seconds > 0.0:
		var fade: Tween = player.create_tween()
		fade.tween_property(player, "volume_db", -50.0, seconds).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		fade.tween_callback(player.queue_free)
