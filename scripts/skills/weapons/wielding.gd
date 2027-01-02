class_name Wielding
extends Skill
## A weapon or tool in hand, anywhere. use: a row of three blows, held for a
## strong one. aim: looks at the nearest one and guards. jump with aim: a step
## aside. A guard or a step at the last moment slows everything down and makes
## the next blows count twice. Whatever stands in front is hit, see Hit.

signal landed(what: Object, material: StringName)
signal opened

@export_group("Blows")
## Held for so long, a blow becomes a strong one; it falls by itself after the second number.
@export var strong_after: float = 0.22
@export var held_most: float = 1.4
@export var strong: float = 2.0
@export var last_of_row: float = 1.5
## At work the tool is lifted so long, seconds: the eye must see it go over the shoulder.
@export var lifts_at_work: float = 0.36
## And swings down for so long: quicker, one sees no swing at all.
@export var falls_at_work: float = 0.24
@export var row_ends: float = 0.55
## A button pressed too early is remembered, seconds.
@export var remembers: float = 0.22
@export_group("Guard and step")
@export var step_speed: float = 6.8
@export var step_pause: float = 0.34
@export var slow_share: float = 0.35
@export var slow_seconds: float = 0.75
@export var opening_seconds: float = 1.6
@export var looks_at: float = 9.0
## Metres that a blow into the air carries the body.
@export var free_step: float = 0.38
@export_group("View")
## Close to somebody the camera goes further aside, up and back, metres.
@export var view_aside: float = 1.05
@export var view_up: float = 0.40
@export var view_back: float = 0.10
## With two around it goes so much further back and looks further down, and a little more for
## each further one, so that all fit into the picture and nobody stands before it.
@export var view_two: float = 0.65
@export var view_many: float = 0.14
## Further back while a tree falls that one has struck, and for so long after, seconds.
@export var view_tree: float = 3.2
@export var after_tree: float = 1.4
@export var most_seen: int = 4
@export var view_from: float = 6.0
## After a blow the view stays open so long, seconds.
@export var clears_for: float = 1.2
@export_group("Legs")
## So far the hand with a weapon swings to and fro in walking, metres.
@export var sway_most: float = 0.055
## The weapon sinks after so long without a blow, seconds.
@export var lowers_after: float = 3.5

## With a weapon held up the body turns so quickly to where one walks, per second.
const TURNS_HELD: float = 9.0
## A blow that goes round meets so much ahead at first, half an angle; and it walks on, m/s.
## The step to a tree or a rock, at most, metres.
const MOST_TO_WORK: float = 0.7
const FIRST_OF_ROUND: float = 0.35
const ROUND_PACE: float = 0.9
## Carrying, in the figure's own space: the hand beside the hip, the top of the right shoulder,
## the hand in front that holds a shaft on it, the hand on a pole that stands.
const SIDE_HAND := Vector3(0.265, 0.905, -0.115)
const SHOULDER := Vector3(0.185, 1.500, 0.015)
const SHOULDER_HAND := Vector3(0.150, 1.265, -0.30)
## On the march the hand holds a pole nearer to its lower end.
const MARCHES_AT: float = -0.22
## A shaft on the shoulder dips so much with each step, metres at the hand, walking and running,
## and so much later than the foot, radians.
const DIPS := Vector2(0.012, 0.030)
const DIPS_LATER: float = 1.0
const STAFF_HAND := Vector3(0.38, 1.16, -0.19)

var id: StringName = &"sword"
var way: FightWay
var strikes_at_once: bool = false
var play: SwordPlay
## The blow goes into wood or stone, at one certain place; null = a blow as in a fight.
var _job: WorkSwing
## The iron sticks in the wood: how it comes free will still be heard.
var _sticks: bool = false
var target: HitSpot

var _row: Dictionary
var _model: Node3D
var _feel := FightFeel.new()
var _camera: FightCamera
var _count: int = 0
var _asked_for: float = -1.0
## The tree that comes down near by, and how far the view has opened for it, 0-1.
var _tree: StruckTree
var _since_tree: float = 100.0
var _tree_share: float = 0.0
## So many near ones stand against one.
var _against: int = 0
## Whom the last blow was meant for.
var _struck_at: HitSpot
var _since_blow: float = 10.0
var _since_step: float = 10.0
var _opening: float = 0.0
var _way := Vector3.FORWARD
var _lunge := Vector3.ZERO
var _lunge_for: float = 0.0
## The stick has turned the body while the blow was held back.
var _led: bool = false
## Whom the step goes to; the blow waits for the legs, at most so long.
var _goal: HitSpot
## The chop has met the ground already.
var _has_landed: bool = true
var _waits: float = 0.0
var _ready_share: float = 0.0
var _guards: bool = false
var _near: float = 0.0
## A blow that goes round: so far it has come, radians, and whom it has met on the way.
var _passed: float = 0.0
var _met_already: Array[Object] = []
var _many: float = 0.0
var _trail := BladeTrail.new()
var _long: float = 1.0
var _is_near: bool = false
var _seen_now: int = 0
var _next_look: float = 0.0
## Blood on the blade, 0-1.
var _stained: float = 0.0
var _stain: StandardMaterial3D
## 0 = the pole stands on the ground, 1 = on the shoulder. And its lower end.
var _march: float = 0.0
var _butt: float = 0.0
var _low := Follower.new(3.4, 0.85)
var _low_way := Follower.new(3.4, 0.85)


