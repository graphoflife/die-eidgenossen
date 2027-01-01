class_name AlpineSkiing
extends OtherWay
## Modern skis for any figure on any snow: player.go_by(AlpineSkiing.new(race, outfit)).
## Reads the hands, lets SkiRun do the mechanics and shows the result. It moves
## in _process, not in the physics steps: at 40 m/s the picture would tremble. So
## nothing may be drawn in between here either: runs_smooth stays false, see Smooth.
##   stick left/right or A D   edge the skis, further = tighter
##   right trigger, left mouse or W   crouch in the tuck
##   left trigger, right mouse or S   skis across: brake, drift, stop
##   stick up or W, when slow   skate and push
##   A or Space   tap over an edge: legs up, stay low. Hold and let go: leap
##   Y or F   skis off, when slow

enum State {RIDE, FALLEN, RISING}

@export var vibration: float = 1.0
@export_group("Keyboard")
## Seconds for a full lean with a key, slow and fast; the way back is quicker.
@export var key_seconds: float = 0.16
@export var key_seconds_fast: float = 0.30
## Keys ease the edge off before it breaks out; Shift presses on.
@export var key_help: bool = true
@export_group("Edge")
## A tap keeps the legs up so long, seconds: enough to cross an edge.
@export var tap_seconds: float = 0.36
@export_group("Falling")
@export var slide_most_seconds: float = 3.2
@export var rise_seconds: float = 1.5
## Hitting something faster than this throws the skier, m/s.
@export var crash_speed: float = 5.0
@export_group("Camera")
@export var camera_low: float = 0.42
## Higher = the feet follow every small edge of the ground more exactly.
@export var soles_follow: float = 12.0
@export var camera_back: float = 0.35
@export var camera_back_fast: float = 0.55
## How far it looks into the bend, radians.
@export var look_into: float = 0.24
@export var rush_deg: float = 6.0

var run := SkiRun.new()
var race: bool = true
var state: State = State.RIDE
var state_time: float = 0.0
## Which side the skier lies on.
var fall_side: float = 1.0
var pad: bool = false
## Blow of the last landing, dies away, 0-1.
var knock: float = 0.0
## A course may give more or less hold than the snow itself, 1 = as it is.
var grip: float = 1.0
## Skis lie in the snow somewhere behind.
var skis_off: float = 0.0

var gear: PisteGear
var outfit := SkiOutfit.new()
var pose: AlpinePose
var effects: AlpineEffects

var _outfit_kind: SkiOutfit.Kind
var _steer: float = 0.0
var _ease: float = 1.0
var _pressed: float = 0.0
var _tap_left: float = 0.0
var _was_held: bool = false
var _set_at := Vector3.INF
var _sole: float = NAN
var _set_speed := Vector3.ZERO
var _deck: Dictionary = {}
var _rig_before: Dictionary = {}
var _buzz: float = 0.0
var _device: int = 0
var _said_fast: float = 0.0


func _init(p_race: bool = true, p_outfit: SkiOutfit.Kind = SkiOutfit.Kind.RACE) -> void:
	race = p_race
	_outfit_kind = p_outfit
	process_priority = -1
	if not race:
		run.sidecut = 17.0
		run.most_edge = deg_to_rad(50.0)
		run.edge_speed = 12.0
		run.skill = 1.06
		run.hard_landing = 10.5
		run.drag_upright = 0.0058
		run.drag_tuck = 0.0021


func goes_far() -> bool:
	return true


func is_steady() -> bool:
	return state == State.RIDE and not run.flying


func land_changed(by: Vector3) -> void:
	super(by)
	run.shift(by)
	_deck = {}
	if _set_at != Vector3.INF:
		_set_at += by
	effects.jump()


func _begin() -> void:
	pad = not Input.get_connected_joypads().is_empty()
	for id: String in ["follow_speed", "follow_height", "follows_ways", "breathes"]:
		_rig_before[id] = rig.get(id)
	rig.set("follows_ways", false)
	rig.set("breathes", false)
	camera_waits = 0.7
	run.height_of = _height
	run.place(player.global_position, figure.global_rotation.y, player.velocity)
	gear = PisteGear.new(race)
	add_child(gear)
	outfit.put_on(figure, _outfit_kind)
	pose = AlpinePose.new(self)
	effects = AlpineEffects.new()
	effects.way = self
	add_child(effects)
	var hud := SkiHud.new()
	hud.way = self
	add_child(hud)
	_show(0.001)
	stand_ready()


