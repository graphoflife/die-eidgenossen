class_name Fishing
extends Skill
## Hazel rod, horsehair line, a cork float and no reel. Read the water, choose
## the bait, set the float beside the fish, know its bite, then pull, give and
## lean until it is tired.
## Fish: FishKind. Signs on the water: WaterReading. Bites: FishBite. Fight:
## FishFight. Rod, line and float: TackleView.

signal landed(kind: String, kilos: float)
signal lost(how: String)

enum State {READY, SWING, FLY, WAIT, NIBBLE, BITE, FIGHT, SHOW}

@export var shortest_cast: float = 3.6
@export var longest_cast: float = 9.5
## The mark on the water goes out and back in this time.
@export var swing_seconds: float = 3.0
## Seconds until a fish comes: beside one that shows itself, and into empty water.
@export var least_wait: float = 2.5
@export var most_wait: float = 7.0
@export var blind_wait: float = 2.2
## So often a fish comes back after a strike too early.
@export var forgiven: float = 0.7
## Seconds the catch is looked at.
@export var show_seconds: float = 9.0
@export var camera_nearer: float = 0.5

var state: State = State.READY
var fish_kind: FishKind
var kilos: float = 0.0
## Pull on the line: 1 = it is about to break.
var tension: float = 0.0
## Water between player and fish, metres.
var distance: float = 0.0
var catches: Array[String] = []
var kept: int = 0
var bait: FishKind.Bait = FishKind.Bait.WORM
var fight: FishFight
var bite: FishBite
var reading := WaterReading.new()

## Heaviest of each kind since the game began.
static var records: Dictionary = {}

var _tackle := TackleView.new()
var _target := MeshInstance3D.new()
var _catch: FishModel
var _lie: WaterReading.Lie
var _spot := Vector3.ZERO
var _flying := Vector3.ZERO
var _first := Vector3.FORWARD
var _power: float = 0.0
var _time: float = 0.0
var _next: float = 0.0
var _early: int = 0
var _nod: float = 0.0
var _tell: float = 0.0
var _record: bool = false
## Where the view has to go back to after a catch; NAN = nowhere.
var _yaw_back: float = NAN
var _lift := Follower.new(2.2, 0.6)
var _rng := RandomNumberGenerator.new()


func _begin() -> void:
	motion.grip_thick = [0.012, 0.0125]
	_rng.randomize()
	add_child(_tackle)
	add_child(reading)
	_make_target()
	_tackle.put_float(player.global_position)


func hints() -> Array:
	return [[&"use", "hold to swing, let go to cast"], [&"aim", "other bait"], [&"put_away", "put the rod away"]]


func holds_body() -> bool:
	return state != State.READY


func _work(delta: float) -> void:
	_time += delta
	_tell += delta
	player.speed_limit = 1.3 if state == State.READY else 0.0
	hud.bar = -1.0
	var ahead: Vector3 = _ahead()
	if state == State.READY:
		player.facing = NAN
	else:
		var to: Vector3 = _spot - player.global_position
		player.facing = atan2(-to.x, -to.z)
	reading.look(delta, player.global_position, ahead)
	_target.visible = state == State.SWING
	match state:
		State.READY:
			_spot = player.global_position + ahead * 4.0
			if Input.is_action_just_pressed(&"aim"):
				_change_bait()
			elif pressed():
				_go(State.SWING)
		State.SWING:
			_swing()
		State.FLY:
			_fly(delta)
		State.WAIT, State.NIBBLE, State.BITE:
			_wait_for_fish(delta)
		State.FIGHT:
			_fight(delta)
		State.SHOW:
			_admire()
	_place_camera(delta)
	_draw(delta)


func _go(next: State) -> void:
	state = next
	_time = 0.0
	if next == State.READY:
		_lie = null
		if _catch != null:
			_catch.queue_free()
			_catch = null
		if rig.get("frame") != null:
			rig.call("end_frame")
			_yaw_back = _first_yaw()


func _first_yaw() -> float:
	return atan2(-_first.x, -_first.z)


