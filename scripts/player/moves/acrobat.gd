class_name Acrobat
extends RefCounted
## The second way of being on foot: a jump in the air, a run along the wall with
## a jump off it, and a long glide while the jump button is held. player.gd asks
## it once in every step in which the feet are off the ground.

const WAY: StringName = &"acrobat"

## Second jump: up, and forward where the stick points.
var second_jump: float = 6.6
var second_push: float = 7.6
var over_seconds: float = 0.42
## So fast and so long one runs along a wall.
var wall_speed: float = 8.0
var wall_seconds: float = 1.1
var wall_reach: float = 0.85
var wall_lift: float = 1.6
var needs_speed: float = 3.0
## Off the wall: up and away from it.
var off_up: float = 6.4
var off_away: float = 5.0
## So long the stick does not pull back to the wall.
var off_seconds: float = 0.28
## Holding the button: the fall gets no faster than this, for so long.
var glide_fall: float = 2.0
var glide_speed: float = 8.5
var glide_seconds: float = 1.8

## Normal of the wall one runs along, ZERO = none.
var wall := Vector3.ZERO
var gliding: bool = false
var jumps: int = 0
var wall_jumps: int = 0

var _player: Player
var _jumped: bool = false
var _on_wall: float = 0.0
## This wall is used up until another one or the ground comes.
var _used := Vector3.ZERO
var _glided: float = 0.0
var _off := Vector3.ZERO
var _off_for: float = 0.0
var _lean: float = 0.0
var _spread: float = 0.0
## What is left of turning over, 1 to 0.
var _over: float = 0.0
var _holds: bool = false
var _query := PhysicsRayQueryParameters3D.new()


func _init(player: Player) -> void:
	_player = player
	_query.exclude = [player.get_rid()]
	_query.collision_mask = player.collision_mask


## A short press shortens only the jump from the ground.
func is_own_jump() -> bool:
	return _jumped or _off_for > 0.0 or _used != Vector3.ZERO


func landed() -> void:
	_jumped = false
	_on_wall = 0.0
	_used = Vector3.ZERO
	_glided = 0.0
	_off_for = 0.0
	wall = Vector3.ZERO
	gliding = false


## One step in the air. Gives back the level speed; sets velocity.y itself.
func fly(flat: Vector3, wish: Vector3, delta: float) -> Vector3:
	var pressed: bool = Input.is_action_just_pressed(&"jump")
	gliding = false
	_off_for -= delta
	if _off_for > 0.0:
		return _off
	_touch_wall(flat, wish)
	if wall != Vector3.ZERO:
		if pressed:
			return _jump_off(flat)
		_on_wall += delta
		var along: Vector3 = _along(flat)
		# First a little up, then slowly down.
		_player.velocity.y = lerpf(wall_lift, -1.8, _on_wall / wall_seconds)
		# A light pull keeps the body at the wall.
		return along * maxf(flat.length(), wall_speed) - wall * 0.6
	if pressed and not _jumped:
		_jumped = true
		jumps += 1
		_over = 1.0
		_glided = 0.0
		_player.velocity.y = second_jump
		if wish.length() > 0.2:
			return wish.normalized() * maxf(flat.length(), second_push * minf(wish.length(), 1.0))
		return flat
	if Input.is_action_pressed(&"jump") and _player.velocity.y < -glide_fall * 0.5 and _glided < glide_seconds:
		gliding = true
		_glided += delta
		_player.velocity.y = maxf(_player.velocity.y, -glide_fall)
		if wish.length() > 0.2:
			return flat.move_toward(wish * glide_speed, 14.0 * delta)
	return flat


