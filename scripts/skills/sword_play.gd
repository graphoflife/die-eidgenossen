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

## Stabs with a dagger, one after the other: from the hip, from the shoulder, from
## above. [hand, direction of the blade] drawn back and at the goal.
const STABS: Array[Array] = [
	[[Vector3(0.28, 0.98, 0.16), Vector3(-0.05, 0.12, -0.99)], [Vector3(0.03, 1.14, -0.74), Vector3(0.0, 0.14, -0.99)]],
	[[Vector3(0.34, 1.40, 0.10), Vector3(-0.12, -0.02, -0.99)], [Vector3(0.0, 1.40, -0.72), Vector3(-0.04, 0.0, -1.0)]],
	[[Vector3(0.20, 1.80, 0.08), Vector3(0.0, -0.10, -0.99)], [Vector3(0.0, 1.24, -0.76), Vector3(0.0, -0.42, -0.91)]],
]

## Thrusts with a spear, high and low: [right hand, direction, metres to the left hand]
## drawn back and at the goal. The left hand hardly moves; the shaft slides through it,
## and the right one slips SLIPS metres towards the butt, so that the point goes further.
const SLIPS: float = 0.32
const THRUSTS: Array[Array] = [
	[[Vector3(0.30, 1.28, 0.34), Vector3(-0.17, 0.02, -0.98), 0.74], [Vector3(0.09, 1.34, -0.74), Vector3(-0.03, 0.02, -1.0), -0.10]],
	[[Vector3(0.30, 0.90, 0.36), Vector3(-0.17, 0.12, -0.98), 0.74], [Vector3(0.10, 1.01, -0.74), Vector3(-0.03, -0.12, -0.99), -0.10]],
]
## Blows with a cudgel, for each side: [hand, direction] behind the shoulder, at the goal,
## and past it when nothing was there.
const BASHES: Array[Array] = [
	[[Vector3(0.24, 1.78, 0.04), Vector3(0.12, 0.30, 0.95)], [Vector3(0.08, 1.38, -0.56), Vector3(0.0, 0.10, -0.99)], [Vector3(0.05, 1.02, -0.46), Vector3(0.0, -0.60, -0.80)]],
	[[Vector3(0.34, 1.50, 0.12), Vector3(0.45, 0.55, 0.70)], [Vector3(0.06, 1.30, -0.56), Vector3(-0.10, 0.10, -0.99)], [Vector3(-0.10, 1.16, -0.48), Vector3(-0.60, -0.18, -0.78)]],
	[[Vector3(-0.16, 1.48, -0.12), Vector3(-0.60, 0.55, 0.58)], [Vector3(0.06, 1.28, -0.58), Vector3(0.10, 0.08, -0.99)], [Vector3(0.24, 1.16, -0.46), Vector3(0.65, -0.18, -0.74)]],
]
## The wood follows the hand so much later, and springs back so far (share of the way) for
## so long, seconds.
const WRIST_LAGS: float = 1.7
const SPRINGS_BACK: float = 0.42
const SPRINGS_FOR: float = 0.24
## The pose is so much ahead of the clock, seconds: when the hit counts and all stands
## still for a blink, the weapon has to be there and not just before it.
const AHEAD: float = 0.035
const SWING_AHEAD: float = 0.018

## Once round with the whole body: so many seconds from the hit on, quick first and slower
## at the end. The weapon hangs so much behind the hips, radians.
const ROUND_SECONDS: float = 0.52
const ROUND_SLOWS: float = 1.7
const HANGS_BEHIND: float = 0.45

## A held one is drawn back so much further, metres; the chest is so much ahead of the hand.
const FURTHER_BACK: float = 0.12
const CHEST_LEADS: float = 1.5

