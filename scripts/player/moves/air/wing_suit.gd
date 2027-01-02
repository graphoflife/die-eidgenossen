class_name WingSuit
extends OtherWay
## Flying in a suit with wings: player.go_by(WingSuit.new(kind)).
## GLIDE: hold a direction, it follows; it never stalls and keeps off the slope.
## DIVE: speed is the fuel: dive to gain it, pull up to spend it.
## Near the rock it gets faster and counts points. Jump opens the parachute; it
## also opens by itself before level ground. A hard touch makes one tumble.
## FALLS: out of a craft high up. One button spreads the wings and folds them again.

signal crashed
signal landed
## A stretch close to the rock is over.
signal skimmed(points: int)

enum Kind {GLIDE, DIVE}
enum State {FLIES, HANGS, TUMBLES, FALLS}

@export_group("Glide: speed m/s, angle down")
## Stick back, middle, forward.
@export var glide_pace := Vector3(19.0, 27.0, 39.0)
@export var glide_dip := Vector3(0.18, 0.60, 0.92)
@export var glide_turn: float = 1.05
## Metres over the slope, for the same three.
@export var glide_keeps_off := Vector3(9.0, 5.5, 2.8)
@export_group("Dive")
@export var pull: float = 15.0
@export var drag: float = 0.0056
@export var dive_most: float = 1.15
@export var climb_most: float = 0.65
@export var dive_level: float = 0.42
@export var dive_turn: float = 1.25
## Slower than this the nose sinks by itself.
@export var needs: float = 15.0
@export var fastest: float = 58.0
@export_group("Near the rock")
@export var near: float = 8.0
@export var near_gives: float = 7.0
@export_group("Rock and ground")
## Harder than this into the rock is too much, m/s: glide, dive.
@export var bears := Vector2(12.0, 8.5)
@export var tumble_seconds: float = 0.9
@export var opens_at: float = 34.0
## Air never takes more speed than this, m/s each second: out of a jet one comes with 330 m/s.
@export var air_brakes: float = 42.0
@export_group("Free fall: back, middle, forward")
@export var fall_pace := Vector3(-4.0, 3.0, 24.0)
@export var fall_sink := Vector3(43.0, 54.0, 68.0)
@export var fall_turn: float = 1.3
## The parachute opens by itself so high over the land, seconds of falling and metres.
@export var fall_opens := Vector2(1.8, 45.0)
@export var fall_brakes: float = 14.0
@export_group("Parachute: back, middle, forward")
## The canopy brakes harder than the air alone, m/s each second.
@export var hang_brakes: float = 85.0
@export var hang_pace := Vector3(4.5, 9.0, 13.0)
@export var hang_sink := Vector3(2.4, 4.6, 7.5)
## Touching something and sinking no more for so long, seconds: that is a landing too.
@export var hang_rests: float = 0.5

const HEART: float = 1.0
## Steps for guessing where one lands: seconds each, and at most so many.
const GUESS_STEP: float = 0.2
const GUESS_MOST: int = 600
const TRICK: float = 0.6
const FEELERS: Array[Vector3] = [Vector3(0, -1, 0), Vector3(-1, -0.4, 0), Vector3(1, -0.4, 0), Vector3(-0.6, 0.8, 0), Vector3(0.6, 0.8, 0), Vector3(0, -0.7, -0.7)]

var kind: Kind
var state: State = State.FLIES
## FALLS or HANGS: out of a craft, high up or low. TUMBLES: thrown out near the ground.
var begins: State = State.FLIES
var pace: float = 16.0
## Radians, positive = downwards.
var dip: float = 0.7
var yaw: float = 0.0
var bank: float = 0.0
## Metres to the nearest rock, and all points so far.
var clear: float = 99.0
var points: float = 0.0
var streak: float = 0.0

var _pose: GivenPose
var _outfit := SkiOutfit.new()
var _cloth := WingCloth.new()
var _wings := Node3D.new()
var _rested: float = 0.0
var _chute: Parachute
var _hud := SpeedHud.new()
var _near_hud := NearHud.new()
var _trails := WingTrails.new()
var _wind := AudioStreamPlayer.new()
var _flap := AudioStreamPlayer.new()
var _time: float = 0.0
var _away: float = 9.0
var _trick: float = 0.0
var _trick_side: float = 1.0
var _spin := Vector3.ZERO
## Fell out of a craft: then the wings can be folded again.
var _can_fall: bool = false
var _swing: float = 0.0
var _tips: float = 0.4
var _rig_follow := Vector2(14.0, 9.0)
var _query := PhysicsRayQueryParameters3D.new()