func _end() -> void:
	outfit.take_off()
	for id: String in _rig_before:
		rig.set(id, _rig_before[id])
	rig.set("roll", 0.0)
	if vibration > 0.0:
		Input.stop_joy_vibration(_device)
	player.velocity = level(run.velocity).limit_length(player.run_speed)
	if not is_inside_tree() or player.global_position.distance_to(_set_at) < 2.0:
		player.global_position.y = maxf(player.global_position.y, _height(player.global_position.x, player.global_position.z) + 0.03)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.35:
		pad = true
		_device = event.device
	elif event is InputEventKey or event is InputEventMouseButton:
		pad = false


func _advance(_delta: float) -> void:
	survival.effort = clampf(0.15 + run.pushing * 0.45 + run.climbing * 0.3 + run.tuck * 0.2 + absf(run.tilt) * 0.25, 0.0, 0.9)


func _process(delta: float) -> void:
	if player == null or player.other_way != self:
		return
	delta = minf(delta, 0.1)
	state_time += delta
	knock = maxf(knock - delta * 2.2, 0.0)
	_said_fast = maxf(_said_fast - delta, 0.0)
	_notice_jump()
	if Input.is_action_just_pressed(&"put_away") and state == State.RIDE:
		if run.speed() < 2.5 and not run.flying:
			player.on_foot()
			return
		if _said_fast <= 0.0:
			_said_fast = 2.0
			Prompt.tell(SkiTexts.of("too_fast"))
	if shape.water_level_at(run.body.x, run.body.z) > run.ground + 0.5 and run.height < 1.0:
		player.on_foot()
		return
	_find_deck(delta)
	match state:
		State.RIDE:
			_ride(delta)
		State.FALLEN:
			_slide(delta)
		State.RISING:
			_rise(delta)
	_show(delta)


## Somebody put the player elsewhere, or gave them another speed.
func _notice_jump() -> void:
	if _set_at == Vector3.INF:
		return
	var moved: bool = player.global_position.distance_to(_set_at) > 0.6
	if moved or not player.velocity.is_equal_approx(_set_speed):
		var yaw: float = figure.global_rotation.y
		var fast: Vector3 = player.velocity if not player.velocity.is_equal_approx(_set_speed) else Vector3.ZERO
		if level(fast).length() > 0.7:
			yaw = atan2(-fast.x, -fast.z)
		_deck = {}
		run.place(player.global_position, yaw, fast)
		_enter(State.RIDE)
		skis_off = 0.0
		if moved:
			_sole = NAN
			pose.jump()
			effects.jump()


# --- Hands ---------------------------------------------------------------------------

func _read_hands(delta: float) -> void:
	var s: Vector2 = stick()
	var goal: float = s.x
	if pad:
		_steer = goal
	else:
		var fast: float = smoothstep(8.0, 28.0, run.speed())
		_ease = 1.0
		if key_help and not Input.is_action_pressed(&"run"):
			# Just under the limit, as a good skier feels it.
			_ease = clampf(1.0 - (run.strain - 0.86) * 2.2, 0.35, 1.0)
		goal *= _ease
		var back: bool = absf(goal) < absf(_steer) or signf(goal) != signf(_steer)
		_steer = move_toward(_steer, goal, delta / (0.12 if back else lerpf(key_seconds, key_seconds_fast, fast)))
	run.steer = _steer
	# With keys W and S do everything; on the pad the stick may roll freely up while turning.
	var up: float = maxf(s.y, 0.0)
	run.want_tuck = maxf(Input.get_action_strength(&"use"), 0.0 if pad else up)
	run.want_brake = maxf(Input.get_action_strength(&"aim"), smoothstep(0.75, 0.95, -s.y) if pad else maxf(-s.y, 0.0))
	run.want_push = maxf(up if not pad else smoothstep(0.3, 0.8, up), run.want_tuck)
	_tap_left -= delta
	var holds: bool = Input.is_action_pressed(&"jump")
	if holds and not _was_held:
		_pressed = 0.0
		_tap_left = tap_seconds
		run.absorb = true
	_was_held = holds
	if holds:
		_pressed += delta
	elif run.absorb and _pressed > 0.30:
		run.absorb = false
		run.leap(clampf(_pressed / 0.7, 0.55, 1.0))
	elif _tap_left <= 0.0:
		run.absorb = false


# --- Riding -----------------------------------------------------------------------------

func _ride(delta: float) -> void:
	# After a fall on the spot the skis come back under the feet while one already gets up.
	skis_off = move_toward(skis_off, 0.0, delta * 3.5)
	_read_hands(delta)
	run.skill = lerpf(1.0, survival.speed_factor(), 0.35) * (1.0 if race else 1.06) * grip
	var before: Vector3 = run.body
	run.advance(delta)
	_meet_walls(before)
	if run.landed >= 0.0:
		knock = clampf(run.landed / run.hard_landing, 0.0, 1.0)
		effects.land(run.landed)
		_shake(0.2, 0.9 * knock, 0.16)
		if run.last_air > 0.35:
			did.emit(&"jumped")
		run.landed = -1.0
	if run.fell:
		fall()
		return
	if absf(run.tilt) > 0.35 and run.skidding < 0.5:
		did.emit(&"carved")
	if run.tuck > 0.8 and run.speed() > 14.0:
		did.emit(&"tucked")
	if run.want_brake > 0.5 and run.speed() < 1.0:
		did.emit(&"stopped")


