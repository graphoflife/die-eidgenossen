class_name Fencing
extends Skill
## A weapon in the hands. The mouse chooses the side: up, right or left, down
## makes a thrust. Left button: a cut; hold it for a heavy one. Right button:
## guard on that side, best at the last moment. Space steps aside, Q rolls,
## E looks at the next opponent.

signal finished(won: bool)

@export var hits_to_lose: int = 4
## Mouse pixels that change the side.
@export var side_pixels: float = 26.0
## Held for so long, a cut becomes a heavy one; longer than the last number it falls by itself.
@export var heavy_after: float = 0.20
@export var held_most: float = 1.1
@export_group("Step and roll")
@export var step_speed: float = 6.4
@export var step_effort: float = 0.05
@export var step_pause: float = 0.42
## Seconds after its start in which a step cannot be hit.
@export var step_safe := Vector2(0.02, 0.22)
## Share of the roll in which nothing meets the body.
@export var roll_safe := Vector2(0.08, 0.60)
@export_group("Legs")
@export var pace_ahead: float = 2.3
@export var pace_aside: float = 2.0
@export var pace_back: float = 1.65
@export var pace_run: float = 3.9
@export var seconds_on_the_ground: float = 3.0
@export_group("Rows and help")
## Pause after which a new row of cuts begins, seconds.
@export var row_ends: float = 0.45
@export var last_of_row_force: float = 1.5
## An answer so soon after a parry or a step past the blow hits harder.
@export var answer_seconds: float = 0.95
## Greatest speed of the small step into a cut, and the distance it looks for, share of the reach.
@export var lunge_speed: float = 5.2
@export var lunge_to: float = 0.74
## A cut that came a moment too short still meets whoever the step reaches, seconds.
@export var blade_passes: float = 0.15
## Whom the step was meant for, the blade reaches so many metres further.
@export var stretch: float = 0.45

var kind: FightWeapon.Kind = FightWeapon.Kind.LONG_SWORD
var play: SwordPlay
var me: Combatant
## Whom to fight, set before take_up(); empty = only straw men.
var opponents: Array[Opponent] = []
## Middle of the ring.
var ring := Vector3.ZERO
var bout: Bout
var target: Opponent
## Straw men and posts: hit(side) is called on them.
var targets: Array[Node3D] = []
var landed_hits: int = 0
var speaker: FightVoice = FightVoice.new()

var _weapon: Node3D
var _shield: Node3D
var _feel: FightFeel
var _camera: FightCamera
var _pushed := Vector2.ZERO
## Side chosen while the cut before still swings, -1 = none.
var _side_next: int = -1
var _survival: Survival
var _since_step: float = 10.0
var _wants_next: bool = false
var _down_for: float = -1.0
var _over_for: float = -1.0
var _has_won: bool = false
var _style: FightStyle
var _asked_for: float = -1.0
var _row: int = 0
var _since_cut: float = 10.0
var _since_opening: float = 10.0
var _lunge := Vector3.ZERO
var _lunge_for: float = 0.0
var _passes_for: float = 0.0


func hints() -> Array:
	var all: Array = [[&"use", "cut, hold for a heavy one"], [&"mouse_move", "choose the side"], [&"aim", "guard"]]
	return all if opponents.is_empty() else all + [[&"jump", "step"], [&"roll", "roll"]] + ([[&"interact", "next opponent"]] if opponents.size() > 1 else [])


func sounds() -> Array[StringName]:
	return [&"arms/swish", &"arms/swish_strong", &"arms/swish_light", &"arms/swish_broad", &"arms/gathers", &"arms/blunt", &"arms/clack", &"arms/clash", &"arms/shield", &"breath_out", &"run_dirt"]