func _init(p_kind: Kind = Kind.GLIDE, p_begins: State = State.FLIES) -> void:
	kind = p_kind
	begins = p_begins
	runs_smooth = true


func goes_far() -> bool:
	return true


func is_falling() -> bool:
	return true


func soon_at(_seconds: float) -> Vector3:
	return lands_about()


func land_changed(by: Vector3) -> void:
	super(by)
	_trails.shift(by)


func _begin() -> void:
	_pose = motion.given
	_outfit.put_on(figure, SkiOutfit.Kind.JACKET)
	# One step further down: the outfit hides every other mesh on the figure itself.
	_wings.add_child(_cloth)
	figure.add_child(_wings)
	_query.exclude = [player.get_rid()]
	var flat: Vector3 = level(player.velocity)
	yaw = atan2(-flat.x, -flat.z) if flat.length() > 1.0 else figure.global_rotation.y
	pace = maxf(player.velocity.length(), 16.0)
	dip = 0.7
	_rig_follow = Vector2(float(rig.get("follow_speed")), float(rig.get("follow_height")))
	camera_waits = 0.35
	camera_follow = 4.0
	player.floor_snap_length = 0.0
	_hud.of = func() -> float: return player.velocity.length()
	_hud.more = func() -> String: return SpeedHud.over_sea(player.global_position.y)
	add_child(_hud)
	add_child(PlaceNames.new())
	add_child(_near_hud)
	add_child(_trails)
	for one: Array in [[_wind, &"piste_wind"], [_flap, &"wing_flap"]]:
		var voice: AudioStreamPlayer = one[0]
		voice.stream = Sounds.load_sound(one[1], true)
		voice.volume_linear = 0.0
		voice.bus = Sounds.NEAR
		add_child(voice)
		voice.play(randf())
	did.emit(&"flies")
	_spread(1.0)
	stand_ready()
	if begins == State.FALLS:
		_can_fall = true
		_fall_again()
	elif begins == State.HANGS:
		_open()
	elif begins == State.TUMBLES:
		_crash(player.velocity, Vector3.UP, 6.0)


func _end() -> void:
	PlaceEnd.stop_at(player)
	_outfit.take_off()
	_wings.queue_free()
	if _chute != null:
		_chute.queue_free()
	rig.set("follow_speed", _rig_follow.x)
	rig.set("follow_height", _rig_follow.y)
	rig.set("roll", 0.0)
	figure.transform = Transform3D(Basis(Vector3.UP, yaw - player.global_rotation.y), Vector3.ZERO)


func _advance(delta: float) -> void:
	_time += delta
	_outfit.keep_on()
	# Zero and place may have changed since the last step.
	shape = Journey.stream.land_now() if Journey.stream.is_away() else TerrainShape.shared()
	PlaceEnd.pass_through(player, player.velocity, 1.2)
	match state:
		State.FLIES:
			_fly(delta)
		State.HANGS:
			_hang(delta)
		State.TUMBLES:
			_tumble(delta)
		State.FALLS:
			_fall(delta)
	if player == null or player.other_way != self:
		return
	_look(delta)
	_hear(delta)
	survival.effort = 0.1


# --- With the wings --------------------------------------------------------------------

func _fly(delta: float) -> void:
	var push: Vector2 = stick()
	_feel(delta)
	if Input.is_action_just_pressed(&"roll") and _trick <= 0.0:
		_trick = 1.0
		_trick_side = signf(push.x) if absf(push.x) > 0.1 else 1.0
		pace += 3.0
		did.emit(&"rolled")
	_trick = maxf(_trick - delta / TRICK, 0.0)
	if kind == Kind.GLIDE:
		_glide(push, delta)
	else:
		_dive(push, delta)
	bank = lerpf(bank, -push.x * 0.95, 1.0 - exp(-5.0 * delta))
	yaw = wrapf(yaw + bank / 0.95 * (glide_turn if kind == Kind.GLIDE else dive_turn) * delta, -PI, PI)
	var wanted: Vector3 = (heading(yaw) * cos(dip) + Vector3.DOWN * sin(dip)) * pace
	player.velocity = wanted
	player.move_and_slide()
	_lie(delta)
	if _time > 0.5 and (Input.is_action_just_pressed(&"jump") or _must_open()):
		_open()
		return
	if _can_fall and _time > 0.3 and Input.is_action_just_pressed(&"use"):
		_fall_again()
		return
	if player.get_slide_collision_count() > 0:
		_touch(wanted)