func fall() -> void:
	if state != State.RIDE:
		return
	fall_side = signf(run.edge) if absf(run.edge) > 0.1 else 1.0
	run.flying = false
	_enter(State.FALLEN)
	effects.tumble()
	_shake(0.6, 1.0, 0.35)
	survival.spend(0.05)
	did.emit(&"fell")


## Stands on the skis again at another spot, already gliding.
func put_back(at: Vector3, fast: Vector3) -> void:
	var far: bool = at.distance_to(run.body) > 3.0
	run.recover()
	run.place(at, atan2(-fast.x, -fast.z), fast)
	_enter(State.RIDE)
	_steer = 0.0
	_sole = NAN
	if far:
		skis_off = 0.0
		pose.jump()
		effects.jump()
	_show(0.001)


## Caught by a safety net: soft, but the run is over for a moment.
func catch_in_net(n: Vector3) -> void:
	run.velocity = run.velocity.slide(n) * 0.25 + n * 0.8
	fall()


func _enter(what: State) -> void:
	state = what
	state_time = 0.0


## On the hip down the slope, always over within a few seconds.
func _slide(delta: float) -> void:
	var v: Vector3 = run.velocity
	var at: Vector3 = run.body
	run._feel()
	var n: Vector3 = run.normal
	var up: float = (at.y - run.ground) * n.y
	if up > 0.42:
		v += Vector3.DOWN * SkiRun.G * delta
	else:
		v -= n * minf(v.dot(n), 0.0)
		v -= n * maxf(v.dot(n), 0.0) * 0.5
		var pull: Vector3 = Vector3.DOWN * SkiRun.G
		v += (pull - n * pull.dot(n)) * delta
		# The snow holds a lying body more and more.
		var brake: float = 4.6 + 3.4 * state_time + 9.0 * smoothstep(slide_most_seconds * 0.6, slide_most_seconds, state_time)
		v = v.move_toward(Vector3.ZERO, brake * delta)
	var before: Vector3 = at
	at += v * delta
	run.velocity = v
	run.body = at
	_meet_walls(before)
	at = run.body
	var h: float = _height(at.x, at.z)
	run.body.y = maxf(at.y, h + 0.34) if up > 0.45 else lerpf(at.y, h + 0.34, 1.0 - exp(-12.0 * delta))
	run.body.y = maxf(run.body.y, h + 0.2)
	run.ground = h
	run.height = 0.4
	run.edge = lerpf(run.edge, 0.0, 1.0 - exp(-4.0 * delta))
	run.tilt = run.edge
	run.tuck = 0.0
	run.strain = 0.0
	run.chatter = 0.0
	run.pressure = 1.0
	run.slip = 0.0
	skis_off = move_toward(skis_off, 1.0, delta * 5.0)
	# Whoever slides over a cliff falls first: nobody gets up in the air.
	if up < 0.7 and (state_time > 0.7 and v.length() < 0.6 or state_time > slide_most_seconds + 1.5):
		run.velocity = Vector3.ZERO
		_enter(State.RISING)


func _rise(delta: float) -> void:
	run.velocity = Vector3.ZERO
	# Stand across the slope, so that the skis do not run away.
	var flat: Vector3 = level(run.normal)
	if flat.length() > 0.06:
		var across: float = atan2(-flat.z, flat.x)
		if absf(angle_difference(run.yaw, across)) > PI * 0.5:
			across += PI
		run.yaw = lerp_angle(run.yaw, across, 1.0 - exp(-4.0 * delta))
	skis_off = 1.0 - smoothstep(0.25, 0.8, state_time / rise_seconds)
	if state_time >= rise_seconds:
		run.recover()
		run.place(run.body, run.yaw)
		skis_off = 0.0
		_enter(State.RIDE)
		effects.click()
		did.emit(&"stood_up")


# --- Ground and walls ----------------------------------------------------------------------

## Land, or a bridge or ramp that lies over it.
func _height(x: float, z: float) -> float:
	var h: float = shape.height_at(x, z)
	if not _deck.is_empty():
		var n: Vector3 = _deck.normal
		var p: Vector3 = _deck.position
		h = maxf(h, p.y - (n.x * (x - p.x) + n.z * (z - p.z)) / n.y)
	return h


