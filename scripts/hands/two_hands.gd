class_name TwoHands
extends Node
## Each hand holds one thing, and what one holds is what one cannot do.
## Part of the player: player.hands. 0 = left, 1 = right.
##
## The left button is the right hand and the right button the left one, as in a
## fight; on a gamepad each trigger is the hand on its side. A tap puts the thing down, holding the button
## and holding the button throws it, both buttons together give it to the other hand.
## Two other versions to compare, see WAYS.
##
## Others ask free_hands(), is_free() and reach_up(); a skill or a way to move
## says with hands_needed() how many it wants, and the rest is put down first.

signal took(thing: Carried, hand: int)
signal let_go(thing: Carried, hand: int)
## For a vibrating controller: how strong 0-1, how long, seconds.
signal felt(strength: float, seconds: float)

const BUTTONS: Array[StringName] = [&"aim", &"use"]
const SIDES: Array[float] = [-1.0, 1.0]
## Versions of letting go, chosen with PlayWays.of(CARRYING, WAYS[0]):
## throw: tap puts down, hold aims with an arc, letting go throws.
## quick: tap throws at once, hold puts down.
## careful: tap puts down, hold lets it fall.
const CARRYING: StringName = &"carrying"
const WAYS: Array[StringName] = [&"throw", &"quick", &"careful"]

## So far away a thing can be taken, metres from the feet.
@export var reach: float = 1.35
## Held for so long, the hand opens.
@export var opens_after: float = 0.40
@export_group("Throwing")
## Held for so long, the arm goes up and the arc shows.
@export var aims_after: float = 0.16
@export var throw_reach: float = 26.0
@export var follow_seconds: float = 0.22
@export_group("With a full hand")
## One hand is enough for a wall up to this height, metres.
@export var easy_wall: float = 0.90
## A full jug takes away this share of the speed.
@export var heavy_steps: float = 0.10
## Climbing takes so many times longer.
@export var slower: float = 1.8
@export_group("Putting down")
@export var put_seconds: float = 0.42
@export var take_seconds: float = 0.28
## Highest place a thing can be put on, and the lowest, seen from the feet.
@export var highest_place: float = 1.45
@export var lowest_place: float = -0.45

var player: Player
var things: Array[Carried] = [null, null]

var _figure: Figure
var _motion: FigureMotion
## Seconds a button has been held, -1 = not, -2 = has already done its work.
var _held: Array[float] = [-1.0, -1.0]
## The free hand helps the full one.
var _lent: bool = false
var _raised: Array[float] = [0.0, 0.0]
## Way into the hand: where the thing was, and how much of the way is left.
var _from: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
var _coming: Array[float] = [0.0, 0.0]
## Way out of the hand: goal in the world, and how far it is; below 0 = none.
var _to: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
var _going: Array[float] = [-1.0, -1.0]
var _glance: float = 0.0
## The knees give for a moment when weight comes into the hand.
var _dip: float = 0.0
var _glance_side: float = 0.0
## Seconds of the game until the next thing is offered.
var _rests: float = 0.0
var _ray := PhysicsRayQueryParameters3D.new()
var _hint := HandHint.new()
var _arc := ThrowArc.new()
## The hand that is about to throw, -1 = none.
var _aims: int = -1
## The arm goes on after the throw, 1-0.
var _follow: Array[float] = [0.0, 0.0]


func _ready() -> void:
	# After a skill has moved its tool and before the figure moves.
	process_priority = -1
	player = get_parent()
	player.hands = self
	# Short and small is felt in the fingers, long and strong in the arm.
	felt.connect(func(strength: float, seconds: float) -> void: Rumble.play(0.7 * strength, 0.8 * maxf(strength - 0.25, 0.0), seconds))
	_figure = player.get_node("Body")
	_ray.exclude = [player.get_rid()]
	_ray.collision_mask = player.collision_mask
	_hint.hands = self
	add_child(_hint)
	add_child(_arc)


# --- What others ask -------------------------------------------------------------

func is_free(hand: int) -> bool:
	return things[hand] == null


func free_hands() -> int:
	return int(is_free(0)) + int(is_free(1))


