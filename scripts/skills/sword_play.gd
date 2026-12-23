class_name SwordPlay
extends RefCounted
## Where a weapon is in every moment of a guard, a cut, a thrust or a parry, in
## the figure's own space. Player and opponents use the same movements.

enum Cut {ABOVE, RIGHT, LEFT, THRUST}

## The blow meets its goal after this share of its fall.
const MEETS_AT: float = 0.7
## A cut that begins where the last one ended is quicker, the same one again slower.
const FLOWING: float = 0.62
const REPEATED: float = 1.15
## So long after the hit the next cut may begin, seconds.
const CHAIN_AFTER: float = 0.13

## [hand, direction of the blade] for each side: guard, wound up, met, passed.
const WAYS: Array[Array] = [
	[[Vector3(0.10, 1.08, -0.30), Vector3(0.0, 0.62, -0.78)], [Vector3(0.10, 1.72, -0.02), Vector3(0.05, 0.75, 0.65)], [Vector3(0.0, 1.30, -0.62), Vector3(0.0, 0.18, -0.98)], [Vector3(-0.06, 0.88, -0.42), Vector3(-0.12, -0.55, -0.82)]],
	[[Vector3(0.22, 1.12, -0.24), Vector3(0.20, 0.72, -0.66)], [Vector3(0.34, 1.52, 0.02), Vector3(0.62, 0.70, 0.36)], [Vector3(0.08, 1.26, -0.60), Vector3(-0.08, 0.22, -0.97)], [Vector3(-0.26, 1.00, -0.34), Vector3(-0.80, -0.22, -0.55)]],
	[[Vector3(-0.10, 1.12, -0.28), Vector3(-0.24, 0.72, -0.65)], [Vector3(-0.22, 1.52, -0.06), Vector3(-0.66, 0.68, 0.32)], [Vector3(-0.02, 1.26, -0.60), Vector3(0.08, 0.22, -0.97)], [Vector3(0.30, 1.00, -0.34), Vector3(0.80, -0.22, -0.55)]],
	[[Vector3(0.16, 1.02, -0.22), Vector3(0.0, 0.30, -0.95)], [Vector3(0.24, 1.14, 0.10), Vector3(-0.05, 0.10, -0.99)], [Vector3(0.05, 1.28, -0.66), Vector3(0.0, 0.05, -1.0)], [Vector3(0.05, 1.26, -0.58), Vector3(0.0, 0.10, -0.99)]],
]
## The same for the halberd: the right hand behind, the left one leads the shaft.
const POLE_WAYS: Array[Array] = [
	[[Vector3(0.24, 0.98, 0.02), Vector3(-0.22, 0.42, -0.88)], [Vector3(0.22, 1.24, 0.06), Vector3(-0.16, 0.95, -0.12)], [Vector3(0.16, 1.02, -0.22), Vector3(-0.12, 0.16, -0.98)], [Vector3(0.16, 0.92, -0.18), Vector3(-0.16, -0.42, -0.89)]],
	[[Vector3(0.28, 1.00, 0.06), Vector3(-0.10, 0.55, -0.82)], [Vector3(0.30, 1.02, 0.20), Vector3(0.10, 0.84, -0.50)], [Vector3(0.20, 1.02, -0.16), Vector3(-0.16, 0.14, -0.98)], [Vector3(0.10, 0.98, -0.16), Vector3(-0.78, -0.06, -0.62)]],
	[[Vector3(0.18, 1.00, -0.02), Vector3(-0.42, 0.50, -0.76)], [Vector3(0.14, 1.04, 0.02), Vector3(-0.72, 0.62, -0.28)], [Vector3(0.14, 1.02, -0.18), Vector3(-0.12, 0.14, -0.98)], [Vector3(0.26, 0.98, -0.02), Vector3(0.38, -0.02, -0.92)]],
	[[Vector3(0.28, 1.02, 0.10), Vector3(-0.20, 0.10, -0.97)], [Vector3(0.30, 1.04, 0.32), Vector3(-0.20, 0.08, -0.98)], [Vector3(0.14, 1.14, -0.34), Vector3(-0.10, 0.10, -0.99)], [Vector3(0.18, 1.12, -0.22), Vector3(-0.12, 0.10, -0.99)]],
]
## The blade held against a cut from each side.
const PARRIES: Array[Array] = [
	[Vector3(0.24, 1.62, -0.34), Vector3(-0.92, 0.26, -0.30)], [Vector3(0.26, 1.16, -0.42), Vector3(0.18, 0.94, -0.30)],
	[Vector3(-0.22, 1.16, -0.42), Vector3(-0.18, 0.94, -0.30)], [Vector3(0.12, 0.98, -0.42), Vector3(-0.30, 0.86, -0.42)],
]
const POLE_PARRIES: Array[Array] = [
	[Vector3(0.26, 1.50, -0.34), Vector3(-0.96, 0.22, -0.18)], [Vector3(0.26, 0.92, -0.36), Vector3(-0.06, 0.98, -0.16)],
	[Vector3(-0.02, 0.92, -0.36), Vector3(-0.22, 0.96, -0.16)], [Vector3(0.24, 0.92, -0.30), Vector3(-0.52, 0.74, -0.42)],
]
## Left hand with the small shield: waiting, behind the own cut, and against each side.
const SHIELD: Vector3 = Vector3(-0.16, 1.18, -0.44)
const SHIELD_BACK: Vector3 = Vector3(-0.20, 1.20, -0.26)
const SHIELD_GUARDS: Array[Vector3] = [Vector3(-0.04, 1.56, -0.44), Vector3(0.12, 1.30, -0.50), Vector3(-0.26, 1.30, -0.46), Vector3(-0.04, 1.12, -0.52)]