## The stick chooses how one flies, and it flies so at once.
func _glide(push: Vector2, delta: float) -> void:
	var goal_dip: float = _three(glide_dip, push.y)
	var keeps_off: float = _three(glide_keeps_off, push.y)
	var goal_pace: float = _three(glide_pace, push.y) + near_gives * _nearness()
	# Keeps off the slope by itself, unless the slope is a wall.
	for ahead: float in [0.45, 0.9]:
		var flat: float = pace * cos(dip) * ahead
		var there: Vector3 = player.global_position + heading(yaw) * flat
		var room: float = player.global_position.y - keeps_off - shape.height_at(there.x, there.z)
		goal_dip = minf(goal_dip, maxf(atan2(room, flat), -0.45))
	dip = lerpf(dip, goal_dip, 1.0 - exp(-(3.4 if goal_dip < dip else 2.2) * delta))
	pace = maxf(lerpf(pace, goal_pace, 1.0 - exp(-1.3 * delta)), pace - air_brakes * delta)


## Height becomes speed, speed becomes height.
func _dive(push: Vector2, delta: float) -> void:
	var goal: float = lerpf(dive_level, dive_most, push.y) if push.y > 0.0 else lerpf(dive_level, -climb_most, -push.y)
	# Without speed the wings carry nothing: the nose sinks, softly.
	goal = maxf(goal, lerpf(0.75, -climb_most, smoothstep(needs * 0.75, needs * 1.5, pace)))
	dip = lerpf(dip, goal, 1.0 - exp(-lerpf(1.6, 3.2, smoothstep(12.0, 40.0, pace)) * delta))
	var held: float = drag * (1.0 - 0.4 * _nearness()) * (1.0 + 0.35 * absf(bank))
	pace += maxf(pull * sin(dip) - held * pace * pace, -air_brakes) * delta
	pace = clampf(pace, 9.0, maxf(fastest, pace - air_brakes * delta))


# --- Free fall -------------------------------------------------------------------------

func _fall_again() -> void:
	state = State.FALLS
	_time = 0.0
	streak = 0.0
	_trick = 0.0
	_cloth.visible = false
	_trails.on = false
	_near_hud.show_state(0.0, 0.0)
	camera_waits = 2.0
	camera_follow = 1.8
	Prompt.hints([[&"use", tr("air.wings")], [&"jump", tr("air.chute")]], 7.0)
	did.emit(&"falls")


func _spread_wings() -> void:
	state = State.FLIES
	_time = 0.0
	_cloth.visible = true
	_trails.on = true
	camera_waits = 0.35
	camera_follow = 4.0
	pace = maxf(player.velocity.length(), 16.0)
	# On from just how one falls: out of the depth it swings into the glide.
	dip = asin(clampf(-player.velocity.y / pace, -1.0, 1.0))
	var flat: Vector3 = level(player.velocity)
	if flat.length() > 8.0:
		yaw = atan2(-flat.x, -flat.z)
	SkillSounds.play(self, &"chute_open", player.global_position, -4.0, 1.5)
	Rumble.hit(0.3)
	Prompt.hints([[&"use", tr("air.fold")], [&"jump", tr("air.chute")]], 7.0)
	did.emit(&"spread")


func _fall(delta: float) -> void:
	var push: Vector2 = stick()
	bank = lerpf(bank, -push.x * 0.6, 1.0 - exp(-4.0 * delta))
	yaw = wrapf(yaw + bank / 0.6 * fall_turn * delta, -PI, PI)
	var flat: Vector3 = level(player.velocity)
	var goal: Vector3 = heading(yaw) * _three(fall_pace, push.y)
	# What the craft gave along goes slowly, what the stick asks for comes softly.
	flat = flat.move_toward(goal, minf(air_brakes, 5.0 + flat.distance_to(goal) * 0.8) * delta)
	var sink: float = -player.velocity.y
	var most: float = _three(fall_sink, push.y)
	sink += (9.8 * (1.0 - sink * absf(sink) / (most * most)) if sink < most else -minf(fall_brakes, (sink - most) * 1.2)) * delta
	var wanted: Vector3 = flat + Vector3.DOWN * sink
	player.velocity = wanted
	pace = wanted.length()
	player.move_and_slide()
	_lie(delta)
	if _time > 0.3 and (Input.is_action_just_pressed(&"jump") or _ground_comes(wanted)):
		_open()
	elif _time > 0.3 and Input.is_action_just_pressed(&"use"):
		_spread_wings()
	elif player.get_slide_collision_count() > 0:
		_touch(wanted)


