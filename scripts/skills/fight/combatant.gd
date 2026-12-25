class_name Combatant
extends RefCounted
## One side of a fight: weapon, strength and the hits it can still bear. The
## rules of what a blow does stand only here, the same for player and opponents.

enum Outcome {SHORT, DODGED, HIT, GUARDED, PARRIED, BROKEN}

## A stopped heavy blow costs so many times more; so does the wrong side.
const HEAVY_GUARD: float = 2.2
const WRONG_SIDE: float = 2.0
## How long someone stands open, as `shock` and its speed per second.
const OPENED := Vector2(1.0, 0.78)
const HURT := Vector2(0.85, 2.3)
const BROKEN_GUARD := Vector2(1.0, 1.0)
const STOPPED := Vector2(0.55, 2.4)
const DODGED_BY := Vector2(0.85, 1.05)
## Blows meet only what stands in front: cosine of the angle.
const IN_FRONT: float = 0.55
const GUARD_WIDTH: float = 0.30

var play: SwordPlay
var body: Node3D
var hits_most: int = 3
var hits_left: int = 3
## 0-1. The player's lives in Survival, see fencing.gd.
var strength: float = 1.0
## Set while a step or a roll carries the body out of the way.
var safe: bool = false
var out_of_fight: bool = false


func _init(with: FightWeapon, of: Node3D, hits: int) -> void:
	play = SwordPlay.new(with)
	body = of
	hits_most = hits
	hits_left = hits


func weapon() -> FightWeapon:
	return play.weapon


func at() -> Vector3:
	return body.global_position


func tire(amount: float) -> void:
	strength = maxf(strength - amount, 0.0)


## Tired arms are slow.
func pace() -> float:
	return lerpf(0.72, 1.0, smoothstep(0.0, 0.35, strength))


## The own blade has reached its goal: does it meet this one? front: where the
## own body looks; their_front: where the other one looks.
## Metres more for a cut that a step carries on.
var stretches: float = 0.0


func blow_against(other: Combatant, front: Vector3, their_front: Vector3) -> Outcome:
	var to: Vector3 = (other.at() - at()) * Vector3(1, 0, 1)
	var far: float = to.length()
	if far > weapon().reach + stretches or far < 0.01 or front.dot(to / far) < IN_FRONT or other.out_of_fight:
		return Outcome.SHORT
	if other.safe:
		if other.play.style != null and other.play.style.rows:
			# Struck into the air with full weight: open for a moment.
			play.break_off(DODGED_BY.x, DODGED_BY.y)
		return Outcome.DODGED
	var outcome: Outcome = other._take(play, far < weapon().nearest, their_front.dot(-to / far) > GUARD_WIDTH)
	match outcome:
		Outcome.PARRIED:
			play.break_off(OPENED.x, OPENED.y)
			tire(0.06)
		Outcome.GUARDED:
			play.break_off(STOPPED.x, STOPPED.y)
	return outcome


func _take(blow: SwordPlay, only_shaft: bool, faces: bool) -> Outcome:
	if play.parrying and faces:
		var right_side: bool = weapon().covers_all or SwordPlay.covers(play.side, blow.side)
		if right_side and play.parried_for < weapon().parry_seconds:
			tire(weapon().guard_effort * 0.3)
			play.shock = 0.0
			return Outcome.PARRIED
		if right_side or blow.side != SwordPlay.Cut.THRUST:
			var cost: float = weapon().guard_effort * (HEAVY_GUARD if blow.is_heavy and not only_shaft else 1.0) * (1.0 if right_side else WRONG_SIDE)
			var holds: bool = strength > cost
			tire(cost)
			if holds:
				return Outcome.GUARDED
			play.break_off(BROKEN_GUARD.x, BROKEN_GUARD.y)
			return Outcome.BROKEN
	hits_left = maxi(hits_left - (1 if only_shaft else blow.damage), 0)
	play.break_off(HURT.x, HURT.y)
	return Outcome.HIT