func hints() -> Array:
	# At work nobody needs the words of a fight.
	if Gear.INFO[id].kind == &"tool" and target == null:
		return [[&"use", "strike"], [&"put_away", "put away"]]
	var all: Array = [[&"use", "strike, hold for a strong blow"], [&"aim", "guard" if FightWay.now().guards else "dash out of the way"]]
	if FightWay.now().steps:
		all.append([&"jump", "with guard: step aside"])
	return all + [[&"put_away", "put away"]]


func hands_needed() -> int:
	return 2 if WieldWeapon.TABLE[id].both else 1


## With the guard up jump is a step, and no ledge is climbed.
func holds_body() -> bool:
	return _guards or play != null and play.striking() and player.is_on_floor()


func stays_in_hand() -> bool:
	return player.moves.kind == Moves.Kind.ROLL


func just_stepped() -> bool:
	return _since_step < 0.45


func sounds() -> Array[StringName]:
	return ArmsSounds.all_of(id)


func _begin() -> void:
	_row = WieldWeapon.TABLE[id]
	play = SwordPlay.new(WieldWeapon.make(id))
	use_way(FightWay.now())
	var style := FightStyle.middle()
	play.style = style
	play.broad = true
	_feel.style = style
	_feel.camera = rig.get_node("Arm/Camera")
	add_child(_feel)
	_camera = FightCamera.new(rig)
	_model = Gear.model(id)
	_model.top_level = true
	add_child(_model)
	add_child(_trail)
	add_child(SwingAir.new(play, id, func() -> Vector3: return player.global_position + Vector3.UP * 1.3))
	_long = _measure(_model)
	_butt = -_measure(_model, true)
	close_around(_model, float(_row.left), 0.0)
	# Whatever sword it is: the one at the hip is in the hand now.
	motion.sword_drawn = id in [&"sword", &"two_hander"]
	motion.twist_hips = 0.62 if play.weapon.bashes else 0.45
	_low.set_to(_lowered().origin)
	_low_way.set_to(_lowered().basis.y)
	if strikes_at_once:
		_asked_for = remembers
	_say(ArmsSounds.drawn(id))


## Another way of fighting, also in the middle of a fight.
func use_way(which: FightWay) -> void:
	var other: bool = way != null and way != which
	way = which
	play.weapon = WieldWeapon.make(id)
	play.weapon.light *= way.beat
	play.weapon.heavy *= way.beat
	play.weapon.reach *= way.reach
	if other:
		Prompt.hints(hints(), HINT_SECONDS)


func _end() -> void:
	if is_inside_tree():
		_say(ArmsSounds.put_away(id))
	motion.lunge.follow_blow(null)
	_camera.let_go()
	rig.set("extra_aside", 0.0)
	rig.set("lower", 0.0)
	motion.act_side = -1


func _wait(delta: float) -> void:
	_since_step += delta
	play.break_off(0.0)
	play.advance(delta)
	_guards = false
	hud.mark = Vector3.INF
	hud.warn = Vector3.INF
	motion.twist = 0.0
	motion.lunge.follow_blow(null)
	_trail.follow(_model.global_transform, _long, false, delta)
	_job = null
	_model.global_transform = out(motion.hand_place(1))


func _work(delta: float) -> void:
	_since_step += delta
	_since_blow += delta
	_asked_for -= delta
	_opening = maxf(_opening - delta, 0.0)
	# While all is slow the own arm is quicker than the others.
	var own: float = delta / slow_share * 0.7 if _feel.is_slow() else delta
	var hears: bool = Gear.listens()
	if way.guards:
		_guard(hears and Input.is_action_pressed(&"aim"), delta)
	else:
		_guard(false, delta)
		if hears and Input.is_action_just_pressed(&"aim"):
			_dash()
	if hears:
		_strike(delta)
		_step()
	_go_into_it(delta)
	if _must_wait(own):
		own = 0.0
		_waits -= delta
		_lunge_for = maxf(_lunge_for, 0.05)
	if play.advance(own):
		_passed = 0.0
		_met_already.clear()
		_meet(_way, _wide())
	elif play.goes_round and play.met and play.gone_round() > _passed:
		_sweep()
	_ground()
	_set_legs()
	_warn()
	_show(delta)
	_clean(delta)
	_widen_view(delta)


