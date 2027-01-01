class_name Moves
extends RefCounted
## Everything the player's body can do besides walking: roll, vault, climb,
## slide and swim. One at a time; player.gd asks before it walks.

## Up an edge, for sounds: "caught" = the hands take it, "pulls" = the arms pull the body up,
## "foot" = the first foot stands on it, "up" = done. `at` is the edge, for "up" the feet.
signal edge(what: StringName, at: Vector3)

enum Kind {NONE, ROLL, VAULT, CLIMB, SLIDE, SWIM, SPIN}

## Names of the poses, see FigureMotion.act.
const POSES: Dictionary = {Kind.NONE: &"", Kind.ROLL: &"roll", Kind.VAULT: &"vault", Kind.CLIMB: &"climb", Kind.SLIDE: &"slide", Kind.SWIM: &"swim", Kind.SPIN: &""}
const GROUND_REACH: float = 0.7
## On level ground a slide ends after so many seconds, whatever pushes.
const SLIDES_ON: float = 2.0
## When in a climb each part comes, share of its time, see `edge`.
const EDGE_BEATS: Array[Array] = [[0.12, &"caught"], [0.16, &"pulls"], [0.60, &"foot"]]

var kind: Kind = Kind.NONE
## 0-1 for moves with an end, seconds for the others.
var time: float = 0.0
## Direction the body faces during the move, level.
var ahead := Vector3.FORWARD
var edge_height: float = 0.0
## The climb begins with the hands on the edge already and the feet at the wall.
var hangs: bool = false
var _ends_with: float = 0.6
## So many of EDGE_BEATS have been told.
var _told: int = 0
## Side of a spin: 1 = to the left.
var turned: float = 1.0

var _player: Player
var _finder: LedgeFinder
var _seconds: float = 1.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _speed: float = 0.0
var _ray := PhysicsRayQueryParameters3D.new()


func _init(player: Player) -> void:
	_player = player
	_finder = LedgeFinder.new(player)
	_ray.exclude = [player.get_rid()]
	_ray.collision_mask = player.collision_mask


func busy() -> bool:
	return kind != Kind.NONE


## Hands are free for tools only on foot.
func hands_free() -> bool:
	return kind == Kind.NONE


func stop() -> void:
	kind = Kind.NONE
	_player.floor_max_angle = deg_to_rad(_player.steepest_slope_deg)


## One step of the running move. False = finished.
func advance(delta: float, wish: Vector3) -> bool:
	match kind:
		Kind.ROLL:
			_roll(delta, wish)
		Kind.SPIN:
			_spin(delta, wish)
		Kind.VAULT, Kind.CLIMB:
			_pull_up(delta)
		Kind.SLIDE:
			_slide(delta, wish)
		Kind.SWIM:
			_swim(delta, wish)
	return busy()


# --- Roll ---------------------------------------------------------------------

func roll(direction: Vector3, speed: float) -> void:
	_begin(Kind.ROLL, direction, _player.roll_seconds)
	_speed = maxf(speed, _player.roll_length / _player.roll_seconds)


func _roll(delta: float, wish: Vector3) -> void:
	time += delta / _seconds
	# Fast in the middle, then back into the walking speed.
	var speed: float = _speed * lerpf(1.0, 0.45, smoothstep(0.55, 1.0, time))
	if wish.length() > 0.1:
		ahead = swung(ahead, wish.normalized(), minf(1.5 * delta, 1.0))
	_glide(ahead * speed, delta)
	if time >= 1.0:
		stop()


# --- Spin ---------------------------------------------------------------------

## Once round on the ball of the foot, past somebody who stands in the way.
func spin(direction: Vector3, speed: float) -> void:
	_begin(Kind.SPIN, direction, _player.spin_seconds)
	_speed = maxf(speed, _player.spin_length / _player.spin_seconds)
	turned = -1.0 if direction.cross(_player.velocity).y < 0.0 else 1.0


func _spin(delta: float, wish: Vector3) -> void:
	time = minf(time + delta / _seconds, 1.0)
	if wish.length() > 0.1:
		ahead = swung(ahead, wish.normalized(), minf(3.0 * delta, 1.0))
	_glide(ahead * _speed * lerpf(1.0, 0.75, sin(PI * time)), delta)
	if time >= 1.0:
		stop()


# --- Vault and climb ----------------------------------------------------------