## The camera walks round to see fish and fisherman from the front.
func _show_front() -> void:
	var frame := ViewFrame.new()
	frame.yaw = wrapf(_first_yaw() + PI - 0.5, -PI, PI)
	frame.pitch = -0.12
	frame.distance = 2.1
	frame.aside = 0.25
	rig.set("frame", frame)
	rig.set("frame_soon", true)


func _ahead() -> Vector3:
	var yaw: float = rig.get("yaw")
	return Vector3(-sin(yaw), 0, -cos(yaw))


func _change_bait() -> void:
	bait = ((bait + 1) % 4) as FishKind.Bait
	sound(&"tools/gear", player.global_position + Vector3.UP, -12.0, 1.1)
	Prompt.tell(tr("On the hook: %s") % tr(FishKind.BAIT_NAMES[bait]), 1.8)


# --- Cast -----------------------------------------------------------------------

## The mark wanders out and back while the button is held.
func _swing() -> void:
	_power = 0.5 - 0.5 * cos(TAU * _time / swing_seconds)
	var far: float = lerpf(shortest_cast, longest_cast, _power)
	var aside: float = influence.tremble().x * 4.0
	_spot = _on_water(player.global_position + _ahead().rotated(Vector3.UP, aside) * far)
	_target.global_position = _spot + Vector3.UP * 0.02
	if not held():
		_cast()


func _on_water(at: Vector3) -> Vector3:
	var shape: TerrainShape = TerrainShape.shared()
	return Vector3(at.x, maxf(shape.water_level_at(at.x, at.z), shape.height_at(at.x, at.z)), at.z)


func _cast() -> void:
	var miss: float = 0.12 + influence.unsteady() * 1.4
	_spot = _on_water(_spot + Vector3(_rng.randf_range(-miss, miss), 0, _rng.randf_range(-miss, miss)))
	const SECONDS: float = 0.75
	_tackle.put_float(_tackle.tip())
	_flying = (_spot - _tackle.tip()) / SECONDS + Vector3.UP * 4.9 * SECONDS
	sound(&"arms/swish_light", _tackle.tip(), -10.0, 0.85)
	_go(State.FLY)


func _fly(delta: float) -> void:
	_flying.y -= 9.8 * delta
	_tackle.put_float(_tackle.float_at() + _flying * delta)
	if _time < 0.75:
		return
	_tackle.put_float(_spot)
	if TerrainShape.shared().water_depth_at(_spot.x, _spot.z) < 0.22:
		Lines.say("fish_grass")
		_go(State.READY)
		return
	sound(&"tools/plop", _spot, -9.0, 1.1)
	reading.ring(_spot, 0.5, 1.0)
	WaterRipples.touch(_spot, 0.10, -0.02)
	_early = 0
	if reading.startle(_spot):
		sound(&"tools/plop", _spot, -4.0, 0.9)
		Lines.say("fish_scared")
	_wait_again()


# --- Waiting and biting -----------------------------------------------------------

func _wait_again() -> void:
	_go(State.WAIT)
	_lie = reading.noticed(_spot)
	var dark: float = clampf(Weather.wetness + Weather.rainfall_at(_spot.y), 0.0, 1.0)
	var mood: float
	if _lie != null and _lie.kind.baits[bait] >= 0.3:
		fish_kind = _lie.kind
		mood = 0.5 + 0.5 * _lie.kind.appetite(DayClock.april_hour(), dark) * _lie.kind.baits[bait]
	else:
		# The fish that shows itself does not care for this bait.
		_lie = null
		fish_kind = reading.draw_kind(_spot, bait)
		mood = (0.4 + 0.6 * fish_kind.appetite(DayClock.april_hour(), dark)) / blind_wait
	_next = _rng.randf_range(least_wait, most_wait) / maxf(mood, 0.2)