var weapon := FightWeapon.make(FightWeapon.Kind.LONG_SWORD)
var side: Cut = Cut.ABOVE
## Seconds since the cut began, below 0 = no cut.
var time: float = -1.0
var is_heavy: bool = false
## Counts the blows, so that others notice a new one.
var blows: int = 0
## The weapon stays up as long as this is true; then the cut falls.
var held_back: bool = false
var held_for: float = 0.0
var parrying: bool = false
## How long the parry has been held; the first moments are the best.
var parried_for: float = 0.0
var pace: float = 1.0
var met: bool = false
## There was something: a cudgel springs back from it.
var rebounds: bool = false
## This blow goes once round, see go_round().
var goes_round: bool = false
## 1 = thrown back by a parry or a hit; nothing else is possible until it is gone.
var shock: float = 0.0
## How quickly that passes, per second.
var recovers: float = 2.2
## Shows the coming cut without beginning it, 0-1; see show_threat().
var threat: int = -1
var threat_share: float = 0.0
## Nothing moves for so long: the moment of the impact, seconds.
var frozen: float = 0.0

## Set for the player: quicker cuts that run into each other. null = as people without it fence.
var style: FightStyle
## Third cut in a row, or the answer after a parry: more behind it.
var force: float = 1.0
var damage: int = 1
## Large swings round the whole body, from far behind to far past the goal.
var broad: bool = false

var _hand := Follower.new(4.6, 0.75)
var _blade := Follower.new(4.6, 0.72)
var _shield := Follower.new(4.2, 0.78)
var _twist: float = 0.0
var _wind_up: float = 0.24
## This blow falls for so long until it meets, seconds; 0 = as the weapon does.
var _falls: float = 0.0
var _stab: int = 0
## The last swing has not come to rest: over the head into this one.
var _carries_on: bool = false
## Where hand and blade were when the blow began.
var _from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
## Metres from the right to the left hand on a shaft, while it slides.
var _slide: float = 0.0
var _slip: float = 0.0


func _init(with: FightWeapon = null) -> void:
	if with != null:
		weapon = with
	_hand.set_to(_ways()[0][0][0])
	_blade.set_to(_ways()[0][0][1])
	_shield.set_to(SHIELD)
	_slide = weapon.left_hand


func _ways() -> Array[Array]:
	return POLE_WAYS if weapon.is_pole() else WAYS


func striking() -> bool:
	return time >= 0.0


## The blow that has just begun carries the whole body once round.
func go_round() -> void:
	goes_round = weapon.whirls and side in [Cut.RIGHT, Cut.LEFT]


## 0-1: how far it has come round since the hit.
func gone_round() -> float:
	if not goes_round or not striking():
		return 0.0
	return 1.0 - pow(1.0 - clampf((time - seconds_to_hit()) / ROUND_SECONDS, 0.0, 1.0), ROUND_SLOWS)


## The same as an angle, to the left positive.
func turned() -> float:
	return TAU * gone_round() * (1.0 if side == Cut.RIGHT else -1.0)


## The blow has passed and the next one may follow.
func may_chain() -> bool:
	if goes_round and striking() and gone_round() < 0.97:
		return false
	var after: float = CHAIN_AFTER
	if style != null and style.rows:
		# After the last cut of a row the arms need a moment.
		after = 0.24 if force > 1.0 or is_heavy else lerpf(CHAIN_AFTER, 0.07, minf(style.quickness, 1.0))
	return not striking() or met and time > seconds_to_hit() + after


func can_act() -> bool:
	return shock < 0.25


func strike(which: Cut, how_fast: float = 1.0, heavy: bool = false, raised: bool = false) -> void:
	var flows: float = 1.0
	_stab = (_stab + 1) % STABS.size() if striking() else 0
	_carries_on = weapon.whirls and which == side and met and striking() and not goes_round
	if striking():
		flows = REPEATED if which == side and not weapon.stabs and not weapon.whirls else FLOWING
	blows += 1
	side = which
	pace = how_fast
	is_heavy = heavy
	force = 1.0
	damage = 2 if heavy else 1
	_falls = 0.0
	_wind_up = _beat().x * flows * (0.45 if raised else 1.0)
	_from = [_hand.value, _blade.value.normalized()]
	time = 0.0
	held_for = 0.0
	met = false
	rebounds = false
	goes_round = false
	parrying = false
	threat = -1


