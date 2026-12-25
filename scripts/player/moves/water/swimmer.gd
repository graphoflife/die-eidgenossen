class_name Swimmer
extends OtherWay
## Swimming as a jump and run, on the surface, below it and out of it.
##
## Stick: swim, under water where the camera looks. Run: faster. Jump: leap out
## of the water, under water up at once. Sneak: down. Roll: dash. Pushing
## against a jetty or a bank climbs it. Air only counts on the level "middle".

enum At {SURFACE, UNDER, AIR}

## The one switch between the levels; the realistic version is Moves + Diving.
const LEVEL: StringName = &"swimming"

@export_group("Speed, m/s")
@export var crawl_speed: float = 4.2
@export var fast_speed: float = 6.4
@export var under_speed: float = 5.2
@export var under_fast: float = 7.6
@export var dash_speed: float = 12.0
@export var dash_seconds: float = 0.50
@export var dash_pause: float = 0.30
## How quickly the body follows the stick, per second.
@export var response: float = 11.0
@export var stop_response: float = 4.5
## Share of all speeds on the level "middle".
@export var middle_share: float = 0.62
@export_group("Up and down")
@export var dive_speed: float = 5.5
@export var rise_speed: float = 6.5
@export var leap_speed: float = 7.2
## Whoever comes up faster than this flies out of the water, at most so fast.
@export var leaps_from: float = 3.4
@export var fastest_leap: float = 9.8
@export var gravity: float = 13.5
## Left alone near the surface the body comes up by itself.
@export var floats_up: float = 1.6
@export var floats_from: float = 3.0
@export_group("Air")
## Seconds, only on the level "middle".
@export var air_seconds: float = 60.0
@export_group("Ashore")
## The feet stand again where the water is shallower than this.
@export var stands_in: float = 1.12
@export var climbs_after: float = 0.10

## Size of the lying body, its middle above the origin, and the middle's depth at the surface.
const SIZE: float = 0.68
const MIDDLE: float = 0.34
const LIES: float = 0.10

var at: At = At.SURFACE
var breath: float = 1.0
var found: Array[StringName] = []
## 1 right after a dash, 0 when it is over.
var dash: float = 0.0
var speed_share: float = 1.0
var air_time: float = 0.0

var _pose: SwimmerPose
var _spray := SwimSpray.new()
var _hud: SkillHud
var _dash_way := Vector3.ZERO
var _dash_wait: float = 0.0
var _pushes: float = 0.0
var _under_time: float = 0.0


## The version that the player has chosen.
static func chosen() -> Swimmer:
	return Dolphin.new() if PlayWays.of(LEVEL, &"quick") == Dolphin.WAY else Swimmer.new()


func in_water() -> bool:
	return true


func hands_needed() -> int:
	return 0


func _begin() -> void:
	if Levels.of(LEVEL) != Levels.Kind.PLAYFUL:
		speed_share = middle_share
		_hud = SkillHud.new()
		add_child(_hud)
	var fall: Vector3 = player.velocity
	var deep: float = _surface() - player.global_position.y
	var capsule: CapsuleShape3D = (player.get_node("Shape") as CollisionShape3D).shape
	capsule.height = SIZE
	(player.get_node("Shape") as Node3D).position.y = MIDDLE
	player.floor_snap_length = 0.0
	motion.water = 1.0
	_pose = SwimmerPose.new(self)
	if HatOnBack.wears(figure) and Levels.of(LEVEL) == Levels.Kind.PLAYFUL:
		add_child(HatOnBack.new(figure))
	add_child(_spray)
	# From standing in the water to lying around the middle of the body.
	if fall.y < -4.0:
		_plunge(fall)
	elif deep > 2.0:
		at = At.UNDER
	else:
		player.global_position.y = _surface() - MIDDLE - LIES - 0.12
		player.velocity.y = 0.0