func _wait_for_fish(_delta: float) -> void:
	if pressed():
		_strike()
		return
	if state == State.WAIT:
		if Input.is_action_just_pressed(&"aim"):
			_tease()
		if _time > _next:
			bite = FishBite.new(fish_kind, _rng)
			_go(State.NIBBLE)
		return
	if bite.plucks(_time - get_process_delta_time(), _time):
		Rumble.bite()
		reading.ring(_spot, 0.32, 1.0)
		WaterRipples.touch(_spot, 0.10, -0.012)
		sound(&"tools/plop", _spot, -6.0 if bite.sits(_time) else -13.0, 0.85 if bite.sits(_time) else 1.2)
	state = State.BITE if bite.sits(_time) else State.NIBBLE
	if bite.over(_time):
		Lines.say("fish_missed")
		if _lie != null:
			reading.drop(_lie)
		_wait_again()


## A little towards oneself: hunters like it, the others do not mind.
func _tease() -> void:
	var to: Vector3 = (player.global_position - _spot) * Vector3(1, 0, 1)
	var next: Vector3 = _spot + to.normalized() * 0.35
	if to.length() < 2.6 or TerrainShape.shared().water_depth_at(next.x, next.z) < 0.22:
		return
	_spot = _on_water(next)
	_nod = 1.0
	reading.ring(_spot, 0.24, 0.7)
	var near: WaterReading.Lie = reading.noticed(_spot)
	if near != _lie:
		_wait_again()
	elif fish_kind.shows in [FishKind.Sign.SHADOW, FishKind.Sign.FRY]:
		_next -= 0.8


func _strike() -> void:
	if state == State.BITE:
		_hook()
	elif state == State.NIBBLE:
		_early += 1
		sound(&"tools/plop", _spot, -7.0, 1.05)
		if _early == 1 and _rng.randf() < forgiven:
			Lines.say("fish_early")
			_go(State.WAIT)
			_next = _rng.randf_range(1.2, 2.6)
		else:
			Lines.say("fish_early")
			if _lie != null:
				reading.drop(_lie)
			_wait_again()
	else:
		_go(State.READY)


func _hook() -> void:
	kilos = _lie.kilos if _lie != null else reading.draw_kilos(fish_kind)
	if _lie != null:
		reading.drop(_lie)
		_lie = null
	_first = ((_spot - player.global_position) * Vector3(1, 0, 1)).normalized()
	distance = Vector2(_spot.x - player.global_position.x, _spot.z - player.global_position.z).length()
	fight = FishFight.new(fish_kind, kilos, distance, bite.firmness(_time), _rng)
	fight.began.connect(_fish_changes)
	sound(&"tools/fish", _spot, -5.0, 1.05)
	_go(State.FIGHT)


# --- Fight ------------------------------------------------------------------------

func _fish_changes(what: FishFight.Mode) -> void:
	match what:
		FishFight.Mode.WARN:
			# Two nods of the rod tip say that something is coming.
			_nod = 1.0
			sound(&"tools/rod_bends", _tackle.tip(), -8.0, 1.1)
		FishFight.Mode.LEAP:
			sound(&"tools/fish", _spot, 1.0, 0.95)
			reading.ring(_spot, 1.0, 1.4)
			WaterRipples.touch(_spot, 0.30, 0.05)
		FishFight.Mode.RUN, FishFight.Mode.DIVE:
			sound(&"tools/fish", _spot, -5.0, 0.85)


func _fight(delta: float) -> void:
	var lean: float = Input.get_axis(&"move_left", &"move_right")
	var ended: FishFight.End = fight.step(delta, held(), lean)
	tension = fight.tension
	distance = fight.distance
	_move_fish(delta)
	hud.bar = tension
	hud.good = Vector2(0.24, minf(fight.kind.mouth, 0.92))
	match ended:
		FishFight.End.LANDED:
			_land()
		FishFight.End.NONE:
			pass
		_:
			var how: String = {FishFight.End.BROKEN: "fish_broken", FishFight.End.SLACK: "fish_slack", FishFight.End.UNHOOKED: "fish_slack", FishFight.End.WEED: "fish_weed"}[ended]
			if ended == FishFight.End.UNHOOKED and fight.mode == FishFight.Mode.LEAP:
				how = "fish_leapt"
			elif ended == FishFight.End.UNHOOKED:
				how = "fish_torn"
			Lines.say(how, 4.5)
			sound(&"tools/fish", _spot, -2.0, 1.0)
			reading.ring(_spot, 1.1, 1.2)
			lost.emit(how)
			_go(State.READY)


