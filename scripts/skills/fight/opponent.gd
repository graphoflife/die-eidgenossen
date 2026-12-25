class_name Opponent
extends CharacterBody3D
## A person one can fence with: figure, weapon and legs. fight_mind.gd thinks,
## fight_temper.gd says what kind of person it is, bout.gd keeps the rules.

## The own blade reaches its goal now.
signal blade_arrives(who: Opponent)
signal gave_up(who: Opponent)

enum State {REST, FIGHT, DOWN, YIELD, FLEE, RETURN}

## So far ahead the legs feel for walls, metres; the turns they try, radians.
const PROBE: float = 0.55
const TURNS: Array[float] = [0.35, 0.7, 1.05, 1.35, 1.65, 2.0, 2.5]
const DETOUR_SECONDS: float = 5.0

@export var sit_seconds: float = 3.4
@export var flee_metres: float = 15.0
@export var flee_speed: float = 4.6

var temper: FightTemper
var state: State = State.REST
var me: Combatant
var mind: FightMind
var figure := Figure.new()

var _weapon: Node3D
var _shield: Node3D
var _opponent: Node3D
var _time: float = 0.0
var _home := Transform3D.IDENTITY
## The side on which he goes around something, 0 = nothing in the way.
var _detour_side: float = 0.0
var _detour_for: float = 0.0
var _leap := Vector3.ZERO
var _hit: float = 1.0
## Seconds in which the blow moves the legs, not the will.
var _reels_for: float = 0.0
var _hit_seconds: float = 0.45
var _leap_waits: float = 0.0


func _init(who: FightTemper) -> void:
	temper = who
	me = Combatant.new(FightWeapon.make(who.weapon), self, who.hits)
	mind = FightMind.new(who, me)


func _ready() -> void:
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.78
	shape.shape = capsule
	shape.position.y = 0.89
	add_child(shape)
	figure.look = temper.look
	figure.motion_seed = hash(temper.id) % 1000
	add_child(figure)
	figure.motion.gestures = false
	_weapon = me.weapon().draw()
	_weapon.top_level = true
	add_child(_weapon)
	if me.weapon().covers_all:
		_shield = FightTools.buckler()
		_shield.top_level = true
		add_child(_shield)
	_home = global_transform


func challenge(who: Combatant, bout: Bout) -> void:
	figure.stand()
	_opponent = who.body
	me.hits_most = ceili(temper.hits * FightStyle.now.toughness)
	me.hits_left = me.hits_most
	me.strength = 1.0
	me.out_of_fight = false
	me.play.break_off(0.0)
	mind.begin(who, bout)
	_to(State.FIGHT)


## Ends the fight for this one.
func rest() -> void:
	mind.threat = -1
	me.play.break_off(0.0)
	me.out_of_fight = true
	if state == State.FIGHT or state == State.YIELD:
		_to(State.RETURN)


func stands() -> bool:
	return state == State.FIGHT


## A blow has landed on this body. force 1 = a light cut, 0 = without an answer from that side.
func feel_blow(side: SwordPlay.Cut, heavy: bool, force: float = 0.0) -> void:
	_hit = 0.0
	var away: Vector3 = ((global_position - _opponent.global_position) * Vector3(1, 0, 1)).normalized()
	var aside: Vector3 = away.cross(Vector3.UP) * [0.0, -0.6, 0.6, 0.0][side]
	_leap = (away + aside) * (3.4 if heavy else 2.0)
	_hit_seconds = 0.45
	figure.motion.act_side = -1
	if force > 0.0:
		var more: float = clampf((force - 1.0) / 0.7, 0.0, 1.0)
		_leap = (away + aside * 0.7).normalized() * lerpf(2.4, 6.0, more) * FightStyle.now.thrown * randf_range(0.88, 1.12)
		_reels_for = 0.20 + 0.20 * more
		# First the body answers and stands for a blink, then it is thrown.
		_leap_waits = mind.bout.feel.answers_first + 0.02
		_hit_seconds = randf_range(0.42, 0.50) * lerpf(1.0, 1.55, more)
		figure.motion.act_side = side
		figure.motion.act_force = force * randf_range(0.85, 1.15)
	if me.hits_left <= 0:
		_lose(State.DOWN)
	elif me.hits_left <= temper.flees_at:
		_lose(State.FLEE)
	elif me.hits_left <= temper.yields_at:
		_lose(State.YIELD)