func _end() -> void:
	motion.water = 0.0
	(player.get_node("Shape") as Node3D).position.y = 0.89
	((player.get_node("Shape") as CollisionShape3D).shape as CapsuleShape3D).height = 1.78
	figure.rotation = Vector3(0, figure.rotation.y, 0)
	rig.set("dives", false)


func _advance(delta: float) -> void:
	_keep_above_bed()
	_dash_wait -= delta
	dash = maxf(dash - delta / dash_seconds, 0.0)
	if Input.is_action_just_pressed(&"roll") and _dash_wait <= 0.0:
		_start_dash()
	match at:
		At.SURFACE: _on_surface(delta)
		At.UNDER: _under(delta)
		At.AIR: _in_air(delta)
	if player.other_way != self:
		return
	_use_air(delta)
	_pose.show(delta)
	_look_after_camera(delta)
	_spray.follow(self, delta)
	survival.effort = 0.3


# --- On the surface ---------------------------------------------------------------

func _on_surface(delta: float) -> void:
	var wish: Vector3 = _level_wish()
	var fast: bool = Input.is_action_pressed(&"run")
	var goal: Vector3 = wish * (fast_speed if fast else crawl_speed) * speed_share
	var flat: Vector3 = level(player.velocity)
	flat = flat.lerp(goal, 1.0 - exp(-(response if wish.length() > 0.1 else stop_response) * delta))
	if dash > 0.0:
		flat = _dash_way * maxf(dash_speed * speed_share * smoothstep(0.0, 0.7, dash), flat.dot(_dash_way))
	if wish.length() > 0.3 and _climb_out(wish.normalized(), delta):
		return
	if Input.is_action_just_pressed(&"jump"):
		_leap(flat, leap_speed * lerpf(1.0, speed_share, 0.5))
		return
	if Input.is_action_just_pressed(&"sneak"):
		at = At.UNDER
		_under_time = 0.0
		player.velocity = flat + Vector3.DOWN * dive_speed * speed_share
		SkillSounds.play(self, &"land_water", player.global_position, -8.0, 1.1)
		WaterRipples.touch(player.global_position, 0.5, -0.05)
		did.emit(&"dived")
		return
	var rest: float = _surface() - LIES + 0.02 * sin(motion.act_time * 1.9) - _middle().y
	player.velocity = Vector3(flat.x, clampf(rest * 9.0, -4.0, 4.0), flat.z)
	player.move_and_slide()
	if _stand_up():
		return
	if flat.length() > 3.0:
		did.emit(&"swam")


## Hands on the edge: up at once.
func _climb_out(ahead: Vector3, delta: float) -> bool:
	var asks: bool = Input.is_action_just_pressed(&"jump") or at == At.AIR
	_pushes = _pushes + delta if asks or player.is_on_wall() or dash > 0.0 else 0.0
	if not asks and _pushes < climbs_after:
		return false
	# LedgeFinder measures from the feet of a standing body.
	var lying: Vector3 = player.global_position
	player.global_position.y = _surface() - player.swim_low
	if player.moves.try_ledge(ahead, 2.45, false):
		player.on_foot()
		did.emit(&"climbed")
		return true
	player.global_position = lying
	return false


func _stand_up() -> bool:
	var hit: Dictionary = ground_under(_middle(), 0.25, 1.6)
	if hit.is_empty() or hit.normal.y < 0.6 or _surface() - hit.position.y > stands_in:
		return false
	_go_on_foot(hit.position)
	return true


func _go_on_foot(feet: Vector3) -> void:
	var going: Vector3 = player.velocity
	player.on_foot()
	player.global_position = feet + Vector3.UP * 0.03
	player.velocity = level(going)


# --- Under water ------------------------------------------------------------------

