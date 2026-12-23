class_name MusicSeat
extends Marker3D
## A place to sit down with an instrument: on the ground, looking along -z.

const GROUP: StringName = &"music_seats"
const REACH: float = 2.6

@export var height: float = 0.46


func _ready() -> void:
	add_to_group(GROUP)


static func nearest(who: Node3D) -> MusicSeat:
	var best: MusicSeat = null
	for seat: MusicSeat in who.get_tree().get_nodes_in_group(GROUP):
		var away: float = seat.global_position.distance_to(who.global_position)
		if away < REACH and (best == null or away < best.global_position.distance_to(who.global_position)):
			best = seat
	return best
