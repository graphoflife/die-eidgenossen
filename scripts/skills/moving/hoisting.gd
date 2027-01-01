class_name Hoisting
extends Skill
## The hoist: a rope with a wooden block and a hook that holds a heavy thing in
## the air, there where one looks. One press takes, one lets go; the other
## button turns it, held it tips it. Swung fast it flies off and knocks down
## whatever is in the way. Far stronger than any man, and nobody wonders.

signal took(what: HeavyThing)
signal let_go(what: HeavyThing, pace: float)

@export var reach: float = 16.0
## How near and how far it hangs, metres before the chest.
@export var hangs := Vector2(2.4, 7.5)
@export var gain: float = 7.5
@export var fastest: float = 13.0
@export var answers_in: float = 13.0
@export var turns: float = 9.0
## Held longer than this, the other button tips instead of turning.
@export var tap_seconds: float = 0.24
@export var looks: float = 25.0
## So near above another thing it settles over its middle, metres.
@export var settles: float = 0.55
@export var slips_at: float = 13.0

const QUARTER: float = PI * 0.25
const ROPE_COLOR := Color(0.62, 0.50, 0.31)
const PLUMB_COLOR := Color(1.0, 0.72, 0.25)
const ROPE: float = 0.016

var thing: HeavyThing
var seen: HeavyThing

var _block: Node3D
var _rope := Cord.new(ROPE_COLOR)
var _plumb := Cord.new(PLUMB_COLOR)
var _far: float = 4.0
var _turned := Quaternion.IDENTITY
var _yaw: float = 0.0
var _since_look: float = 1.0
var _held_for: float = -1.0
var _throws: float = 0.0
var _hand := Follower.new(3.2, 0.8)
var _time: float = 0.0
var _under := Vector3.INF
var _settles_on: HeavyThing


func hints() -> Array:
	return [[&"use", "take, let go"], [&"aim", "turn, hold to tip"], [&"put_away", "put away"]]


func stays_in_hand() -> bool:
	return true


func sounds() -> Array[StringName]:
	return [&"arms/swish", &"rope"]


func _begin() -> void:
	_block = GearModels.hoist_block()
	_block.top_level = true
	add_child(_block)
	add_child(_rope)
	add_child(_plumb)
	_hand.set_to(Vector3(0.24, 1.0, -0.26))


func _end() -> void:
	_mark(null)
	_open()


func _work(delta: float) -> void:
	_time += delta
	_throws = maxf(_throws - delta / 0.16, 0.0)
	if thing != null and not is_instance_valid(thing):
		thing = null
	_look(delta)
	if Gear.listens():
		_buttons(delta)
	if thing != null:
		face_camera()
	else:
		player.facing = NAN
	hud.spread = 0.0 if thing == null else -1.0
	_show(delta)


func _wait(_delta: float) -> void:
	_mark(null)
	_open()
	hud.spread = -1.0
	for cord: Cord in [_rope, _plumb]:
		cord.draw(PackedVector3Array(), PackedFloat32Array())
	_block.visible = false


func _buttons(delta: float) -> void:
	if pressed():
		if thing != null:
			_open()
		elif seen != null:
			_catch()
	if thing == null:
		_held_for = -1.0
		return
	if Input.is_action_just_pressed(&"aim"):
		_held_for = 0.0
	elif _held_for >= 0.0 and Input.is_action_pressed(&"aim"):
		_held_for += delta
		if _held_for > tap_seconds:
			_held_for = -1.0
			# Over, away from the body.
			_turned = Quaternion(Vector3.RIGHT, -PI * 0.5) * _turned
			sound(&"rope", thing.global_position, -4.0, 1.0)
	elif _held_for >= 0.0:
		_held_for = -1.0
		_turned = Quaternion(Vector3.UP, QUARTER) * _turned
		sound(&"rope", thing.global_position, -6.0, 1.1)


func _camera() -> Node3D:
	return rig.get_node(^"Arm/Camera") as Node3D


func _chest() -> Vector3:
	return player.global_position + Vector3.UP * 1.25


## On the line of sight, beside the chest: what hangs there is in the middle of the picture.
func _before_chest() -> Vector3:
	var from: Vector3 = _camera().global_position
	return from + look_direction() * maxf((_chest() - from).dot(look_direction()), 0.0)


