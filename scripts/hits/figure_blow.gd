class_name FigureBlow
extends RefCounted
## What a blow does to a figure, whoever moves it: stagger, knocked out for a
## while, or dead until the next visit; children hop aside. It holds the body
## where it was struck, so walkers, guests and dancers need no code for it.

enum State {WELL, STAGGERS, HOPS, OUT, DEAD}

## So much bite somebody bears: about four blows of a sword.
const LIFE: float = 4.0
## Seconds without a blow until all is forgotten.
const HEALS: float = 25.0
const STAGGER: float = 0.55
const HOP: float = 0.45
## Seconds of falling, of lying knocked out, and of getting up.
const FALL: float = 0.62
const OUT_FOR: float = 7.0
const RISE: float = 1.1
## Thrown to the ground, but awake: up again soon.
const SHORT: float = 0.9
## Who lies further away than this is well again when one comes back, metres.
const FORGOTTEN_AT: float = 90.0
## How quickly a pushed body steps back to its place, m/s.
const RETURNS: float = 1.3

var state: State = State.WELL
var life: float = LIFE
## Life of somebody who is well. Set `life` with it.
var full: float = LIFE
## 0-1, for faces and owners: how angry or frightened somebody still is.
var upset: float = 0.0
## What somebody does then: run, fight back, go home.
var will: FigureWill

var _figure: Figure
var _bones: Node3D
var _size := Vector3.ONE
var _time: float = 0.0
var _way := Vector3.FORWARD
var _force: float = 1.0
var _side: int = 0
## Where the body stands instead of where its owner puts it, in the world.
var _held := Transform3D.IDENTITY
var _speed := Vector3.ZERO
## Through the air: speed upwards, and the height where it ends; INF = on the ground.
var _up: float = 0.0
var _lands_at: float = INF
var _away: bool = false
var _kept: Array = []
## Turned a little to one side while falling, radians.
var _turned: float = 0.0
## Seconds on the ground.
var _lies: float = OUT_FOR


func _init(of: Figure, bones: Node3D) -> void:
	_figure = of
	_bones = bones
	_size = bones.scale
	will = FigureWill.new(of)


## The body has not finished with the last blow: its owner lets it stand.
func busy() -> bool:
	return state != State.WELL or will.busy()


## Where the body stands now, in the world.
func held() -> Transform3D:
	return _held if _away else _figure.global_transform.orthonormalized()


## The owner is about to stand somewhere else: the body stays here and walks there.
func walks_after(hurry: float = 1.0) -> void:
	if not _away:
		_held = _figure.global_transform.orthonormalized()
		_away = true
	will.walk_home(hurry)


func is_down() -> bool:
	return state == State.OUT or state == State.DEAD


func take(hit: Hit) -> StringName:
	if _figure.look.childlike > 0.3:
		_dodge(hit)
		return Hit.MISSED
	if is_down():
		return Hit.MISSED if state == State.OUT else &"flesh"
	_way = (hit.way * Vector3(1, 0, 1)).normalized() if absf(hit.way.y) < 0.95 else _figure.global_basis.z.normalized()
	var bite: float = hit.bite(&"flesh")
	life -= bite
	if will.stays:
		life = maxf(life, 0.3)
	upset = 1.0
	_force = clampf(0.7 + 0.5 * bite, 0.6, 1.6)
	var fast: bool = life > 0.0 and will.stands_fast(hit)
	if not fast:
		_begin(State.STAGGERS)
	var by: Node3D = hit.by.get_parent() as Node3D if hit.by is Figure and hit.by.get_parent() is Player else hit.by
	FigureWill.alarm(_figure, by, _held.origin)
	if life > 0.0:
		if fast:
			will.jerk(_held.basis.inverse() * _way)
		else:
			will.shaken()
		will.answer(by, life / full)
		if hit.fells:
			state = State.OUT
			_lies = SHORT
		_feel(&"pain", clampf(0.5 + 0.35 * bite, 0.6, 1.0), 0.8)
	else:
		will.has_fallen()
		will.forget()
		_lies = OUT_FOR
		state = State.DEAD if Hit.can_die and not will.spares and hit.tool not in Hit.BLUNT else State.OUT
		_feel(&"dead", 1.0, 0.0)
	var local: Vector3 = _held.basis.inverse() * _way
	_side = 0 if absf(local.x) < 0.35 else (1 if local.x > 0.0 else 2)
	_speed = Vector3.ZERO if fast else _way * lerpf(1.6, 4.2, clampf(bite / 2.0, 0.0, 1.0)) * hit.push
	if hit.lifts > 0.0 and is_down():
		_fly(hit.lifts)
	SkillSounds.play(_figure, &"breath_out", _figure.global_position + Vector3.UP * 1.6, 4.0, 1.15 if _figure.look.woman else 0.92)
	return &"flesh"