## The same moment once more, to look ahead without moving anything.
func twin() -> SwordPlay:
	var other := SwordPlay.new(weapon)
	for one: Dictionary in get_property_list():
		if one.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var here: Variant = get(one.name)
			other.set(one.name, (here as Follower).twin() if here is Follower else here)
	return other


## Before it falls, a cut can still turn into something else.
func may_break_off() -> bool:
	if style != null and style.rows:
		return not striking() or not met or may_chain()
	return not striking() or not met and time <= _wind_up


## The raised weapon comes down now.
func let_fall(heavy: bool) -> void:
	held_back = false
	if heavy and time <= _wind_up + 0.05:
		is_heavy = true
		damage = 2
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
	var usual: Vector3 = weapon.heavy if is_heavy else weapon.light
	var beat: Vector3 = style.beat(usual, is_heavy) if style != null else usual
	return beat if _falls <= 0.0 else Vector3(beat.x, _falls / MEETS_AT, beat.z)


## Seconds from the button to the hit, if nobody holds it back.
func seconds_to_hit() -> float:
	return _wind_up + _beat().y * MEETS_AT


## So long the weapon falls until it meets.
func seconds_of_fall() -> float:
	return _beat().y * MEETS_AT


## Hand and direction of the blade as this blow began.
func from_where() -> Array[Vector3]:
	return _from


## This blow is lifted at least so long, seconds.
func lifts_for(seconds: float) -> void:
	_wind_up = maxf(_wind_up, seconds)


## And falls for so long until it meets, seconds.
func falls_for(seconds: float) -> void:
	_falls = seconds


## Somebody else leads the weapon for a while: from here it goes on.
func is_led(spot: Transform3D) -> void:
	_hand.set_to(spot.origin)
	_blade.set_to(spot.basis.y.normalized())
	_twist = 0.0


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
	if time > (seconds_to_hit() + ROUND_SECONDS + 0.22 if goes_round else _wind_up + beat.y + beat.z):
		time = -1.0
	return hits


## Place of the weapon and turn of the shoulders.
func place(delta: float) -> Transform3D:
	var ways: Array[Array] = _ways()
	var pole: bool = weapon.is_pole()
	var goal: Array = ways[side][0]
	var twist: float = 0.0
	var quick: bool = striking()
	if frozen > 0.0:
		return _as_place(pole)
	if broad and striking() and weapon.bashes and side != Cut.THRUST:
		return _bash(delta)
	if broad and striking() and side != Cut.THRUST:
		return _swing(delta)
	if broad and striking() and weapon.thrusts:
		return _thrust(delta)
	_slide = lerpf(_slide, weapon.left_hand, 1.0 - exp(-9.0 * delta))
	_slip = lerpf(_slip, 0.0, 1.0 - exp(-9.0 * delta))
	if broad and striking() and weapon.stabs:
		return _dart(delta)
	if parrying and not weapon.covers_all:
		goal = (POLE_PARRIES if pole else PARRIES)[side]
		twist = [0.0, -0.25, 0.25, 0.0][side]
	elif striking():
		var turn: float = [0.15, 0.55, -0.55, 0.35][side] * (1.25 if is_heavy or held_for > 0.0 else 1.0)
		var beat: Vector3 = _beat()
		if time < _wind_up:
			goal = ways[side][1]
			twist = -turn
			if style != null and style.quickness > 0.0:
				# A quick cut is not lifted all the way.
				var up: float = lerpf(1.0, 0.72, minf(style.quickness, 1.0))
				goal = [(ways[side][0][0] as Vector3).lerp(goal[0], up), (ways[side][0][1] as Vector3).lerp(goal[1], up)]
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
	var haste: float = 1.0 + minf(style.quickness, 1.2) if style != null else 1.0
	_hand.rate = 5.6 * haste if quick else 3.6
	_blade.rate = 6.2 * haste if quick else 3.6
	for half: int in 2:
		_hand.follow(hand, delta * 0.5)
		_blade.follow(blade, delta * 0.5)
	_twist = lerpf(_twist, twist, 1.0 - exp(-13.0 * haste * delta))
	return _as_place(pole)


