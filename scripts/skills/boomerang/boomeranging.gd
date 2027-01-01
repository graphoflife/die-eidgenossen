class_name Boomeranging
extends Skill
## Throwing the boomerang. A press throws it at what is in the middle of the
## picture. Holding: way A marks one goal after the other, way B steers it in flight.

signal thrown(it: Boomerang)
signal caught(brought: Array[Node3D])

const LEVEL: StringName = &"boomerang"
const MARKS: StringName = &"marks"
const STEERS: StringName = &"steers"

@export var reach: float = 20.0
## Held longer than this it is no tap.
@export var tap_seconds: float = 0.18
@export var most_marks: int = 5
## So near the middle of the picture a goal is marked, metres.
@export var marks_within: float = 0.45

class Mark:
	var thing: Object
	var key: Variant
	var at := Vector3.ZERO

var _wood: Node3D
var _flying: Boomerang
var _hand := Follower.new(3.8, 0.75)
var _held_for: float = -1.0
var _marks: Array[Mark] = []
var _follow: float = 0.0
## The hand goes back when the wood smacks into it.
var _catch: float = 0.0


func hands_needed() -> int:
	return 1


func stays_in_hand() -> bool:
	return true


func hints() -> Array:
	if PlayWays.of(LEVEL, MARKS) == STEERS:
		return [[&"use", "throw, hold to steer"], [&"put_away", "put away"]]
	return [[&"use", "throw, hold to mark several"], [&"aim", "wipe the marks"], [&"put_away", "put away"]]


func is_out() -> bool:
	return is_instance_valid(_flying)


func marked() -> int:
	return _marks.size()


func sounds() -> Array[StringName]:
	return [&"arms/swish", &"arms/swish_light", &"arms/clack", &"arms/cut", &"arms/blunt", &"clay_clink"]


func _begin() -> void:
	_wood = Boomerang.model()
	_wood.top_level = true
	add_child(_wood)
	_hand.set_to(Vector3(0.285, 0.87, -0.08))
	motion.grip_thick[1] = 0.018


func _end() -> void:
	rig.set("aim", 0.0)
	player.facing = NAN
	if is_out():
		_receive(_flying.hand_over(), false)
		_flying.queue_free()
	_flying = null


func _work(delta: float) -> void:
	_follow = maxf(_follow - delta / 0.26, 0.0)
	_catch = maxf(_catch - delta / 0.20, 0.0)
	var steers: bool = PlayWays.of(LEVEL, MARKS) == STEERS
	if Gear.listens():
		_buttons(delta, steers)
	var aims: bool = _held_for >= tap_seconds and not steers and not is_out()
	rig.set("aim", 0.6 if aims else 0.0)
	if aims:
		_look_for_marks()
	if aims or _follow > 0.0 or is_out() and _flying.state == Boomerang.State.STEERED:
		face_camera()
	else:
		player.facing = NAN
	hud.spread = 0.0 if not is_out() or steers else -1.0
	hud.marks = _mark_places()
	if is_out() and _flying.state == Boomerang.State.STEERED:
		_steer()
	_show(delta)


func _wait(_delta: float) -> void:
	_held_for = -1.0
	rig.set("aim", 0.0)
	player.facing = NAN
	hud.marks = _mark_places()
	_wood.visible = false


func _buttons(delta: float, steers: bool) -> void:
	if pressed():
		if is_out():
			# Impatient: it turns round at once.
			_flying.come_back()
			return
		_held_for = 0.0
		if steers:
			_throw(true)
	elif held() and _held_for >= 0.0:
		_held_for += delta
	elif _held_for >= 0.0:
		var tapped: bool = _held_for < tap_seconds
		_held_for = -1.0
		if not steers:
			_throw(false)
		elif is_out() and not tapped:
			_flying.come_back()
	if Input.is_action_just_pressed(&"aim") and not _marks.is_empty() and not is_out():
		_marks.clear()
		sound(&"arms/grab", player.global_position + Vector3.UP * 1.4, -12.0)


func _throw(steered: bool) -> void:
	face_camera()
	var goals: Array[Callable] = []
	for mark: Mark in _marks:
		goals.append(_place_of.bind(mark))
	if goals.is_empty():
		var one: Mark = _under_the_dot()
		if one != null:
			goals.append(_place_of.bind(one))
		else:
			var there: Vector3 = aimed_point(reach)
			goals.append(func() -> Vector3: return there)
	_flying = Boomerang.new()
	player.get_parent().add_child(_flying)
	_steer()
	_flying.fly(player, _hand_place(), goals, _hand_place, steered)
	_flying.is_back.connect(_caught)
	_flying.struck.connect(func(_thing: Object, made_of: StringName) -> void:
		if made_of != Hit.MISSED:
			hud.hit_flash = 1.0
			Rumble.hit(0.25))
	_follow = 1.0
	SwingAir.at(self, &"arms/swish", _hand_place(), -3.0, 1.0)
	Rumble.string()
	thrown.emit(_flying)


## Away from the camera, a little ahead of where it is now.
func _steer() -> void:
	var camera: Vector3 = (rig.get_node(^"Arm/Camera") as Node3D).global_position
	var way: Vector3 = look_direction()
	var far: float = maxf((_flying.global_position - camera).dot(way), 3.0) + 5.0
	_flying.steer_to = camera + way * far


func _caught() -> void:
	_marks.clear()
	_catch = 1.0
	sound(&"arms/clack", _hand_place(), -6.0, 1.1)
	Rumble.hit(0.4)
	var brought: Array[Node3D] = _flying.hand_over()
	_flying.queue_free()
	_flying = null
	_receive(brought, true)
	caught.emit(brought)


