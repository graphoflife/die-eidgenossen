class_name Skill
extends Node3D
## Something the player does with both hands. player.take_up(skill) starts it,
## the put_away key ends it. While the body rolls, climbs or swims, it waits.

const HINT_SECONDS: float = 7.0

var player: Player
var figure: Figure
var motion: FigureMotion
var rig: Node3D
var hud: SkillHud
var influence: Influence


func begin(who: Player) -> void:
	# After the body's physics and before the figure moves, or its pose is lost.
	process_priority = -2
	player = who
	figure = player.get_node("Body")
	motion = figure.motion
	rig = player.get_node("CameraRig")
	influence = player.get_node("Influence")
	if get_parent() == null:
		player.get_parent().add_child(self)
	global_transform = Transform3D.IDENTITY
	hud = SkillHud.new()
	add_child(hud)
	Sounds.prepare(sounds())
	_begin()
	if not hints().is_empty():
		Prompt.hints(hints(), HINT_SECONDS)


func end() -> void:
	_end()
	motion.grips = []
	motion.grip_weight = Vector2.ZERO
	motion.grip_thick = [FigureFist.USUAL, FigureFist.USUAL]
	motion.grip_elbows = [Vector3.ZERO, Vector3.ZERO]
	motion.grips_lean = true
	motion.grip_stretch = Vector2(FigureGrips.LONGEST, FigureGrips.LONGEST)
	motion.twist = 0.0
	motion.twist_hips = 0.15
	motion.sword_drawn = false
	queue_free()


## What the hands can do, for Prompt.hints(): shown once at the start and in
## the pause menu. Actions by name, never letters.
func hints() -> Array:
	return []


## Jumping and climbing would drop what the hands hold.
func holds_body() -> bool:
	return false


## The tool stays in the right hand while the body rolls, instead of vanishing.
func stays_in_hand() -> bool:
	return false


func _process(delta: float) -> void:
	if player == null or is_queued_for_deletion():
		return
	if Input.is_action_just_pressed(&"put_away"):
		player.put_away()
		return
	var free: bool = player.moves.hands_free()
	visible = free or stays_in_hand()
	if free:
		_work(delta)
	else:
		motion.grip_weight = Vector2.ZERO
		_wait(delta)


# --- What each skill fills in --------------------------------------------------

## 2 = both hands, 1 = the right one: the left may go on holding something.
func hands_needed() -> int:
	return 2


## What will be heard, read in the background from the moment the tool is taken in hand.
func sounds() -> Array[StringName]:
	return []


func _begin() -> void:
	pass


func _work(_delta: float) -> void:
	pass


## In place of _work() while the body rolls, climbs or swims.
func _wait(_delta: float) -> void:
	pass


func _end() -> void:
	pass


# --- Helpers -------------------------------------------------------------------

func pressed() -> bool:
	return Input.is_action_just_pressed(&"use") and not Reading.takes(&"use")


func held() -> bool:
	return Input.is_action_pressed(&"use") and not Reading.takes(&"use")


func released() -> bool:
	return Input.is_action_just_released(&"use")


## From the figure's own space into the world.
func out(local: Transform3D) -> Transform3D:
	return Smooth.seen(figure) * local


## Both hands on a tool: places along its y axis.
func hold(tool: Transform3D, left: float, right: float) -> void:
	motion.grips = [tool.translated_local(Vector3(0, left, 0)), tool.translated_local(Vector3(0, right, 0))]
	motion.grip_weight = Vector2.ONE


## The hands close as far as the model is thick there: places along its y axis, as in hold().
func close_around(model: Node3D, left: float, right: float) -> void:
	for i: int in 2:
		var thick: float = FigureFist.measure(model, left if i == 0 else right)
		motion.grip_thick[i] = thick if thick > 0.0 else FigureFist.USUAL


## A place beside the body that a hand carries something at: it swings a little with the steps, less than an
## empty hand, and rises and falls with the hips. i: 0 = left, 1 = right.
func carried_beside(local: Vector3, i: int, most: float = 0.05) -> Vector3:
	var side: float = -1.0 if i == 0 else 1.0
	var ahead: float = cos(motion.feet.phase + 0.12) * side * motion.feet.forward * clampf(motion.moving, 0.0, 1.0)
	return local + Vector3(0.0, 0.08 * motion.feet.run + motion.pelvis.origin.y - FigureMotion.HIP_HEIGHT, -0.05 * motion.feet.run - most * ahead)


## Direction the camera looks, and the point it looks at.
func look_direction() -> Vector3:
	return -(rig.get_node("Arm/Camera") as Camera3D).global_basis.z


func aimed_point(reach: float) -> Vector3:
	var camera: Camera3D = rig.get_node("Arm/Camera")
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, camera.global_position + look_direction() * reach)
	query.exclude = [player.get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position if not hit.is_empty() else query.to


func face_camera() -> void:
	player.facing = float(rig.get("yaw"))


## A transform at a point with its y axis along `up` and its -z axis close to `ahead`.
static func pointing(at: Vector3, up: Vector3, ahead: Vector3) -> Transform3D:
	var y: Vector3 = up.normalized()
	var x: Vector3 = y.cross(-ahead).normalized() if absf(y.dot(ahead.normalized())) < 0.98 else y.cross(Vector3(0.1, 1, 0.3)).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), at)


func sound(id: StringName, at: Vector3, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	SkillSounds.play(self, id, at, volume_db, pitch)