func _under(delta: float) -> void:
	_under_time += delta
	var wish: Vector3 = _free_wish()
	var fast: bool = Input.is_action_pressed(&"run")
	var goal: Vector3 = wish * (under_fast if fast else under_speed) * speed_share
	var rises: float = Input.get_action_strength(&"jump")
	var sinks: float = Input.get_action_strength(&"sneak")
	if breath <= 0.0:
		rises = 1.0
		sinks = 0.0
	if rises + sinks > 0.0:
		goal.y = (rises * rise_speed - sinks * dive_speed) * speed_share + goal.y * 0.4
	elif wish.length() < 0.1 and surface_above() < floats_from:
		goal.y = floats_up
	var quick: float = response * 0.8 if goal.length() > 0.5 else stop_response * 0.6
	# A dive from high up keeps its swing for a moment.
	quick *= smoothstep(0.0, 0.45, _under_time) * 0.8 + 0.2
	var v: Vector3 = player.velocity.lerp(goal, 1.0 - exp(-quick * delta))
	if dash > 0.0:
		v = _dash_way * maxf(dash_speed * speed_share * smoothstep(0.0, 0.7, dash), v.dot(_dash_way))
	player.velocity = v
	player.move_and_slide()
	_come_up()


## Out with a leap, or to rest at the surface, or on one's feet.
func _come_up() -> void:
	var depth: float = surface_above()
	if depth < LIES + 0.02 and _under_time > 0.15:
		if player.velocity.y > leaps_from * lerpf(1.0, speed_share, 0.5):
			_leap(level(player.velocity), minf(player.velocity.y, fastest_leap), false)
		elif player.velocity.y > -0.5:
			at = At.SURFACE
			SkillSounds.play(self, &"breath_in", player.global_position, 0.0, 0.95)
			WaterRipples.touch(player.global_position, 0.5, 0.04)
			did.emit(&"surfaced")
	elif depth < 1.0:
		_stand_up()


# --- Out of the water ---------------------------------------------------------------

func _leap(flat: Vector3, up: float, from_surface: bool = true) -> void:
	at = At.AIR
	air_time = 0.0
	dash = 0.0
	player.velocity = flat * (1.08 if from_surface else 1.0) + Vector3.UP * up
	player.global_position.y = maxf(player.global_position.y, _surface() - MIDDLE)
	_spray.splash(_at_surface(), 0.5 + up * 0.07)
	SkillSounds.play(self, &"lift_water", player.global_position, 3.0, 0.9)
	WaterRipples.touch(player.global_position, 0.7, 0.10)
	did.emit(&"leapt")


func _in_air(delta: float) -> void:
	air_time += delta
	var wish: Vector3 = _level_wish()
	var flat: Vector3 = level(player.velocity)
	if wish.length() > 0.1:
		flat = flat.lerp(wish * maxf(flat.length(), crawl_speed * speed_share), 1.0 - exp(-3.0 * delta))
	var fall: float = player.velocity.y - gravity * delta
	player.velocity = Vector3(flat.x, fall, flat.z)
	player.move_and_slide()
	if fall < 2.0 and wish.length() > 0.3 and absf(surface_above()) < 1.3 and player.is_on_wall() and _climb_out(wish.normalized(), delta):
		return
	var here: Vector3 = player.global_position
	if player.is_on_floor() and air_time > 0.08:
		# On a jetty, a boat or the shore.
		_go_on_foot(here)
		did.emit(&"landed")
	elif surface_above() > LIES and fall < 0.0 and shape.water_depth_at(here.x, here.z) > 0.4:
		_plunge(Vector3(flat.x, fall, flat.z))


func _plunge(v: Vector3) -> void:
	at = At.UNDER
	_under_time = 0.0
	player.global_position.y = minf(player.global_position.y, _surface() - MIDDLE - 0.25)
	player.velocity = Vector3(v.x, maxf(v.y * 0.75, -9.0), v.z)
	var hard: float = clampf(-v.y / 9.0, 0.3, 1.4)
	_spray.splash(_at_surface(), hard)
	WaterRipples.touch(player.global_position, 0.8, -0.14 * hard)
	SkillSounds.play(self, &"land_water", player.global_position, 1.0 + 3.0 * hard, 0.9)
	Rumble.landing(-v.y)
	did.emit(&"plunged")