## Small things go into the free hand or the pockets, the rest lies at the feet.
func _receive(brought: Array[Node3D], to_hand: bool) -> void:
	var beside: int = 0
	for thing: Node3D in brought:
		if thing is LoosePiece:
			(thing as LoosePiece).pick_up()
			continue
		var one := thing as Carried
		one.hands = null
		one.state = Carried.State.STANDS
		if to_hand and player.hands.is_free(0):
			player.hands.take(one, 0)
			continue
		one.global_position = player.global_position + figure.global_basis * Vector3(-0.35 + 0.35 * beside, 0.5, -0.6)
		one.fall(Vector3.ZERO)
		beside += 1


# --- Marks ------------------------------------------------------------------------

func _look_for_marks() -> void:
	if _marks.size() >= most_marks:
		return
	var one: Mark = _under_the_dot()
	if one == null or _marks.any(func(other: Mark) -> bool: return other.thing == one.thing and other.key == one.key):
		return
	_marks.append(one)
	sound(&"clay_clink", player.global_position + Vector3.UP * 1.5, -12.0, 1.3 + 0.12 * _marks.size())
	Rumble.string()


func _under_the_dot() -> Mark:
	var camera: Vector3 = (rig.get_node(^"Arm/Camera") as Node3D).global_position
	var from: Vector3 = camera + look_direction() * maxf((player.global_position + Vector3.UP * 1.4 - camera).dot(look_direction()), 0.0)
	var goal: Vector3 = from + look_direction() * reach
	var query := PhysicsRayQueryParameters3D.create(from, goal, player.collision_mask, [player.get_rid()])
	var seen: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if not seen.is_empty():
		goal = seen.position
	var found := Mark.new()
	var spot: Hit = HitFinder.on_the_way(player, from, goal, marks_within, figure)
	if spot != null:
		found.thing = HitFinder.thing(spot)
		found.key = spot.key
		found.at = spot.at
		return found
	# What it can bring, small as it is.
	var least: float = marks_within + 0.15
	for one: Node in get_tree().get_nodes_in_group(Carried.GROUP) + get_tree().get_nodes_in_group(Blast.LOOSE):
		var thing := one as Node3D
		if thing is LoosePiece and not (thing as LoosePiece).can_be_fetched() or thing is Carried and not (thing as Carried).can_be_taken():
			continue
		var beside: float = Geometry3D.get_closest_point_to_segment(thing.global_position, from, goal).distance_to(thing.global_position)
		if beside < least:
			least = beside
			found.thing = thing
			found.at = thing.global_position
	if found.thing != null:
		return found
	if not seen.is_empty() and Hit.answers(seen.collider) != null:
		found.thing = seen.collider
		found.at = seen.position
		return found
	return null


## Goals walk about; the last known place is good enough when one is gone.
func _place_of(mark: Mark) -> Vector3:
	if not is_instance_valid(mark.thing):
		return mark.at
	if mark.thing is Figure and (mark.thing as Figure).blow != null:
		mark.at = (mark.thing as Figure).blow.held().origin + Vector3.UP * 1.15
	elif mark.thing is Figure:
		mark.at = (mark.thing as Figure).global_position + Vector3.UP * 1.15
	elif mark.thing is Carried and (mark.thing as Carried).state == Carried.State.HELD or mark.thing is LoosePiece and not (mark.thing as LoosePiece).can_be_fetched():
		# It is on its way already: running after it would never end.
		return mark.at
	elif mark.thing is Carried or mark.thing is RigidBody3D:
		mark.at = (mark.thing as Node3D).global_position + Vector3.UP * 0.1
	elif mark.key != null:
		for spot: HitSpot in HitFinder.spots(player, mark.at, 4.0):
			if spot.thing == mark.thing and is_same(spot.key, mark.key):
				mark.at = spot.foot + Vector3.UP * spot.height * 0.6
	return mark.at


func _mark_places() -> PackedVector3Array:
	var places := PackedVector3Array()
	for mark: Mark in _marks:
		places.append(_place_of(mark))
	return places


# --- Looks ------------------------------------------------------------------------

func _hand_place() -> Vector3:
	return out(Transform3D(Basis.IDENTITY, _hand.value)).origin


func _show(delta: float) -> void:
	var goal: Vector3 = carried_beside(Vector3(0.285, 0.87, -0.08), 1)
	if _follow > 0.0:
		goal = Vector3(0.02, 1.25, -0.62)
	elif is_out():
		# Up and open, ready to catch.
		goal = Vector3(0.30, 1.35, -0.42) if _flying.state == Boomerang.State.BACK else Vector3(0.30, 1.10, -0.30)
	elif _held_for >= 0.0:
		goal = Vector3(0.40, 1.56, 0.16)
	goal += Vector3(0.05, -0.10, 0.28) * _catch
	var hand: Vector3 = _hand.follow(goal, delta)
	var grip := Skill.pointing(hand, Vector3(0.15, 1.0, -0.35), Vector3.FORWARD)
	motion.grips = [Transform3D(Basis.IDENTITY, Vector3(-0.27, 0.90, -0.10)), grip]
	motion.grip_weight = Vector2(0.0, 1.0)
	motion.twist = lerpf(motion.twist, 0.5 if _held_for >= 0.0 and not is_out() else (-0.4 if _follow > 0.0 else 0.0), 1.0 - exp(-14.0 * delta))
	_wood.visible = not is_out()
	# Held by the end of one arm, the bend above the fist.
	_wood.global_transform = out(grip * Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, Boomerang.BEND), Vector3(0, 0.24, 0)))