## -1 = wound up, 0 = at the goal, 1 = swung through.
func swung(ahead: float = 0.0) -> float:
	var fall: float = _beat().y * MEETS_AT
	if not striking() or time < _wind_up or held_back:
		return -1.0
	var share: float = (time + ahead - _wind_up) / fall
	return pow(share, 1.6) - 1.0 if share < 1.0 else 1.0 - exp(-1.6 * (share - 1.0))


## 0-1 while the weapon is lifted, gone when it falls; for the body.
func wound() -> float:
	if time < _wind_up or held_back:
		return smoothstep(0.0, maxf(_wind_up, 0.01), time)
	return 1.0 - smoothstep(-1.0, -0.4, swung())


## 0-1: how far the weight has gone into the blow; it stays there for a moment.
func into_it() -> float:
	if time < _wind_up or held_back:
		return 0.0
	var since: float = time - seconds_to_hit() - (ROUND_SECONDS if goes_round and met else 0.0)
	if since < 0.0 and not met:
		return smoothstep(-1.0, -0.05, swung())
	return 1.0 - 0.75 * smoothstep(0.14, maxf(_beat().z, 0.2) + 0.10, since)


## The blade falls and leaves its trail.
func is_falling() -> bool:
	return striking() and not held_back and time >= _wind_up and time < (seconds_to_hit() + ROUND_SECONDS * 0.9 if goes_round else _wind_up + _beat().y * 1.6)


## A cut as one large curve: round the body from the side, or over the head.
func _swing(delta: float) -> Transform3D:
	var pole: bool = weapon.is_pole()
	var u: float = swung(SWING_AHEAD)
	var back: float = smoothstep(_beat().y * 1.6, _beat().y + _beat().z, time - _wind_up)
	var hand: Vector3
	var blade: Vector3
	var twist: float
	if side == Cut.ABOVE:
		var turn: float = lerpf(2.55, 0.05, u + 1.0) if u < 0.0 else lerpf(0.05, -0.95, u)
		blade = Vector3(-0.12 * u, sin(turn), -cos(turn))
		hand = Vector3(0.10, 1.82, 0.02).lerp(Vector3(0.02, 1.34, -0.60), u + 1.0) if u < 0.0 else Vector3(0.02, 1.34, -0.60).lerp(Vector3(-0.08, 0.82, -0.40), u)
		if weapon.chops:
			# From behind the head in one long arc, until the iron meets the ground.
			# Early at the goal, because the hands follow a little late.
			if u < 0.0:
				u = -pow(-u, 2.4)
			turn = lerpf(2.95, 0.0, u + 1.0) if u < 0.0 else lerpf(0.0, -0.62, u)
			# Beside the head, not through it.
			blade = Vector3(-0.16 * minf(u, 0.0) - 0.08 * maxf(u, 0.0), sin(turn), -cos(turn))
			hand = Vector3(0.33, 1.74, 0.06).lerp(Vector3(0.12, 1.12, -0.36), u + 1.0) if u < 0.0 else Vector3(0.12, 1.12, -0.36).lerp(Vector3(0.10, 0.84, -0.26), u)
		elif pole:
			hand += Vector3(0.10, -0.34, 0.16)
		twist = 0.40 * u
	else:
		var other: float = 1.0 if side == Cut.RIGHT else -1.0
		var turn: float = -u * other * (1.35 if pole else 1.95)
		blade = Vector3(sin(turn), lerpf(0.55, -0.02, u + 1.0) if u < 0.0 else lerpf(-0.02, -0.42, u), -cos(turn))
		var arm: float = turn * 0.72
		var far: float = lerpf(0.36, 0.54, clampf(0.5 + sin(arm) * 0.7, 0.0, 1.0)) * (0.45 if pole else 0.72 if weapon.two_handed else 1.0)
		hand = Vector3(0.06 + sin(arm) * far, 1.24 - 0.24 * u * (0.5 if pole else 1.0), -0.08 - cos(arm) * far)
		twist = 0.95 * u * other
		if goes_round and u > 0.0:
			# The blade stays out ahead and hangs a little behind; the hips pull it round.
			var pull: float = sin(PI * gone_round())
			var hangs: float = HANGS_BEHIND * pull * other
			blade = Vector3(sin(hangs), -0.02 + 0.06 * pull, -cos(hangs))
			hand = Vector3(0.06 + sin(hangs * 0.6) * 0.33, 1.24, -0.08 - cos(hangs * 0.6) * 0.33)
			twist = -0.40 * pull * other
			back = smoothstep(ROUND_SECONDS, ROUND_SECONDS + 0.22, time - seconds_to_hit())
		elif time < _wind_up:
			var up: float = smoothstep(0.0, 1.0, time / maxf(_wind_up, 0.01))
			if _carries_on:
				# On the same way round: behind the back, the hands over the head.
				var round_it: float = lerpf(-1.95, 1.95 - TAU, up) * other
				var high: float = sin(PI * up)
				blade = Vector3(sin(round_it), lerpf(-0.42, 0.55, up) + 0.25 * high, -cos(round_it))
				hand = _from[0].lerp(hand, up) + Vector3(0.0, 0.52 * high, 0.10 * high)
				twist = lerpf(0.95, -0.95, up) * other
			else:
				hand = _from[0].lerp(hand, up)
				blade = _from[1].slerp(blade.normalized(), up)
				twist *= up
	if back > 0.0:
		hand = hand.lerp(_ways()[side][0][0], back)
		blade = blade.normalized().slerp((_ways()[side][0][1] as Vector3).normalized(), back)
		twist *= 1.0 - back
	# Heavy iron on a long way: it must be there when the blow counts.
	var sure: float = 2.2 if weapon.chops and side == Cut.ABOVE and time >= _wind_up else 1.0
	_hand.rate = 11.0 * sure
	_blade.rate = 12.0 * sure
	# So quick a spring needs small steps.
	var steps: int = 4 if sure > 1.0 else 1
	for i: int in steps:
		_hand.follow(hand, delta / steps)
		_blade.follow(blade.normalized(), delta / steps)
	_twist = lerpf(_twist, twist, 1.0 - exp(-26.0 * delta))
	return _as_place(pole)