## About there the feet will touch if nobody steers: for whoever builds the place below. After a jet that is up to
## 1300 metres further on than where one got out. Falls and hangs by the same rules as the real one, in big steps.
func lands_about() -> Vector3:
	var at: Vector3 = player.global_position
	var flat: Vector3 = level(player.velocity)
	var ahead: Vector3 = heading(yaw)
	if state == State.FLIES:
		# With wings one mostly steers: the air takes the speed evenly, unless the land comes first.
		var over: float = maxf(at.y - shape.height_at(at.x, at.z), 0.0)
		var seconds: float = minf(flat.length() / air_brakes, over / 40.0 + 2.0)
		var far: float = (flat.length() - air_brakes * seconds * 0.5) * seconds + over / tan(glide_dip.y)
		return at + (flat.normalized() if flat.length() > 1.0 else ahead) * far
	var sink: float = -player.velocity.y
	var hangs: bool = state != State.FALLS
	for i: int in GUESS_MOST:
		if at.y <= maxf(shape.height_at(at.x, at.z), shape.water_level_at(at.x, at.z)):
			break
		if hangs:
			var goal: Vector3 = ahead * hang_pace.y
			var away: float = flat.distance_to(goal)
			flat = flat.move_toward(goal, minf(away * (1.0 - exp(-2.6 * GUESS_STEP)), hang_brakes * GUESS_STEP))
			sink = move_toward(sink, hang_sink.y, minf(absf(sink - hang_sink.y) * (1.0 - exp(-4.5 * GUESS_STEP)), hang_brakes * GUESS_STEP))
		else:
			var goal: Vector3 = ahead * fall_pace.y
			flat = flat.move_toward(goal, minf(air_brakes, 5.0 + flat.distance_to(goal) * 0.8) * GUESS_STEP)
			sink += (9.8 * (1.0 - sink * absf(sink) / (fall_sink.y * fall_sink.y)) if sink < fall_sink.y else -minf(fall_brakes, (sink - fall_sink.y) * 1.2)) * GUESS_STEP
			hangs = _ground_comes(flat + Vector3.DOWN * sink, at)
		at += (flat + Vector3.DOWN * sink) * GUESS_STEP
	return at


## Below, or where one gets in the next moments.
func _ground_comes(goes: Vector3, from: Vector3 = player.global_position) -> bool:
	var least: float = fall_opens.y + maxf(-goes.y, 0.0) * fall_opens.x
	for ahead: float in [0.0, 0.7, 1.4]:
		var there: Vector3 = from + level(goes) * ahead
		if there.y - maxf(shape.height_at(there.x, there.z), shape.water_level_at(there.x, there.z)) < least:
			return true
	return false


func _nearness() -> float:
	return clampf(1.0 - (clear - 1.5) / (near - 1.5), 0.0, 1.0) if _time > 1.2 else 0.0


## How near is the rock, on all sides?
func _feel(delta: float) -> void:
	var heart: Vector3 = player.global_position + Vector3.UP * HEART
	var turn := Basis(Vector3.UP, yaw)
	clear = 99.0
	for way: Vector3 in FEELERS:
		_query.from = heart
		_query.to = heart + turn * way.normalized() * (near + 1.0)
		var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(_query)
		if not hit.is_empty():
			clear = minf(clear, heart.distance_to(hit.position))
	var share: float = _nearness()
	if share > 0.0:
		var gain: float = pace * (0.25 + share) * delta
		streak += gain
		points += gain
		_away = 0.0
	else:
		_away += delta
		if _away > 0.7 and streak > 0.0:
			if streak > 15.0:
				skimmed.emit(int(streak))
			streak = 0.0
	_near_hud.show_state(share, streak)


## Level ground is coming: time for the parachute.
func _must_open() -> bool:
	var here: Vector3 = player.global_position
	var under: float = shape.height_at(here.x, here.z)
	if here.y - under > opens_at:
		return false
	for way: Vector2 in [Vector2(0, 25), Vector2(0, 50), Vector2(0, 90), Vector2(-25, 10), Vector2(25, 10)]:
		var there: Vector3 = here + Basis(Vector3.UP, yaw) * Vector3(way.x, 0, -way.y)
		if absf(shape.height_at(there.x, there.z) - under) > way.length() * 0.16:
			return false
	return true