# --- Blows -------------------------------------------------------------------------

func _strike(delta: float) -> void:
	if pressed():
		_asked_for = remembers
	if _asked_for > 0.0 and play.may_chain() and play.can_act():
		_asked_for = -1.0
		_count = _count + 1 if _since_blow < row_ends + play.seconds_to_hit() and _count < way.row - 1 else 0
		_since_blow = 0.0
		_job = _find_job()
		_sticks = _job != null and _job.in_wood
		play.strike(_row.row[_count % 3] as SwordPlay.Cut if _job == null else SwordPlay.Cut.RIGHT if _job.way == WorkSwing.Way.SIDE else SwordPlay.Cut.ABOVE)
		if _job != null:
			play.lifts_for(lifts_at_work)
			play.falls_for(falls_at_work)
		play.held_back = held()
		_led = false
		if _count == way.row - 1 or not player.is_on_floor():
			play.force = last_of_row
			if player.is_on_floor() and _job == null:
				play.go_round()
		_aim_blow()
	if play.held_back and _job == null and target == null and player.other_way == null and Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back").length() > 0.3:
		# One walks ahead with it, not sideways like a crab.
		var turns: float = _way.signed_angle_to(_wanted(), Vector3.UP)
		_way = _way.rotated(Vector3.UP, turns * (1.0 - exp(-TURNS_HELD * delta)))
		_led = true
	if play.held_back and (not held() or play.held_for > held_most):
		var ripe: bool = play.held_for > strong_after
		play.let_fall(ripe)
		_since_blow = 0.0
		if ripe:
			play.force = strong
			if player.is_on_floor() and _job == null:
				play.go_round()
			_aim_blow()


## A row of ArmsSounds, at the chest.
func _say(row: Array, louder: float = 0.0, pitch: float = 1.0) -> void:
	sound(row[0], player.global_position + Vector3.UP * 1.3, float(row[1]) + louder, float(row[2]) * pitch)


## Nobody to fight near by, but wood or stone in front of the axe.
func _find_job() -> WorkSwing:
	if target != null or player.other_way != null or not player.is_on_floor() or not _in_view(play.weapon.reach).is_empty():
		return null
	return WorkSwing.find(player, id, _wanted(), play.weapon.reach)


## One small step, so that the iron comes down where it shall, also back if one stands too near.
func _step_to_work() -> void:
	var here: Vector3 = player.global_position
	_goal = null
	_struck_at = null
	_way = _flat(_job.at - here).normalized()
	var missing: Vector3 = (_flat(_job.place_to_stand(here) - here)).limit_length(MOST_TO_WORK)
	_lunge_for = maxf(play.seconds_to_hit() - play.seconds_of_fall() - play.time, 0.06) if missing.length() > 0.03 else 0.0
	_lunge = missing / maxf(_lunge_for, 0.06)


## Where the blow goes: to the one in view, to somebody close to where the
## stick or the camera points, or straight there.
func _aim_blow() -> void:
	if _job != null:
		_step_to_work()
		return
	# Whoever has walked with the weapon held up strikes ahead, not back to where the camera looks.
	var wanted: Vector3 = _way if _led else _wanted()
	_way = wanted
	_lunge_for = 0.0
	_goal = null
	var best: HitSpot = target
	var help: float = Levels.pick(&"fighting", 1.0, 0.6, 0.0)
	if best == null:
		var most: float = 0.0
		for spot: HitSpot in _in_view(play.weapon.reach + way.leap * help):
			var to: Vector3 = _flat(spot.foot - player.global_position)
			var worth: float = wanted.dot(to.normalized()) - 0.12 * to.length()
			if wanted.dot(to.normalized()) > way.looks_wide and (best == null or worth > most):
				best = spot
				most = worth
	if best == null:
		# Nobody there: the step goes ahead all the same.
		if player.other_way == null and player.is_on_floor():
			_lunge_for = maxf(play.seconds_to_hit() - play.time, 0.06)
			_lunge = _way * (free_step / _lunge_for)
		return
	_struck_at = best
	var there: Vector3 = _flat(best.foot - player.global_position)
	if there.length() > 0.1:
		_way = there.normalized()
	var missing: float = there.length() - best.radius - play.weapon.reach * _closes()
	if missing > 0.0 and missing < way.leap * help and player.other_way == null:
		_lunge_for = maxf(play.seconds_to_hit() - play.time, 0.06)
		if missing / _lunge_for > way.leap_speed:
			# Too far for one step: the blow waits until the leap is there.
			var takes: float = missing / way.leap_speed
			play.pace = _lunge_for / takes
			_lunge_for = takes
			if missing > 2.2 and player.is_on_floor():
				player.velocity.y = clampf(takes * 6.5, 1.5, 3.4)
		_lunge = _way * minf(missing / _lunge_for, way.leap_speed)
		_goal = best
		_waits = 0.30