func _begin() -> void:
	me = Combatant.new(FightWeapon.make(kind), player, hits_to_lose)
	play = me.play
	_style = FightStyle.now
	play.style = _style
	_weapon = play.weapon.draw()
	close_around(_weapon, play.weapon.left_hand, 0.0)
	_weapon.top_level = true
	add_child(_weapon)
	if play.weapon.covers_all:
		_shield = FightTools.buckler()
		_shield.top_level = true
		add_child(_shield)
	_survival = player.get_node("Survival")
	_camera = FightCamera.new(rig)
	hud.hearts_most = Vector2i(hits_to_lose, 3)
	if opponents.is_empty():
		_feel = FightFeel.new()
		add_child(_feel)
	else:
		bout = Bout.new()
		add_child(bout)
		bout.global_position = ring
		_feel = bout.feel
		target = opponents[0]
		for one: Opponent in opponents:
			rig.call("ignore", one)
		bout.struck.connect(_on_struck)
		bout.ended.connect(_on_ended)
		bout.begin(me, figure, opponents)
		speaker.greet(opponents)
	_feel.hear(me)
	_feel.style = _style
	_feel.camera = rig.get_node("Arm/Camera")


## A halberd wants both hands. With everything else the left one may be full,
## but then it cannot guard.
func hands_needed() -> int:
	return 2 if kind == FightWeapon.Kind.HALBERD else 1


func _may_guard() -> bool:
	return player.hands.is_free(0)


func holds_body() -> bool:
	return bout != null


func stays_in_hand() -> bool:
	return player.moves.kind == Moves.Kind.ROLL


func _end() -> void:
	if bout != null and not bout.over:
		bout.finish()
	_camera.let_go()
	motion.act_side = -1
	if _down_for >= 0.0:
		figure.stand()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_pushed += (event as InputEventMouseMotion).screen_relative


func _work(delta: float) -> void:
	_since_step += delta
	_since_cut += delta
	_since_opening += delta
	_asked_for -= delta
	if _style != FightStyle.now:
		_style = FightStyle.now
		play.style = _style
		_feel.style = _style
	_look_after_target(delta)
	if _down_for >= 0.0:
		_sit(delta)
		return
	_borrow_strength()
	me.safe = _since_step > step_safe.x and _since_step < step_safe.y
	_choose_side(delta)
	_use_weapon()
	_step()
	_set_pace()
	_go_into_it(delta)
	_passes_for -= delta
	if play.advance(delta):
		_passes_for = blade_passes if bout != null and _style.help > 0.0 else 0.0
		_meet()
	elif _passes_for > 0.0 and play.striking() and play.frozen <= 0.0:
		_meet()
	_return_strength()
	_show(delta)
	if _over_for >= 0.0:
		_over_for -= delta
		if _over_for < 0.0:
			player.put_away.call_deferred()
	elif bout != null and bout.hero_has_left():
		speaker.left()
		finished.emit(false)
		player.put_away.call_deferred()


## Rolling: the body is on its own way, the weapon stays in the fist.
func _wait(delta: float) -> void:
	_since_step += delta
	_look_after_target(delta)
	var moves: Moves = player.moves
	me.safe = moves.kind == Moves.Kind.ROLL and moves.time > roll_safe.x and moves.time < roll_safe.y
	if play.striking() or play.parrying:
		play.break_off(0.0)
	play.advance(delta)
	motion.twist = 0.0
	hud.threat = _threat()
	_weapon.global_transform = out(motion.hand_place(1))
	if _shield != null:
		_shield.global_transform = out(motion.hand_place(0))


# --- Strength is the player's stamina ---------------------------------------------

func _borrow_strength() -> void:
	me.strength = _survival.stamina


func _return_strength() -> void:
	if not _survival.endless_stamina:
		_survival.stamina = minf(me.strength, _survival.stamina)


# --- Hands ------------------------------------------------------------------------

func _choose_side(delta: float) -> void:
	var stick: Vector2 = Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
	if stick.length() > 0.5:
		_pushed = stick * side_pixels * 1.5
	_pushed = _pushed.lerp(Vector2.ZERO, 1.0 - exp(-7.0 * delta))
	if play.striking() and not play.may_chain() or _pushed.length() < side_pixels:
		return
	var wanted: SwordPlay.Cut
	if absf(_pushed.x) > absf(_pushed.y):
		wanted = SwordPlay.Cut.RIGHT if _pushed.x > 0.0 else SwordPlay.Cut.LEFT
	else:
		wanted = SwordPlay.Cut.ABOVE if _pushed.y < 0.0 else SwordPlay.Cut.THRUST
	if play.striking():
		_side_next = wanted
	else:
		play.side = wanted


