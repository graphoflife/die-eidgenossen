class_name Diving
extends OtherWay
## Under water. The arms pull the body where the player looks; full lungs carry
## it up near the surface, wet wool pulls it down below. Whoever runs out of
## air swims up by themselves: nobody drowns here.
##
## Forward, back, left, right: swim that way. Jump: up. Sneak: down. Use: hold
## on to the bed and pull along it. Interact: take what lies there. Run: strong strokes.

@export_group("Swimming")
@export var stroke_speed: float = 1.25
@export var strong_speed: float = 1.75
## How long a stroke carries on, per second: lower = longer glide.
@export var water_drag: float = 1.05
@export var stroke_seconds: float = 1.5
@export var turn_response: float = 2.4
## m/s² upwards with full lungs at the surface; soaked clothes take this away.
@export var lung_lift: float = 0.42
@export var clothes_weight: float = 0.30
## At this depth lungs and clothes balance, metres.
@export var balance_depth: float = 2.6
@export_group("Breath")
@export var breath_seconds: float = 42.0
## Share of air used while holding on quietly, and with strong strokes.
@export var quiet_share: float = 0.55
@export var strong_share: float = 1.7
## Cold water shortens the breath to this share.
@export var cold_share: float = 0.5
@export var up_speed: float = 1.5
@export_group("Bed")
@export var hold_reach: float = 0.95
@export var pull_speed: float = 0.65

## Size of the body while it swims, and where its middle is above the origin.
const SIZE: float = 0.68
const MIDDLE: float = 0.34

## 1 = lungs full, 0 = empty.
var breath: float = 1.0
var holding: bool = false
## Things taken from the bed on this dive.
var found: Array[StringName] = []
## Radians upwards.
var climb: float = -0.6
var yaw: float = 0.0
var beat: float = 0.0
var stroke: float = 0.0

var _pose: GivenPose
var _hud := SkillHud.new()
var _bubbles := GPUParticles3D.new()
var _grip_at := Vector3.ZERO
var _bed_y: float = -INF
var _empty: float = 0.0
var _limp: float = 0.0
var _last_air := Vector3.ZERO
var _roll: float = 0.0


func _init() -> void:
	runs_smooth = true


func in_water() -> bool:
	return true


func goes_far() -> bool:
	return true


func land_changed(by: Vector3) -> void:
	super(by)
	_last_air += by
	_grip_at += by
	if _bed_y > -INF:
		_bed_y += by.y


func _begin() -> void:
	yaw = figure.global_rotation.y
	_last_air = player.global_position
	# From hanging upright to a flat body around its middle.
	player.global_position.y = _surface() - 0.75
	player.velocity = heading(yaw) * 0.6 + Vector3.DOWN * 1.1
	var capsule: CapsuleShape3D = (player.get_node("Shape") as CollisionShape3D).shape
	capsule.height = SIZE
	(player.get_node("Shape") as Node3D).position.y = MIDDLE
	player.floor_snap_length = 0.0
	motion.water = 1.0
	_pose = motion.given
	_pose.plain()
	add_child(_hud)
	_make_bubbles()
	WaterRipples.touch(player.global_position, 0.5, -0.06)
	Lesson.start(self, "dive")


func _end() -> void:
	motion.water = 0.0
	(player.get_node("Shape") as Node3D).position.y = 0.89
	((player.get_node("Shape") as CollisionShape3D).shape as CapsuleShape3D).height = 1.78
	figure.rotation = Vector3(0, figure.rotation.y, 0)
	rig.set("lower", 0.0)


func _advance(delta: float) -> void:
	# Whoever lands under the bed, by a jump of the story or a gap, is put back on it.
	var bed: float = shape.height_at(player.global_position.x, player.global_position.z)
	if player.global_position.y < bed - 0.6:
		# Beyond the end of a place a lake is shallow until the next one stands: up gently.
		var is_simple: bool = Journey.stream.state != WorldStream.State.HOME
		player.global_position.y = minf(player.global_position.y + 5.0 * delta, bed + 0.1) if is_simple else bed + 0.1
		player.velocity = Vector3.ZERO
	var at: Vector3 = player.global_position + Vector3.UP * MIDDLE
	var depth: float = _surface() - at.y
	var wish: Vector3 = _wish() if _empty <= 0.0 else Vector3.UP
	var strong: bool = Input.is_action_pressed(&"run") and survival.can_run() and wish.length() > 0.2
	_use_air(delta, strong, wish.length() > 0.2)
	_hold_bed(at)
	if holding:
		_pull_along(delta, wish)
	else:
		_swim(delta, wish, strong, depth)
	if player.is_on_floor() and player.velocity.y < 0.0:
		player.velocity.y = 0.0
	_turn(delta, wish)
	_show(delta, strong)
	ease_camera(delta, &"lower", 1.02, 3.0)
	ease_camera(delta, &"extra_distance", 0.5, 2.0)
	rig.set("ceiling", _surface() - 0.12 if depth > 0.75 else INF)
	survival.effort = 0.9 if strong else (0.45 if wish.length() > 0.2 else 0.25)
	if act_seconds() > 0.8 and depth < 0.36 or _bed_y > _surface() - 0.75:
		_come_up()