## What hangs in the middle of the picture, with some help.
func _look(delta: float) -> void:
	_since_look += delta
	if thing != null or _since_look < 1.0 / looks:
		return
	_since_look = 0.0
	var way: Vector3 = look_direction()
	var from: Vector3 = _before_chest()
	var query := PhysicsRayQueryParameters3D.create(from, from + way * reach, player.collision_mask, [player.get_rid()])
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	var found: HeavyThing = hit.collider as HeavyThing if not hit.is_empty() else null
	if found == null:
		var goal: Vector3 = hit.position if not hit.is_empty() else from + way * reach
		var least: float = 0.6
		for node: Node in get_tree().get_nodes_in_group(HeavyThing.GROUP):
			var one := node as HeavyThing
			var beside: float = one.far_from(Geometry3D.get_closest_point_to_segment(one.global_position, from, goal))
			if beside < least and one.holder == null:
				least = beside
				found = one
	_mark(found if found != null and found.holder == null and not _stands_on(found) else null)


func _mark(what: HeavyThing) -> void:
	if what == seen:
		return
	if is_instance_valid(seen):
		seen.show_line(false)
	seen = what
	if seen != null:
		seen.show_line(true)


func _stands_on(what: HeavyThing) -> bool:
	return what.far_from(player.global_position) < 0.25 and player.global_position.y > what.global_position.y


func _catch() -> void:
	thing = seen
	seen = null
	thing.be_held(self, figure)
	thing.gravity_scale = 0.0
	rig.set("extra_distance", 2.4)
	rig.set("aim", 0.75)
	thing.show_line(true, Color(1.0, 0.86, 0.5, 0.75))
	_far = clampf(_chest().distance_to(thing.global_position), hangs.x + thing.half_along(look_direction()) * 0.6, hangs.y)
	_yaw = rig.rotation.y
	_turned = _square(Quaternion(Basis(Vector3.UP, -_yaw) * thing.global_basis.orthonormalized()))
	_throws = 1.0
	sound(&"arms/swish", _chest(), -8.0, 1.0)
	sound(&"rope", thing.global_position, 0.0, 0.9)
	Rumble.hit(0.35)
	took.emit(thing)


## The nearest attitude with an axis straight up, so that everything can be set down flat.
func _square(now: Quaternion) -> Quaternion:
	var basis_now := Basis(now)
	var up: int = 0
	for axis: int in 3:
		if absf(basis_now[axis].y) > absf(basis_now[up].y):
			up = axis
	var goal: Vector3 = Vector3.UP * signf(basis_now[up].y)
	return Quaternion(basis_now[up], goal) * now


func _open() -> void:
	rig.set("extra_distance", 0.0)
	rig.set("aim", 0.0)
	if thing == null:
		return
	if is_instance_valid(thing):
		thing.gravity_scale = 1.0
		var pace: float = thing.linear_velocity.length()
		if pace < 1.6:
			# Set down, not dropped askew.
			thing.linear_velocity = Vector3.ZERO
			thing.angular_velocity = Vector3.ZERO
		thing.show_line(false)
		thing.be_let_go()
		sound(&"tools/gear", _chest(), -4.0, 0.9)
		let_go.emit(thing, pace)
	thing = null


func _physics_process(delta: float) -> void:
	if thing == null or not is_instance_valid(thing):
		return
	if thing.global_position.distance_to(_chest()) > slips_at or _stands_on(thing):
		_open()
		return
	var goal: Vector3 = _before_chest() + look_direction() * _far
	var turned := Quaternion(Vector3.UP, rig.rotation.y) * _turned
	_find_below(goal)
	if _under != Vector3.INF:
		goal.y = maxf(goal.y, _under.y + thing.half_along(Vector3.UP) + 0.03)
		var other: HeavyThing = _settles_on
		if other != null:
			goal = Vector3(other.global_position.x, goal.y, other.global_position.z)
			turned = _like(turned, other)
	var wish: Vector3 = ((goal - thing.global_position) * gain).limit_length(fastest)
	thing.linear_velocity = thing.linear_velocity.lerp(wish, 1.0 - exp(-answers_in * delta))
	var rest: Quaternion = turned * thing.global_basis.get_rotation_quaternion().inverse()
	if rest.w < 0.0:
		rest = -rest
	var angle: float = rest.get_angle()
	var spin: Vector3 = rest.get_axis() * angle * turns if angle > 0.004 else Vector3.ZERO
	thing.angular_velocity = thing.angular_velocity.lerp(spin.limit_length(9.0), 1.0 - exp(-14.0 * delta))


