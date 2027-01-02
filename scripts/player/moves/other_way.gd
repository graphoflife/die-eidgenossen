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

## Everything that belongs to this way is drawn in between the physics steps, see Smooth. As long as it is not,
## the player is not either: a smooth rider on a jumping horse would slide about in the saddle.
@export var runs_smooth: bool = false

## Not only drawn in between: pose, camera and things on the feet are made anew for every picture, in _picture().
## For ways whose skis or runners lie in the world by themselves. Needs runs_smooth.
@export var paints_itself: bool = false

## The tool stays in the hands when this way begins, because it belongs to it.
var keeps_skill: bool = false

## With paints_itself: where feet and figure are in the picture that is just being made.
var feet := Vector3.ZERO
var stands := Transform3D.IDENTITY

var player: Player
var figure: Figure
var motion: FigureMotion
var rig: Node3D
var survival: Survival
var shape: TerrainShape

var _looked: float = 10.0
var _yaw_set := Vector2.INF
## Where the camera shall look: yaw, pitch and how much, in this physics step and in the one before.
var _lead := Vector3.ZERO
var _lead_before := Vector3.ZERO
var _lead_step: int = -10
var _yaw_shown: float = NAN
## Values of the camera on their way: name -> goal and speed.
var _eases: Dictionary[StringName, Vector2] = {}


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
	feet = player.global_position
	stands = figure.global_transform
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
	if runs_smooth and not paints_itself:
		motion.keep_pose()
	_advance(delta)
	if runs_smooth:
		motion.pose_is_set()
	motion.velocity = Vector3(player.velocity.x, 0.0, player.velocity.z)
	motion.strain = survival.strain()
	motion.cold = smoothstep(0.6, 0.1, survival.warmth)


## One picture. Before figure and camera, see process_priority of the ways that use it.
func _process(delta: float) -> void:
	if not paints_itself or player == null or player.other_way != self:
		return
	feet = Smooth.place(player)
	stands = Smooth.seen(figure)
	_picture(minf(delta, 0.1))


## Is the player somewhere where nobody sees them, such as under dark glass?
func hides_figure() -> bool:
	return false


# --- What each way fills in ------------------------------------------------------

## 2 = both hands, 0 = the way looks after them itself; see TwoHands.make_room().
func hands_needed() -> int:
	return 2

## May this tool be used without leaving, for example from the saddle?
func lets_use(_skill: Skill) -> bool:
	return false


## May one go on like this over the end of a place? The way then gives land_changed() what it
## remembers of the world, see ComesAlong. Else the next place waits until one is on foot again.
func goes_far() -> bool:
	return false


## What one rides or steers, beside the player in the scene: it comes along into the next place.
func carries() -> Array[Node3D]:
	return []


## In the middle of a leap or a fall the next place waits a moment.
func is_steady() -> bool:
	return true


func land_changed(_by: Vector3) -> void:
	shape = Journey.stream.land_now()


## Does the body lie in the water? Then nothing can be carried.
func in_water() -> bool:
	return false


# How one moves, for everybody who must not ask for the kind of way: see Going.

## In the air and steering. On wheels a craft does not fly yet.
func is_flying() -> bool:
	return false


func is_falling() -> bool:
	return false


## Flies down to get off here.
func is_landing() -> bool:
	return false


## Goes by the surface of the water.
func floats() -> bool:
	return lies_deep()


func lies_deep() -> bool:
	return in_water()


## Half the width that has to be free around, metres.
func room_needed() -> float:
	return 0.7


func soon_at(seconds: float) -> Vector3:
	return player.global_position + player.velocity * seconds


func craft_around() -> Aircraft:
	return null


## Who comes down: to this spot, the real place stands there now.
func aim(_at: Vector3) -> void:
	pass


func _begin() -> void:
	pass


func _advance(_delta: float) -> void:
	pass


## Pose, things on the feet, tracks, camera: everything that is seen, when the way paints itself.
func _picture(_delta: float) -> void:
	pass


func _end() -> void:
	pass


# --- Helpers ----------------------------------------------------------------------

## Straight into the new pose, for ways that begin with things on the feet: out of a run the soft change
## from the pose before would leave the feet beside them. Whoever stands is on them anyway and goes over softly.
func stand_ready() -> void:
	if level(player.velocity).length() < 0.6:
		return
	figure.animate(0.35)
	figure.settle()


func stick() -> Vector2:
	return Input.get_vector(&"move_left", &"move_right", &"move_back", &"move_forward")


## The camera swings behind the player unless they look around by themselves.
func lead_camera(delta: float, yaw: float, pitch: float, how_much: float = 1.0) -> void:
	if runs_smooth:
		var step: int = Engine.get_physics_frames()
		_lead_before = _lead if step - _lead_step == 1 and not paints_itself else Vector3(yaw, pitch, how_much)
		_lead = Vector3(yaw, pitch, how_much)
		_lead_step = step
		return
	var now := Vector2(float(rig.get("yaw")), float(rig.get("pitch")))
	if _yaw_set != Vector2.INF and absf(angle_difference(now.x, _yaw_set.x)) + absf(now.y - _yaw_set.y) > 0.0015:
		_looked = 0.0
	_looked += delta
	var share: float = (1.0 - exp(-camera_follow * how_much * delta)) * smoothstep(camera_waits, camera_waits + 1.2, _looked)
	now = Vector2(wrapf(lerp_angle(now.x, yaw, share), -PI, PI), lerpf(now.y, pitch, share * 0.6))
	rig.set("yaw", now.x)
	rig.set("pitch", now.y)
	_yaw_set = now


## A value of the camera goes softly to a goal, speed: share per second.
func ease_camera(delta: float, what: StringName, goal: float, speed: float) -> void:
	if runs_smooth:
		_eases[what] = Vector2(goal, speed)
	else:
		rig.set(what, lerpf(float(rig.get(what)), goal, 1.0 - exp(-speed * delta)))


## Called by the camera in every picture, before it looks: a view turned only in the beat of the physics trembles.
func turn_camera(delta: float) -> void:
	if not runs_smooth or delta <= 0.0:
		return
	for what: StringName in _eases:
		rig.set(what, lerpf(float(rig.get(what)), _eases[what].x, 1.0 - exp(-_eases[what].y * delta)))
	# Time without looking around counts only while something leads: who sets off keeps their own view for a while.
	if Engine.get_physics_frames() - _lead_step > 1:
		_yaw_shown = NAN
		return
	var now := Vector2(float(rig.get("yaw")), float(rig.get("pitch")))
	if _yaw_set != Vector2.INF and absf(angle_difference(now.x, _yaw_set.x)) + absf(now.y - _yaw_set.y) > 0.0015:
		_looked = 0.0
	_looked += delta
	_yaw_set = now
	var part: float = Engine.get_physics_interpolation_fraction()
	var yaw: float = lerp_angle(_lead_before.x, _lead.x, part)
	var before: float = yaw if is_nan(_yaw_shown) else _yaw_shown
	_yaw_shown = yaw
	var speed: float = camera_follow * _lead.z * smoothstep(camera_waits, camera_waits + 1.2, _looked)
	if speed < 0.001:
		return
	now.x = wrapf(yaw + Smooth.follow(angle_difference(yaw, now.x), angle_difference(yaw, before), 0.0, speed, delta), -PI, PI)
	now.y = lerpf(now.y, lerpf(_lead_before.y, _lead.y, part), 0.6 * (1.0 - exp(-speed * delta)))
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