func act_seconds() -> float:
	return motion.act_time


## Where the camera looks, not level: looking down and swimming forward leads down.
func _wish() -> Vector3:
	var push: Vector2 = stick()
	var look := Basis(Vector3.UP, float(rig.get("yaw"))) * Basis(Vector3.RIGHT, clampf(float(rig.get("pitch")) + 0.10, -1.25, 1.1))
	var wish: Vector3 = look * Vector3(push.x, 0.0, -push.y)
	wish.y += Input.get_action_strength(&"jump") - Input.get_action_strength(&"sneak")
	return wish.limit_length(1.0)


func _swim(delta: float, wish: Vector3, strong: bool, depth: float) -> void:
	var v: Vector3 = player.velocity
	var works: float = wish.length()
	if works > 0.1:
		beat += delta / (stroke_seconds * (0.78 if strong else 1.0))
		var t: float = fposmod(beat, 1.0)
		# Arms pull first, the kick follows, then the body glides.
		stroke = exp(-pow((t - 0.30) / 0.11, 2.0)) * 0.9 + exp(-pow((t - 0.70) / 0.08, 2.0)) * 1.25
		var top: float = (strong_speed if strong else stroke_speed) * survival.speed_factor()
		v += wish * top * water_drag * stroke * 2.15 * delta
	else:
		stroke = 0.0
	v -= v * water_drag * lerpf(0.55, 1.0, clampf(v.length(), 0.0, 1.0)) * delta
	# Air in lungs and wool gets smaller with the depth.
	var lift: float = lung_lift * breath * exp(-depth / (balance_depth * 2.4)) * 1.5 - clothes_weight
	if _empty > 0.0:
		lift = 1.6
		v.y = minf(v.y, up_speed)
	v.y += lift * delta
	# Not out into the air like a dolphin.
	if depth < 0.7 and v.y > 0.0:
		v.y = minf(v.y, 0.35 + depth * 1.6)
	player.velocity = v
	player.move_and_slide()


## A hand on a stone: quiet, and the current of the own body stops.
func _hold_bed(at: Vector3) -> void:
	var hit: Dictionary = ground_under(at, 0.2, 2.5)
	_bed_y = hit.position.y if not hit.is_empty() else -INF
	var near: bool = at.y - _bed_y < hold_reach
	if near and Input.is_action_pressed(&"use") and _empty <= 0.0:
		if not holding:
			_grip_at = hit.position
			did.emit(&"held")
			_dust(hit.position)
		holding = true
	else:
		holding = false


func _pull_along(delta: float, wish: Vector3) -> void:
	var flat: Vector3 = level(wish)
	var goal := Vector3.ZERO
	if flat.length() > 0.15:
		beat += delta / 1.7
		goal = flat * pull_speed * (0.35 + 1.1 * maxf(sin(beat * TAU), 0.0))
	goal.y = clampf((_bed_y + 0.52 - (player.global_position.y + MIDDLE)) * 2.5, -0.8, 0.8)
	player.velocity = player.velocity.lerp(goal, 1.0 - exp(-5.0 * delta))
	player.move_and_slide()
	stroke = 0.0


func _use_air(delta: float, strong: bool, works: bool) -> void:
	var share: float = strong_share if strong else (1.0 if works else quiet_share)
	var cold: float = lerpf(1.0, cold_share, smoothstep(14.0, 4.0, WaterFeel.temperature()))
	breath = maxf(breath - delta * share / (breath_seconds * cold), 0.0)
	_hud.bar = breath
	_hud.good = Vector2(0.0, breath)
	if breath <= 0.0:
		if _empty == 0.0:
			Prompt.tell("Air!", 1.5)
			_bubbles.amount_ratio = 1.0
		_empty += delta
		if _empty > 14.0:
			_wash_ashore()


