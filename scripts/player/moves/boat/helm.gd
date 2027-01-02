class_name Helm
extends OtherWay
## The player stands on the stern deck of a Nauen and gives the orders.
## Left, right: steering oar. Forward, back: oars. Run: all strength.
## Jump or use: hoist or lower the sail. Interact: step ashore.

@export var camera_far: float = 6.2
@export var camera_high: float = 1.5
@export var step_ashore: float = 5.5

var boat: Nauen

var _pose: GivenPose
var _hips := Follower.new(1.5, 0.7)
var _seconds: float = 0.0


func _init(ship: Nauen) -> void:
	boat = ship
	runs_smooth = true


func goes_far() -> bool:
	return true


func floats() -> bool:
	return true


func carries() -> Array[Node3D]:
	return [boat]


func _begin() -> void:
	_pose = motion.given
	_pose.plain()
	(player.get_node("Shape") as CollisionShape3D).disabled = true
	rig.call("ignore", boat)
	rig.set("yaw", boat.global_rotation.y)
	rig.set("pitch", -0.20)
	_hips.set_to(Vector3(0, 0.88, 0))
	boat.happened.connect(_on_happened)
	_stand(0.016)


func _end() -> void:
	boat.rudder = 0.0
	boat.oars = 0.0
	boat.hard = false
	if boat.happened.is_connected(_on_happened):
		boat.happened.disconnect(_on_happened)
	(player.get_node("Shape") as CollisionShape3D).disabled = false
	figure.rotation = Vector3(0, figure.rotation.y, 0)


func _advance(delta: float) -> void:
	_seconds += delta
	var order: Vector2 = stick()
	boat.rudder = order.x
	boat.oars = order.y if absf(order.y) > 0.2 else 0.0
	boat.hard = Input.is_action_pressed(&"run")
	if absf(order.x) > 0.6:
		did.emit(&"steered")
	if order.y > 0.5 and boat.speed() > 1.0:
		did.emit(&"rowed")
	if Input.is_action_just_pressed(&"jump") or Input.is_action_just_pressed(&"use"):
		boat.toggle_sail()
	_stand(delta)
	ease_camera(delta, &"extra_distance", camera_far, 1.6)
	ease_camera(delta, &"lower", -camera_high, 1.6)
	lead_camera(delta, boat.global_rotation.y, -0.20, 0.35)
	survival.effort = 0.15
	if _seconds > 0.6 and (Input.is_action_just_pressed(&"interact") and not Reading.takes(&"interact") or Input.is_action_just_pressed(&"put_away")):
		_go_ashore()


func _on_happened(what: StringName) -> void:
	did.emit(what)
	if what == &"too_much" or what == &"bumped":
		Lesson.remark("boat_" + what, 4.0)


## The feet follow the deck, the body stays upright over them.
func _stand(delta: float) -> void:
	var deck: Transform3D = boat.hull.global_transform
	player.global_position = deck * Nauen.HELM
	player.velocity = Vector3.ZERO
	figure.global_rotation = Vector3(0, boat.global_rotation.y, 0)
	var into: Transform3D = figure.global_transform.affine_inverse()
	var loom: Array[Transform3D] = boat.loom()
	var grips: Array[Transform3D] = [into * loom[1], into * loom[0]]
	motion.grips = grips
	motion.grip_weight = Vector2.ONE
	var middle: Vector3 = (grips[0].origin + grips[1].origin) * 0.5
	var tilt: Vector3 = boat.hull.rotation
	var goal := Vector3(clampf(middle.x - 0.32, -0.32, 0.30) * 0.7 - tilt.z * 0.35, 0.86 - 0.05 * absf(boat.rudder), 0.02 - tilt.x * 0.3)
	var hips: Vector3 = _hips.follow(goal, delta)
	_pose.hips = hips
	_pose.turn = Quaternion(Vector3.UP, -0.22) * Quaternion(Vector3.BACK, -tilt.z * 0.35 - hips.x * 0.25) * Quaternion(Vector3.RIGHT, -0.06)
	_pose.curl = 7.0 + 5.0 * absf(boat.rudder)
	_pose.twist = clampf(-(middle.x - hips.x) * 0.7, -0.6, 0.6)
	_pose.head = -8.0
	_pose.look = clampf(0.25 - boat.rudder * 0.3, -0.5, 0.6)
	var floor_turn: Basis = into.basis * deck.basis
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var foot: Vector3 = into * (deck * (Nauen.HELM + Vector3(side * 0.19, 0.09, -0.13 if i == 0 else 0.15)))
		_pose.ankles[i] = foot
		_pose.tilts[i] = asin(clampf(-floor_turn.z.y, -0.6, 0.6))
		_pose.yaws[i] = -side * 0.22


func _go_ashore() -> void:
	if boat.velocity.length() > 1.1:
		Prompt.tell("Too fast to step off")
		return
	var from: Vector3 = boat.global_position
	var surface: float = shape.water_level_at(from.x, from.z)
	var best := Vector3.INF
	# Planks first, then dry land, the nearest first.
	for out: float in [2.2, 3.0, 4.0, step_ashore]:
		for along: int in range(-6, 7):
			for side: float in [-1.0, 1.0]:
				var spot: Vector3 = boat.global_transform * Vector3(side * out, 0, along)
				if can_stand(Vector3(spot.x, surface, spot.z), 2.4, 0.05, boat) and (best == Vector3.INF or spot.distance_to(player.global_position) < best.distance_to(player.global_position)):
					best = Vector3(spot.x, ground_under(Vector3(spot.x, surface, spot.z), 3.0, 1.0).position.y, spot.z)
		if best != Vector3.INF:
			break
	for i: int in 5:
		var spot: Vector3 = boat.global_transform * Vector3(0, 0, -6.2 - i * 0.5)
		if best == Vector3.INF and can_stand(Vector3(spot.x, surface, spot.z), 2.4, 0.05, boat):
			best = Vector3(spot.x, ground_under(Vector3(spot.x, surface, spot.z), 3.0, 1.0).position.y, spot.z)
	if best == Vector3.INF:
		Prompt.tell("Too far from the shore")
		return
	boat.moored = true
	boat.sail.wanted = 0.0
	did.emit(&"landed")
	player.on_foot()
	player.global_position = best + Vector3.UP * 0.08
	player.velocity = Vector3.ZERO
	rig.call("snap")