func _find_below(goal: Vector3) -> void:
	_settles_on = null
	var query := PhysicsRayQueryParameters3D.create(goal + Vector3.UP * 0.6, goal + Vector3.DOWN * 12.0, 0xFFFFFFFF, [thing.get_rid(), player.get_rid()])
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	_under = hit.position if not hit.is_empty() else Vector3.INF
	var below: HeavyThing = hit.collider as HeavyThing if not hit.is_empty() else null
	if below != null and hit.normal.y > 0.9 and Vector2(goal.x - below.global_position.x, goal.z - below.global_position.z).length() < settles:
		_settles_on = below


## Edge along edge with what is below.
func _like(turned: Quaternion, other: HeavyThing) -> Quaternion:
	var mine: Vector3 = Basis(turned).x if absf(Basis(turned).x.y) < 0.5 else Basis(turned).z
	var theirs: Vector3 = other.global_basis.x if absf(other.global_basis.x.y) < 0.5 else other.global_basis.z
	var angle: float = angle_difference(atan2(mine.x, mine.z), atan2(theirs.x, theirs.z))
	angle -= roundf(angle / (PI * 0.5)) * PI * 0.5
	return Quaternion(Vector3.UP, angle) * turned


# --- Looks ------------------------------------------------------------------------------

func _show(delta: float) -> void:
	var strain: float = 0.0
	var goal := Vector3(0.24, 1.0, -0.26)
	if thing != null:
		strain = clampf(thing.linear_velocity.length() / 8.0, 0.0, 1.0)
		goal = Vector3(0.10, 1.18 + 0.05 * strain, -0.46)
	var hand: Vector3 = _hand.follow(goal, delta)
	var tool := Skill.pointing(hand, Vector3(0.0, 0.35, -1.0), Vector3.UP)
	hold(tool, -0.26, 0.0)
	_block.visible = true
	if thing == null:
		# The block swings below the fist.
		var hangs_at: Vector3 = out(Transform3D(Basis.IDENTITY, hand)).origin + Vector3.DOWN * 0.34
		_block.global_transform = Transform3D(Basis(Vector3.RIGHT, 0.06 * sin(_time * 2.3)), hangs_at)
		_rope.draw(PackedVector3Array([out(Transform3D(Basis.IDENTITY, hand)).origin, hangs_at + Vector3.UP * 0.12]), PackedFloat32Array([ROPE]))
		_plumb.draw(PackedVector3Array(), PackedFloat32Array())
		return
	var from: Vector3 = out(Transform3D(Basis.IDENTITY, hand)).origin
	var top: Vector3 = thing.global_position + Vector3.UP * (thing.half_along(Vector3.UP) + 0.16)
	var to: Vector3 = from.lerp(top, 1.0 - _throws * _throws)
	_block.global_transform = Transform3D(Basis(Vector3.UP, rig.rotation.y), to)
	var points := PackedVector3Array()
	for i: int in 13:
		var t: float = i / 12.0
		var hum: float = 0.012 * sin(_time * 70.0 + i * 2.0) * strain
		points.append(from.lerp(to + Vector3.UP * 0.12, t) + Vector3.UP * (sin(PI * t) * (0.35 * _far / 5.0 + hum)))
	_rope.draw(points, PackedFloat32Array([ROPE]))
	if _under != Vector3.INF and thing.global_position.y - thing.half_along(Vector3.UP) - _under.y > 0.15:
		# A line down to where it would stand.
		var foot := Vector3(thing.global_position.x, _under.y + 0.02, thing.global_position.z)
		_plumb.draw(PackedVector3Array([thing.global_position + Vector3.DOWN * thing.half_along(Vector3.UP), foot]), PackedFloat32Array([0.008]))
		hud.ring = foot
	else:
		_plumb.draw(PackedVector3Array(), PackedFloat32Array())
		hud.ring = Vector3.INF