## Tries what stands in front: jump over it or pull up onto it.
func try_ledge(direction: Vector3, highest: float, may_vault: bool) -> bool:
	var ledge: LedgeFinder.Ledge = _finder.find(direction, _player.ledge_reach, _player.step_height, highest)
	if ledge == null:
		return false
	var over: bool = ledge.thin and may_vault and ledge.height < _player.vault_height
	if ledge.thin and not over:
		return false
	_begin(Kind.VAULT if over else Kind.CLIMB, ledge.into, 0.0)
	edge_height = ledge.height
	_from = _player.global_position
	_to = ledge.stand
	_speed = Vector2(_player.velocity.x, _player.velocity.z).length()
	_seconds = lerpf(0.50, 0.66, ledge.height) if over else 0.42 + 0.33 * ledge.height
	if over and _speed < 3.0:
		_seconds *= 1.25
	_seconds *= _player.climb_time
	_player.velocity = Vector3.ZERO
	return true


## The same climb for whoever hangs at an edge already: over it and onto `stand`.
func climb_over(stand: Vector3, into: Vector3, height: float, ends_with: float = 0.6) -> void:
	_begin(Kind.CLIMB, into, (0.42 + 0.33 * height) * _player.climb_time)
	hangs = true
	# The hands have it already, whoever hung there has told so.
	_told = 1
	_ends_with = ends_with
	edge_height = height
	_from = _player.global_position
	_to = stand
	_speed = 0.0
	_player.velocity = Vector3.ZERO


## With a full hand everything takes longer.
func slow_down(times: float) -> void:
	_seconds *= times


func _pull_up(delta: float) -> void:
	time = minf(time + delta / _seconds, 1.0)
	var forward: float
	var high: float
	if kind == Kind.VAULT:
		forward = lerpf(time, smoothstep(0.0, 1.0, time), 0.4)
		# Over the edge in the middle, seat a hand's breadth above it.
		high = lerpf(0.0, _to.y - _from.y, smoothstep(0.55, 1.0, time)) + sin(time * PI) * maxf(edge_height - 0.28, 0.25)
	else:
		forward = smoothstep(0.52, 1.0, time)
		high = (_to.y - _from.y) * lerpf(smoothstep(0.08, 0.86, time), smoothstep(0.0, 1.0, time), 0.3)
	var at: Vector3 = _from.lerp(_to, forward)
	at.y = _from.y + high
	_player.global_position = at
	while kind == Kind.CLIMB and _told < EDGE_BEATS.size() and time >= float(EDGE_BEATS[_told][0]):
		_told += 1
		edge.emit(EDGE_BEATS[_told - 1][1], _from + ahead * 0.42 + Vector3.UP * edge_height)
	if time >= 1.0:
		if kind == Kind.CLIMB:
			edge.emit(&"up", _to)
		_player.velocity = ahead * (maxf(_speed * 0.85, 1.2) if kind == Kind.VAULT else _ends_with)
		stop()


# --- Slide --------------------------------------------------------------------

## Rise of the ground below, 0 = level; -1 = nothing there.
func steepness() -> float:
	var hit: Dictionary = _ground()
	return acos(clampf(hit.normal.y, -1.0, 1.0)) if not hit.is_empty() else -1.0


var _level_for: float = 0.0


func slide() -> void:
	_level_for = 0.0
	_begin(Kind.SLIDE, ahead, 0.0)
	_player.floor_max_angle = deg_to_rad(74.0)