var weapon := FightWeapon.make(FightWeapon.Kind.LONG_SWORD)
var side: Cut = Cut.ABOVE
## Seconds since the cut began, below 0 = no cut.
var time: float = -1.0
var is_heavy: bool = false
## The weapon stays up as long as this is true; then the cut falls.
var held_back: bool = false
var held_for: float = 0.0
var parrying: bool = false
## How long the parry has been held; the first moments are the best.
var parried_for: float = 0.0
var pace: float = 1.0
var met: bool = false
## 1 = thrown back by a parry or a hit; nothing else is possible until it is gone.
var shock: float = 0.0
## How quickly that passes, per second.
var recovers: float = 2.2
## Shows the coming cut without beginning it, 0-1; see show_threat().
var threat: int = -1
var threat_share: float = 0.0
## Nothing moves for so long: the moment of the impact, seconds.
var frozen: float = 0.0

var _hand := Follower.new(4.6, 0.75)
var _blade := Follower.new(4.6, 0.72)
var _shield := Follower.new(4.2, 0.78)
var _twist: float = 0.0
var _wind_up: float = 0.24


func _init(with: FightWeapon = null) -> void:
	if with != null:
		weapon = with
	_hand.set_to(_ways()[0][0][0])
	_blade.set_to(_ways()[0][0][1])
	_shield.set_to(SHIELD)


func _ways() -> Array[Array]:
	return POLE_WAYS if weapon.kind == FightWeapon.Kind.HALBERD else WAYS


func striking() -> bool:
	return time >= 0.0


## The blow has passed and the next one may follow.
func may_chain() -> bool:
	return not striking() or met and time > _wind_up + _beat().y * MEETS_AT + CHAIN_AFTER


func can_act() -> bool:
	return shock < 0.25


func strike(which: Cut, how_fast: float = 1.0, heavy: bool = false, raised: bool = false) -> void:
	var flows: float = 1.0
	if striking():
		flows = REPEATED if which == side else FLOWING
	side = which
	pace = how_fast
	is_heavy = heavy
	_wind_up = _beat().x * flows * (0.45 if raised else 1.0)
	time = 0.0
	held_for = 0.0
	met = false
	parrying = false
	threat = -1


## Before it falls, a cut can still turn into something else.
func may_break_off() -> bool:
	return not striking() or not met and time <= _wind_up


## The raised weapon comes down now.
func let_fall(heavy: bool) -> void:
	held_back = false
	if heavy and time <= _wind_up + 0.05:
		is_heavy = true
		time = _wind_up


func break_off(how_much: float, per_second: float = 2.2) -> void:
	time = -1.0
	shock = how_much
	recovers = per_second
	held_back = false
	parrying = false
	threat = -1


func guard(which: Cut) -> void:
	side = which
	if not parrying:
		parried_for = 0.0
	parrying = true


func show_threat(which: Cut, share: float) -> void:
	threat = which
	threat_share = share


func _beat() -> Vector3:
	return weapon.heavy if is_heavy else weapon.light