func _move_fish(delta: float) -> void:
	var way: Vector3 = _first.rotated(Vector3.UP, -fight.angle)
	var next: Vector3 = player.global_position + way * distance
	var shape: TerrainShape = TerrainShape.shared()
	if shape.water_depth_at(next.x, next.z) > 0.12:
		_spot = Vector3(next.x, shape.water_level_at(next.x, next.z), next.z)
	else:
		# The bank: it turns round, or comes over the last metre.
		if fight.mode == FishFight.Mode.RUN:
			fight.side = -fight.side
			fight.angle += fight.side * delta * 0.8
		_spot = Vector3(next.x, _spot.y, next.z)
	if fight.mode in [FishFight.Mode.RUN, FishFight.Mode.SHAKE] and _tell > 0.22:
		_tell = 0.0
		reading.ring(_spot, 0.45 + 0.1 * minf(kilos, 5.0), 1.0)
		WaterRipples.touch(_spot, 0.16, 0.02 + 0.01 * minf(kilos, 4.0))
		if _rng.randf() < 0.25:
			sound(&"tools/plop", _spot, -7.0, 0.95)


func _land() -> void:
	catches.append(fish_kind.gsw)
	_record = kilos > float(records.get(fish_kind.id, 0.0))
	records[fish_kind.id] = maxf(kilos, records.get(fish_kind.id, 0.0))
	_catch = FishModel.new(fish_kind, kilos)
	_catch.top_level = true
	add_child(_catch)
	_catch.global_position = _spot
	sound(&"tools/fish", _spot, 0.0, 0.9)
	reading.ring(_spot, 0.8, 1.3)
	landed.emit(fish_kind.gsw, kilos)
	_go(State.SHOW)
	_show_front()
	Lines.say("fish_legend" if kilos > fish_kind.legend * 0.8 else "fish_landed", 2.2)
	get_tree().create_timer(2.3).timeout.connect(_name_catch)


func _name_catch() -> void:
	if state != State.SHOW or not is_inside_tree():
		return
	var words: String = "%s, %.1f kg, %d cm" % [tr(fish_kind.english) if Words.is_swiss() else "%s (%s)" % [fish_kind.gsw, fish_kind.english], kilos, roundi(_catch.long * 100.0)]
	if _record and records.size() > 1 or kilos > fish_kind.legend * 0.8:
		words = tr("%s   ·   your best so far") % words
	Prompt.tell(words, show_seconds)
	Prompt.hints([[&"use", "let it swim"], [&"interact", "keep it"]], show_seconds)


func _admire() -> void:
	_catch.alive = maxf(0.75 - _time * 0.22, 0.04 + 0.25 * maxf(sin(_time * 1.3) - 0.8, 0.0) * 5.0)
	if _time < 1.4:
		return
	if Input.is_action_just_pressed(&"interact"):
		kept += 1
		sound(&"tools/gear", player.global_position + Vector3.UP, -8.0, 0.95)
		_go(State.READY)
	elif pressed() or _time > show_seconds + 2.0:
		var at: Vector3 = _on_water(player.global_position + _first * 1.8)
		sound(&"tools/plop", at, -4.0, 0.9)
		reading.ring(at, 0.7, 1.2)
		WaterRipples.touch(at, 0.2, -0.03)
		_go(State.READY)


# --- What one sees -----------------------------------------------------------------

## Small ones hang on the line, big ones lie on both arms.
func _in_arms() -> bool:
	return state == State.SHOW and kilos > 0.7