## The step ends at this share of the reach.
func _closes() -> float:
	return float(_row.get("closes", 0.72))


func _wanted() -> Vector3:
	var stick: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	var turn := Basis(Vector3.UP, float(rig.get("yaw")))
	return (turn * Vector3(stick.x, 0, stick.y)).normalized() if stick.length() > 0.3 else turn * Vector3.FORWARD


func _go_into_it(delta: float) -> void:
	if play.frozen > 0.0:
		player.velocity *= Vector3(0, 1, 0)
	if _lunge_for <= 0.0 or play.frozen > 0.0 or play.held_back or not play.striking():
		return
	_lunge_for -= delta
	var along: Vector3 = _lunge.normalized()
	if _goal != null and _far_from_goal() < play.weapon.reach * (_closes() - 0.10):
		# Near enough: not into the arms of him.
		_lunge_for = 0.0
		player.velocity -= along * maxf(player.velocity.dot(along), 0.0)
		return
	var fast: float = _lunge.length()
	if _goal != null:
		# The ground brakes the body all the time: what is still missing sets the speed, not the first guess.
		fast = clampf((_far_from_goal() - play.weapon.reach * _closes()) / maxf(_lunge_for, maxf(delta, 0.03)), 0.0, maxf(fast, way.leap_speed) * 1.15)
	player.velocity += along * maxf(fast - player.velocity.dot(along), 0.0)


## True as long as the step has not brought the blade to whom it is meant for.
func _must_wait(own: float) -> bool:
	if _goal == null or _waits <= 0.0 or play.met or play.held_back or play.frozen > 0.0:
		return false
	return _far_from_goal() > play.weapon.reach * (_closes() + 0.13) and play.time + own * play.pace >= play.seconds_to_hit()


func _far_from_goal() -> float:
	var one: Figure = _goal.thing as Figure if is_instance_valid(_goal.thing) else null
	var foot: Vector3 = one.blow.held().origin if one != null and one.blow != null else _goal.foot
	return _flat(foot - player.global_position).length() - _goal.radius


func _is_narrow() -> bool:
	return play.side == SwordPlay.Cut.THRUST or play.side == SwordPlay.Cut.ABOVE


## Half the angle in which a blow meets.
func _wide() -> float:
	if play.goes_round:
		return FIRST_OF_ROUND
	return (minf(float(_row.get("narrow", _row.wide)), 0.5) if _is_narrow() else float(_row.wide)) * way.wide


## Once round: whoever the blade passes in this picture is hit now, not before.
func _sweep() -> void:
	var now: float = play.gone_round()
	var middle: float = play.turned() * (now + _passed) * 0.5 / maxf(now, 0.001)
	var half: float = TAU * (now - _passed) * 0.5
	_passed = now
	if play.frozen <= 0.0:
		_meet(_way.rotated(Vector3.UP, middle), half)


## Everything in a sector, ahead = its middle and wide = half its angle.
func _meet(ahead: Vector3, wide: float) -> void:
	var chest: Vector3 = player.global_position + Vector3.UP * (1.2 if player.other_way == null else 1.9)
	var narrow: bool = _is_narrow()
	var aside: Vector3 = Vector3.UP.cross(ahead) * [0.0, 1.0, -1.0, 0.0][play.side]
	var weight: float = 0.0
	var number: int = 0
	var is_big: bool = _count == way.row - 1 or play.force >= strong
	for hit: Hit in HitFinder.in_front(player, chest, ahead, play.weapon.reach, wide, [player.get_rid()]):
		if play.goes_round:
			var who: Object = hit.key if hit.key is Object else Hit.answers(HitFinder.thing(hit))
			if who != null and who in _met_already:
				continue
			_met_already.append(who)
		if _job != null and Hit.answers(HitFinder.thing(hit)) == _job.thing and hit.at.distance_to(_job.at) < 1.2:
			hit.at = _job.at
		hit.tool = id
		hit.push = way.push * (float(_row.get("shoves", 1.0)) if is_big else 1.0)
		hit.fells = way.each_fells or way.last_fells and _count == way.row - 1 or is_big and _row.get("fells", false)
		hit.strength = (float(_row.get("deep", 1.0)) if is_big else 1.0) * way.bite * float(_row.strength) * play.force * (2.0 if _opening > 0.0 else 1.0)
		# From right to left the blow pushes to the left, and always away.
		hit.way = (ahead + aside * 0.7 + (Vector3.DOWN * 0.4 if narrow and id != &"spear" else Vector3.ZERO)).normalized()
		hit.by = player
		var what: Object = HitFinder.thing(hit)
		var made_of: StringName = hit.on(what)
		if made_of == Hit.MISSED:
			continue
		weight = maxf(weight, HitFeel.weight(made_of))
		if play.goes_round and made_of in [&"wood", &"stone"]:
			# A tree, a wall: here the round ends, or does not even begin.
			if _passed > 0.0:
				play.break_off(0.5)
			play.goes_round = false
		if made_of == &"flesh" and Options.blood and id not in Hit.BLUNT:
			_stained = minf(_stained + 0.3, 1.0)
		landed.emit(what, made_of)
		number += 1
		if number >= (int(_row.get("through", 1)) if narrow else 5):
			break
	play.rebounds = weight > 0.0
	if weight > 0.0:
		var force: float = play.force * lerpf(1.0, 1.3, float(_row.strength) - 1.0)
		# On the way round nobody holds it for long.
		_feel.bump((0.35 if _passed > 0.0 else 1.0) * way.stop * float(_row.stop) * lerpf(0.7, 1.4, clampf(force - 0.6, 0.0, 1.0)) * minf(weight, 1.2), 0.05 * force * weight, play.side, play, figure)
		Rumble.hit(minf(0.5 * force * weight, 1.0))