func _touch(wanted: Vector3) -> void:
	var hard: float = 0.0
	var out := Vector3.UP
	for i: int in player.get_slide_collision_count():
		var normal: Vector3 = player.get_slide_collision(i).get_normal()
		if -wanted.dot(normal) > hard:
			hard = -wanted.dot(normal)
			out = normal
	if hard > (bears.x if kind == Kind.GLIDE else bears.y):
		_crash(wanted, out, hard)
		return
	if hard < 0.5:
		return
	# A graze: thrown off a little, with less speed.
	var goes: Vector3 = wanted + out * (hard + 3.0)
	pace = goes.length() * 0.93
	dip = asin(clampf(-goes.normalized().y, -1.0, 1.0))
	var flat: Vector3 = level(goes)
	if flat.length() > 1.0:
		yaw = atan2(-flat.x, -flat.z)
	SkillSounds.play(self, &"land_dirt", player.global_position, -2.0, 1.2)
	Rumble.hit(0.35)
	did.emit(&"grazed")


# --- Under the parachute ---------------------------------------------------------------

func _open() -> void:
	state = State.HANGS
	_time = 0.0
	_chute = Parachute.new()
	Smooth.carry(_chute)
	add_child(_chute)
	_chute.global_position = player.global_position + Vector3.UP * 1.45
	Smooth.jump(_chute)
	_cloth.visible = false
	_near_hud.show_state(0.0, 0.0)
	_trails.on = false
	_swing = 0.9
	SkillSounds.play(self, &"chute_open", player.global_position + Vector3.UP * 4.0, 4.0)
	Rumble.hit(0.5)
	did.emit(&"opened")


func _hang(delta: float) -> void:
	var push: Vector2 = stick()
	bank = lerpf(bank, -push.x * 0.5, 1.0 - exp(-3.0 * delta))
	yaw = wrapf(yaw + bank * 2.6 * delta, -PI, PI)
	var goal: Vector3 = heading(yaw) * _three(hang_pace, push.y)
	var sink: float = _three(hang_sink, push.y)
	var under: Dictionary = ground_under(player.global_position, 0.5, 4.0)
	if not under.is_empty():
		# The last metres are always soft.
		sink = minf(sink, 1.6)
	var share: float = 1.0 - exp(-2.6 * delta)
	var before: Vector3 = level(player.velocity)
	var flat: Vector3 = before.move_toward(goal, minf(before.distance_to(goal) * share, hang_brakes * delta))
	player.velocity = Vector3(flat.x, move_toward(player.velocity.y, -sink, minf(absf(player.velocity.y + sink) * (1.0 - exp(-4.5 * delta)), hang_brakes * delta)), flat.z)
	pace = player.velocity.length()
	player.move_and_slide()
	_dangle(delta)
	var here: Vector3 = player.global_position
	var wet: bool = shape.water_level_at(here.x, here.z) > here.y and shape.water_depth_at(here.x, here.z) > 0.6
	var ground: Dictionary = ground_under(here, 0.5, 0.25)
	# On a ridge or between two rocks nothing below is level, and still one hangs there no longer.
	var rests: bool = player.get_slide_collision_count() > 0 and player.get_real_velocity().y > -0.3
	_rested = _rested + delta if rests else 0.0
	if wet or not ground.is_empty() and ground.normal.y > 0.7 or _rested > hang_rests:
		_land()


func _land() -> void:
	var goes: Vector3 = level(player.velocity).limit_length(4.0)
	SkillSounds.play(self, &"land_dirt", player.global_position, 0.0)
	_leave_chute()
	did.emit(&"landed")
	landed.emit()
	player.on_foot()
	player.velocity = goes


## The canopy sinks down behind and is gone.
func _leave_chute() -> void:
	var left: Parachute = _chute
	_chute = null
	left.reparent(player.get_parent())
	Smooth.off(left)
	var falls: Tween = left.create_tween().set_parallel()
	falls.tween_property(left, ^"position", left.position + Basis(Vector3.UP, yaw) * Vector3(0, -5.2, 2.5), 1.3).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	falls.tween_property(left, ^"rotation:x", 1.1, 1.3)
	falls.chain().tween_property(left, ^"visible", false, 0.6)
	falls.chain().tween_callback(left.queue_free)