func _slide(delta: float, wish: Vector3) -> void:
	time += delta
	var hit: Dictionary = _ground()
	if hit.is_empty():
		stop()
		return
	var n: Vector3 = hit.normal
	var down: Vector3 = (Vector3.DOWN - n * Vector3.DOWN.dot(n))
	var pull: Vector3 = down * _player.gravity
	var v: Vector3 = _player.velocity
	# move_and_slide() leaves nothing of the way down on a floor. The level part is right: along the slope belongs so
	# much down to it. Taking away what goes into the ground instead would cost a third of the speed at every step.
	if _player.is_on_floor() and n.y > 0.1:
		v.y = -(v.x * n.x + v.z * n.z) / n.y
	else:
		v = v - n * v.dot(n)
	v += pull * delta
	if not _player.is_on_floor():
		# Over an edge or a hollow one falls: the slope below pulls only whoever touches it, and level land not at all.
		v.y = minf(v.y, _player.velocity.y) - _player.gravity * delta
	v = v.move_toward(Vector3.ZERO, _player.slide_friction * n.y * delta)
	# Steering with the heels.
	var side: Vector3 = down.normalized().cross(n)
	v += side * side.dot(wish) * _player.slide_steering * delta
	v = v.limit_length(_player.slide_speed)
	var level := Vector3(v.x, 0.0, v.z)
	if level.length() > 0.4:
		ahead = swung(ahead, level.normalized(), minf(6.0 * delta, 1.0))
	_player.velocity = v
	_player.move_and_slide()
	var slope: float = acos(clampf(n.y, -1.0, 1.0))
	_level_for = _level_for + delta if slope < deg_to_rad(_player.slide_ends_deg) else 0.0
	if _level_for > SLIDES_ON or slope < deg_to_rad(_player.slide_ends_deg) and v.length() < _player.run_speed * 0.8 or time > 0.4 and v.length() < 0.8:
		stop()


# --- Swim ---------------------------------------------------------------------

func swim() -> void:
	_begin(Kind.SWIM, ahead, 0.0)


func _swim(delta: float, wish: Vector3) -> void:
	time += delta
	var shape: TerrainShape = TerrainShape.shared()
	var at: Vector3 = _player.global_position
	var surface: float = shape.water_level_at(at.x, at.z)
	var on_planks: bool = _player.is_on_floor() and at.y > surface - _player.swim_depth + 0.25
	if on_planks or surface - shape.height_at(at.x, at.z) < _player.swim_depth - 0.25:
		stop()  # feet on something firm again
		return
	if wish.length() > 0.3 and Input.is_action_just_pressed(&"jump") and try_ledge(wish.normalized(), 2.4, false):
		return
	if Input.is_action_just_pressed(&"sneak") or Input.is_action_just_pressed(&"roll"):
		_player.go_by(Diving.new())
		return
	# Arms pull, legs kick, then the body glides: in step with FigureActs.STROKE.
	var beat: float = fposmod(time / FigureActs.STROKE_SECONDS, 1.0)
	var push: float = 0.9 * exp(-pow((beat - 0.31) / 0.10, 2.0)) + 1.25 * exp(-pow((beat - 0.67) / 0.08, 2.0))
	var v := Vector3(_player.velocity.x, 0.0, _player.velocity.z)
	v += wish * _player.swim_now() * push * 3.05 * delta
	v *= exp(-(1.05 if wish.length() > 0.2 else 1.5) * delta)
	if wish.length() > 0.3 and push > 0.85:
		WaterRipples.touch(at - ahead * 0.5, 0.30, 0.006)
	if v.length() > 0.15:
		ahead = swung(ahead, v.normalized(), minf(3.0 * delta, 1.0))
	# Every kick lifts the chest a little; soaked wool lies deeper.
	var goal: float = surface - _player.swim_low + 0.03 * sin(time * 1.7) + 0.05 * push * wish.length()
	_player.velocity = Vector3(v.x, clampf((goal - at.y) * 3.0, -2.5, 1.6), v.z)
	_player.move_and_slide()


# --- Shared -------------------------------------------------------------------

func _begin(what: Kind, direction: Vector3, seconds: float) -> void:
	kind = what
	hangs = false
	_told = 0
	_ends_with = 0.6
	time = 0.0
	ahead = Vector3(direction.x, 0.0, direction.z).normalized()
	_seconds = seconds


## Along the ground, with gravity.
func _glide(level: Vector3, delta: float) -> void:
	var fall: float = _player.velocity.y
	fall = 0.0 if _player.is_on_floor() else fall - _player.gravity * delta
	_player.velocity = Vector3(level.x, fall, level.z)
	_player.move_and_slide()


func _ground() -> Dictionary:
	_ray.from = _player.global_position + Vector3.UP * 0.4
	_ray.to = _player.global_position + Vector3.DOWN * GROUND_REACH
	return _player.get_world_3d().direct_space_state.intersect_ray(_ray)


## From one direction towards another by a share. When almost nothing is left to turn, slerp cannot
## work out its axis and the engine complains.
static func swung(from: Vector3, to: Vector3, share: float) -> Vector3:
	return (from.lerp(to, share) if from.dot(to) > 0.9999 else from.slerp(to, share)).normalized()