## A chop that ends in the ground: a thud and dust where the iron meets it.
func _ground() -> void:
	if not play.weapon.chops or play.side != SwordPlay.Cut.ABOVE or not play.striking() or play.swung() < 0.75:
		_has_landed = not play.striking() or play.side != SwordPlay.Cut.ABOVE or play.swung() >= 0.75
		return
	if _has_landed or player.other_way != null or not player.is_on_floor():
		return
	_has_landed = true
	var at: Vector3 = _model.global_transform * Vector3(0, _long, 0)
	at.y = player.global_position.y + 0.06
	_feel.puff(at, Color(0.55, 0.47, 0.35, 0.45), 14, 0.25, 0.09)
	sound(&"arms/arrow_earth", at, -10.0, 0.7)
	Rumble.hit(0.5)


# --- Guard and step ------------------------------------------------------------------

func _guard(wanted: bool, delta: float) -> void:
	_guards = wanted
	target = _seen() if wanted else null
	if not wanted:
		play.parrying = false
	elif play.can_act() and _asked_for <= 0.0 and not play.held_back and (not play.striking() or play.may_chain()):
		play.time = -1.0
		play.guard(SwordPlay.Cut.RIGHT)
	if target == null:
		_camera.follow(player, Vector3.INF, [], delta)
		if _is_near and (_against > 1 or _since_blow < clears_for and _struck_at != null):
			# To the one who is struck, or to the middle of all who fight.
			var all: Array[Vector3] = []
			for spot: HitSpot in _in_view(view_from):
				var one := spot.thing as Figure
				if _since_blow < clears_for and _struck_at != null and spot.thing == _struck_at.thing and spot.key == _struck_at.key or one != null and one.blow != null and one.blow.will.is_against():
					all.append(spot.foot)
			if not all.is_empty():
				_camera.clear_view(player, all.reduce(func(sum: Vector3, at: Vector3) -> Vector3: return sum + at, Vector3.ZERO) / all.size(), delta, all.size() > 1)
		elif _tree != null and is_instance_valid(_tree):
			_camera.clear_view(player, _tree.stands_at(), delta)
		hud.mark = Vector3.INF
		return
	if player.other_way == null:
		_camera.follow(player, target.foot, _all_who_fight(), delta)
	hud.mark = target.foot + Vector3.UP * (target.height + 0.28)
	hud.mark_filled = _threat_of(target)


## The one who strikes next, locked or not.
func _warn() -> void:
	var one: Figure = FigureWill.striker()
	hud.warn = Vector3.INF
	if one == null or not one.is_visible_in_tree() or one.blow.held().origin.distance_to(player.global_position) > 7.0:
		return
	hud.warn = one.blow.held().origin + Vector3.UP * 2.2 * one.look.height
	hud.warn_near = one.blow.will.threat


## Where they stand; the one looked at comes first.
func _all_who_fight() -> Array[Vector3]:
	var all: Array[Vector3] = [target.foot]
	for spot: HitSpot in _in_view(looks_at):
		var one := spot.thing as Figure
		if one != null and one != target.thing and all.size() < most_seen and one.blow != null and one.blow.will.is_against():
			all.append(spot.foot)
	return all


func _threat_of(spot: HitSpot) -> float:
	var one: Figure = spot.thing as Figure if spot != null and is_instance_valid(spot.thing) else null
	return one.blow.will.threat if one != null and one.blow != null else 0.0