## How high a wall may be that costs `usual` with both hands.
func reach_up(usual: float) -> float:
	return usual if free_hands() == 2 else (minf(usual, easy_wall) if free_hands() == 1 else 0.0)


## Weight makes the steps shorter: share of the usual speed.
func pace() -> float:
	var own: float = 1.0
	for thing: Carried in things:
		own = minf(own, thing.pace()) if thing != null else own
	return own * (1.0 - heavy_steps * minf(_weight(0) + _weight(1), 3.0))


## Does something in the hands turn a roll into a spin?
func spins() -> bool:
	return things.any(func(thing: Carried) -> bool: return thing != null and thing.spins())


## Where the steps are, radians; for things that swing with them.
func steps() -> float:
	return _motion.feet.phase if _motion != null else 0.0


## A level spot in front of this hand, INF = none.
func level_place(hand: int) -> Vector3:
	return _find_place(hand)


## A free hand helps the thing in the other one. grip: a handle in the figure's space.
func lend(hand: int, grip: Transform3D, share: float) -> void:
	if not is_free(hand) or _motion.grips.size() != 2:
		return
	if share > 0.0:
		_motion.grips[hand] = grip
	_motion.grip_weight[hand] = share
	_lent = share > 0.0


func _weight(hand: int) -> float:
	return things[hand].weight if things[hand] != null else 0.0


## Is there a table or a wall in front on which this hand could set its thing?
func place_ahead(hand: int) -> bool:
	if things[hand] == null or player.skill != null or player.other_way != null:
		return false
	var place: Vector3 = _find_place(hand)
	return place != Vector3.INF and place.y > player.global_position.y + 0.4


## How far a button has been held on the way to letting go, 0-1.
func opening(hand: int) -> float:
	return clampf(_held[hand] / (aims_after if way() == &"throw" else opens_after), 0.0, 1.0)


func hand_in_world(hand: int) -> Vector3:
	if things[hand] != null and not player.moves.busy():
		return (things[hand].global_transform * things[hand].grip()).origin
	return Smooth.seen(_figure) * _motion.hand_place(hand).origin


## Something needs hands: 2 = both, 1 = the right one, 0 = none.
func make_room(needed: int) -> void:
	if needed <= 0:
		return
	if needed == 1:
		if not is_free(1) and is_free(0):
			change_hands()
		_set_beside(1)
		return
	_set_beside(0)
	_set_beside(1)


## A full hand is not enough for this: he looks at what he holds.
func refuse() -> void:
	for hand: int in 2:
		if things[hand] != null:
			_raised[hand] = 1.0
			_glance_side = SIDES[hand]
	_glance = 0.8


# --- What the hands do ------------------------------------------------------------

func take(thing: Carried, hand: int = -1) -> bool:
	if hand < 0:
		hand = thing.best_hand() if is_free(thing.best_hand()) else 1 - thing.best_hand()
	if not is_free(hand) or not thing.can_be_taken():
		return false
	things[hand] = thing
	_from[hand] = thing.global_transform
	_coming[hand] = 1.0
	_going[hand] = -1.0
	_raised[hand] = 0.0
	_held[hand] = -1.0
	_rests = 0.3
	thing.be_taken(self)
	SkillSounds.play(self, &"gear", thing.global_position, -9.0, 1.1)
	felt.emit(0.15 + 0.2 * thing.weight, 0.05)
	_dip = maxf(_dip, 0.35 + 0.35 * thing.weight)
	took.emit(thing, hand)
	return true


## Opens the hand. The thing keeps the speed of the body.
func drop(hand: int) -> void:
	if things[hand] == null:
		return
	var ahead: Vector3 = -_figure.global_basis.z
	felt.emit(0.5, 0.08)
	_give_away(hand).fall(player.velocity * Vector3(1, 0, 1) + ahead * 0.7 + Vector3.UP * 0.4)


## Whoever takes it looks after it from now on. Null = the hand was empty.
func hand_over(hand: int) -> Carried:
	return _give_away(hand) if hand >= 0 and things[hand] != null else null


