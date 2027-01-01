class_name Bombing
extends Skill
## Bombs without end, one after the other in the right hand: a press throws,
## holding shows the way it will fly, the other button lays one down.

signal thrown(bomb: Bomb)

@export var throw_reach: float = 26.0
## Held longer than this, the arm goes up and the arc shows.
@export var aims_after: float = 0.13
@export var next_after: float = 0.38
## So many may burn at once.
@export var most: int = 6

const SMALL: float = 0.25

var _bomb: Bomb
var _arc := ThrowArc.new()
## The middle of the pot, so high above its bottom, and half as thick as the hand feels it.
const POT := Vector3(0.25, 1.05, -0.33)
const POT_MIDDLE: float = 0.11
const POT_THICK: float = 0.118

var _thumb := Follower.new(3.4, 0.8)
var _hand := Follower.new(3.6, 0.8)
var _held_for: float = -1.0
var _wait_for: float = 0.0
var _follow: float = 0.0
var _burning: Array[Bomb] = []


func hands_needed() -> int:
	return 1


func hints() -> Array:
	return [[&"use", "throw, hold to aim"], [&"aim", "lay down"], [&"put_away", "put away"]]


func sounds() -> Array[StringName]:
	return [&"arms/swish_heavy", &"clay_clink", &"bomb_burst"]


func _begin() -> void:
	add_child(_arc)
	_hand.set_to(POT)
	_thumb.set_to(Vector3.RIGHT)
	_next()


func _end() -> void:
	rig.set("aim", 0.0)
	player.facing = NAN
	if is_instance_valid(_bomb):
		_bomb.queue_free()
	_bomb = null


func has_bomb() -> bool:
	return is_instance_valid(_bomb)


func _next() -> void:
	_bomb = Bomb.new()
	player.get_parent().add_child(_bomb)
	_bomb.be_taken(player.hands)
	_bomb.scale = Vector3.ONE * SMALL
	_place(1.0)
	sound(&"tools/gear", _bomb.global_position, -12.0, 1.2)


func _work(delta: float) -> void:
	_burning = _burning.filter(func(one: Variant) -> bool: return is_instance_valid(one))
	_follow = maxf(_follow - delta / 0.24, 0.0)
	_wait_for -= delta
	if not has_bomb() and _wait_for <= 0.0 and _burning.size() < most:
		_next()
	if Gear.listens():
		_buttons(delta)
	var aims: bool = _held_for >= aims_after and has_bomb()
	rig.set("aim", 0.6 if aims else 0.0)
	if aims or _follow > 0.0:
		face_camera()
	else:
		player.facing = NAN
	_place(delta)
	if aims:
		_arc.lay(_bomb, ThrowArc.velocity_for(_bomb, player, throw_reach), player)
	else:
		_arc.hide()


func _wait(delta: float) -> void:
	_held_for = -1.0
	_arc.hide()
	rig.set("aim", 0.0)
	player.facing = NAN
	if has_bomb():
		_bomb.global_position = out(motion.hand_place(1)).origin - _bomb.grip().origin
	_wait_for -= delta


func _buttons(delta: float) -> void:
	if pressed():
		_held_for = 0.0
	elif held() and _held_for >= 0.0:
		_held_for += delta
	elif _held_for >= 0.0:
		_held_for = -1.0
		if has_bomb():
			_throw()
	if Input.is_action_just_pressed(&"aim") and has_bomb():
		# While one aims, the other button means: no, not now.
		if _held_for >= aims_after:
			_held_for = -1.0
		else:
			_lay_down()


func _throw() -> void:
	face_camera()
	_bomb.scale = Vector3.ONE
	_give(_bomb)
	_bomb.be_thrown(ThrowArc.velocity_for(_bomb, player, throw_reach), figure)
	SwingAir.at(self, &"arms/swish_heavy", _bomb.global_position, -7.0, 1.0)
	Rumble.string()
	_follow = 1.0
	_gone()


## Right in front of the feet, or on whatever stands there.
func _lay_down() -> void:
	var ahead: Vector3 = -figure.global_basis.z
	var over: Vector3 = player.global_position + ahead * 0.65 + Vector3.UP * 1.3
	var query := PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP * 1.3, over, player.collision_mask, [player.get_rid()])
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		over = player.global_position + Vector3.UP * 1.3 + ahead * 0.3
	query.from = over
	query.to = over + Vector3.DOWN * 3.0
	var ground: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	_bomb.scale = Vector3.ONE
	_give(_bomb)
	if ground.is_empty():
		_bomb.be_thrown(ahead * 1.5, figure)
	else:
		var from: Transform3D = _bomb.global_transform
		_bomb.stand_at(Transform3D(Basis(Vector3.UP, figure.global_rotation.y), ground.position))
		_bomb.glide_from(from)
	sound(&"clay_clink", _bomb.global_position, -6.0, 0.7)
	motion.crouch = 0.5
	_gone()


func _give(bomb: Bomb) -> void:
	bomb.whose(figure)
	_burning.append(bomb)
	thrown.emit(bomb)


func _gone() -> void:
	_bomb = null
	_wait_for = next_after


func _place(delta: float) -> void:
	# The pot stands on the open hand, the fingers up in front of it.
	var goal: Vector3 = carried_beside(POT, 1, 0.02)
	var thumb := Vector3(1.0, 0.0, 0.0)
	if _held_for >= 0.0 and has_bomb():
		goal = Vector3(0.36, 1.72, 0.10)
		thumb = Vector3(-1.0, 0.0, 0.25)
	elif _follow > 0.0:
		goal = Vector3(0.06, 1.15, -0.62)
		thumb = Vector3(-1.0, 0.0, 0.0)
	var hand: Vector3 = _hand.follow(goal, delta)
	motion.grips = [Transform3D(Basis.IDENTITY, Vector3(-0.27, 0.90, -0.10)), Skill.pointing(hand, _thumb.follow(thumb, delta), Vector3.UP)]
	motion.grip_thick[1] = POT_THICK
	motion.grip_weight = Vector2(0.0, 1.0 if has_bomb() or _follow > 0.0 else 0.0)
	if has_bomb():
		var size: float = move_toward(_bomb.scale.x, 1.0, delta * 6.0)
		_bomb.global_transform = out(Transform3D(Basis.IDENTITY, hand + Vector3.DOWN * POT_MIDDLE)).scaled_local(Vector3.ONE * size)