## True in the one moment when the blade reaches its goal.
func advance(delta: float) -> bool:
	if frozen > 0.0:
		frozen -= delta
		return false
	shock = move_toward(shock, 0.0, delta * recovers)
	parried_for = parried_for + delta if parrying else 0.0
	if not striking():
		return false
	if held_back and time >= _wind_up:
		held_for += delta
		return false
	time += delta * pace
	var hits: bool = false
	var beat: Vector3 = _beat()
	if not met and time >= _wind_up + beat.y * MEETS_AT:
		met = true
		hits = true
	if time > _wind_up + beat.y + beat.z:
		time = -1.0
	return hits


## Place of the weapon and turn of the shoulders.
func place(delta: float) -> Transform3D:
	var ways: Array[Array] = _ways()
	var pole: bool = weapon.kind == FightWeapon.Kind.HALBERD
	var goal: Array = ways[side][0]
	var twist: float = 0.0
	var quick: bool = striking()
	if frozen > 0.0:
		return _as_place(pole)
	if parrying and not weapon.covers_all:
		goal = (POLE_PARRIES if pole else PARRIES)[side]
		twist = [0.0, -0.25, 0.25, 0.0][side]
	elif striking():
		var turn: float = [0.15, 0.55, -0.55, 0.35][side] * (1.25 if is_heavy or held_for > 0.0 else 1.0)
		var beat: Vector3 = _beat()
		if time < _wind_up:
			goal = ways[side][1]
			twist = -turn
		elif held_back:
			goal = ways[side][1]
			twist = -turn * 1.2
		elif time < _wind_up + beat.y:
			var t: float = (time - _wind_up) / beat.y
			goal = ways[side][2] if t < 0.75 else ways[side][3]
			twist = turn
		else:
			goal = ways[side][3] if time < _wind_up + beat.y + beat.z * 0.4 else ways[side][0]
			twist = turn * 0.5
	elif threat >= 0:
		var from: Array = ways[threat][0]
		var up: Array = ways[threat][1]
		goal = [(from[0] as Vector3).lerp(up[0], threat_share), (from[1] as Vector3).lerp(up[1], threat_share)]
		twist = -[0.15, 0.60, -0.60, 0.40][threat] * threat_share
	var hand: Vector3 = goal[0]
	var blade: Vector3 = goal[1]
	if shock > 0.0:
		var thrown: float = minf(shock, 1.0)
		hand += Vector3(0.10, 0.16, 0.22) * thrown * (0.4 if pole else 1.0)
		blade = blade.lerp(Vector3(0.1, 1.0, 0.1) if pole else Vector3(0.4, 0.9, 0.5), thrown * 0.8)
	_hand.rate = 5.6 if quick else 3.6
	_blade.rate = 6.2 if quick else 3.6
	_hand.follow(hand, delta)
	_blade.follow(blade, delta)
	_twist = lerpf(_twist, twist, 1.0 - exp(-13.0 * delta))
	return _as_place(pole)


func _as_place(pole: bool) -> Transform3D:
	var blade: Vector3 = _blade.value.normalized()
	var edge: Vector3 = Vector3.DOWN if absf(blade.y) < 0.7 else Vector3.FORWARD
	if pole and side != Cut.THRUST and absf(blade.y) < 0.9:
		edge = Vector3([0.0, -0.8, 0.8, 0.0][side], -0.6, -0.3)
	return Skill.pointing(_hand.value, blade, edge)


## The small shield in the left hand; the handle lies along y.
func shield_place(delta: float) -> Transform3D:
	var goal: Vector3 = SHIELD
	if parrying:
		goal = SHIELD_GUARDS[side]
	elif striking():
		goal = SHIELD_BACK
	if shock > 0.0:
		goal += Vector3(-0.14, -0.08, 0.14) * minf(shock, 1.0)
	if frozen <= 0.0:
		_shield.follow(goal, delta)
	var at: Vector3 = _shield.value
	var out := Vector3(at.x * 0.6, (at.y - 1.25) * 0.5, -1.0).normalized()
	var up: Vector3 = (Vector3(0.45, 1, 0) - out * out.dot(Vector3(0.45, 1, 0))).normalized()
	return Transform3D(Basis(up.cross(-out), up, -out), at)


func twist_now() -> float:
	return _twist


## Does a guard on this side stop that cut? Sides are seen by each fighter
## from behind their own hands, so right meets left.
static func covers(parry: Cut, cut: Cut) -> bool:
	return parry == against(cut)


static func against(cut: Cut) -> Cut:
	return [Cut.ABOVE, Cut.LEFT, Cut.RIGHT, Cut.THRUST][cut] as Cut