# --- Dash -------------------------------------------------------------------------

func _start_dash() -> void:
	if at == At.AIR:
		# Head first into the water.
		player.velocity = level(player.velocity) * 1.1 + Vector3.DOWN * 7.0
		_dash_wait = dash_seconds
		return
	var wish: Vector3 = _free_wish() if at == At.UNDER else _level_wish()
	if at == At.UNDER:
		wish.y += Input.get_action_strength(&"jump") - Input.get_action_strength(&"sneak")
	_dash_way = wish.normalized() if wish.length() > 0.2 else _pose.ahead()
	if at == At.SURFACE:
		_dash_way = level(_dash_way).normalized()
		_spray.splash(_at_surface() - _dash_way * 0.6, 0.5)
	dash = 1.0
	_dash_wait = dash_seconds + dash_pause
	_pose.spin()
	SkillSounds.play(self, &"run_water", player.global_position, 4.0, 0.8)
	SkillSounds.play(self, &"lift_water", player.global_position, 1.0, 0.75)
	did.emit(&"dashed")


# --- What the stick asks for ----------------------------------------------------------

func _level_wish() -> Vector3:
	var push: Vector2 = stick()
	return Basis(Vector3.UP, float(rig.get("yaw"))) * Vector3(push.x, 0.0, -push.y)


## Where the camera looks: like flying.
func _free_wish() -> Vector3:
	var push: Vector2 = stick()
	# The camera looks a little down when it looks at the body.
	var look := Basis(Vector3.UP, float(rig.get("yaw"))) * Basis(Vector3.RIGHT, clampf(float(rig.get("pitch")) + 0.12, -1.3, 1.2))
	return look * Vector3(push.x, 0.0, -push.y)


# --- Helpers ----------------------------------------------------------------------

func _middle() -> Vector3:
	return player.global_position + Vector3.UP * MIDDLE


func _surface() -> float:
	return shape.water_level_at(player.global_position.x, player.global_position.z)


func _at_surface() -> Vector3:
	return Vector3(player.global_position.x, _surface(), player.global_position.z)


## Metres of water above the middle of the body.
func surface_above() -> float:
	return _surface() - _middle().y


func above_bed() -> float:
	var here: Vector3 = player.global_position
	return here.y - shape.height_at(here.x, here.z)


## Whoever lands under the bed, by a gap or a jump of a story, is put back on it.
func _keep_above_bed() -> void:
	var here: Vector3 = player.global_position
	var bed: float = shape.height_at(here.x, here.z)
	if here.y < bed - 0.6:
		player.global_position.y = bed + 0.1
		player.velocity.y = 0.0


func _use_air(delta: float) -> void:
	if _hud == null:
		return
	breath = maxf(breath - delta / air_seconds, 0.0) if at == At.UNDER else minf(breath + delta * 0.8, 1.0)
	_hud.visible = breath < 0.98
	_hud.bar = breath
	_hud.good = Vector2(0.0, breath)


func _look_after_camera(delta: float) -> void:
	var soft: float = 1.0 - exp(-5.0 * delta)
	var going: float = player.velocity.length()
	rig.set("dives", at != At.SURFACE)
	rig.set("lower", lerpf(float(rig.get("lower")), 0.42 if at == At.SURFACE else 0.95, soft))
	rig.set("extra_distance", lerpf(float(rig.get("extra_distance")), (0.2 if at == At.SURFACE else -0.9) + 0.07 * minf(going, 9.0), soft * 0.6))
	rig.set("rush", 11.0 * smoothstep(5.0, 11.0, going))
	rig.set("ceiling", _surface() - 0.15 if at == At.UNDER and surface_above() > 0.9 else INF)


func take(what: StringName) -> void:
	found.append(what)
	did.emit(&"found")
