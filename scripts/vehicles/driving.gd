class_name Driving
extends OtherWay
## The player at the wheel of a car or a boat. Forward: gas, back: brake and backwards, left and
## right: steer, run: full speed, jump held in a bend: slide. Interact: in and
## out, also while it moves.

@export var hop_seconds: float = 0.42
@export var fast_view: float = 16.0

enum State {IN, DRIVES, OUT}

var what: Vehicle
var state: State = State.IN

var _pose: GivenPose
var _time: float = 0.0
var _from := Vector3.ZERO
var _hud := SpeedHud.new()
var _lean: float = 0.0


func _init(vehicle: Vehicle) -> void:
	what = vehicle
	runs_smooth = true


func hands_needed() -> int:
	return 2


func hides_figure() -> bool:
	return what.closed and state == State.DRIVES


func goes_far() -> bool:
	return true


func floats() -> bool:
	return what.floats or super()


func room_needed() -> float:
	return 1.7


func carries() -> Array[Node3D]:
	return [what]


func is_steady() -> bool:
	return state == State.DRIVES and not what.flying


var _rig_follow: float = 14.0


func _begin() -> void:
	_pose = motion.given
	_pose.plain()
	_from = what.to_local(player.global_position)
	(player.get_node("Shape") as CollisionShape3D).disabled = true
	rig.call("ignore", what)
	_rig_follow = float(rig.get("follow_speed"))
	what.driver = player
	if what is Car:
		OwnCar.of(player).adopt(what)
	elif what is Aircraft:
		for one: OwnCraft in OwnCraft.all(player):
			if one.is_kind(what):
				one.boarded(what)
	# After the figure has taken its pose, for the sword.
	process_priority = 5
	camera_waits = 0.35
	camera_follow = 4.5
	SkillSounds.play(self, what.sound_in, what.global_position, 0.0)
	SkillSounds.play(self, what.sound_start, what.global_position, 0.0)
	_hud.of = func() -> float: return what.velocity.length()
	add_child(_hud)


func _end() -> void:
	set_process(false)
	_show_sword(true)
	rig.set("follow_speed", _rig_follow)
	what.driver = null
	(player.get_node("Shape") as CollisionShape3D).disabled = false
	figure.rotation = Vector3(0, what.heading(), 0)
	figure.position = Vector3.ZERO


func _advance(delta: float) -> void:
	_time += delta
	match state:
		State.IN:
			_ask()
			_hop(clampf(_time / hop_seconds, 0.0, 1.0))
			if _time >= hop_seconds:
				state = State.DRIVES
				_time = 0.0
				did.emit(&"got_in")
		State.DRIVES:
			_ask()
			_sit(1.0)
			_wave_wheel(delta)
			if Input.is_action_just_pressed(&"interact") and _time > 0.15 and not Talking.has_button():
				_leave()
		State.OUT:
			what.gas = 0.0
			what.brake = 0.2
			_hop(clampf(1.0 - _time / hop_seconds, 0.0, 1.0))
			if _time >= hop_seconds:
				_step_out()
				return
	if what.in_water():
		_swim_out()
		return
	player.velocity = what.velocity
	_look(delta)
	survival.effort = 0.1


## Sword and scabbard are put away while one drives: there is no room for them.
func _process(_delta: float) -> void:
	_show_sword(false)


func _show_sword(on: bool) -> void:
	(figure.get("_bones") as Skeleton3D).set_bone_pose_scale(FigureRig.SWORD, Vector3.ONE * (1.0 if on else 0.001))


func _ask() -> void:
	var push: Vector2 = stick()
	var pulls: float = Input.get_action_strength(&"use") if Device.kind == Device.Kind.PAD else 0.0
	var brakes: float = Input.get_action_strength(&"aim") if Device.kind == Device.Kind.PAD else 0.0
	what.steer = clampf(push.x * 1.15, -1.0, 1.0)
	# In a bend the stick lies aside: still full gas.
	var ahead: float = 0.0 if absf(push.y) < 0.2 else signf(push.y) * minf(push.length() * 1.1, 1.0)
	what.gas = maxf(maxf(ahead, 0.0), pulls)
	what.brake = maxf(maxf(-ahead, 0.0), brakes)
	what.full = Input.is_action_pressed(&"run") or pulls > 0.6
	what.slide = Input.is_action_pressed(&"jump")