func _use_weapon() -> void:
	# A button pressed a little early counts.
	if pressed():
		_asked_for = _style.remembers
	if not play.can_act() or _over_for >= 0.0:
		_wants_next = false
		play.parrying = false
		return
	# A cut that has not fallen yet can still become a guard: that is a feint, too.
	if Input.is_action_pressed(&"aim") and _may_guard() and play.may_break_off():
		play.time = -1.0
		play.held_back = false
		play.guard(play.side)
		_wants_next = false
		return
	play.parrying = false
	if pressed() or _asked_for > 0.0:
		_wants_next = true
	if _wants_next and play.may_chain() and me.strength > 0.03:
		_wants_next = false
		_asked_for = -1.0
		_choose_target()
		var side: SwordPlay.Cut = play.side
		if play.striking():
			# Without a word the next cut comes from the other side.
			side = (_side_next if _side_next >= 0 else _next_side()) as SwordPlay.Cut
		_side_next = -1
		play.strike(side, me.pace() * (1.0 - 0.25 * influence.unsteady()))
		play.held_back = held()
		_count_row()
		_begin_lunge()
		me.tire(play.weapon.effort * _style.effort)
	if play.held_back:
		var ripe: bool = play.held_for > heavy_after
		if not held() or play.held_for > held_most:
			play.let_fall(ripe)
			_begin_lunge()
			if ripe:
				me.tire(play.weapon.heavy_effort - play.weapon.effort)


## Right, left, and the last one of a row from above, if nobody chooses.
func _next_side() -> SwordPlay.Cut:
	if not _style.rows:
		return [SwordPlay.Cut.THRUST, SwordPlay.Cut.LEFT, SwordPlay.Cut.RIGHT, SwordPlay.Cut.ABOVE][play.side]
	if _row % 3 == 1 and play.side != SwordPlay.Cut.ABOVE:
		return SwordPlay.Cut.ABOVE
	return [SwordPlay.Cut.RIGHT, SwordPlay.Cut.LEFT, SwordPlay.Cut.RIGHT, SwordPlay.Cut.ABOVE][play.side]


## Every third cut of a row has more behind it, and so has the answer to a parry.
func _count_row() -> void:
	if not _style.rows:
		return
	_row = _row + 1 if _since_cut < row_ends else 0
	_since_cut = 0.0
	if _since_opening < answer_seconds:
		_since_opening = 10.0
		play.force = last_of_row_force
		play.damage = 2
	elif _row % 3 == 2:
		play.force = last_of_row_force


## With the stick towards another one, the next cut goes to him.
func _choose_target() -> void:
	if bout == null or _style.help <= 0.0:
		return
	var stick: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	if stick.length() < 0.5:
		return
	var way: Vector3 = (Basis(Vector3.UP, rig.rotation.y) * Vector3(stick.x, 0, stick.y)).normalized()
	var best: float = 0.75
	for one: Opponent in bout.standing():
		var to: Vector3 = (one.global_position - player.global_position) * Vector3(1, 0, 1)
		if to.length() < play.weapon.reach + 1.4 and way.dot(to.normalized()) > best:
			best = way.dot(to.normalized())
			target = one


## A small step towards the one who is meant, so that a cut that looks right does hit.
func _begin_lunge() -> void:
	_lunge_for = 0.0
	if bout == null or _style.help <= 0.0 or target == null or not target.stands():
		return
	var to: Vector3 = (target.global_position - player.global_position) * Vector3(1, 0, 1)
	var missing: float = to.length() - play.weapon.reach * lunge_to
	if missing <= 0.0 or missing > 1.4 * _style.help:
		return
	_lunge_for = maxf(play.seconds_to_hit() - play.time, 0.05)
	var takes: float = _lunge_for
	_lunge_for += blade_passes
	_lunge = to.normalized() * minf(missing / takes, lunge_speed * _style.help)