## Keeps the same one in view as long as it stands and is near.
func _seen() -> HitSpot:
	var best: HitSpot = null
	var least: float = INF
	var view: Vector3 = Basis(Vector3.UP, float(rig.get("yaw"))) * Vector3.FORWARD
	var all: Array[HitSpot] = _in_view(looks_at)
	# Whoever strikes next matters more than the one in view.
	for spot: HitSpot in all:
		if _threat_of(spot) > 0.05 and _threat_of(target) <= 0.05:
			return spot
	for spot: HitSpot in all:
		if target != null and spot.thing == target.thing and spot.key == target.key:
			return spot
		var to: Vector3 = _flat(spot.foot - player.global_position)
		var one := spot.thing as Figure
		var angry: bool = one != null and one.blow != null and one.blow.will.is_against()
		var cost: float = to.length() * (1.6 - view.dot(to.normalized())) - (6.0 if angry else 0.0)
		if (angry or view.dot(to.normalized()) > 0.2) and cost < least:
			least = cost
			best = spot
	return best


## Living ones that stand: people, and animals large enough to be meant.
func _in_view(reach: float) -> Array[HitSpot]:
	var here: Vector3 = player.global_position
	return HitFinder.spots(player, here, reach).filter(func(spot: HitSpot) -> bool:
		if not spot.living:
			return false
		var one := spot.thing as Figure
		if one != null and (one.blow != null and one.blow.is_down() or one.look.childlike > 0.3):
			return false
		if spot.key is Animal and ((spot.key as Animal).is_dead() or spot.height < 0.45):
			return false
		return _flat(spot.foot - here).length() - spot.radius < reach and absf(spot.foot.y - here.y) < 2.5)


func _step() -> void:
	if not _guards or not way.steps or player.other_way != null or not Input.is_action_just_pressed(&"jump") or _since_step < step_pause or not player.is_on_floor():
		return
	var stick: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	var along: Vector3 = Basis(Vector3.UP, float(rig.get("yaw"))) * Vector3(stick.x, 0, stick.y)
	if along.length() < 0.2:
		along = figure.global_basis.z
	_since_step = 0.0
	if play.striking():
		play.break_off(0.0)
	player.velocity = along.normalized() * step_speed + Vector3.UP * 1.6
	_feel.puff(player.global_position + Vector3.UP * 0.08, Color(0.55, 0.47, 0.35, 0.35), 7, 0.2)
	sound(&"run_dirt", player.global_position, 0.0, 0.9)


## Out of the way, in the direction of the stick or back; nothing meets meanwhile.
func _dash() -> void:
	if _since_step < step_pause or player.other_way != null or not player.is_on_floor():
		return
	var stick: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	_since_step = 0.0
	play.break_off(0.0)
	player.velocity = (_wanted() if stick.length() > 0.3 else figure.global_basis.z) * step_speed * 1.45
	_feel.puff(player.global_position + Vector3.UP * 0.08, Color(0.55, 0.47, 0.35, 0.35), 7, 0.2)
	sound(&"run_dirt", player.global_position, 0.0, 0.9)


## Somebody strikes at the player: what comes of it? flesh = it meets.
func defend(hit: Hit) -> StringName:
	if player.moves.kind == Moves.Kind.ROLL or not way.guards and _lunge_for > 0.0:
		return Hit.MISSED
	if _since_step < float(Levels.pick(&"fighting", 0.55, 0.40, 0.28)):
		_open_up()
		return Hit.MISSED
	var front: Vector3 = -figure.global_basis.z
	if not play.parrying or front.dot(-_flat(hit.way).normalized()) < 0.1:
		play.break_off(0.0)
		return &"flesh"
	var at: Vector3 = player.global_position + Vector3.UP * 1.3 + front * 0.5
	if play.parried_for < float(Levels.pick(&"fighting", 0.42, 0.28, 0.18)):
		if id not in ArmsSounds.BLADES:
			_block_sound(at, 0.0)
		if id != &"fist" and id != &"cudgel":
			_feel.sparks(at)
		var one := hit.by as Figure
		if one != null and one.blow != null:
			one.blow.will.shaken()
		_open_up()
	else:
		_block_sound(at, -1.0)
		_feel.bump(0.05, 0.03, SwordPlay.Cut.THRUST, play, figure)
		player.velocity += _flat(hit.way).normalized() * 1.6
	Rumble.hit(0.5)
	return Hit.SILENT


func _block_sound(at: Vector3, louder: float) -> void:
	var row: Array = ArmsSounds.blocked(id)
	sound(row[0], at, float(row[1]) + louder, row[2])


## At the last moment: slow for a blink, and the next blows count twice.
func _open_up() -> void:
	if not way.slows:
		return
	_opening = opening_seconds
	_feel.slow(slow_share, slow_seconds)
	# Clear and full where a blade has caught it, softer for a step aside.
	sound(ArmsSounds.RING, player.global_position + Vector3.UP * 1.4, 0.0 if play.parrying else -7.0)
	opened.emit()