func is_aiming() -> bool:
	return _aims >= 0


func way() -> StringName:
	return PlayWays.of(CARRYING, WAYS[0])


## Throws it to where the middle of the picture is.
func throw(hand: int) -> void:
	if things[hand] == null:
		return
	var speed: Vector3 = _throw_velocity(hand)
	var from: Vector3 = things[hand].global_position
	_follow[hand] = 1.0
	felt.emit(0.45, 0.07)
	SkillSounds.play(self, &"fight_whoosh", from, -4.0, 1.25 - 0.25 * minf(_weight(hand), 2.0))
	_give_away(hand).be_thrown(speed, _figure)


func _throw_velocity(hand: int) -> Vector3:
	return ThrowArc.velocity_for(things[hand], player, throw_reach)


func _aim_with(hand: int) -> void:
	if _aims < 0:
		player.get_node(^"CameraRig").set("aim", 0.6)
	_aims = hand
	player.facing = float(player.get_node(^"CameraRig").get("yaw"))
	_arc.lay(things[hand], _throw_velocity(hand), player)


func _end_aim() -> void:
	if _aims < 0:
		return
	_aims = -1
	player.facing = NAN
	player.get_node(^"CameraRig").set("aim", 0.0)
	_arc.hide()


## Sets it on the table, wall or ground in front. False = there is no room.
func put_down(hand: int) -> bool:
	if things[hand] == null or _going[hand] >= 0.0:
		return false
	var place: Vector3 = _find_place(hand)
	if place == Vector3.INF:
		refuse()
		return false
	_to[hand] = Transform3D(Basis(Vector3.UP, _figure.global_rotation.y), place)
	_from[hand] = things[hand].global_transform
	_going[hand] = 0.0
	_coming[hand] = 0.0
	player.rooted = true
	return true


## From one hand to the other; both full = they change places.
func change_hands() -> void:
	things.reverse()
	for hand: int in 2:
		# A button still down was meant for what lay there before: letting go puts nothing down.
		if _held[hand] >= 0.0:
			_held[hand] = -2.0
		_going[hand] = -1.0
		_coming[hand] = 0.0
		if things[hand] != null:
			_from[hand] = things[hand].global_transform
			_coming[hand] = 1.0
			took.emit(things[hand], hand)


## A blow meets the body.
func jolt() -> void:
	for hand: int in 2:
		if things[hand] != null and things[hand].jolt():
			drop(hand)


func _give_away(hand: int) -> Carried:
	var thing: Carried = things[hand]
	things[hand] = null
	_going[hand] = -1.0
	_coming[hand] = 0.0
	if player.skill == null:
		_motion.grip_thick[hand] = FigureFist.USUAL
	if player.skill == null and player.other_way == null:
		_motion.grip_weight[hand] = 0.0
		if _lent:
			_motion.grip_weight[1 - hand] = 0.0
	_lent = false
	let_go.emit(thing, hand)
	return thing


## At once and without a movement, because something else begins now.
func _set_beside(hand: int) -> void:
	if things[hand] == null:
		return
	var place: Vector3 = _find_place(hand)
	if place == Vector3.INF:
		drop(hand)
		return
	_give_away(hand).stand_at(Transform3D(Basis(Vector3.UP, _figure.global_rotation.y), place))


## A level spot in front of this hand, INF = none.
func _find_place(hand: int) -> Vector3:
	var turn: Basis = _figure.global_basis
	var feet: Vector3 = player.global_position
	for out: Vector2 in [Vector2(0.18, 0.72), Vector2(0.18, 0.52), Vector2(0.34, 0.42), Vector2(0.45, 0.10)]:
		var over: Vector3 = feet + turn * Vector3(SIDES[hand] * out.x, 0.0, -out.y) + Vector3.UP * (highest_place + 0.1)
		if not _cast(feet + Vector3.UP * (highest_place + 0.1), over).is_empty():
			continue
		var hit: Dictionary = _cast(over, over + Vector3.DOWN * (highest_place + 0.1 - lowest_place))
		if hit.is_empty() or hit.normal.y < 0.8 or _is_taken(hit.position):
			continue
		return hit.position
	return Vector3.INF


