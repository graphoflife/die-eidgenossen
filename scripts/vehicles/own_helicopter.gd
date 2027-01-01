class_name OwnHelicopter
extends OwnCraft
## The rescue helicopter, for the whistle too: it comes over the hills, brakes and lets itself down
## on the nearest free spot, much smaller than the aeroplane needs.

## It comes from so far away and so high above the spot, metres.
@export var way_in: float = 75.0
@export var height: float = 34.0
## Free above the spot, metres.
@export var free_above: float = 30.0


static func of(player: Player) -> OwnHelicopter:
	return player.get_node_or_null("OwnHelicopter")


func _init() -> void:
	name = "OwnHelicopter"
	lands_from = 10.0
	room = 5.0
	# About 10, 15 and 21 degrees.
	tries = [Vector2(0.985, 50.0), Vector2(0.965, 90.0), Vector2(0.933, 130.0)]
	seconds = 5.0
	stands_near = 25.0


func _make() -> Aircraft:
	return Helicopter.new()


func is_kind(what: Vehicle) -> bool:
	return what is Helicopter


func _card() -> StringName:
	return &"helicopter"


func _name_of() -> String:
	return "helicopter"


func _fits(at: Vector3, from: float) -> bool:
	for by: Vector3 in [Vector3.ZERO, Vector3(1, 0, 1), Vector3(-1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, -1)]:
		var foot: Vector3 = at + by * room * 0.7 + Vector3.UP * 1.5
		if not _cast(foot, foot + Vector3.UP * free_above).is_empty():
			return false
	for k: int in 8:
		# Across the view first: one sees its side, and the doors.
		var way := Vector3.FORWARD.rotated(Vector3.UP, -from + k * TAU / 8.0)
		if _cast(at + Vector3.UP * height * 0.6, _on_way(at, way, 0.0)).is_empty():
			_ahead = way
			return true
	return false


## First along, then down.
func _on_way(spot: Vector3, way: Vector3, share: float) -> Vector3:
	var at: Vector3 = spot - way * way_in * pow(1.0 - minf(share / 0.72, 1.0), 2.0)
	var over: float = height * (1.0 - smoothstep(0.30, 1.0, share))
	at.y = maxf(spot.y + over, _land(at) + minf(over, 12.0))
	return at


func _glide(share: float) -> void:
	var helicopter := craft as Helicopter
	var step: float = 0.02
	var at: Vector3 = _on_way(_spot, _ahead, share)
	helicopter.flying = share < 1.0
	helicopter.turning = 1.0
	helicopter.velocity = (_on_way(_spot, _ahead, minf(share + step, 1.0)) - at) / (step * seconds)
	helicopter.speed = Vector2(helicopter.velocity.x, helicopter.velocity.z).length()
	helicopter.throttle = lerpf(0.8, 0.4, share)
	# The nose comes up while it brakes, and sinks again.
	var level := Basis(Vector3.UP, _yaw())
	helicopter.frame = level * Basis(Vector3.RIGHT, 0.24 * smoothstep(0.0, 0.25, share) * (1.0 - smoothstep(0.55, 0.85, share)))
	helicopter.global_transform = Transform3D(level, at)