## After the figure has been posed: leans away from the wall, turns over in the
## second jump, spreads the arms in the glide.
func pose(body: Figure, delta: float) -> void:
	var soft: float = 1.0 - exp(-14.0 * delta)
	var goal: float = 0.0
	if wall != Vector3.ZERO:
		goal = -0.42 * signf(body.global_basis.x.dot(wall))
	_lean = lerpf(_lean, goal, soft)
	var rig: Node3D = _player.get_node(^"CameraRig")
	rig.set("off_wall", rig.global_basis.x.dot(wall))
	_spread = lerpf(_spread, float(gliding), soft)
	if _over > 0.0:
		_over = maxf(_over - delta / over_seconds, 0.0)
		if wall != Vector3.ZERO or _player.is_on_floor():
			_over = 0.0
	var turned: float = -TAU * smoothstep(0.0, 1.0, 1.0 - _over) if _over > 0.0 else 0.0
	body.rotation = Vector3(turned - 0.55 * _spread, body.rotation.y, _lean)
	# Turns round the hips, not round the soles.
	var hips := Vector3(0.0, 0.95, 0.0)
	var share: float = 1.0 if _over > 0.0 else _spread
	var off: Vector3 = (hips - body.basis * hips) * share
	body.position = Vector3(off.x, body.position.y + off.y, off.z)
	if _over > 0.0:
		body.motion.crouch = 0.9 * sin(PI * _over)
	_arms(body.motion)


## Stands upright again, before a move or another way takes the body over.
func let_go(body: Figure) -> void:
	_player.get_node(^"CameraRig").set("off_wall", 0.0)
	_lean = 0.0
	_spread = 0.0
	_over = 0.0
	body.rotation = Vector3(0.0, body.rotation.y, 0.0)
	body.position = Vector3(0.0, body.position.y, 0.0)
	_arms(body.motion)


func _arms(motion: FigureMotion) -> void:
	if _spread < 0.03:
		if _holds:
			_holds = false
			motion.grips = []
			motion.grip_weight = Vector2.ZERO
		return
	_holds = true
	var hands: Array[Transform3D] = []
	for side: float in [-1.0, 1.0]:
		hands.append(Skill.pointing(Vector3(side * 0.66, 1.46, 0.06), Vector3.FORWARD, Vector3.DOWN))
	motion.grips = hands
	motion.grip_weight = Vector2.ONE * _spread


func _touch_wall(flat: Vector3, wish: Vector3) -> void:
	var before: Vector3 = wall
	wall = Vector3.ZERO
	if _on_wall > wall_seconds or wish.length() < 0.3 or flat.length() < needs_speed:
		if before != Vector3.ZERO:
			_leave_wall(before)
		return
	var way: Vector3 = flat.normalized()
	var side: Vector3 = way.cross(Vector3.UP)
	var found: Vector3 = Vector3.ZERO
	for one: Vector3 in [-before, side, -side, (way + side).normalized(), (way - side).normalized()]:
		if one != Vector3.ZERO:
			found = _wall_there(one)
			if found != Vector3.ZERO:
				break
	# Straight at a wall is for climbing.
	if found == Vector3.ZERO or found.dot(_used) > 0.9 or before == Vector3.ZERO and way.dot(-found) > 0.8 or wish.dot(found) > 0.6:
		if before != Vector3.ZERO:
			_leave_wall(before)
		return
	if before == Vector3.ZERO:
		_on_wall = 0.0
	wall = found


func _leave_wall(from: Vector3) -> void:
	_used = from
	_on_wall = 0.0
	_jumped = false


func _jump_off(flat: Vector3) -> Vector3:
	var from: Vector3 = wall
	var along: Vector3 = _along(flat)
	wall = Vector3.ZERO
	_leave_wall(from)
	wall_jumps += 1
	_glided = 0.0
	_player.velocity.y = off_up
	_off = along * wall_speed * 0.8 + from * off_away
	_off_for = off_seconds
	return _off


func _along(flat: Vector3) -> Vector3:
	var along: Vector3 = wall.cross(Vector3.UP).normalized()
	return along if along.dot(flat) > 0.0 else -along


## A steep wall there at the height of the hips and of the head, else ZERO.
func _wall_there(way: Vector3) -> Vector3:
	var normal := Vector3.ZERO
	for up: float in [0.9, 1.5]:
		_query.from = _player.global_position + Vector3.UP * up
		_query.to = _query.from + way * wall_reach
		var hit: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(_query)
		if hit.is_empty() or absf(hit.normal.y) > 0.25 or hit.collider is CharacterBody3D:
			return Vector3.ZERO
		normal = hit.normal
	return Vector3(normal.x, 0.0, normal.z).normalized()