## In a bow, not through walls, and down to whatever ground is there.
func _fly(up: float) -> void:
	_up = up
	var space: PhysicsDirectSpaceState3D = _figure.get_world_3d().direct_space_state
	var seconds: float = 2.0 * up / 9.8
	var from: Vector3 = _held.origin + Vector3.UP * 0.9
	var far: Vector3 = _speed * seconds
	var without: Array[RID] = []
	var wall: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + far + _way * 0.5, 1, without))
	if not wall.is_empty():
		_speed *= maxf(from.distance_to(wall.position) - 0.5, 0.0) / (far.length() + 0.5)
	var over: Vector3 = from + _speed * seconds
	var ground: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(over, over + Vector3.DOWN * 30.0, 1, without))
	_lands_at = ground.position.y if not ground.is_empty() else _held.origin.y


## Down at once, whatever life is left; for the player, who has hearts of his own.
func fall(way: Vector3) -> void:
	will.forget()
	_way = (way * Vector3(1, 0, 1)).normalized() if absf(way.y) < 0.95 else _figure.global_basis.z.normalized()
	_begin(State.OUT)
	_lies = OUT_FOR
	_speed = _way * 2.2


## Leaps out of the way. way: direction and pace, metres per second.
func hop(way: Vector3) -> void:
	if is_down() or state == State.HOPS:
		return
	_begin(State.HOPS)
	_speed = way


func _dodge(hit: Hit) -> void:
	if state == State.HOPS:
		return
	upset = 0.6
	hop((hit.way.cross(Vector3.UP).normalized() * (1.0 if randf() < 0.5 else -1.0) + hit.way * 0.6).normalized() * 4.0)


func _begin(next: State) -> void:
	if not _away:
		_held = _figure.global_transform.orthonormalized()
		_away = true
	state = next
	_time = 0.0
	_turned = randf_range(0.25, 0.60) * (1.0 if randf() < 0.5 else -1.0)


## Faces, where the figure has them.
func _feel(what: StringName, strength: float, seconds: float) -> void:
	if _figure.has_method(&"feel"):
		_figure.call(&"feel", what, strength, seconds)


func get_well() -> void:
	_feel(&"calm", 1.0, 0.0)
	state = State.WELL
	life = full
	upset = 0.0
	_away = false
	_lands_at = INF
	will.forget()
	Blood.wash(_figure)
	_bones.transform = Transform3D(Basis.from_scale(_size), Vector3.ZERO)
	_figure.motion.settle()