func _find_deck(delta: float) -> void:
	var there: Vector3 = run.body + run.velocity * delta
	var land: float = shape.height_at(there.x, there.z)
	var hit: Dictionary = ground_under(Vector3(there.x, run.body.y, there.z), 0.1, 2.5)
	_deck = {}
	if not hit.is_empty() and hit.position.y > land + 0.08 and hit.normal.y > 0.75:
		_deck = hit


## The body between knees and head against walls, trees, fences and nets.
func _meet_walls(before: Vector3) -> void:
	var way: Vector3 = run.body - before
	if way.length() < 0.0005:
		return
	var feet_before: Vector3 = before - Vector3.UP * (run.body.y - run.feet().y)
	var from := Transform3D(player.global_basis, feet_before + Vector3.UP * 0.55)
	var hit := KinematicCollision3D.new()
	if not player.test_move(from, way, hit):
		return
	var n: Vector3 = hit.get_normal()
	if n.y > 0.5:
		return
	n = Vector3(n.x, 0, n.z).normalized()
	var into: float = -run.velocity.dot(n)
	if into <= 0.0:
		return
	run.body = before + hit.get_travel() + n * 0.02
	var h: float = _height(run.body.x, run.body.z)
	run.body.y = maxf(run.body.y, h + run.leg_least)
	var thing := hit.get_collider() as Node
	if thing != null and thing.is_in_group(&"ski_net") and into > 2.0:
		catch_in_net(n)
		return
	run.velocity += n * into * (1.15 if into > crash_speed else 1.0)
	if into > crash_speed:
		run.velocity *= 0.35
		knock = 1.0
		effects.land(into)
		fall()


# --- Showing ---------------------------------------------------------------------------------

## The feet as one sees them. The land consists of small flat pieces, and at 100 km/h fifteen edges of them come
## in a second: whoever stood exactly on it would tremble by centimetres. The weight of the skier glides over them
## smoothly, so its speed up and down leads, and the ground only draws the feet softly towards itself.
func _soles(delta: float) -> Vector3:
	var at: Vector3 = run.feet()
	if is_nan(_sole):
		_sole = at.y
	_sole += run.velocity.y * delta
	_sole = clampf(lerpf(_sole, at.y, 1.0 - exp(-soles_follow * delta)), at.y - 0.02, at.y + 0.05)
	return Vector3(at.x, _sole, at.z)


func _show(delta: float) -> void:
	player.global_position = _soles(delta)
	player.velocity = run.velocity
	_set_at = player.global_position
	_set_speed = player.velocity
	figure.global_rotation.y = run.yaw
	outfit.keep_on()
	pose.advance(delta)
	effects.live(delta)
	_look(delta)
	_feel_edges(delta)


func _look(delta: float) -> void:
	var fast: float = smoothstep(4.0, 32.0, run.speed())
	var v: Vector3 = run.velocity
	var flat: float = level(v).length()
	var yaw: float = run.yaw + run.slip
	var pitch: float = -0.10
	if flat > 1.0:
		yaw = atan2(-v.x, -v.z)
		pitch = clampf(atan2(v.y, flat) * 0.62, -0.5, 0.3) - 0.03
	camera_follow = lerpf(2.4, 5.0, fast)
	lead_camera(delta, yaw - run.tilt * look_into, pitch)
	rig.set("extra_distance", camera_back + camera_back_fast * fast)
	rig.set("lower", camera_low + 0.25 * run.tuck)
	rig.set("rush", rush_deg * fast)
	rig.set("roll", lerpf(float(rig.get("roll")), -run.tilt * 0.055, 1.0 - exp(-4.0 * delta)))
	# Never further behind than half a metre more, however fast.
	rig.set("follow_speed", 14.0 + run.speed() * 1.6)
	rig.set("follow_height", 13.0 + run.speed() * 0.4)


## The hand feels the grip: a fine trembling before the edge breaks out.
func _feel_edges(delta: float) -> void:
	_buzz -= delta
	if _buzz > 0.0 or not pad or state != State.RIDE:
		return
	_buzz = 0.05
	var fine: float = run.chatter * 0.55 + run.skidding * 0.25 + run.snow.rough * 0.22 * smoothstep(5.0, 25.0, run.speed()) * (0.0 if run.flying else 1.0)
	var strong: float = 0.30 * smoothstep(1.7, 3.5, run.pressure) + 0.35 * run.skidding
	_shake(fine, strong, 0.09)


func _shake(fine: float, strong: float, seconds: float) -> void:
	if pad and vibration > 0.0 and fine + strong > 0.02:
		Input.start_joy_vibration(_device, clampf(fine * vibration, 0.0, 1.0), clampf(strong * vibration, 0.0, 1.0), seconds)