# --- Too hard --------------------------------------------------------------------------

func _crash(wanted: Vector3, out: Vector3, hard: float) -> void:
	state = State.TUMBLES
	_time = 0.0
	streak = 0.0
	_near_hud.show_state(0.0, 0.0)
	_cloth.visible = false
	_trails.on = false
	player.velocity = (wanted + out * hard * 1.35) * 0.5 + Vector3.UP * 3.0
	_spin = Vector3(randf_range(7.0, 11.0), randf_range(-3.0, 3.0), randf_range(-5.0, 5.0))
	SkillSounds.play(self, &"fight_thud", player.global_position, 6.0, 0.6)
	SkillSounds.play(self, &"land_dirt", player.global_position, 4.0, 0.7)
	Rumble.hit(1.0)
	did.emit(&"crashed")


func _tumble(delta: float) -> void:
	player.velocity.y -= 16.0 * delta
	var before: Vector3 = player.velocity
	player.move_and_slide()
	if player.get_slide_collision_count() > 0:
		player.velocity = before.bounce(player.get_slide_collision(0).get_normal()) * 0.45
		SkillSounds.play(self, &"land_dirt", player.global_position, -2.0, 0.8)
	var heart: Vector3 = player.global_position + Vector3.UP * HEART * 0.7
	figure.global_transform = Transform3D(Basis.from_euler(_spin * delta) * figure.global_basis.orthonormalized(), Vector3.ZERO)
	figure.global_position = heart - figure.global_basis.y * 0.92
	_curl_up()
	if _time > tumble_seconds:
		state = State.HANGS if _chute != null else State.FLIES
		crashed.emit()
		if player != null and player.other_way == self:
			# Nobody puts them back: they stay where they fell.
			player.on_foot()


# --- Figure ----------------------------------------------------------------------------

## Face down, arms and legs spread; the whole figure turns round its middle.
func _lie(delta: float) -> void:
	_spread(1.0 - exp(-8.0 * delta))
	var rolls: float = bank + TAU * smoothstep(0.0, 1.0, 1.0 - _trick) * -_trick_side * (1.0 if _trick > 0.0 else 0.0)
	var falls: bool = state == State.FALLS
	# Falling one lies flat on the air; forward the head goes down.
	var tips: float = 0.10 + maxf(stick().y, 0.0) * 0.55 if falls else dip * 0.85 - 0.20
	_tips = lerpf(_tips, tips, 1.0 - exp(-7.0 * delta))
	var turn: Basis = Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, rolls) * Basis(Vector3.RIGHT, -PI * 0.5 - _tips)
	figure.global_transform = Transform3D(turn, player.global_position + Vector3.UP * HEART - turn * Vector3(0, 0.95, 0))
	_cloth.set_instance_shader_parameter(&"flutter", 0.3 + pace * 0.035)
	_trails.follow([figure.global_transform * (WingCloth.HAND * Vector3(-1, 1, 1)), figure.global_transform * WingCloth.HAND], smoothstep(22.0, 42.0, pace))


func _spread(share: float) -> void:
	_pose.hips = _pose.hips.lerp(Vector3(0, 0.92, 0), share)
	_pose.turn = Quaternion.IDENTITY
	_pose.curl = -8.0
	_pose.head = -34.0
	_pose.look = bank * 0.4
	_pose.twist = 0.0
	_pose.closed = 0.75
	var push: float = clampf(bank, -1.0, 1.0) * 0.06
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		_pose.ankles[i] = _pose.ankles[i].lerp(Vector3(side * 0.33, 0.12, 0.04), share)
		_pose.tilts[i] = -0.9
		_pose.yaws[i] = 0.0
		_pose.toes[i] = 0.0
		_pose.hands[i] = _pose.hands[i].lerp(WingCloth.HAND * Vector3(side, 1, 1) + Vector3(0, push * side, 0), share)
		_pose.elbows[i] = Vector3(0.0, 0.2, 1.0)
		if state == State.FALLS:
			# Arms bent beside the head, shins in the wind.
			var shakes: float = sin(_time * 9.0 + i * 1.7) * 0.012
			_pose.hands[i] = _pose.hands[i].lerp(Vector3(side * 0.50, 1.66 + push * side + shakes, 0.10), share)
			_pose.elbows[i] = Vector3(side, -0.2, 0.3)
			_pose.ankles[i] = _pose.ankles[i].lerp(Vector3(side * 0.24, 0.24 + shakes, 0.26), share)