func _lose(how: State) -> void:
	me.out_of_fight = true
	mind.threat = -1
	mind.bout.done(me)
	_to(how)
	gave_up.emit(self)


func _to(next: State) -> void:
	state = next
	_time = 0.0
	if next == State.REST:
		_opponent = null


func _physics_process(delta: float) -> void:
	_time += delta
	var way := Vector3.ZERO
	var look := Vector3.ZERO
	match state:
		State.FIGHT:
			if me.play.frozen <= 0.0:
				way = mind.think(delta)
				look = _opponent.global_position - global_position
				if mind.leap != Vector3.ZERO:
					_leap = mind.leap
			way = mind.bout.keep_inside(global_position, way)
		State.YIELD:
			look = _opponent.global_position - global_position if _opponent != null else Vector3.ZERO
		State.DOWN:
			if _time > sit_seconds:
				figure.stand()
				_to(State.RETURN)
		State.FLEE:
			var away: Vector3 = (global_position - _opponent.global_position) * Vector3(1, 0, 1)
			if away.length() > flee_metres or _time > 6.0:
				_to(State.RETURN)
			else:
				way = away.normalized() * flee_speed
				look = way
		State.RETURN:
			var back: Vector3 = (_home.origin - global_position) * Vector3(1, 0, 1)
			if back.length() < 0.35:
				look = -_home.basis.z
				if _time > 1.2 and absf(angle_difference(rotation.y, atan2(-look.x, -look.z))) < 0.1:
					_to(State.REST)
			else:
				# Out of breath and embarrassed: he takes his time.
				way = back.normalized() * (1.3 if _time > 2.0 else 0.0)
				look = way
	_walk(way, look, delta)


func _walk(way: Vector3, look: Vector3, delta: float) -> void:
	way = _around_things(way, delta)
	var goal := way
	var grips: float = 7.0
	if _reels_for > 0.0:
		_reels_for -= delta
		goal = Vector3.ZERO
		grips = 5.0
	velocity.x = lerpf(velocity.x, goal.x, 1.0 - exp(-grips * delta))
	velocity.z = lerpf(velocity.z, goal.z, 1.0 - exp(-grips * delta))
	velocity.y = velocity.y - 13.0 * delta if not is_on_floor() else 0.0
	_leap_waits -= delta
	if _reels_for > 0.0 and (_leap_waits > 0.0 or me.play.frozen > 0.0):
		velocity.x = 0.0
		velocity.z = 0.0
		_reels_for += delta
	elif _leap != Vector3.ZERO:
		if _reels_for > 0.0 and is_instance_valid(mind.bout):
			mind.bout.feel.puff(global_position + Vector3.UP * 0.06, Color(0.80, 0.72, 0.58, 0.8), 14, 0.25, mind.bout.feel.dust_size)
		velocity.x = _leap.x
		velocity.z = _leap.z
		_leap = Vector3.ZERO
	if look.length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(-look.x, -look.z), 1.0 - exp(-(3.5 if me.play.striking() else 8.0) * delta))
	move_and_slide()


## Whoever walks against something goes along it, for a while always on the
## same side, or two corners would hold him for ever.
func _around_things(way: Vector3, delta: float) -> Vector3:
	if way.length() < 0.2:
		return way
	if _detour_side != 0.0:
		_detour_for -= delta
		if state == State.FIGHT and _way_is_free():
			_detour_side = 0.0
		elif _detour_for <= 0.0:
			# No end on this side: try the other one, for longer.
			_detour_side = -_detour_side if state == State.FIGHT else 0.0
			_detour_for = DETOUR_SECONDS * 1.6
	var probe: Vector3 = way.normalized() * PROBE
	var from: Transform3D = global_transform.translated(Vector3.UP * 0.25)
	if not test_move(from, probe):
		return way
	if _opponent != null and _opponent.global_position.distance_to(global_position) < 1.1:
		return way
	for side: float in ([_detour_side] if _detour_side != 0.0 else [mind.circle, -mind.circle]):
		for turn: float in TURNS:
			if test_move(from, probe.rotated(Vector3.UP, turn * side)):
				continue
			if _detour_side == 0.0:
				_detour_side = side
				_detour_for = DETOUR_SECONDS
			if state == State.FIGHT:
				mind.circle = side
			return way.rotated(Vector3.UP, turn * side)
	_detour_side = 0.0
	return -way