## Before the pose is worked out.
func before(delta: float) -> void:
	upset = maxf(upset - delta / 12.0, 0.0)
	if not is_down():
		life = minf(life + delta * full / HEALS, full)
	if will.busy() and not _away:
		_held = _figure.global_transform.orthonormalized()
		_away = true
	if not _away:
		return
	var before_now: float = _time
	_time += delta
	if is_down() and before_now < FALL and _time >= FALL:
		_lands()
	_held.origin += _speed * delta
	if _lands_at < INF:
		_held.origin.y += _up * delta
		_up -= 9.8 * delta
		if _up < 0.0 and _held.origin.y <= _lands_at:
			_held.origin.y = _lands_at
			_lands_at = INF
	else:
		_speed *= exp(-6.0 * delta)
	if state == State.STAGGERS and _time > STAGGER or state == State.HOPS and _time > HOP:
		state = State.WELL
		if will.wish == FigureWill.Wish.FIGHT:
			_feel(&"angry", 0.8, 10.0)
	elif state == State.OUT and _time > _lies + RISE:
		state = State.WELL
		if life <= 0.0:
			life = full
			_feel(&"calm", 1.0, 0.0)
			if will.spares:
				will.give_up()
	elif state == State.DEAD and _time > 5.0:
		var camera: Camera3D = _figure.get_viewport().get_camera_3d()
		if camera != null and camera.global_position.distance_to(_held.origin) > FORGOTTEN_AT:
			get_well()
			return
	if state == State.WELL:
		# Back to where its owner wants it.
		var home: Transform3D = _figure.global_transform.orthonormalized()
		if not will.busy() and _held.origin.distance_to(home.origin) > 0.7:
			will.wish = FigureWill.Wish.HOME
		if will.busy():
			_held = will.advance(delta, _held, home)
			_bones.transform = _figure.global_transform.affine_inverse() * _held * Transform3D(Basis.from_scale(_size))
			_pose()
			will.pose(delta)
			return
		_held.origin = _held.origin.move_toward(home.origin, RETURNS * delta)
		_held.basis = _held.basis.slerp(home.basis, 1.0 - exp(-6.0 * delta)).orthonormalized()
		if _held.origin.distance_to(home.origin) < 0.01 and _held.basis.z.dot(home.basis.z) > 0.999:
			_away = false
			_bones.transform = Transform3D(Basis.from_scale(_size), Vector3.ZERO)
			return
	var place: Transform3D = _held
	if state == State.HOPS:
		place.origin.y += 0.35 * sin(PI * clampf(_time / HOP, 0.0, 1.0))
	elif is_down():
		var lying: float = _fallen()
		place = Transform3D(Basis(Vector3.UP.cross(_way).normalized(), lying * 1.50) * _held.basis * Basis(Vector3.UP, _turned * lying), _held.origin + Vector3.UP * 0.12 * lying)
	_bones.transform = _figure.global_transform.affine_inverse() * place * Transform3D(Basis.from_scale(_size))
	if state != State.WELL:
		_pose()


## The whole weight comes down.
func _lands() -> void:
	var at: Vector3 = _held.origin + _way * 1.0
	SkillSounds.play(_figure, &"fight_thud", at, 5.0, 0.55)
	SkillSounds.play(_figure, &"land_dirt", at, 2.0, 0.75)
	if state == State.DEAD:
		Blood.pool(_figure, _held.origin + _way * 1.15)


## 0 = stands, 1 = lies. Falls faster and faster, with one small bounce.
func _fallen() -> float:
	if _time < FALL:
		return pow(_time / FALL, 2.2)
	if state == State.OUT and _time > _lies:
		return 1.0 - smoothstep(0.0, RISE, _time - _lies)
	return 1.0 - 0.05 * absf(sin((_time - FALL) * 11.0)) * exp(-7.0 * (_time - FALL))


func _pose() -> void:
	var motion: FigureMotion = _figure.motion
	_kept = [motion.act, motion.act_time, motion.sitting, motion.velocity, motion.crouch, motion.look_weight, motion.talking, motion.gestures, motion.grips, motion.grip_weight, motion.twist]
	motion.velocity = Vector3.ZERO
	motion.talking = 0.0
	motion.gestures = false
	if state == State.WELL:
		motion.act = &""
		motion.sitting = false
		motion.velocity = will.velocity
	elif state == State.STAGGERS:
		motion.act = &"hit"
		motion.act_time = clampf(_time / STAGGER, 0.0, 0.999)
		motion.act_side = _side
		motion.act_force = _force
	elif is_down():
		motion.sitting = false
		motion.look_weight = 0.0
		motion.grips = []
		motion.grip_weight = Vector2.ZERO
		motion.act = &"given"
		_loose(motion.given)