# --- Legs and pose ---------------------------------------------------------------------

func _set_legs() -> void:
	if player.other_way != null:
		return
	player.facing = NAN
	player.speed_limit = INF
	if play.striking():
		player.facing = atan2(-_way.x, -_way.z) + play.turned() if _job == null else _job.facing(player.global_position)
		if play.goes_round and play.met:
			figure.rotation.y = player.facing
			if play.gone_round() < 0.6:
				player.velocity += _way * maxf(ROUND_PACE - player.velocity.dot(_way), 0.0)
		player.speed_limit = way.pace_striking
		if play.goes_round and not play.held_back and play.gone_round() < 0.9:
			# Two wide steps carry the body round; faster than they are the feet would slide.
			player.speed_limit = minf(player.speed_limit, ROUND_PACE)
	elif _guards:
		player.speed_limit = way.pace_guarding
		if target != null:
			var to: Vector3 = target.foot - player.global_position
			player.facing = atan2(-to.x, -to.z)
		else:
			face_camera()
	if play.striking() or _guards:
		player.sneaking = false


func _show(delta: float) -> void:
	var fights: bool = play.striking() or _guards or _since_blow < lowers_after and player.velocity.length() < 3.2
	_ready_share = move_toward(_ready_share, 1.0 if fights else 0.0, delta * (14.0 if fights else 3.5))
	var share: float = smoothstep(0.0, 1.0, _ready_share)
	_march = move_toward(_march, 1.0 if motion.moving > 0.15 else 0.0, delta * 3.0)
	var low: Transform3D = _lowered()
	low = Skill.pointing(_low.follow(low.origin, delta), _low_way.follow(low.basis.y, delta), Vector3.DOWN if absf(low.basis.y.y) < 0.8 else Vector3.FORWARD)
	if _guards:
		_job = null
	var place: Transform3D = low.interpolate_with(play.place(delta) if _job == null else _at_work(), share)
	motion.twist = (play.twist_now() if _job == null else _job.twist) * share
	motion.lunge.works = _job != null
	motion.lunge.over_head = _job != null and _job.way == WorkSwing.Way.DOWN
	motion.lunge.follow_blow(play)
	if _job == null:
		place.origin += motion.lunge.carries()
	if play.goes_round and play.met:
		# The head stays with whom it is meant for as long as it can, and is there first again.
		var there: float = angle_difference(figure.rotation.y, atan2(-_way.x, -_way.z))
		motion.look_at = Vector2(clampf(there, -1.2, 1.2), 0.0)
		motion.look_weight = 1.0
	motion.crouch = maxf(motion.crouch, 0.16 * share)
	hold(place, motion.along(0, place, play.left_now()) if _row.pole else float(_row.left), lerpf(_carried_at(), play.right_now() if _job == null else _job.right, share))
	var left_free: bool = player.hands.is_free(0) and player.other_way == null
	if id == &"fist":
		# Both fists up; the left one stays before the chin.
		motion.grips = [Transform3D(Basis.IDENTITY, Vector3(-0.15, 1.30, -0.34)), place]
		motion.grip_weight = Vector2(share if left_free else 0.0, share)
	else:
		motion.grip_weight = Vector2(1.0 if _row.both and left_free and share > 0.4 else 0.0, 1.0)
	_model.global_transform = out(place)
	_trail.follow(_model.global_transform, _long, id != &"fist" and play.is_falling() and play.swung() > -0.8, 0.0 if play.frozen > 0.0 else delta)


func _at_work() -> Transform3D:
	var place: Transform3D = _job.place(play, play.from_where(), Smooth.seen(figure).affine_inverse()) if play.striking() else _job.rests()
	if _sticks and play.striking() and _job.is_pulled(play):
		_sticks = false
		if play.met:
			_say(ArmsSounds.comes_free())
	if play.frozen <= 0.0:
		play.is_led(place)
	return place


## From the hand to the tip, or to the lower end.
static func _measure(model: Node3D, down: bool = false) -> float:
	var tip: float = 0.0 if down else 0.5
	for part: Node in model.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = (part as MeshInstance3D).get_aabb()
		tip = maxf(tip, -box.position.y if down else box.end.y)
	return tip