## A stab: drawn back, darts out, stays there for a blink and is gone again.
func _dart(delta: float) -> Transform3D:
	var from: Array = STABS[_stab][0]
	var to: Array = STABS[_stab][1]
	var u: float = swung()
	var out: float = clampf(u + 1.0, 0.0, 1.0)
	var back: float = smoothstep(_beat().y * 1.8, _beat().y + _beat().z, time - _wind_up)
	var hand: Vector3 = (from[0] as Vector3).lerp(to[0], out).lerp(_ways()[side][0][0], back)
	var blade: Vector3 = (from[1] as Vector3).lerp(to[1], out).lerp(_ways()[side][0][1], back)
	_hand.rate = 13.0
	_blade.rate = 13.0
	_hand.follow(hand, delta)
	_blade.follow(blade.normalized(), delta)
	_twist = lerpf(_twist, lerpf(-0.55, 0.75, out) * (1.0 - back), 1.0 - exp(-26.0 * delta))
	return _as_place(false)


## A long thrust: slowly back, out along one line with the whole body, slowly home.
func _thrust(delta: float) -> Transform3D:
	var from: Array = THRUSTS[_stab % THRUSTS.size()][0]
	var to: Array = THRUSTS[_stab % THRUSTS.size()][1]
	var home: Array = _ways()[side][0]
	var up: float = smoothstep(0.0, 1.0, time / maxf(_wind_up, 0.01))
	var gone: float = clampf(swung() + 1.0, 0.0, 1.0)
	var back: float = smoothstep(_beat().y * 1.4, _beat().y + _beat().z, time - _wind_up)
	var drawn: Vector3 = (from[0] as Vector3) + Vector3(0, 0, FURTHER_BACK * smoothstep(0.0, 0.3, held_for))
	var hand: Vector3 = _from[0].lerp(drawn, up).lerp(to[0], gone).lerp(home[0], back)
	var blade: Vector3 = _from[1].slerp((from[1] as Vector3).normalized(), up).lerp(to[1], gone).lerp(home[1], back)
	var falls: bool = gone > 0.0 and back <= 0.0
	_hand.rate = 14.0 if falls else 8.0
	_blade.rate = 12.0 if falls else 7.0
	for half: int in 2:
		_hand.follow(hand, delta * 0.5)
		_blade.follow(blade.normalized(), delta * 0.5)
	var slides: float = lerpf(lerpf(weapon.left_hand, from[2], up), to[2], gone)
	var follows: float = 1.0 - exp(-(30.0 if falls else 14.0) * delta)
	_slide = lerpf(_slide, lerpf(slides, weapon.left_hand, back), follows)
	_slip = lerpf(_slip, -SLIPS * gone * (1.0 - back), follows)
	var chest: float = lerpf(-0.6 * up, 0.8, minf(gone * CHEST_LEADS, 1.0)) * (1.0 - back)
	_twist = lerpf(_twist, chest, 1.0 - exp(-(26.0 if falls else 12.0) * delta))
	return _as_place(true)