## Something was in the way up. Wake up coughing where the dive began.
func _wash_ashore() -> void:
	var from := Vector2(_last_air.x, _last_air.z)
	for ring: int in 40:
		for i: int in 16:
			var spot: Vector2 = from + Vector2.from_angle(TAU * i / 16.0) * ring * 2.0
			if shape.water_depth_at(spot.x, spot.y) < 0.02 and shape.normal_at(spot.x, spot.y).y > 0.8 and shape.building_distance(spot.x, spot.y) > 1.0:
				player.global_position = shape.on_ground(spot, 0.1)
				player.velocity = Vector3.ZERO
				survival.spend(0.95)
				survival.warmth = minf(survival.warmth, 0.4)
				player.on_foot()
				rig.call("snap")
				Lesson.remark("dive_ashore", 4.0)
				return


func _come_up() -> void:
	var at: Vector3 = player.global_position
	WaterRipples.touch(at, 0.5, 0.05)
	var lungs: float = breath
	at.y = maxf(_surface() - player.swim_low, shape.height_at(at.x, at.z) + 0.05)
	var up: Dictionary = ground_under(at + Vector3.UP * 0.3, 0.6, 1.2)
	if not up.is_empty() and up.position.y > at.y and up.position.y < _surface():
		at.y = up.position.y + 0.05
	player.global_position = at
	player.velocity = level(player.velocity) * 0.6
	survival.spend(0.10 + 0.25 * (1.0 - lungs))
	did.emit(&"surfaced")
	player.on_foot()


func take(what: StringName) -> void:
	found.append(what)
	did.emit(&"found")


func _surface() -> float:
	return shape.water_level_at(player.global_position.x, player.global_position.z)


# --- Look ---------------------------------------------------------------------------

func _turn(delta: float, wish: Vector3) -> void:
	var goal: Vector3 = wish if wish.length() > 0.2 else player.velocity
	if holding:
		goal = level(goal) + Vector3.DOWN * 0.12
	if goal.length() > 0.15:
		var way: Vector3 = goal.normalized()
		var before: float = yaw
		if level(way).length() > 0.15:
			yaw = lerp_angle(yaw, atan2(-way.x, -way.z), 1.0 - exp(-turn_response * delta))
		climb = lerpf(climb, clampf(asin(clampf(way.y, -1.0, 1.0)), -1.35, 1.3), 1.0 - exp(-turn_response * 0.8 * delta))
		_roll = lerpf(_roll, clampf(angle_difference(before, yaw) / maxf(delta, 0.001) * 0.35, -0.5, 0.5), 1.0 - exp(-3.0 * delta))
	elif not holding:
		climb = lerpf(climb, 0.45, 1.0 - exp(-0.5 * delta))
		_roll *= exp(-2.0 * delta)
	figure.global_rotation = Vector3(0, yaw, 0)


func _show(delta: float, _strong: bool) -> void:
	var works: float = clampf(player.velocity.length() / 0.8, 0.0, 1.0) if stick().length() > 0.1 or absf(player.velocity.y) > 0.3 else 0.0
	_limp = lerpf(_limp, 1.0 - works, 1.0 - exp(-2.2 * delta))
	var t: float = fposmod(beat, 1.0)
	var time: float = motion.act_time
	var body := Quaternion(Vector3.BACK, _roll) * Quaternion(Vector3.RIGHT, -(PI * 0.5 - climb))
	# A slow wave runs through the body with every kick.
	var wave: float = 0.10 * sin(t * TAU - 0.6) * (1.0 - _limp) + 0.05 * sin(time * 1.1) * _limp
	_pose.turn = body * Quaternion(Vector3.RIGHT, wave - 0.10 * _limp)
	_pose.hips = Vector3(0, MIDDLE, 0) + body * Vector3(0, -0.22, 0.0)
	_pose.curl = lerpf(rad_to_deg(-wave) * 1.2 - 3.0, 14.0, _limp)
	_pose.head = lerpf(-24.0, -14.0, _limp)
	_pose.look = clampf(angle_difference(yaw, float(rig.get("yaw"))), -0.7, 0.7) * 0.6
	var pelvis: Quaternion = _pose.turn
	# Knees to the belly, out, and together again.
	var draw_up: float = _bump(t, 0.40, 0.60, 0.72)
	var spread: float = _bump(t, 0.52, 0.68, 0.84)
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var idle: float = sin(time * 1.5 + i * PI)
		var long: float = lerpf(lerpf(0.80, 0.42, draw_up), 0.74 + 0.05 * idle, _limp)
		var wide: float = lerpf(0.09 + 0.30 * spread, 0.13 + 0.02 * idle, _limp)
		var behind: float = lerpf(0.02 + 0.20 * draw_up, 0.10 + 0.13 * idle, _limp)
		_pose.ankles[i] = _pose.hips + pelvis * Vector3(side * wide, -long, behind)
		_pose.tilts[i] = -(PI * 0.5 - climb) - lerpf(lerpf(0.95, -0.4, spread), 0.8, _limp)
		_pose.yaws[i] = -side * 0.5 * spread * (1.0 - _limp)
		_pose.toes[i] = 0.0
	_move_arms(t, time, pelvis)
	motion.sword_drawn = false


