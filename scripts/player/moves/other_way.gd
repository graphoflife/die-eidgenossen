class_name OtherWay
extends Node3D
## Moves the player instead of the legs: skis, saddle, diving. player.go_by(way)
## begins it, player.on_foot() ends it. The way moves the body in advance() and
## poses the figure through GivenPose.

## Something a teacher waits for, see Lesson.
@warning_ignore("unused_signal")
signal did(what: StringName)
signal ended

## Seconds without looking around until the camera turns with the player again.
@export var camera_waits: float = 0.9
@export var camera_follow: float = 2.2

## The tool stays in the hands when this way begins, because it belongs to it.
var keeps_skill: bool = false

var player: Player
var figure: Figure
var motion: FigureMotion
var rig: Node3D
var survival: Survival
var shape: TerrainShape

var _looked: float = 10.0
var _yaw_set := Vector2.INF


func begin(who: Player) -> void:
	player = who
	figure = player.get_node("Body")
	motion = figure.motion
	rig = player.get_node("CameraRig")
	survival = player.get_node("Survival")
	shape = TerrainShape.shared()
	if get_parent() == null:
		player.get_parent().add_child(self)
	global_transform = Transform3D.IDENTITY
	(player.get_node("Footsteps") as Node).set_physics_process(false)
	motion.act = &"given"
	motion.act_time = 0.0
	motion.airborne = false
	motion.crouch = 0.0
	motion.water = 0.0
	motion.slope = Vector2.ZERO
	_begin()


func end() -> void:
	_end()
	motion.act = &""
	motion.grips = []
	motion.grip_weight = Vector2.ZERO
	survival.effort = NAN
	rig.set("extra_distance", 0.0)
	rig.set("rush", 0.0)
	rig.set("lower", 0.0)
	rig.set("ceiling", INF)
	(player.get_node("Footsteps") as Node).set_physics_process(true)
	ended.emit()
	queue_free()


## One physics step, called by the player.
func advance(delta: float) -> void:
	motion.act_time += delta
	_advance(delta)
	motion.velocity = Vector3(player.velocity.x, 0.0, player.velocity.z)
	motion.strain = survival.strain()
	motion.cold = smoothstep(0.6, 0.1, survival.warmth)


# --- What each way fills in ------------------------------------------------------

## 2 = both hands, 0 = the way looks after them itself; see TwoHands.make_room().
func hands_needed() -> int:
	return 2

## May this tool be used without leaving, for example from the saddle?
func lets_use(_skill: Skill) -> bool:
	return false


## Does the body lie in the water? Then nothing can be carried.
func in_water() -> bool:
	return false


func _begin() -> void:
	pass


func _advance(_delta: float) -> void:
	pass


func _end() -> void:
	pass


# --- Helpers ----------------------------------------------------------------------

## Straight into the new pose, for ways that begin with things on the feet: the
## soft change from the pose before would leave the feet beside them.
func stand_ready() -> void:
	figure.animate(0.35)
	figure.settle()


func stick() -> Vector2:
	return Input.get_vector(&"move_left", &"move_right", &"move_back", &"move_forward")


## The camera swings behind the player unless they look around by themselves.
func lead_camera(delta: float, yaw: float, pitch: float, how_much: float = 1.0) -> void:
	var now := Vector2(float(rig.get("yaw")), float(rig.get("pitch")))
	if _yaw_set != Vector2.INF and absf(angle_difference(now.x, _yaw_set.x)) + absf(now.y - _yaw_set.y) > 0.0015:
		_looked = 0.0
	_looked += delta
	var share: float = (1.0 - exp(-camera_follow * how_much * delta)) * smoothstep(camera_waits, camera_waits + 1.2, _looked)
	now = Vector2(wrapf(lerp_angle(now.x, yaw, share), -PI, PI), lerpf(now.y, pitch, share * 0.6))
	rig.set("yaw", now.x)
	rig.set("pitch", now.y)
	_yaw_set = now


## What lies under a point: {} or position, normal, collider.
func ground_under(at: Vector3, up: float, down: float) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * up, at + Vector3.DOWN * down, player.collision_mask, [player.get_rid()])
	return player.get_world_3d().direct_space_state.intersect_ray(query)


## Firm ground at most `up` above and `down` below a point, with room for a person?
func can_stand(at: Vector3, up: float, down: float, ignored: Object = null) -> bool:
	var hit: Dictionary = ground_under(at, up, down)
	if hit.is_empty() or hit.normal.y < 0.75 or hit.collider == ignored:
		return false
	var room := PhysicsShapeQueryParameters3D.new()
	var body := CapsuleShape3D.new()
	body.radius = 0.28
	body.height = 1.6
	room.shape = body
	room.transform.origin = hit.position + Vector3.UP * 1.0
	room.collision_mask = player.collision_mask
	room.exclude = [player.get_rid()]
	return player.get_world_3d().direct_space_state.intersect_shape(room, 1).is_empty()


static func level(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


static func heading(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))
