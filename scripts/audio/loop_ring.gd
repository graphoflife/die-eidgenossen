class_name LoopRing
extends Node3D
## One endless sound that comes from several sides at once. Each side starts at
## another moment and has its own loudness, so a gust can wander past.

## Seconds between two looks at the ground.
const LOOK_PAUSE: float = 0.4

var sides: int = 3
var away: float = 9.0
## Seconds until a new loudness is reached.
var ease_seconds: float = 0.6

var _players: Array[AudioStreamPlayer3D] = []
var _wishes := PackedFloat32Array()
var _angle: float = 0.0
var _shares := PackedFloat32Array()
var _look: float = 0.0


static func make(parent: Node, id: StringName, how_many: int, angle: float) -> LoopRing:
	var ring := LoopRing.new()
	ring.sides = how_many
	ring._angle = angle
	parent.add_child(ring)
	for i: int in how_many:
		var player: AudioStreamPlayer3D = Sounds.player_3d(ring, id, -80.0, ring.away, Sounds.OUTSIDE, true)
		player.attenuation_filter_cutoff_hz = 20500.0
		player.panning_strength = 0.8
		ring._players.append(player)
		ring._wishes.append(0.0)
		ring._shares.append(0.0)
	ring._look = randf() * LOOK_PAUSE  # not all rings in the same frame
	return ring


func spot(side: int, ear: Vector3) -> Vector3:
	var angle: float = _angle + TAU * side / sides
	return ear + Vector3(cos(angle), 0.0, sin(angle)) * away


## How much each side is of the wanted kind, 0-1. The ground changes slowly for a
## walker, so it is looked up only now and then.
func look(delta: float, ear: Vector3, share_at: Callable) -> void:
	_look -= delta
	if _look <= 0.0:
		_look = LOOK_PAUSE
		for i: int in sides:
			_shares[i] = share_at.call(spot(i, ear))


func share(side: int) -> float:
	return _shares[side]


func wish(side: int, loud: float) -> void:
	_wishes[side] = loud


func live(delta: float, ear: Vector3) -> void:
	for i: int in sides:
		var player: AudioStreamPlayer3D = _players[i]
		player.position = spot(i, ear)
		var loud: float = lerpf(player.volume_linear, _wishes[i], 1.0 - exp(-delta / ease_seconds))
		player.volume_linear = loud
		if loud > 0.002 and not player.playing:
			player.play(randf() * player.stream.get_length())
		elif loud < 0.001 and player.playing:
			player.stop()