## Thrown: the chest goes first, arms and legs come after; then loose on the
## ground, one knee drawn up. In the space of the standing body.
func _loose(it: GivenPose) -> void:
	var flies: float = smoothstep(0.0, 0.16, _time) * (1.0 - smoothstep(FALL * 0.8, FALL * 1.25, _time))
	var lies: float = smoothstep(FALL * 0.8, FALL * 1.3, _time)
	if state == State.OUT and _time > _lies:
		lies *= 1.0 - smoothstep(0.0, RISE, _time - _lies)
	# From behind he falls on the face: everything the other way round.
	var back: float = 1.0 if _way.dot(-_held.basis.z) < 0.3 else -1.0
	var one: int = 0 if _turned > 0.0 else 1
	var side: float = -1.0 if one == 0 else 1.0
	it.plain()
	it.hips = Vector3(0.0, 0.92 - 0.10 * flies, 0.03 * back * lies)
	it.curl = (-6.0 * flies - 4.0 * lies) * back + 16.0 * flies * (1.0 if back < 0.0 else -0.4)
	it.head = (26.0 * flies - 5.0 * lies) * back
	it.look = 0.55 * side * lies
	it.closed = 0.30
	var a := Vector3(side * 0.12, 0.09, 0.0)
	var b := Vector3(-side * 0.12, 0.09, 0.0)
	# The leg in front leaves the ground, the other one gives way.
	it.ankles[one] = a + Vector3(side * 0.04, 0.16, -0.30 * back) * flies + (Vector3(side * 0.10, 0.34, -0.03) if back > 0.0 else Vector3(side * 0.10, 0.05, 0.06)) * lies
	it.ankles[1 - one] = b + Vector3(0.0, 0.10, -0.10 * back) * flies + Vector3(-side * 0.10, 0.02, 0.04 * back) * lies
	it.tilts[one] = 0.4 * flies - 0.35 * lies
	it.tilts[1 - one] = -0.2 * flies - 0.7 * lies
	it.yaws[1 - one] = side * 0.7 * lies
	it.yaws[one] = -side * 0.4 * lies
	var rest: float = 1.0 - maxf(flies, lies)
	it.hands[one] = Vector3(side * 0.30, 0.92, -0.10) * rest + Vector3(side * 0.52, 1.50, -0.42 * back) * flies * (1.0 - lies) + Vector3(side * 0.60, 1.50, 0.08 * back) * lies
	it.hands[1 - one] = Vector3(-side * 0.30, 0.92, -0.10) * rest + Vector3(-side * 0.60, 1.28, -0.34 * back) * flies * (1.0 - lies) + Vector3(-side * 0.44, 0.84, 0.08 * back) * lies
	# Until here as if he stood; the whole body turns with the fall.
	var body: Transform3D = _bones.transform
	it.hips = body * it.hips
	for i: int in 2:
		it.ankles[i] = body * it.ankles[i]
		it.hands[i] = body * it.hands[i]


## Afterwards everything belongs to its owner again.
func after() -> void:
	var motion: FigureMotion = _figure.motion
	if is_down():
		motion.blink = 1.0 if life <= 0.0 or _figure.get_parent() is Player else 0.0
	elif upset > 0.0:
		motion.frown = maxf(motion.frown, 0.9 * smoothstep(0.0, 0.4, upset))
	if _kept.is_empty():
		return
	motion.act = _kept[0]
	motion.act_time = _kept[1]
	motion.sitting = _kept[2]
	motion.velocity = _kept[3]
	motion.crouch = _kept[4]
	motion.look_weight = _kept[5]
	motion.talking = _kept[6]
	motion.gestures = _kept[7]
	motion.grips = _kept[8]
	motion.grip_weight = _kept[9]
	motion.twist = _kept[10]
	motion.act_side = -1
	_kept = []
