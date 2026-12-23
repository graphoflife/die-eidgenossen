class_name Flying
extends OtherWay
## Flying for the maker of the world, F2. WASD where the camera looks, Space up,
## Ctrl down, Shift fast. Goes through everything except the ground.

@export var speed: float = 14.0
@export var fast_speed: float = 90.0
@export var response: float = 5.0
## Lowest height over the ground, metres.
@export var lowest: float = 0.4

var _flight := Vector3.ZERO


func _begin() -> void:
	motion.act = &""
	motion.airborne = true
	rig.set("extra_distance", 1.5)


func _advance(delta: float) -> void:
	var yaw: float = rig.get("yaw")
	var pitch: float = rig.get("pitch")
	var ahead: Vector3 = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Vector3.FORWARD
	var side: Vector3 = Basis(Vector3.UP, yaw) * Vector3.RIGHT
	var up: float = Input.get_action_strength(&"jump") - Input.get_action_strength(&"sneak")
	var wish: Vector3 = (ahead * stick().y + side * stick().x + Vector3.UP * up).limit_length(1.0)
	_flight = _flight.lerp(wish * (fast_speed if Input.is_action_pressed(&"run") else speed), 1.0 - exp(-response * delta))
	player.velocity = _flight
	var to: Vector3 = player.global_position + _flight * delta
	to.y = maxf(to.y, shape.height_at(to.x, to.z) + lowest)
	player.global_position = to
	if level(_flight).length() > 0.5:
		var body: Node3D = player.get_node("Body")
		body.rotation.y = lerp_angle(body.rotation.y, yaw, 1.0 - exp(-6.0 * delta))


func _end() -> void:
	motion.airborne = false
	player.velocity = Vector3.ZERO


## On or off for the player.
static func toggle(who: Player) -> void:
	if who.other_way is Flying:
		who.on_foot()
	else:
		who.go_by(Flying.new())
