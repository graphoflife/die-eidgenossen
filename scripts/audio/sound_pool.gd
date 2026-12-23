class_name SoundPool
extends Node3D
## A few players that take turns with single sounds at places in the world.

## Further away than this a sound gets the long echo of the valley, metres.
const FAR_FROM: float = 38.0

var _players: Array[AudioStreamPlayer3D] = []
var _next: int = 0


static func make(parent: Node, count: int, reach: float) -> SoundPool:
	var pool := SoundPool.new()
	parent.add_child(pool)
	for i: int in count:
		var player := AudioStreamPlayer3D.new()
		player.max_distance = reach
		# Air swallows the bright part of far sounds.
		player.attenuation_filter_cutoff_hz = 6500.0
		player.attenuation_filter_db = -11.0
		pool.add_child(player)
		pool._players.append(player)
	return pool


## Returns the player, for sounds that move.
func say(id: StringName, at: Vector3, volume_db: float, unit_size: float, spread: float = 0.05) -> AudioStreamPlayer3D:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var player: AudioStreamPlayer3D = _free_player()
	player.stream = Sounds.pick(id)
	player.global_position = at
	player.unit_size = unit_size
	player.volume_db = volume_db + randf_range(-2.0, 1.0)
	player.pitch_scale = randf_range(1.0 - spread, 1.0 + spread)
	player.bus = Sounds.FAR if camera != null and camera.global_position.distance_to(at) > FAR_FROM else Sounds.NEAR
	player.play()
	return player


func _free_player() -> AudioStreamPlayer3D:
	for i: int in _players.size():
		_next = (_next + 1) % _players.size()
		if not _players[_next].playing:
			break
	return _players[_next]