func _go_into_it(delta: float) -> void:
	if play.frozen > 0.0 and _style.rows:
		# The blade is held by what it met, and the legs with it.
		player.velocity *= Vector3(0, 1, 0)
	if _lunge_for <= 0.0 or play.frozen > 0.0:
		return
	_lunge_for -= delta
	if play.held_back or not play.striking() or play.met and _passes_for <= 0.0:
		return
	var way: Vector3 = _lunge.normalized()
	player.velocity += way * maxf(_lunge.length() - player.velocity.dot(way), 0.0)


## The own blade arrives.
func _meet() -> void:
	var front: Vector3 = -figure.global_basis.z
	if bout != null:
		me.stretches = stretch if _lunge_for > 0.0 else 0.0
		var outcome: Combatant.Outcome = bout.hero_strikes(front, target)
		if outcome != Combatant.Outcome.SHORT:
			_passes_for = 0.0
		if outcome == Combatant.Outcome.HIT:
			landed_hits += 1
		return
	for goal: Node3D in targets:
		var to: Vector3 = (goal.global_position - player.global_position) * Vector3(1, 0, 1)
		if to.length() < play.weapon.reach and front.dot(to.normalized()) > 0.6:
			landed_hits += 1
			goal.call("hit", play.side)
			_feel.blow(Combatant.Outcome.HIT, play.is_heavy, play.side, player.global_position + Vector3.UP * 1.2 + front * 1.4, [me], [figure])
			return


# --- Legs -------------------------------------------------------------------------

func _step() -> void:
	if bout == null or not Input.is_action_just_pressed(&"jump") or _since_step < step_pause or not player.is_on_floor() or me.strength < 0.04:
		return
	if play.shock > 0.6:
		return
	var stick: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	var way: Vector3 = Basis(Vector3.UP, rig.rotation.y) * Vector3(stick.x, 0, stick.y)
	if way.length() < 0.2:
		way = figure.global_basis.z
	_since_step = 0.0
	if play.striking() and not play.met:
		play.break_off(0.0)
	me.tire(step_effort)
	player.velocity = way.normalized() * step_speed
	_feel.puff(player.global_position + Vector3.UP * 0.08, Color(0.55, 0.47, 0.35, 0.35), 7, 0.2)
	sound(&"run_dirt", player.global_position, 0.0, 0.9)


func _set_pace() -> void:
	player.sneaking = false
	if bout == null:
		player.speed_limit = 0.9 if play.striking() else 1.9
		return
	var way: Vector3 = Vector3(player.velocity.x, 0, player.velocity.z)
	var ahead: float = way.normalized().dot(-figure.global_basis.z) if way.length() > 0.2 else 0.0
	var pace: float = lerpf(pace_aside, pace_ahead, ahead) if ahead > 0.0 else lerpf(pace_aside, pace_back, -ahead)
	if Input.is_action_pressed(&"run") and not play.striking() and not play.parrying:
		pace = pace_run
	if play.striking():
		pace = 1.9 if _style.rows else (1.5 if not play.met else 0.8)
	elif play.parrying:
		pace *= 0.6
	player.speed_limit = pace * (1.0 if play.can_act() else 0.5)


func _look_after_target(delta: float) -> void:
	if bout == null:
		face_camera()
		return
	var left: Array[Opponent] = bout.standing()
	if Input.is_action_just_pressed(&"interact") and left.size() > 1:
		target = left[(left.find(target) + 1) % left.size()]
	elif not left.is_empty() and target not in left:
		target = left[0]
	var spots: Array[Vector3] = []
	for one: Opponent in left:
		spots.append(one.global_position)
	if _camera.follow(player, target.global_position, spots, delta):
		var to: Vector3 = target.global_position - player.global_position
		player.facing = atan2(-to.x, -to.z)
	else:
		player.facing = NAN


