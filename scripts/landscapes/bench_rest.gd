class_name BenchRest
extends Resting
## Resting that begins already seated and only for the view: quiet attitudes,
## no words. The camera breathes slowly and comes back to its first picture
## between the others it finds.

@export var first_seconds: float = 75.0
@export var calm_frame_seconds: float = 48.0

var _first: ViewFrame
var _first_next: bool = false


func _init(where: SeatFinder.Place, first: ViewFrame) -> void:
	super(where)
	_first = first


func _begin() -> void:
	super()
	pose.down = 1.0
	player.rooted = true
	player.facing = atan2(-place.view.x, -place.view.z)
	figure.rotation.y = player.facing
	_take_place(1.0)
	_enter(Phase.SIT)
	_hold_pose()
	rig.set("sunk", _how_low())
	rig.set("_sinking", _how_low())
	look_first(_first)
	seated.emit.call_deferred()


## Shows this picture at once and begins the round of pictures anew.
func look_first(first: ViewFrame) -> void:
	_first = first
	_first_next = false
	rig.set("frame", _first)
	rig.set("yaw", _first.yaw)
	rig.set("pitch", _first.pitch)
	# As if one had been looking for a while.
	rig.set("idle", 100.0)
	rig.set("_framed", 1.0)
	rig.set("_glide", 1.0)
	rig.call("snap")
	_next_frame = first_seconds


func _sit(delta: float) -> void:
	var due: bool = _next_frame - delta < 0.0
	super(delta)
	if due:
		_next_frame = calm_frame_seconds
		if _first_next:
			rig.set("frame", _first)
		_first_next = not _first_next


func fitting() -> Array[StringName]:
	var list: Array[StringName] = super()
	list.erase(&"whittle")
	list.erase(&"doze")
	return list