func _move_arms(t: float, time: float, pelvis: Quaternion) -> void:
	var chest: Vector3 = _pose.hips + pelvis * Vector3(0, 0.44, 0)
	var out: float = _bump(t, 0.05, 0.24, 0.46)
	var back: float = smoothstep(0.14, 0.42, t) * smoothstep(0.86, 0.58, t)
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var reach := Vector3(side * (0.07 + 0.40 * out + 0.12 * back), lerpf(0.68, -0.30, back), -0.08 - 0.16 * out)
		var drift := Vector3(side * (0.44 + 0.06 * sin(time * 1.2 + i)), 0.12 + 0.08 * sin(time * 0.9 + i * 2.0), -0.26)
		_pose.hands[i] = chest + pelvis * reach.lerp(drift, _limp)
		_pose.elbows[i] = pelvis * Vector3(side, -0.2, 0.25)
	_pose.closed = 0.10
	if holding:
		# Hand over hand; the fist lies on the bed.
		var turn: float = sin(beat * TAU * 0.5)
		for i: int in 2:
			var side: float = -1.0 if i == 0 else 1.0
			var ahead: float = 0.42 + 0.20 * turn * side
			var spot: Vector3 = player.global_position + Basis(Vector3.UP, yaw) * Vector3(side * 0.20, 0, -0.38 - ahead)
			var hit: Dictionary = ground_under(spot, 0.9, 1.4)
			if not hit.is_empty():
				_pose.hands[i] = figure.to_local(hit.position + Vector3.UP * (0.05 + 0.10 * maxf(cos(beat * TAU * 0.5) * side, 0.0) * (1.0 - _limp)))
		_pose.closed = 1.0


## Rises from a to b and falls again until c.
static func _bump(t: float, a: float, b: float, c: float) -> float:
	return smoothstep(a, b, t) * smoothstep(c, b, t)


func _make_bubbles() -> void:
	var ball := SphereMesh.new()
	ball.radius = 0.011
	ball.height = 0.019
	ball.radial_segments = 8
	ball.rings = 4
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.62, 0.86, 0.92)
	paint.roughness = 0.05
	paint.metallic_specular = 1.0
	paint.rim_enabled = true
	ball.material = paint
	_bubbles.draw_pass_1 = ball
	_bubbles.amount = 46
	_bubbles.lifetime = 2.6
	_bubbles.explosiveness = 0.35
	_bubbles.local_coords = false
	_bubbles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var way := ParticleProcessMaterial.new()
	way.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	way.emission_sphere_radius = 0.05
	way.direction = Vector3.UP
	way.spread = 35.0
	way.initial_velocity_min = 0.2
	way.initial_velocity_max = 0.6
	way.gravity = Vector3(0, 0.55, 0)
	way.turbulence_enabled = true
	way.turbulence_noise_strength = 0.35
	way.scale_min = 0.25
	way.scale_max = 1.5
	_bubbles.process_material = way
	_bubbles.amount_ratio = 0.35
	add_child(_bubbles)


func _process(_delta: float) -> void:
	if player == null:
		return
	# Out of the mouth, in puffs.
	_bubbles.global_position = player.global_position + Basis(Vector3.UP, yaw) * (_pose.hips + _pose.turn * Vector3(0, 0.78, -0.14))
	var surface: float = _surface()
	_bubbles.emitting = _bubbles.global_position.y < surface - 0.25
	_bubbles.lifetime = clampf((surface - _bubbles.global_position.y) / 1.0, 0.4, 3.0) if absf(_bubbles.lifetime - (surface - _bubbles.global_position.y)) > 0.9 else _bubbles.lifetime


## Mud rises where a hand touches the bed.
func _dust(at: Vector3) -> void:
	MudCloud.rise(self, at)