## Short and hard, out of shoulder and wrist: slowly up behind the shoulder, down, and back
## from whatever it met.
func _bash(delta: float) -> Transform3D:
	var from: Array = BASHES[side][0]
	var to: Array = BASHES[side][1]
	var past: Array = BASHES[side][2]
	var home: Array = _ways()[side][0]
	var up: float = smoothstep(0.0, 1.0, time / maxf(_wind_up, 0.01))
	var u: float = swung(AHEAD)
	var gone: float = clampf(u + 1.0, 0.0, 1.0)
	var after: float = maxf(time - seconds_to_hit(), 0.0)
	var back: float = smoothstep(_beat().y * 1.6, _beat().y + _beat().z, time - _wind_up)
	var hand: Vector3 = _from[0].lerp((from[0] as Vector3) + Vector3(0.0, 0.03, 0.10) * smoothstep(0.0, 0.3, held_for), up).lerp(to[0], gone)
	var there: Vector3 = (to[1] as Vector3).normalized()
	var drawn: Vector3 = _from[1].slerp((from[1] as Vector3).normalized(), up)
	var blade: Vector3 = drawn.slerp(there, pow(gone, WRIST_LAGS))
	if rebounds and met:
		var springs: float = SPRINGS_BACK * sin(PI * minf(after / SPRINGS_FOR, 1.0))
		hand = hand.lerp(from[0], springs * 0.45)
		blade = there.slerp((from[1] as Vector3).normalized(), springs)
	elif u > 0.0:
		hand = hand.lerp(past[0], u)
		blade = there.slerp((past[1] as Vector3).normalized(), u)
	hand = hand.lerp(home[0], back)
	blade = blade.slerp((home[1] as Vector3).normalized(), back)
	var falls: bool = gone > 0.0 and back <= 0.0
	_hand.rate = 17.0 if falls else 8.0
	_blade.rate = 20.0 if falls else 7.0
	for part: int in 3:
		_hand.follow(hand, delta / 3.0)
		_blade.follow(blade.normalized(), delta / 3.0)
	var way: float = [0.35, 0.85, -0.85][side]
	var chest: float = lerpf(-way * up, way * (0.45 if rebounds and met else 0.8), minf(gone * CHEST_LEADS, 1.0)) * (1.0 - back)
	_twist = lerpf(_twist, chest, 1.0 - exp(-(26.0 if falls else 12.0) * delta))
	return _as_place(false)


## Place of the left hand along the shaft at this moment.
func left_now() -> float:
	return _slide


## The same for the right hand; 0 = where the weapon is usually held.
func right_now() -> float:
	return _slip


func _as_place(pole: bool) -> Transform3D:
	var blade: Vector3 = _blade.value.normalized()
	var edge: Vector3 = Vector3.DOWN if absf(blade.y) < 0.7 else Vector3.FORWARD
	if broad and striking() and side in [Cut.RIGHT, Cut.LEFT]:
		# The edge goes ahead, slanting, so that one sees the flat of it, too.
		edge = Vector3.UP.cross(blade) * (1.0 if side == Cut.RIGHT else -1.0) + Vector3.DOWN * 0.75
		return Skill.pointing(_hand.value, blade, edge)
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