func _is_taken(spot: Vector3) -> bool:
	return get_tree().get_nodes_in_group(Carried.GROUP).any(func(other: Carried) -> bool:
		return other.state == Carried.State.STANDS and other.global_position.distance_to(spot) < 0.22)


func _cast(from: Vector3, to: Vector3) -> Dictionary:
	_ray.from = from
	_ray.to = to
	return player.get_world_3d().direct_space_state.intersect_ray(_ray)


# --- Every frame -------------------------------------------------------------------

func _process(delta: float) -> void:
	if _motion == null:
		_motion = _figure.motion
	var on_foot: bool = player.is_physics_processing() and player.other_way == null and not player.moves.busy()
	if player.moves.kind == Moves.Kind.SWIM or player.other_way != null and player.other_way.in_water():
		drop(0)
		drop(1)
	if on_foot and player.skill == null:
		_work(delta)
		if Input.is_action_just_pressed(&"put_away"):
			put_down(0)
			put_down(1)
	elif on_foot and player.skill.hands_needed() == 1:
		# The right hand has a tool. The left one can still open: that is a decision.
		_use_buttons([0], false)
	else:
		_held = [-1.0, -1.0]
	if _aims >= 0 and (_held[_aims] < aims_after or things[_aims] == null or player.skill != null):
		_end_aim()
	for hand: int in 2:
		if things[hand] != null:
			_move(hand, delta)
		elif _follow[hand] > 0.0:
			_swing_through(hand, delta)
	_look(delta)
	_rests = maxf(_rests - delta, 0.0)
	_dip = move_toward(_dip, 0.0, delta * 2.4)
	_motion.crouch = maxf(_motion.crouch, 0.30 * _dip)
	_motion.burden = lerpf(_motion.burden, clampf(_weight(1) - _weight(0), -1.3, 1.3), 1.0 - exp(-9.0 * delta))


## A tray looks after the keys itself; the other hand keeps its own button.
func _work(delta: float) -> void:
	for hand: int in 2:
		if things[hand] != null and things[hand].works_itself():
			_held[hand] = -1.0
			_use_buttons([1 - hand], true)
			if _going[hand] < 0.0:
				things[hand].work(delta)
			return
	_offer()
	_use_buttons([0, 1], true)


func _offer() -> void:
	if free_hands() == 0 or _aims >= 0 or Talking.has_button() or _rests > 0.0:
		return
	var best: Carried = null
	var least: float = reach
	for one: Carried in get_tree().get_nodes_in_group(Carried.GROUP):
		if not one.can_be_taken():
			continue
		var to: Vector3 = one.global_position - player.global_position
		# A big thing is nearer than its middle.
		var far: float = Vector2(to.x, to.z).length() - one.footprint()
		if to.y > 1.9 or to.y < -0.8:
			continue
		# What lies in front comes first.
		far += 0.35 * (1.0 + _figure.global_basis.z.dot(to.normalized()))
		if far < least:
			least = far
			best = one
	if best == null:
		return
	Prompt.offer(best.offer_words())
	if Input.is_action_just_pressed(&"interact"):
		take(best)


## may_put: a tap puts the thing down. In a fight there is no time for that.
func _use_buttons(which: Array[int], may_put: bool) -> void:
	for hand: int in which:
		if Input.is_action_just_pressed(BUTTONS[hand]) and _going[hand] < 0.0:
			_held[hand] = 0.0
			var other: int = 1 - hand
			if may_put and which.size() == 2 and _held[other] >= 0.0 and free_hands() < 2:
				change_hands()
				_held = [-2.0, -2.0]
		if _held[hand] == -1.0:
			continue
		if not Input.is_action_pressed(BUTTONS[hand]):
			if _held[hand] >= 0.0 and may_put:
				if (way() == &"throw" and _held[hand] >= aims_after) or way() == &"quick":
					throw(hand)
				else:
					put_down(hand)
			_held[hand] = -1.0
		elif _held[hand] >= 0.0 and things[hand] != null:
			_held[hand] += get_process_delta_time()
			if may_put and way() == &"throw":
				if _held[hand] >= aims_after:
					_aim_with(hand)
			elif _held[hand] >= opens_after:
				if may_put and way() == &"quick":
					put_down(hand)
				else:
					drop(hand)
				_held[hand] = -2.0