func _dangle(delta: float) -> void:
	_swing = lerpf(_swing, 0.0, 1.0 - exp(-2.2 * delta))
	var turn: Basis = Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, bank * 0.7) * Basis(Vector3.RIGHT, _swing * cos(_time * 4.5) * 0.6)
	var share: float = 1.0 - exp(-7.0 * delta)
	# Swings below the canopy.
	var shoulders: Vector3 = player.global_position + Vector3.UP * 1.45
	figure.global_transform = Transform3D(turn, shoulders - turn * Vector3(0, 1.45, 0))
	_chute.global_position = shoulders
	_chute.global_basis = Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, bank)
	var near_ground: float = 1.0 if not ground_under(player.global_position, 0.2, 3.0).is_empty() else 0.0
	_pose.hips = _pose.hips.lerp(Vector3(0, 0.90, 0.02), share)
	_pose.curl = 4.0
	_pose.head = 6.0
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var pulls: float = maxf(-bank * side, 0.0) * 0.7 + maxf(-stick().y, 0.0) * 0.4
		_pose.ankles[i] = _pose.ankles[i].lerp(Vector3(side * 0.12, 0.13, -0.12 - 0.18 * near_ground + 0.08 * side), share)
		_pose.tilts[i] = -0.35 * (1.0 - near_ground)
		_pose.hands[i] = _pose.hands[i].lerp(Vector3(side * 0.27, 1.86 - pulls, -0.10), share)
		_pose.elbows[i] = Vector3(side, -0.4, -0.2)
	_pose.closed = 0.95


func _curl_up() -> void:
	_pose.hips = Vector3(0, 0.92, 0)
	_pose.curl = 34.0
	_pose.head = 25.0
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		_pose.ankles[i] = Vector3(side * 0.16, 0.36, 0.10 + 0.1 * side)
		_pose.hands[i] = Vector3(side * 0.24, 1.35, -0.30)


# --- Camera and ear --------------------------------------------------------------------

func _look(delta: float) -> void:
	if state == State.FALLS:
		ease_camera(delta, &"extra_distance", 1.6, 2.0)
		ease_camera(delta, &"rush", 10.0 * smoothstep(20.0, 60.0, pace), 2.0)
		rig.set("follow_speed", _rig_follow.x + pace * 2.2)
		rig.set("follow_height", _rig_follow.y + pace * 2.2)
		ease_camera(delta, &"roll", 0.0, 3.0)
		lead_camera(delta, yaw, -0.62, 1.0)
		return
	var fast: float = smoothstep(15.0, 48.0, pace) if state == State.FLIES else 0.0
	ease_camera(delta, &"extra_distance", 0.9 - 0.4 * fast if state == State.FLIES else 6.0, 3.0)
	ease_camera(delta, &"rush", 24.0 * fast + 3.0 * _nearness(), 6.0)
	rig.set("follow_speed", _rig_follow.x + pace * 2.2)
	rig.set("follow_height", _rig_follow.y + pace * 2.2)
	ease_camera(delta, &"roll", bank * 0.12 if state == State.FLIES else 0.0, 3.0)
	if state != State.TUMBLES:
		lead_camera(delta, yaw, -dip * 0.72 + 0.02 if state == State.FLIES else -0.10, 1.0)


func _hear(delta: float) -> void:
	var fast: float = clampf(pace / 45.0, 0.0, 1.15)
	var loud: float = pow(fast, 1.4) * (1.0 + 0.5 * _nearness()) if state in [State.FLIES, State.FALLS] else 0.12
	var soft: float = 1.0 - exp(-6.0 * delta)
	_wind.volume_linear = lerpf(_wind.volume_linear, clampf(loud, 0.0, 1.3), soft)
	_wind.pitch_scale = lerpf(0.70, 1.45, fast) * (1.0 + 0.12 * _nearness())
	_flap.volume_linear = lerpf(_flap.volume_linear, (0.10 + 0.30 * fast) if state == State.FLIES else 0.06, soft)
	_flap.pitch_scale = lerpf(0.8, 1.35, fast)


## back, middle, forward for a stick from -1 to 1.
static func _three(of: Vector3, push: float) -> float:
	return lerpf(of.y, of.z, push) if push > 0.0 else lerpf(of.y, of.x, -push)
