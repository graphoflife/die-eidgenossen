class_name Nauen
extends CharacterBody3D
## A flat cargo boat of the lake with a square sail, four oarsmen and a long
## steering oar. No keel: it goes well before the wind, slides sideways when
## the wind comes from the side, and never sails against it.
## Somebody at the helm sets `rudder`, `oars` and `sail.wanted`; see Helm.

## What happens on board: hoisted, lowered, too_much, aground, bumped.
signal happened(what: StringName)

@export_group("Oars")
## m/s² at full pull; with Shift.
@export var pull: float = 0.25
@export var hard_pull: float = 0.42
@export var strokes_per_minute: float = 20.0
@export_group("Sail")
@export var sail_force: float = 0.017
## How far the yard can be turned, degrees.
@export var most_brace_deg: float = 48.0
@export var brace_speed: float = 0.45
## Push of the wind that the crew cannot hold any longer, m/s², and for how long.
@export var too_much: float = 1.35
## From this wind on (m/s, gusts too) nobody sails on, whatever the boat does.
@export var storm_wind: float = 13.5
@export var hold_seconds: float = 3.0
@export_group("Hull")
@export var drag: float = 0.05
@export var drag_fast: float = 0.055
@export var side_drag: float = 0.30
@export var side_drag_fast: float = 0.55
@export var windage: float = 0.0016
@export var draught: float = 0.46
## How much deeper than drawn the loaded boat lies.
@export var load_sinks: float = 0.12
@export var turn_standing: float = 0.045
@export var turn_moving: float = 0.085
## How quickly it begins to turn, per second.
@export var turn_response: float = 0.55
@export var heel_per_push: float = 0.27

const SIZE := Vector3(3.0, 1.15, 12.0)
const DECK: float = 0.62
## Where the helmsman stands, and the pin that holds the steering oar.
const HELM := Vector3(-0.28, DECK, 4.05)
const PIN := Vector3(0.14, 1.36, 5.28)
const INSIDE: float = 1.66
const OUTSIDE: float = 4.9
const OAR_DIP: float = 0.285
const MAST := Vector3(0, 0.0, -1.35)
const ENDS: Array[Vector3] = [Vector3(0, 0, -5.5), Vector3(0, 0, 5.5), Vector3(-1.3, 0, -2.5), Vector3(1.3, 0, -2.5), Vector3(-1.3, 0, 2.5), Vector3(1.3, 0, 2.5)]

## -1 = to the left, 1 = to the right.
var rudder: float = 0.0
## -1 = back, 1 = ahead; and with all strength.
var oars: float = 0.0
var hard: bool = false
var sail := SquareSail.new([Vector3(-1.32, 0.85, 3.6), Vector3(1.32, 0.85, 3.6)] as Array[Vector3])
## Everything that leans with the waves.
var hull := Node3D.new()
var turn_rate: float = 0.0
## Push of the wind in the sail, m/s².
var push := Vector2.ZERO
var aground: bool = false
var moored: bool = true

var _shape: TerrainShape = TerrainShape.shared()
var _crew := BoatCrew.new()
var _steering := Node3D.new()
var _strained: float = 0.0
var _steer: float = 0.0
var _creak: AudioStreamPlayer3D
var _wash: AudioStreamPlayer3D
var _heel: float = 0.0
var _pitch: float = 0.0
var _rise: float = 0.0


## Zero has moved, see WorldStream.
func shift(by: Vector3) -> void:
	global_position += by
	Smooth.jump(self)


func land_changed(_by: Vector3) -> void:
	_shape = Journey.stream.land_now()


func _ready() -> void:
	Smooth.on(self)
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	add_child(hull)
	NauenShape.draw(hull)
	sail.position = MAST
	hull.add_child(sail)
	_crew.boat = self
	hull.add_child(_crew)
	_add_steering_oar()
	var box := CollisionShape3D.new()
	var form := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for y: float in [-0.35, 0.45]:
		for p: Vector2 in [Vector2(0.3, -5.9), Vector2(1.15, -4.0), Vector2(1.5, -1.5), Vector2(1.5, 1.5), Vector2(1.15, 4.0), Vector2(0.3, 5.9)]:
			points.append(Vector3(p.x, y, p.y))
			points.append(Vector3(-p.x, y, p.y))
	form.points = points
	box.shape = form
	add_child(box)
	_wash = Sounds.player_3d(self, &"ship_wash", -60.0, 7.0, Sounds.NEAR, true)
	_creak = Sounds.player_3d(self, &"ship_creak", -60.0, 5.0, Sounds.NEAR, true)
	_wash.play()
	_creak.play()