## Whom one fights has to be seen past the own back.
func _widen_view(delta: float) -> void:
	if player.other_way != null:
		return
	_next_look -= delta
	if _next_look <= 0.0:
		_next_look = 0.25
		_look_for_tree()
		var near: Array[HitSpot] = _in_view(view_from)
		var number: int = near.size()
		_is_near = number > 0
		_against = 0
		for spot: HitSpot in near:
			var one := spot.thing as Figure
			_against += 1 if one != null and one.blow != null and one.blow.will.is_against() else 0
		_seen_now = clampi(number - 1, 0, most_seen - 1)
	# Several who mean one harm: the view opens before the first blow.
	_near = move_toward(_near, 0.0 if not _is_near else 1.0 if _against > 1 else _ready_share, delta * 2.2)
	_many = move_toward(_many, float(_seen_now), delta * 2.0)
	_since_tree += delta
	_tree_share = move_toward(_tree_share, 1.0 if _since_tree < after_tree else 0.0, delta * 1.4)
	# In a room there is no space for it.
	var share: float = smoothstep(0.0, 1.0, _near) * (1.0 - float(rig.get("_in_room")))
	rig.set("extra_aside", view_aside * share)
	var two: float = clampf(_many, 0.0, 1.0)
	rig.set("lower", -(view_up * (1.0 - 0.5 * two)) * share)
	rig.set("extra_distance", float(rig.get("extra_distance")) + (view_back + view_two * two + view_many * _many) * share + view_tree * smoothstep(0.0, 1.0, _tree_share))


## A tree that falls is the reward of the work: nobody shall miss it.
func _look_for_tree() -> void:
	if _since_tree > after_tree:
		_tree = null
	for one: StruckTree in get_tree().get_nodes_in_group(StruckTree.GROUP):
		if one.comes_down() and _flat(one.stands_at() - player.global_position).length() < 5.0:
			_tree = one
			_since_tree = 0.0


## Rain and water wash the blade; dry, it takes minutes.
func _clean(delta: float) -> void:
	if _stained <= 0.0:
		return
	if _stain == null:
		_stain = Blood.on_iron()
		(_model.get_child(0) as MeshInstance3D).material_overlay = _stain
	var at: Vector3 = _model.global_position
	var wet: float = 1.0 if TerrainShape.shared().water_level_at(at.x, at.z) > at.y - 0.4 else Weather.rainfall_at(at.y)
	_stained = maxf(_stained - delta * (1.0 / 240.0 + wet / 10.0), 0.0) if Options.blood else 0.0
	_stain.albedo_color = Color(Blood.FRESH, _stained)


## Carried, not raised: short things beside the leg, pointing ahead and down; axes and long swords
## on the shoulder; poles stand on the ground, and lie on the shoulder as soon as one walks.
## The arm swings a little with the steps, less than an empty one.
func _lowered() -> Transform3D:
	var walks: float = clampf(motion.moving, 0.0, 1.0)
	var sway: float = cos(motion.feet.phase + 0.12) * motion.feet.forward * walks
	if _row.pole and _march < 1.0:
		var stands := Skill.pointing(STAFF_HAND + Vector3.DOWN * _carried_at(), Vector3.UP, Vector3.FORWARD)
		stands.origin.y = maxf(stands.origin.y, 0.02 - _butt)
		return stands.interpolate_with(_shouldered(sway), smoothstep(0.0, 1.0, _march)) if _march > 0.0 else stands
	if _row.both:
		return _shouldered(sway)
	var run: float = motion.feet.run
	var hand: Vector3 = SIDE_HAND + Vector3(0.0, 0.10 * run, -0.05 * run - sway_most * sway)
	# With the hips, not with the chest: the hand would pull the trunk after it.
	hand.y += motion.pelvis.origin.y - FigureMotion.HIP_HEIGHT
	return Skill.pointing(hand, Vector3(0.07, -0.50 + 0.20 * run + 0.14 * sway, -0.90), Vector3.DOWN)


## The shaft lies on the right shoulder, the hand holds it down in front.
func _shouldered(sway: float) -> Transform3D:
	# Leaning forward in a run, the hand is lifted, or the shaft would stand up beside the head.
	# And with each step the heavy end dips: the hand in front goes up a little.
	var give: float = cos(2.0 * motion.feet.phase - DIPS_LATER) * lerpf(DIPS.x, DIPS.y, motion.feet.run) * clampf(motion.moving, 0.0, 1.0)
	var hand: Vector3 = SHOULDER_HAND + Vector3(0.0, 0.012 * sway + give + 0.09 * motion.feet.run, 0.0)
	var along: Vector3 = (SHOULDER + Vector3.UP * motion.grip_thick[1] - hand).normalized()
	return motion.with_chest(Skill.pointing(hand - along * _carried_at(), along, Vector3.DOWN))


## Where the right hand is on the shaft while it is only carried; it slides from there to its usual place.
func _carried_at() -> float:
	var at: float = float(_row.get("carried_at", 0.0))
	return lerpf(at, MARCHES_AT, smoothstep(0.0, 1.0, _march)) if _row.pole else at


static func _flat(it: Vector3) -> Vector3:
	return it * Vector3(1, 0, 1)