func _look(delta: float) -> void:
	var pace: float = absf(what.speed)
	var fast: float = smoothstep(8.0, what.fastest, pace)
	ease_camera(delta, &"extra_distance", what.camera_far - 0.35 * fast, 3.0)
	ease_camera(delta, &"lower", what.camera_low, 3.0)
	rig.set("rush", fast_view * fast)
	# Never left behind, however fast.
	rig.set("follow_speed", _rig_follow + pace * 1.6)
	if pace > 1.5:
		# In a slide the camera looks where it goes, not where the nose points.
		var goes: Vector3 = what.velocity
		var way: float = atan2(-goes.x, -goes.z) if what.speed > 3.0 else what.heading()
		lead_camera(delta, lerp_angle(what.heading(), way, 0.6), -0.13, 1.0)


# --- In and out ----------------------------------------------------------------------

func _leave() -> void:
	for spot: Vector3 in what.ways_out:
		if can_stand(what.global_transform * spot, 1.2, 3.0, what):
			_from = spot
			state = State.OUT
			_time = 0.0
			return
	_from = Vector3(0, 1.2, 0.3) if not what.floats else Vector3(-1.7, 0.2, 0.4)
	state = State.OUT
	_time = 0.0


## The lake is no road: one floats up, and the whistle brings the car ashore.
func _swim_out() -> void:
	did.emit(&"sank")
	player.on_foot()
	player.global_position = what.global_position + Vector3.UP * 1.5
	player.velocity = Vector3.UP


func _step_out() -> void:
	var spot: Vector3 = what.global_transform * _from
	var hit: Dictionary = ground_under(spot, 1.2, 3.0)
	var going: Vector3 = level(what.velocity) * 0.5
	SkillSounds.play(self, what.sound_in, spot, -3.0, 0.9)
	did.emit(&"got_out")
	player.on_foot()
	var lands: Vector3 = hit.position if not hit.is_empty() else spot
	if what.floats:
		# Into the water, not onto its bed.
		lands.y = maxf(lands.y, shape.water_level_at(spot.x, spot.z) - 0.9)
	player.global_position = lands + Vector3.UP * 0.05
	player.velocity = going


## Over the door in one swing. share: 0 = beside the what, 1 = in the seat.
func _hop(share: float) -> void:
	_sit(smoothstep(0.0, 1.0, share))


# --- Figure --------------------------------------------------------------------------

## The figure lives in the space of the body, which nods and leans on its springs.
func _place() -> void:
	player.global_position = what.global_position
	figure.global_transform = what.seat_space()


func _sit(share: float) -> void:
	_place()
	var over: float = sin(PI * share)
	var stood := Vector3(_from.x, _from.y + 0.92, _from.z)
	_pose.hips = stood.lerp(what.seat, share) + Vector3.UP * 0.55 * over
	_pose.turn = Quaternion(Vector3.BACK, _lean * 0.5) * Quaternion(Vector3.RIGHT, lerpf(0.0, 0.26, share) - 0.5 * over)
	_pose.curl = lerpf(4.0, 6.0, share) + 14.0 * over
	_pose.head = lerpf(0.0, -4.0, share)
	_pose.look = -what.steer * 0.35 * share
	_pose.twist = 0.0
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var beside := Vector3(_from.x + side * 0.1, _from.y + 0.09, _from.z)
		_pose.ankles[i] = beside.lerp(what.feet + Vector3(0.05 if i == 0 else 0.13, 0, 0.0), share) + Vector3.UP * 0.62 * over
		_pose.tilts[i] = lerpf(0.0, 0.75, share)
		_pose.yaws[i] = 0.0
		_pose.toes[i] = 0.0
		var wheel: Vector3 = what.on_wheel(side)
		_pose.hands[i] = Vector3(_from.x + side * 0.3, _from.y + 0.95, _from.z - 0.2).lerp(wheel, share) + Vector3.UP * 0.4 * over
		_pose.elbows[i] = Vector3(side * 0.30, -1.0, 0.25)
	_pose.closed = lerpf(0.3, 0.9, share)


func _wave_wheel(delta: float) -> void:
	_lean = lerpf(_lean, -what.steer * 0.12 * smoothstep(2.0, 14.0, absf(what.speed)), 1.0 - exp(-6.0 * delta))