func _place_camera(delta: float) -> void:
	var goal: float = -camera_nearer * 2.0 if state == State.SHOW else (-camera_nearer if state >= State.WAIT else 0.0)
	rig.set("extra_distance", lerpf(rig.get("extra_distance"), goal, 1.0 - exp(-1.6 * delta)))
	if is_nan(_yaw_back):
		return
	# Back behind him, unless the hand turns the view itself.
	rig.set("yaw", lerp_angle(rig.get("yaw"), _yaw_back, 1.0 - exp(-4.5 * delta)))
	if absf(angle_difference(rig.get("yaw"), _yaw_back)) < 0.03 or float(rig.get("idle")) < 0.1 or state == State.SHOW:
		_yaw_back = NAN


func _end() -> void:
	rig.set("extra_distance", 0.0)
	if rig.get("frame") != null:
		rig.call("end_frame")


func _rod_place(delta: float) -> Transform3D:
	var up: float = 0.62
	var aside: float = 0.0
	match state:
		State.SWING:
			up = lerpf(0.75, 2.1, _power)
		State.FLY:
			up = lerpf(2.1, 0.25, smoothstep(0.0, 0.22, _time))
		State.WAIT, State.NIBBLE, State.BITE:
			up = 0.34
		State.FIGHT:
			up = lerpf(0.62, 1.18, 1.0 if held() else 0.0)
			aside = Input.get_axis(&"move_left", &"move_right") * 0.75
		State.SHOW:
			up = 1.35
	var now: Vector3 = _lift.follow(Vector3(up, aside, 0), delta)
	_nod = maxf(_nod - delta * 1.8, 0.0)
	var way := Vector3(sin(now.y), sin(now.x + 0.06 * sin(_nod * 14.0) * _nod), -cos(now.x)).normalized()
	return Skill.pointing(Vector3(0.12, 1.04, -0.30), way, Vector3.FORWARD)


func _draw(delta: float) -> void:
	var rod: Transform3D = _rod_place(delta)
	var world: Transform3D = out(rod)
	var wave: float = 0.010 * sin(_time * 2.4)
	var hook_at: Vector3 = _tackle.tip() + Vector3.DOWN * 1.1 + figure.global_basis.x * 0.05 * sin(_time * 2.0)
	_tackle.pull = Vector3.DOWN
	_tackle.sag = 0.0
	_tackle.bend = 0.06
	match state:
		State.SWING:
			_tackle.bend = -0.25 * _power
			_tackle.put_float(hook_at)
		State.READY:
			_tackle.put_float(hook_at)
		State.FLY:
			hook_at = _tackle.float_at()
			_tackle.sag = -0.3 * sin(PI * minf(_time / 0.75, 1.0))
		State.WAIT:
			hook_at = _spot + Vector3.UP * (wave - 0.02 * _nod)
			_tackle.sag = 0.22
			_tackle.put_float(hook_at, 0.06 * sin(_time * 1.7))
		State.NIBBLE, State.BITE:
			var across: Vector3 = figure.global_basis.x
			hook_at = _spot + across * bite.drift(_time) + Vector3.UP * (wave - bite.dip(_time))
			_tackle.sag = 0.22 - 0.12 * smoothstep(bite.from, bite.until, _time)
			_tackle.put_float(hook_at, bite.lies(_time))
		State.FIGHT:
			hook_at = _fight_line()
		State.SHOW:
			_show_catch(world, delta)
			return
	if state >= State.WAIT:
		_tackle.pull = (hook_at - world * Vector3(0, _tackle.rod_length, 0)).normalized()
	hold(rod, 0.30, 0.0)
	_tackle.draw(world, hook_at, delta)


func _fight_line() -> Vector3:
	_tackle.bend = 0.12 + tension * 1.05
	_tackle.sag = 0.35 * smoothstep(0.24, 0.12, tension)
	var under: float = 0.14 + 0.10 * tension
	if fight.mode == FishFight.Mode.DIVE:
		under = 0.4
	elif fight.mode == FishFight.Mode.LEAP:
		_leap()
	if fight.mode != FishFight.Mode.LEAP and _catch != null:
		_catch.queue_free()
		_catch = null
		reading.ring(_spot, 1.1, 1.4)
		WaterRipples.touch(_spot, 0.35, -0.06)
		sound(&"tools/fish", _spot, 0.0, 0.9)
	_tackle.put_float(_spot + Vector3.DOWN * under, 0.3, fight.mode != FishFight.Mode.DIVE)
	return _catch.global_position if _catch != null else _spot + Vector3.DOWN * under


