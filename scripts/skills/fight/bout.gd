class_name Bout
extends Node3D
## The rules of one fight: who has the turn, where the ring ends, what happens
## when a blade arrives, and when it is over. Two against one stays fair,
## because only one of them strikes at a time.

signal ended(won: bool)
## For sounds, lines and the camera.
signal struck(outcome: Combatant.Outcome, by_hero: bool)

@export var radius: float = 8.0
@export var follows: float = 2.0
## Whoever goes this far beyond the ring has left the fight, metres.
@export var leaves_after: float = 5.0
## Between the blows of two different opponents at least so many seconds.
@export var gap: float = 0.75
## Someone who has the turn and does nothing gives it away.
@export var longest_turn: float = 5.0
## Two keep so far apart, radians seen from the player, both in the picture.
@export var apart: float = 0.95

var hero: Combatant
var hero_figure: Figure
var opponents: Array[Opponent] = []
var feel := FightFeel.new()
var over: bool = false

var _turn: Opponent
var _quiet: float = 10.0
var _turn_for: float = 0.0
var _busy: bool = false


func begin(player: Combatant, figure: Figure, against: Array[Opponent]) -> void:
	hero = player
	hero_figure = figure
	opponents = against
	add_child(feel)
	_turn = opponents[0]
	feel.style = FightStyle.now
	for one: Opponent in opponents:
		one.blade_arrives.connect(_on_blade)
		one.gave_up.connect(_on_gave_up)
		one.challenge(hero, self)


func finish() -> void:
	over = true
	for one: Opponent in opponents:
		one.blade_arrives.disconnect(_on_blade)
		one.gave_up.disconnect(_on_gave_up)
		one.rest()


func standing() -> Array[Opponent]:
	return opponents.filter(func(one: Opponent) -> bool: return one.stands())


func _physics_process(delta: float) -> void:
	if over or hero == null:
		return
	if not _busy:
		_quiet += delta
	_turn_for += delta
	if _turn_for > longest_turn and not _busy or not _turn.stands():
		_pass_on()


# --- Turns -----------------------------------------------------------------------

func has_turn(who: Combatant) -> bool:
	return _turn.me == who


func may_begin(who: Combatant) -> bool:
	return has_turn(who) and _quiet > (gap if standing().size() > 1 else 0.0)


func began(_who: Combatant) -> void:
	_busy = true
	_quiet = 0.0


func done(who: Combatant) -> void:
	if has_turn(who):
		_busy = false
		_quiet = 0.0
		_pass_on()


func _pass_on() -> void:
	_turn_for = 0.0
	_busy = false
	var left: Array[Opponent] = standing()
	if not left.is_empty():
		_turn = left[(left.find(_turn) + 1) % left.size()]


## Which way round the waiting one walks, -1 to 1, so that both stay in sight
## and neither gets behind the player.
func side_for(who: Combatant, usual: float) -> float:
	for other: Opponent in standing():
		if other.me == who:
			continue
		var to_other: Vector3 = other.global_position - hero.at()
		var to_me: Vector3 = who.at() - hero.at()
		var angle: float = angle_difference(atan2(to_other.x, to_other.z), atan2(to_me.x, to_me.z))
		var side: float = signf(angle) if absf(angle) > 0.05 else usual
		# ahead x up points clockwise when seen from the player's side.
		return clampf((apart - absf(angle)) * 2.0, -1.0, 1.0) * side
	return usual * 0.4


func keep_inside(at: Vector3, way: Vector3) -> Vector3:
	var out: Vector3 = (at - global_position) * Vector3(1, 0, 1)
	# A player at the edge is followed a little further.
	var hero_out: float = ((hero.at() - global_position) * Vector3(1, 0, 1)).length()
	var over_edge: float = out.length() - clampf(hero_out, radius, radius + follows)
	if over_edge < 0.0:
		return way
	var n: Vector3 = out.normalized()
	way -= n * maxf(way.dot(n), 0.0)
	return way - n * minf(over_edge, 1.0)


func hero_has_left() -> bool:
	return ((hero.at() - global_position) * Vector3(1, 0, 1)).length() > radius + leaves_after


# --- Blows -----------------------------------------------------------------------

func swung(who: Combatant) -> void:
	feel.swing(who.at() + Vector3.UP * 1.3, who.play.is_heavy, who.weapon())


func _on_blade(who: Opponent) -> void:
	if over:
		return
	var front: Vector3 = -who.global_basis.z
	var outcome: Combatant.Outcome = who.me.blow_against(hero, front, -hero_figure.global_basis.z)
	_show(outcome, who.me, hero, who.figure, hero_figure)
	struck.emit(outcome, false)
	if hero.hits_left <= 0:
		_end(false)


## The player's blade arrives. The chosen one is meant if he stands within reach, else the nearest in front.
func hero_strikes(front: Vector3, chosen: Opponent = null) -> Combatant.Outcome:
	var goal: Opponent = null
	if feel.style.help > 0.0 and chosen != null and chosen.stands() and chosen.global_position.distance_to(hero.at()) < hero.weapon().reach + hero.stretches \
			and front.dot(hero.at().direction_to(chosen.global_position)) > Combatant.IN_FRONT:
		goal = chosen
	for one: Opponent in standing():
		if goal != null and goal == chosen:
			break
		var to: Vector3 = (one.global_position - hero.at()) * Vector3(1, 0, 1)
		if front.dot(to.normalized()) > Combatant.IN_FRONT and (goal == null or to.length() < goal.global_position.distance_to(hero.at())):
			goal = one
	if goal == null or over:
		return Combatant.Outcome.SHORT
	var heavy: bool = hero.play.is_heavy
	var side: SwordPlay.Cut = hero.play.side
	var force: float = maxf(hero.play.force, 1.7 if heavy else 1.0)
	var outcome: Combatant.Outcome = hero.blow_against(goal.me, front, -goal.global_basis.z)
	_show(outcome, hero, goal.me, hero_figure, goal.figure)
	if outcome == Combatant.Outcome.HIT:
		goal.feel_blow(side, heavy, force if feel.style.rows else 0.0)
		if standing().is_empty():
			feel.slow_end()
	struck.emit(outcome, true)
	return outcome


func _show(outcome: Combatant.Outcome, from: Combatant, to: Combatant, a: Figure, b: Figure) -> void:
	if outcome == Combatant.Outcome.SHORT or outcome == Combatant.Outcome.DODGED:
		return
	var point: Vector3 = from.at().lerp(to.at(), 0.60 if outcome != Combatant.Outcome.HIT else 0.91) + Vector3.UP * 1.28
	feel.blow(outcome, from.play.is_heavy, from.play.side, point, [from, to], [a, b])


func _on_gave_up(_who: Opponent) -> void:
	if standing().is_empty():
		_end(true)


func _end(won: bool) -> void:
	if over:
		return
	finish()
	ended.emit(won)
