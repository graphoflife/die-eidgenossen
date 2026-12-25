class_name Flying
extends OtherWay
## Flying for the maker of the world, F2, again or F to stop. WASD where the camera looks, Space up,
## Ctrl down, Shift fast. Goes through everything except the ground.

@export var speed: float = 14.0
@export var fast_speed: float = 90.0
## With streaming: who keeps Shift down gets faster and faster, up to this, in so many seconds.
@export var top_speed: float = 300.0
@export var top_after: float = 6.0
@export var response: float = 5.0
## Lowest height over the ground, metres.
@export var lowest: float = 0.4

## So high one waits for the ground, metres.
@export var hovers_at: float = 45.0
## On the way down to walk on, while the ground below is still being built.
var sinks: bool = false
var _flight := Vector3.ZERO
var _fast_for: float = 0.0


func _begin() -> void:
	motion.act = &""
	motion.airborne = true
	rig.set("extra_distance", 1.5)
	Journey.stream.prepare()


func _advance(delta: float) -> void:
	if Input.is_action_just_pressed(&"put_away"):
		if not Journey.stream.is_away():
			player.on_foot()
			return
		sinks = not sinks
	var yaw: float = rig.get("yaw")
	var pitch: float = rig.get("pitch")
	var ahead: Vector3 = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Vector3.FORWARD
	var side: Vector3 = Basis(Vector3.UP, yaw) * Vector3.RIGHT
	var up: float = Input.get_action_strength(&"jump") - Input.get_action_strength(&"sneak")
	var is_fast: bool = Input.is_action_pressed(&"run") and stick().length() > 0.1
	_fast_for = _fast_for + delta if is_fast else 0.0
	var wish: Vector3 = (ahead * stick().y + side * stick().x + Vector3.UP * up).limit_length(1.0)
	var most: float = top_speed if Journey.stream.is_on else fast_speed
	var pace: float = lerpf(minf(fast_speed, most), most, smoothstep(1.5, top_after, _fast_for)) if is_fast else speed
	if sinks:
		wish = Vector3.DOWN * 3.0
		pace = speed
		var over: float = player.global_position.y - shape.height_at(player.global_position.x, player.global_position.z)
		# High enough not to stare at bare ground until the place is there.
		var stop_at: float = hovers_at if Journey.stream.is_away() else 0.0
		wish *= smoothstep(stop_at + 1.0, stop_at + 25.0, over)
		if over < 6.0 and not Journey.stream.is_away():
			player.on_foot()
			return
	_flight = _flight.lerp(wish * pace, 1.0 - exp(-response * delta))
	_flight = Journey.stream.hold_back(player.global_position, _flight)
	player.velocity = _flight
	shape = TerrainShape.shared()
	var to: Vector3 = player.global_position + _flight * delta
	to.y = maxf(to.y, shape.height_at(to.x, to.z) + lowest)
	player.global_position = to
	if level(_flight).length() > 0.5:
		var body: Node3D = player.get_node("Body")
		body.rotation.y = lerp_angle(body.rotation.y, yaw, 1.0 - exp(-6.0 * delta))


## The same flight goes on with the player of the next place.
func take_over(old: Flying) -> void:
	_flight = old._flight
	_fast_for = old._fast_for
	sinks = old.sinks


func _end() -> void:
	motion.airborne = false
	player.velocity = Vector3.ZERO


## On or off for the player.
static func toggle(who: Player) -> void:
	if who.other_way is Flying:
		if Journey.stream.is_away():
			(who.other_way as Flying).sinks = true
		else:
			who.on_foot()
	else:
		who.go_by(Flying.new())