## Is there room for the whole body on the straight way to the other one?
func _way_is_free() -> bool:
	if _opponent == null:
		return true
	var to: Vector3 = (_opponent.global_position - global_position) * Vector3(1, 0, 1)
	return not test_move(global_transform.translated(Vector3.UP * 0.25), to.limit_length(maxf(to.length() - 0.8, 0.1)))


func _process(delta: float) -> void:
	var play: SwordPlay = me.play
	if play.advance(delta) and state == State.FIGHT:
		blade_arrives.emit(self)
	if play.frozen <= 0.0:
		_hit = minf(_hit + delta / _hit_seconds, 1.0)
	var motion: FigureMotion = figure.motion
	var fights: bool = state == State.FIGHT
	var shows: float = play.threat_share if play.threat >= 0 else 0.0
	motion.velocity = Vector3(velocity.x, 0, velocity.z)
	motion.crouch = 0.0
	motion.strain = clampf(1.15 - me.strength * 1.2, 0.0, 1.0) if state != State.REST else 0.0
	motion.act = &""
	if fights:
		motion.crouch = 0.20 + 0.14 * shows + (0.10 if mind.tired else 0.0)
	if _hit < 1.0:
		motion.act = &"hit"
		motion.act_time = _hit
	if state == State.DOWN:
		_sit_down()
	var look: Vector3 = (_opponent.global_position - global_position) if _opponent != null else Vector3.ZERO
	motion.look_weight = 0.8 if _opponent != null and state != State.FLEE else 0.0
	motion.look_at = Vector2(angle_difference(rotation.y, atan2(-look.x, -look.z)), 0.0)
	motion.twist = play.twist_now()
	var place: Transform3D = play.place(delta)
	if not fights:
		place = _lowered()
		motion.twist = 0.0
	elif mind.tired and play.threat < 0 and not play.striking() and not play.parrying:
		place.origin.y -= 0.16
	if me.weapon().covers_all:
		var held: Transform3D = play.shield_place(delta)
		if not fights:
			held = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-0.34, 0.86, -0.02))
		motion.grips = [held, place]
		_shield.global_transform = figure.global_transform * held
		motion.grip_weight = Vector2.ONE
	else:
		var both: bool = me.weapon().two_handed and (fights or me.weapon().kind == FightWeapon.Kind.HALBERD)
		motion.grips = [place.translated_local(Vector3(0, me.weapon().left_hand, 0)), place]
		motion.grip_weight = Vector2(1.0 if both and state != State.DOWN else 0.0, 1.0)
	_weapon.global_transform = figure.global_transform * place


## Falls back onto the seat, and stays there for a while.
func _sit_down() -> void:
	figure.motion.sitting = true
	figure.motion.seat_height = lerpf(0.72, 0.13, smoothstep(0.0, 0.42, _time))
	figure.motion.seat_floor = 0.0


func _lowered() -> Transform3D:
	if state == State.DOWN:
		return Skill.pointing(Vector3(0.36, 0.22, -0.05), Vector3(0.45, -0.05, -0.9), Vector3.DOWN)
	if me.weapon().kind == FightWeapon.Kind.HALBERD:
		# Upright beside him, like a walking staff.
		return Skill.pointing(Vector3(0.36, 1.02, -0.20), Vector3(0.02, 1.0, 0.0), Vector3.FORWARD)
	return Skill.pointing(Vector3(0.28, 0.86, -0.12), Vector3(0.1, -0.85, -0.4), Vector3.FORWARD)