func _move(hand: int, delta: float) -> void:
	var thing: Carried = things[hand]
	if _motion.grips.size() != 2:
		_motion.grips = [Transform3D.IDENTITY, Transform3D.IDENTITY]
		_motion.grip_weight = Vector2.ZERO
	_raised[hand] = lerpf(_raised[hand], 1.0 if _held[hand] >= 0.0 else 0.0, 1.0 - exp(-(16.0 if _held[hand] >= 0.0 else 5.0) * delta))
	thing.carried(delta)
	if things[hand] != thing:
		return  # it got away
	if player.moves.busy() and not thing.spins() or player.moves.kind in [Moves.Kind.CLIMB, Moves.Kind.VAULT]:
		# The arms have their own way; the thing stays in the fist and upright.
		_motion.grip_weight[hand] = 0.0
		var upright := Basis(Vector3.UP, _figure.global_rotation.y)
		thing.global_transform = Transform3D(upright, hand_in_world(hand) - upright * thing.grip().origin)
		thing.placed(delta)
		return
	var place: Transform3D = thing.place_in_hand(SIDES[hand], _raised[hand])
	place.origin += Vector3.UP * 0.012 * sin(_motion.time * 1.7 + hand)
	place.origin.y -= 0.30 * _motion.crouch
	if _aims == hand:
		place = thing.place_to_throw(SIDES[hand])
	var goal: Transform3D = Smooth.seen(_figure) * place
	if _aims == hand and _coming[hand] <= 0.0:
		goal = thing.global_transform.interpolate_with(goal, 1.0 - exp(-20.0 * delta))
	if _going[hand] >= 0.0:
		_going[hand] = minf(_going[hand] + delta / put_seconds, 1.0)
		goal = _from[hand].interpolate_with(_to[hand], smoothstep(0.0, 1.0, _going[hand]))
		_motion.crouch = maxf(_motion.crouch, smoothstep(0.75, 0.1, _to[hand].origin.y - player.global_position.y) * sin(PI * 0.5 * minf(_going[hand] * 1.6, 1.0)))
	elif _coming[hand] > 0.0:
		_coming[hand] = maxf(_coming[hand] - delta / take_seconds, 0.0)
		goal = goal.interpolate_with(_from[hand], smoothstep(0.0, 1.0, _coming[hand]))
	thing.global_transform = goal
	thing.placed(delta)
	_motion.grips[hand] = Smooth.seen(_figure).affine_inverse() * goal * thing.grip()
	_motion.grip_thick[hand] = thing.grip_thick()
	_motion.grip_weight[hand] = 1.0
	if _going[hand] >= 1.0:
		var there: Transform3D = _to[hand]
		_give_away(hand).stand_at(there)
		SkillSounds.play(self, &"step_wood", there.origin, -10.0, 1.3)
		felt.emit(0.25, 0.04)
		if _going.max() < 0.0:
			player.rooted = false


## The empty hand follows the throw, from behind the ear to far in front.
func _swing_through(hand: int, delta: float) -> void:
	_follow[hand] = maxf(_follow[hand] - delta / follow_seconds, 0.0)
	if _motion.grips.size() != 2 or player.skill != null or _lent:
		_follow[hand] = 0.0
		return
	var far: float = 1.0 - _follow[hand] * _follow[hand]
	_motion.grips[hand] = Transform3D(Basis.IDENTITY, Vector3(SIDES[hand] * lerpf(0.30, 0.05, far), lerpf(1.60, 1.05, far), lerpf(0.10, -0.55, far)))
	_motion.grip_weight[hand] = minf(_follow[hand] * 3.0, 1.0)


func _look(delta: float) -> void:
	if _glance <= 0.0:
		return
	_glance -= delta
	_motion.look_at = Vector2(-_glance_side * 0.45, -0.65)
	_motion.look_weight = 0.9