## One sees for a moment what one has on the line.
func _leap() -> void:
	if _catch == null:
		_catch = FishModel.new(fish_kind, kilos)
		_catch.top_level = true
		_catch.alive = 1.0
		add_child(_catch)
		_time = 0.0
	var t: float = clampf(_time / 0.85, 0.0, 1.0)
	var way: Vector3 = _first.rotated(Vector3.UP, -fight.angle + PI * 0.5 * -fight.side)
	_catch.global_position = _spot + Vector3.UP * (0.75 * sin(PI * t) - 0.05) + way * (t - 0.5) * 0.9
	_catch.global_basis = Basis(Vector3.UP, atan2(-way.x, -way.z)) * Basis(Vector3.RIGHT, 1.1 * cos(PI * t)) * Basis(Vector3.BACK, 0.7 * sin(_time * 11.0))


func _show_catch(world: Transform3D, delta: float) -> void:
	var come: float = smoothstep(0.0, 0.9, _time)
	if _in_arms():
		# The rod leans on the shoulder of nobody: it lies on the ground.
		var ground: Vector3 = player.global_position + figure.global_basis.x * 0.55 + Vector3.UP * 0.04
		_tackle.bend = 0.0
		_tackle.draw(Skill.pointing(ground + figure.global_basis.z * 0.9, -figure.global_basis.z, Vector3.UP), ground - figure.global_basis.z * 1.9, delta)
		_tackle.put_float(ground - figure.global_basis.z * 1.8, 1.0)
		var wide: float = clampf(_catch.long * 0.24, 0.09, 0.24)
		var middle := Vector3(0.0, 1.10 + 0.02 * sin(_time * 1.6), -0.36)
		var place := Transform3D(Basis(Vector3.UP, PI * 0.5 + 0.12) * Basis(Vector3.BACK, 0.18), middle + Vector3(0, 0.012 + _catch.long * fish_kind.deep * 0.18, -0.035))
		_catch.global_transform = Transform3D(Basis(_catch.global_basis.get_rotation_quaternion().slerp(out(place).basis.get_rotation_quaternion(), come)), _spot.lerp(out(place).origin, come) + Vector3.UP * 0.5 * sin(PI * come))
		motion.grips = [Skill.pointing(middle + Vector3(-wide, 0, 0), Vector3(0.25, 0.1, -1), Vector3.UP), Skill.pointing(middle + Vector3(wide, 0, 0), Vector3(-0.25, 0.1, -1), Vector3.UP)]
		motion.grip_weight = Vector2.ONE * come
		motion.look_at = Vector2(0, -0.45)
		motion.look_weight = come
		return
	var rod: Transform3D = Smooth.seen(figure).affine_inverse() * world
	hold(rod, 0.30, 0.0)
	_tackle.bend = 0.10 + 0.10 * kilos
	var at: Vector3 = Smooth.seen(figure) * (Vector3(0.12, 1.45, -0.95))
	at = _spot.lerp(at, come)
	_tackle.draw(world, at, delta)
	_tackle.put_float(at.lerp(_tackle.tip(), 0.45), 0.1)
	_catch.global_basis = Basis(Vector3.UP, _time * 0.7) * Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, 0.15 * sin(_time * 6.0) * _catch.alive)
	_catch.global_position = at - Vector3.UP * _catch.long * 0.42


func _make_target() -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.17
	ring.outer_radius = 0.20
	ring.rings = 28
	ring.ring_segments = 5
	_target.mesh = ring
	_target.scale.y = 0.25
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color(1.0, 0.96, 0.82, 0.75)
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.render_priority = 3
	_target.material_override = paint
	_target.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_target.top_level = true
	_target.visible = false
	add_child(_target)