func _add_steering_oar() -> void:
	var wood := MeshSketch.new()
	var pole: Color = BuildingParts.PLANK * 1.05
	pole.a = 0.0
	wood.stick(Vector3(0, 0, -INSIDE - 0.12), Vector3(0, 0, -0.9), 0.024, 0.036, 8, pole, true)
	wood.stick(Vector3(0, 0, -0.9), Vector3(0, 0, OUTSIDE - 1.3), 0.036, 0.045, 8, pole)
	for k: int in 14:
		var t: float = k / 13.0
		wood.box(Vector3(0, 0, OUTSIDE - 1.35 + k * 0.10), Vector3(lerpf(0.06, 0.022, t), lerpf(0.09, 0.34, smoothstep(0.0, 0.5, t)), 0.104), pole * 0.95)
	BuildingParts.add_mesh(_steering, wood)
	_steering.position = PIN
	hull.add_child(_steering)
	_turn_oar()


func _turn_oar() -> void:
	_steering.basis = Basis(Vector3.UP, -_steer * 0.34) * Basis(Vector3.RIGHT, OAR_DIP)


## Two places on the loom for the hands, in the world, thumbs forward.
func loom() -> Array[Transform3D]:
	var places: Array[Transform3D] = []
	for along: float in [INSIDE - 0.42, INSIDE - 0.02]:
		places.append(_steering.global_transform * Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), Vector3(0, 0, -along)))
	return places


func speed() -> float:
	return -global_basis.z.dot(velocity)


func toggle_sail() -> void:
	sail.wanted = 0.0 if sail.wanted > 0.5 else 1.0
	happened.emit(&"hoisted" if sail.wanted > 0.5 else &"lowered")
	SkillSounds.play(self, &"ship_creak", sail.global_position + Vector3.UP * 2.0, -6.0, 1.25, 2.6)


func _process(_delta: float) -> void:
	Swell.show_on(get_tree(), self, Vector2(SIZE.x * 0.385, SIZE.z * 0.5))


func _physics_process(delta: float) -> void:
	var ahead: Vector3 = -global_basis.z
	var right: Vector3 = global_basis.x
	var v := Vector3(velocity.x, 0, velocity.z)
	_trim(delta, v, ahead)
	var strength: float = hard_pull if hard else pull
	v += ahead * _crew.pull_now(delta, oars, hard) * strength * delta
	v += Vector3(push.x, 0, push.y) * delta
	v += Vector3(Weather.wind.x, 0, Weather.wind.y) * Weather.wind.length() * windage * delta * (0.0 if moored else 1.0)
	var along: float = v.dot(ahead)
	var aside: float = v.dot(right)
	along -= (drag * along + drag_fast * along * absf(along)) * delta
	aside -= (side_drag * aside + side_drag_fast * aside * absf(aside)) * delta
	if moored:
		along *= exp(-2.0 * delta)
		aside *= exp(-2.0 * delta)
		moored = absf(oars) < 0.1 and sail.wanted < 0.5
	v = _stay_afloat(ahead * along + right * aside, delta)
	_turn(delta, along)
	velocity = v
	move_and_slide()
	if get_slide_collision_count() > 0 and v.length() - velocity.length() > 0.5:
		happened.emit(&"bumped")
		SkillSounds.play(self, &"land_wood", global_position + ahead * 4.0, 0.0, 0.6)
	if get_slide_collision_count() > 0:
		# What the shore or a jetty holds back is lost.
		var real: Vector3 = get_real_velocity()
		if Vector2(real.x, real.z).length() < velocity.length():
			velocity = real
	velocity.y = 0.0
	_lie_on_water(delta, right)
	_push_water(ahead, right, along)
	_sound(delta, along)


## The crew turns the yard so that the sail draws best. Wind from ahead only
## presses the cloth against the mast.
func _trim(delta: float, v: Vector3, ahead: Vector3) -> void:
	var air: Vector2 = _gust() - Vector2(v.x, v.z)
	var towards := Vector2(ahead.x, ahead.z)
	var most: float = deg_to_rad(most_brace_deg)
	var off: float = towards.angle_to(air)
	sail.brace = move_toward(sail.brace, clampf(-off * 0.5, -most, most), brace_speed * delta)
	var normal: Vector2 = towards.rotated(-sail.brace)
	var pressed: float = air.dot(normal)
	var up: float = smoothstep(0.25, 1.0, sail.hoisted)
	push = normal * pressed * air.length() * sail_force * up * (1.0 if pressed > 0.0 else 0.35)
	sail.advance(delta, clampf(pressed / 5.0, -0.35, 1.0) * up, air)
	_strained = _strained + delta if push.length() > too_much or sail.hoisted > 0.4 and air.length() > storm_wind * 0.6 and _gust().length() > storm_wind else maxf(_strained - delta, 0.0)
	if _strained > hold_seconds:
		_strained = 0.0
		sail.wanted = 0.0
		happened.emit(&"too_much")


## Wind here and now: gusts wander over the lake with it.
func _gust() -> Vector2:
	var p := Vector2(global_position.x, global_position.z) - Weather.wind_travel * 0.9
	return Weather.wind * (1.0 + 0.26 * sin(p.x * 0.045 + 1.7 * sin(p.y * 0.031)) * sin(p.y * 0.052 + 0.6))