# --- What one sees ------------------------------------------------------------------

## The side from which the target's blow will arrive, as the player sees it.
func _threat() -> int:
	var one: Opponent = target
	if bout == null or one == null or not one.stands():
		return -1
	# Another one strikes: that matters more.
	for other: Opponent in bout.standing():
		if other.mind.threat >= 0:
			one = other
	if one.mind.threat < 0:
		return -1
	hud.threat_near = one.me.play.threat_share if one.me.play.threat >= 0 else 1.0
	return SwordPlay.against(one.mind.threat as SwordPlay.Cut)


func _show(delta: float) -> void:
	motion.twist = play.twist_now()
	motion.crouch = maxf(motion.crouch, 0.20 if bout != null else 0.12)
	var place: Transform3D = play.place(delta)
	var shake: Vector2 = influence.tremble()
	place.origin += Vector3(shake.x, shake.y, 0.0)
	if play.weapon.covers_all:
		var shield: Transform3D = play.shield_place(delta)
		motion.grips = [shield, place]
		motion.grip_weight = Vector2.ONE
		_shield.global_transform = out(shield)
		_shield.visible = _may_guard()
	else:
		hold(place, play.weapon.left_hand, 0.0)
		if not play.weapon.two_handed:
			motion.grip_weight = Vector2(0.0, 1.0)
	_weapon.global_transform = out(place)
	hud.side = play.side if _over_for < 0.0 else -1
	hud.threat = _threat()
	if bout != null and target != null:
		hud.centre = target.global_position + Vector3.UP * 1.25
		hud.hearts = Vector2i(me.hits_left, target.me.hits_left)
		hud.hearts_most.y = target.me.hits_most


## Lost: on the seat, the weapon beside him, a moment to think about it.
func _sit(delta: float) -> void:
	_down_for += delta
	motion.sitting = true
	motion.seat_height = lerpf(0.72, 0.13, smoothstep(0.0, 0.42, _down_for))
	motion.seat_floor = 0.0
	motion.twist = 0.0
	motion.grip_weight = Vector2.ZERO
	hud.side = -1
	hud.threat = -1
	player.rooted = true
	_weapon.global_transform = out(Skill.pointing(Vector3(0.62, 0.04, -0.1), Vector3(0.35, 0.0, -0.94), Vector3.RIGHT))
	if _shield != null:
		_shield.global_transform = out(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-0.55, 0.06, -0.2)))
	if _down_for > seconds_on_the_ground:
		_down_for = -1.0
		figure.stand()
		player.put_away.call_deferred()


# --- What happens -------------------------------------------------------------------

func _on_struck(outcome: Combatant.Outcome, by_hero: bool) -> void:
	if by_hero:
		if outcome == Combatant.Outcome.HIT:
			speaker.hit(target)
		return
	var from: Vector3 = Vector3.ZERO
	for one: Opponent in bout.opponents:
		if one.me.play.met and one.stands():
			from = ((player.global_position - one.global_position) * Vector3(1, 0, 1)).normalized()
			if _style.rows:
				motion.act_side = one.me.play.side
				motion.act_force = 1.5 if one.me.play.is_heavy else 1.0
	match outcome:
		Combatant.Outcome.PARRIED, Combatant.Outcome.DODGED:
			_since_opening = 0.0
		Combatant.Outcome.HIT:
			player.stagger(0.42, from * 2.2)
			player.hands.jolt()
			speaker.struck(me, target)
		Combatant.Outcome.BROKEN:
			player.stagger(0.35, from * 3.0)
			player.hands.jolt()
			speaker.broken(target)
		Combatant.Outcome.GUARDED:
			player.velocity += from * 1.2
	# The blow has cost strength outside of _work().
	_return_strength()


func _on_ended(won: bool) -> void:
	_has_won = won
	speaker.over(won, bout.opponents)
	finished.emit(won)
	if won:
		_over_for = 2.6
	else:
		_down_for = 0.0
