class_name FightMind
extends RefCounted
## Thinks for one opponent: keeps the distance, circles, feints, strikes, stops
## what it sees in time, learns which side you like, and rests when tired.
## Returns where the legs want to go; the arms are moved through SwordPlay.

enum Act {MEASURE, SHOW, CUT, GUARD, BACK, OPEN}

## Seconds until a cut of the other is noticed.
const NOTICES: float = 0.10
## A guard waits no longer than this for a blow that is only held up.
const PATIENCE: float = 0.75
## Who does not have the turn keeps so far away, metres.
const WAITS_AT: float = 3.4
const STEP_SPEED: float = 5.6

var act: Act = Act.MEASURE
var temper: FightTemper
var me: Combatant
var foe: Combatant
var bout: Bout
## Side of the coming blow as the body shows it, -1 = none.
var threat: int = -1
var is_feint: bool = false
var circle: float = 1.0
## A push for the body, once: a quick step.
var leap := Vector3.ZERO
var tired: bool = false

var _time: float = 0.0
var _next: float = 1.2
var _side: SwordPlay.Cut = SwordPlay.Cut.ABOVE
var _real: SwordPlay.Cut = SwordPlay.Cut.ABOVE
var _heavy: bool = false
var _warn: float = 0.6
var _row: int = 0
## Which sides the other has used lately, each 0-1.
var _habits := PackedFloat32Array([0.25, 0.25, 0.25, 0.25])
var _seen_for: float = -1.0
var _answered: bool = false
var _guard_at: float = 0.0
var _rng := RandomNumberGenerator.new()


func _init(of: FightTemper, own: Combatant) -> void:
	temper = of
	me = own
	_rng.randomize()


func begin(against: Combatant, where: Bout) -> void:
	foe = against
	bout = where
	threat = -1
	tired = false
	_seen_for = -1.0
	_to(Act.MEASURE)
	_next = _rng.randf_range(1.2, 1.9)


func _to(next: Act) -> void:
	act = next
	_time = 0.0


func think(delta: float) -> Vector3:
	_time += delta
	leap = Vector3.ZERO
	var to: Vector3 = (foe.at() - me.at()) * Vector3(1, 0, 1)
	var far: float = to.length()
	var ahead: Vector3 = to / maxf(far, 0.01)
	_tire_or_rest(delta)
	if not me.play.can_act():
		if act != Act.OPEN:
			_give_up_turn()
			_to(Act.OPEN)
		return -ahead * 0.7
	if act == Act.OPEN:
		# Whoever has been hit gets out of reach first.
		_next = _rng.randf_range(0.35, 0.8)
		if far < foe.weapon().reach + 0.2 and me.strength > 0.08:
			_step_back(ahead)
			return Vector3.ZERO
		_to(Act.MEASURE)
	_watch(delta, far, ahead)
	match act:
		Act.MEASURE: return _measure(delta, far, ahead)
		Act.SHOW: return _show(far, ahead)
		Act.CUT: return _cut(far, ahead)
		Act.GUARD: return _guard(far, ahead)
		Act.BACK:
			if _time > 0.45:
				_to(Act.MEASURE)
			return -ahead * temper.walk
	return Vector3.ZERO


func _tire_or_rest(delta: float) -> void:
	if act == Act.MEASURE or act == Act.BACK:
		me.strength = minf(me.strength + temper.breath * delta, 1.0)
	if me.strength < temper.tired_below:
		tired = true
	elif me.strength > temper.tired_below + 0.32:
		tired = false


# --- What the other does --------------------------------------------------------

func _watch(delta: float, far: float, ahead: Vector3) -> void:
	if not foe.play.striking() or foe.play.met:
		_seen_for = -1.0
		_answered = false
		return
	if _seen_for < 0.0:
		_seen_for = 0.0
		for k: int in 4:
			_habits[k] = lerpf(_habits[k], 1.0 if k == foe.play.side else 0.0, 0.30)
	_seen_for += delta
	var notices: float = NOTICES
	if foe.play.style != null:
		notices *= 1.0 - 0.45 * minf(foe.play.style.quickness, 1.0)
	if _answered or _seen_for < notices or act == Act.CUT or act == Act.SHOW and _time > 0.12:
		return
	_answered = true
	if far > foe.weapon().reach + 0.35:
		return
	if foe.play.held_back and _rng.randf() < temper.steps_back:
		_step_back(ahead)
		return
	var knows: float = temper.guards + temper.learns * (_habits[foe.play.side] - 0.35) * 0.9
	knows *= 0.45 if tired else 1.0
	_side = SwordPlay.against(foe.play.side)
	if _rng.randf() > knows:
		if _rng.randf() < 0.55:
			return
		_side = ((_side + _rng.randi_range(1, 3)) % 4) as SwordPlay.Cut
	threat = -1
	# Late is good: only a fresh guard throws the blade back.
	_guard_at = 0.10 if _rng.randf() < temper.parries else 0.0
	if act == Act.SHOW:
		# Its own blow is off: without this the turn would never end and all would wait.
		me.play.threat = -1
		_give_up_turn()
	_to(Act.GUARD)