## Shallow water holds the hull, land stops it.
func _stay_afloat(v: Vector3, delta: float) -> Vector3:
	var was: bool = aground
	aground = false
	for end: Vector3 in ENDS:
		var p: Vector3 = global_transform * end
		var depth: float = _shape.water_level_at(p.x, p.z) - _shape.height_at(p.x, p.z)
		if depth > draught:
			continue
		aground = true
		var back: Vector3 = (global_position - p).normalized()
		back.y = 0.0
		var into: float = -v.dot(back)
		if into > 0.0:
			v += back * into * (1.0 if depth < 0.12 else 1.0 - exp(-5.0 * delta))
		if depth < 0.05:
			v += back * 0.25 * delta * 4.0
	if aground and not was and speed() > 0.4:
		happened.emit(&"aground")
		SkillSounds.play(self, &"step_gravel", global_position - global_basis.z * 5.0, 3.0, 0.6)
	return v


func _turn(delta: float, along: float) -> void:
	_steer = lerpf(_steer, rudder, 1.0 - exp(-3.0 * delta))
	_turn_oar()
	var goal: float = -_steer * (turn_standing + turn_moving * absf(along)) * (signf(along) if absf(along) > 0.3 else 1.0)
	turn_rate = lerpf(turn_rate, goal, 1.0 - exp(-turn_response * delta))
	var turned: Transform3D = global_transform.rotated_local(Vector3.UP, turn_rate * delta)
	for end: Vector3 in ENDS:
		var before: Vector3 = global_transform * end
		var after: Vector3 = turned * end
		if _shape.water_depth_at(after.x, after.z) < 0.15 and _shape.height_at(after.x, after.z) > _shape.height_at(before.x, before.z):
			turn_rate = 0.0
			return
	# Never turns into a jetty.
	if test_move(turned, Vector3.ZERO) and not test_move(global_transform, Vector3.ZERO):
		turn_rate *= -0.2
		return
	global_transform = turned


func _lie_on_water(delta: float, right: Vector3) -> void:
	var at: Vector3 = global_position
	var level: float = _shape.water_level_at(at.x, at.z)
	var heights: Array[float] = []
	for p: Vector3 in [Vector3(0, 0, -4.2), Vector3(0, 0, 4.2), Vector3(-1.4, 0, 0), Vector3(1.4, 0, 0)]:
		var w: Vector3 = global_transform * p
		heights.append(Swell.height_at(w, _shape.water_level_at(w.x, w.z) - _shape.height_at(w.x, w.z)))
	var blend: float = 1.0 - exp(-3.2 * delta)
	_rise = lerpf(_rise, (heights[0] + heights[1] + heights[2] + heights[3]) * 0.25, blend)
	_pitch = lerpf(_pitch, atan((heights[0] - heights[1]) / 8.4) * 1.25, blend)
	var side_push: float = push.dot(Vector2(right.x, right.z))
	var heel: float = -side_push * heel_per_push + atan((heights[3] - heights[2]) / 2.8) * 0.55 + turn_rate * speed() * 0.12
	_heel = lerpf(_heel, clampf(heel, -0.42, 0.42), 1.0 - exp(-1.5 * delta))
	var bob: float = Swell.seconds()
	global_position.y = level
	hull.position.y = _rise - load_sinks + 0.012 * sin(bob * 1.1)
	hull.rotation = Vector3(_pitch + 0.006 * sin(bob * 0.9), 0, _heel + 0.010 * sin(bob * 0.7 + 1.0))


func _push_water(ahead: Vector3, right: Vector3, along: float) -> void:
	var share: float = clampf(along / 3.0, -1.0, 1.0)
	if absf(share) < 0.06 and absf(turn_rate) < 0.03:
		return
	for side: float in [-1.0, 1.0]:
		WaterRipples.touch(global_position + ahead * 4.3 * signf(share) + right * side * 0.75, 0.55, 0.026 * absf(share))
	WaterRipples.touch(global_position - ahead * 5.2 * signf(share), 0.8, -0.034 * absf(share))
	WaterRipples.touch(_steering.global_transform * Vector3(0, 0, OUTSIDE - 0.4), 0.3, 0.012 * absf(rudder))


func _sound(delta: float, along: float) -> void:
	var blend: float = 1.0 - exp(-2.0 * delta)
	_wash.volume_db = lerpf(_wash.volume_db, linear_to_db(0.02 + 0.55 * smoothstep(0.2, 2.8, absf(along))), blend)
	var works: float = absf(turn_rate) * 1.5 + absf(_heel) * 1.2 + absf(_pitch) * 2.0
	_creak.volume_db = lerpf(_creak.volume_db, linear_to_db(0.03 + clampf(works, 0.0, 0.7)), blend)