func _step_back(ahead: Vector3) -> void:
	threat = -1
	me.tire(0.05)
	leap = (-ahead + ahead.cross(Vector3.UP) * circle * 0.5).normalized() * STEP_SPEED
	_give_up_turn()
	_to(Act.BACK)


# --- What it does itself ---------------------------------------------------------

func _measure(delta: float, far: float, ahead: Vector3) -> Vector3:
	me.play.parrying = false
	var my_turn: bool = bout.has_turn(me)
	var keep: float = me.weapon().reach * temper.distance
	if tired:
		keep = maxf(keep + 0.9, foe.weapon().reach + 0.5)
	if not my_turn:
		keep = maxf(keep, WAITS_AT)
	var speed: float = clampf((far - keep) * 1.7, -1.0, 1.0) * temper.walk
	var around: float = circle * temper.walk * (0.30 if my_turn else 0.55) * smoothstep(keep + 1.5, keep + 0.4, far)
	if not my_turn:
		around = bout.side_for(me, circle) * temper.walk * 0.7
	_next -= delta
	if _rng.randf() < delta * 0.35:
		circle = -circle
	# Someone who stands open is not spared, but still warned.
	var opening: bool = foe.play.shock > 0.45 and _next > 0.15
	if opening and my_turn:
		_next = 0.12
	if my_turn and not tired and _next < 0.0 and far < me.weapon().reach + 0.75 and bout.may_begin(me):
		_begin()
	return ahead * speed + ahead.cross(Vector3.UP) * around


func _begin() -> void:
	_row = 0
	_choose()
	bout.began(me)


func _choose() -> void:
	var before: SwordPlay.Cut = _real
	_real = SwordPlay.Cut.THRUST if _rng.randf() < temper.thrusts else _rng.randi_range(0, 2) as SwordPlay.Cut
	if _real == before and _rng.randf() < 0.6:
		_real = ((_real + _rng.randi_range(1, 2)) % 3) as SwordPlay.Cut
	is_feint = _rng.randf() < temper.feints
	_side = ((_real + _rng.randi_range(1, 2)) % 3) as SwordPlay.Cut if is_feint else _real
	_heavy = not is_feint and _row == 0 and _rng.randf() < temper.heavy
	_warn = maxf(temper.warning * (1.35 if _heavy else 1.0) * (0.78 if _row > 0 else 1.0) / me.pace(), temper.least_warning)
	threat = _side
	_to(Act.SHOW)


## Weapon up, shoulders turned, a step in: this is what one learns to read.
func _show(far: float, ahead: Vector3) -> Vector3:
	if is_feint and _time > _warn * 0.6:
		is_feint = false
		_side = _real
		threat = _side
		_warn = maxf(temper.least_warning, temper.warning * 0.72)
		_time = 0.0
	me.play.show_threat(_side, (1.0 if _heavy else 0.8) * smoothstep(0.0, _warn * 0.75, _time))
	var reach: float = me.weapon().reach
	if far > reach + 1.1 or _time > _warn + 0.7:
		# Out of reach again: no blow into the air.
		_stop_showing()
		return Vector3.ZERO
	if _time > _warn and far < reach * 0.98:
		me.play.strike(_real, me.pace(), _heavy, true)
		me.tire(me.weapon().heavy_effort if _heavy else me.weapon().effort)
		bout.swung(me)
		_to(Act.CUT)
	return ahead * clampf((far - reach * 0.84) * 3.0, -0.5, 1.0) * temper.walk * (1.35 if _time > _warn * 0.4 else 0.6)


func _stop_showing() -> void:
	me.play.threat = -1
	threat = -1
	_next = _rng.randf_range(0.3, 0.7)
	_give_up_turn()
	_to(Act.MEASURE)


func _cut(far: float, ahead: Vector3) -> Vector3:
	if me.play.met:
		threat = -1
	if not me.play.striking():
		threat = -1
		_row += 1
		if _row < temper.chain_most and not tired and _rng.randf() < temper.chain and foe.hits_left > 0:
			_choose()
			_heavy = false
			bout.began(me)
			return Vector3.ZERO
		_next = _rng.randf_range(temper.pause.x, temper.pause.y)
		_give_up_turn()
		_to(Act.MEASURE)
	return ahead * (temper.walk * 0.8 if far > me.weapon().reach * 0.72 and not me.play.met else 0.0)


func _guard(far: float, ahead: Vector3) -> Vector3:
	var falls: bool = foe.play.striking() and not foe.play.met
	var soon: bool = foe.play.time > foe.play.weapon.light.x * 0.8 or _time > 0.3
	if _guard_at == 0.0 or soon:
		me.play.guard(_side)
		if _guard_at == 0.0 and foe.play.style != null and foe.play.style.quickness > 0.0:
			# Against quick cuts every guard would be a fresh one: only the wanted ones throw back.
			me.play.parried_for = maxf(me.play.parried_for, me.weapon().parry_seconds + 0.01)
	if not falls or _time > PATIENCE:
		if _time > 0.22:
			me.play.parrying = false
			_next = minf(_next, _rng.randf_range(0.15, 0.6))
			_to(Act.MEASURE)
	return -ahead * (0.5 if far < 1.5 else 0.15)


func _give_up_turn() -> void:
	threat = -1
	bout.done(me)
