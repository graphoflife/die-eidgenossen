class_name Helicopter
extends Aircraft
## The "Bergdohle", a small modern rescue helicopter of our own design, in the
## colours of the alpine chough: dark blue, a yellow beak, coral legs.
## EASY: it goes where one points, stops when one lets go and hangs in the air.
## FEELING: leaning pushes it, it drifts on, and one catches it oneself.
## Roll button: the winch goes down, and up again.

enum Kind {EASY, FEELING}

@export_group("Easy")
## Speed, m/s: usual, with full gas.
@export var easy_pace := Vector2(17.0, 30.0)
@export var easy_back: float = 8.0
@export var easy_answers: float = 1.7
@export var turns: float = 1.35
## Metres per second up and down.
@export var climbs := Vector2(9.0, 7.5)
## High over the land it rises and sinks so many times faster, from and to these metres.
@export var high_up: float = 5.0
@export var high_from := Vector2(150.0, 1500.0)
@export_group("Feeling")
@export var leans: float = 0.50
@export var pushes: float = 15.0
@export var drags: float = 0.24
@export var lifts: float = 11.0
@export var lift_drag: float = 0.9
@export var bears: float = 10.0
@export var sinks_most: float = 7.0
@export_group("The rotor")
@export var starts_in: float = 1.1

var kind: Kind = Kind.EASY
var body := HelicopterBody.new()
var winch: Winch
## 0 = the rotor stands, 1 = it carries.
var turning: float = 0.0

var _goes := Vector3.ZERO
var _turn: float = 0.0
var _floor_y: float = 0.0
var _dust := RotorDust.new()
## Metres below that the eye should see, too: the rope, or whoever waits there.
var _shows: float = 0.0


func _init() -> void:
	super()
	usual = 17.0
	fastest = 34.0
	seat = Vector3(0.36, 1.06, -0.62)
	feet = Vector3(0.30, 0.90, -1.44)
	ways_out = [Vector3(1.8, 0.3, -0.6), Vector3(-1.8, 0.3, -0.6), Vector3(2.4, 0.3, 0.6), Vector3(-2.4, 0.3, 0.6)]
	door_text = "Fly"
	door_radius = 3.4
	camera_far = 6.0
	camera_low = -0.9
	add_child(body)
	for one: Array in [[0.95, 3.0, Vector3(0, 1.42, -0.4)], [0.42, 4.0, Vector3(0, 1.85, 3.1)]]:
		var form := CapsuleShape3D.new()
		form.radius = one[0]
		form.height = one[1]
		var hull := CollisionShape3D.new()
		hull.shape = form
		hull.position = one[2]
		hull.rotation.x = PI * 0.5
		add_child(hull)


func _ready() -> void:
	super()
	add_child(RotorSound.new(self))
	Smooth.off(_dust)
	add_child(_dust)
	winch = Winch.new(self)
	add_child(winch)


func put_at(at: Vector3, yaw: float) -> void:
	super(at, yaw)
	_goes = Vector3.ZERO
	_turn = 0.0
	if winch != null:
		winch.wind_in_now()


func shift(by: Vector3) -> void:
	super(by)
	_floor_y += by.y
	winch.shift(by)


func seat_space() -> Transform3D:
	return body.seat_space()


func on_wheel(side: float) -> Vector3:
	return body.on_wheel(side)


## Nothing to roll here: the button works the winch.
func trick(_side: float) -> void:
	winch.toggle()


func eye_pitch() -> float:
	return -0.20 - 0.10 * smoothstep(0.0, 9.0, _shows) - 0.10 * dip


func _process(delta: float) -> void:
	super(delta)
	_dust.show_state(Smooth.place(self), _floor_y, turning if flying else turning * 0.5)


func _show(delta: float) -> void:
	var lies: Basis = global_basis.inverse() * frame
	var heart := Vector3(0, 1.6, 0) if flying else Vector3.ZERO
	body.show_state(Transform3D(lies, heart - lies * heart + Vector3.UP * _at.y), Vector3(steer, nose, lift), turning, delta)
	_shows = lerpf(_shows, winch.depth_wanted() if flying else 0.0, 1.0 - exp(-1.8 * delta))
	camera_low = -0.9 + _shows * 0.50
	camera_far = 6.0 + _shows * 0.42


func _physics_process(delta: float) -> void:
	_clock += delta
	turning = move_toward(turning, 1.0 if driver != null else 0.0, delta / (starts_in if driver != null else 4.0))
	if driver == null:
		steer = 0.0
		nose = 0.0
		lift = -0.6
		full = false
		_leave_alone(delta)
	_floor_y = _under()
	if flying:
		if kind == Kind.EASY:
			_point(delta)
		else:
			_lean(delta)
		_stay_in_room(delta)
		_move()
	else:
		_stand(delta)
	throttle = lerpf(throttle, turning * clampf(0.55 + 0.3 * lift + 0.25 * _goes.length() / fastest, 0.2, 1.0), 1.0 - exp(-4.0 * delta))
	_at.y = lerpf(_at.y, 0.0, 1.0 - exp(-8.0 * delta))
	_show(delta)


## What lies below, also roofs and ledges.
func _under() -> float:
	var hit: Dictionary = _ground(1.2, 70.0)
	var low: float = _floor(global_position)
	return maxf((hit.position as Vector3).y, _shape.water_level_at(global_position.x, global_position.z)) if not hit.is_empty() else low


func above() -> float:
	return global_position.y - _floor_y


func _stand(delta: float) -> void:
	velocity = Vector3.ZERO
	speed = 0.0
	_goes = Vector3.ZERO
	dip = lerpf(dip, 0.0, 1.0 - exp(-8.0 * delta))
	bank = lerpf(bank, 0.0, 1.0 - exp(-8.0 * delta))
	_lie()
	if above() > 0.3:
		flying = true
		return
	global_position.y = _floor_y
	# Forward lifts off, too: nobody has to look for a button.
	if turning >= 1.0 and (lift > 0.1 or nose > 0.4):
		flying = true
		air_time = 0.0
		happened.emit(&"rose")


# --- Easy ----------------------------------------------------------------------------

func _point(delta: float) -> void:
	air_time += delta
	var wants: float = nose * (easy_pace.y if full else easy_pace.x) if nose > 0.0 else nose * easy_back
	# With somebody on the rope one goes gently.
	if winch.length > 1.5:
		wants *= 0.45
	wants = minf(wants, _room_ahead())
	var goal: Vector3 = ahead() * wants
	_goes = _goes.lerp(goal, 1.0 - exp(-easy_answers * (1.5 if absf(wants) < 1.0 else 1.0) * delta))
	_turn = lerpf(_turn, -steer * turns * (0.6 if winch.length > 1.5 else 1.0), 1.0 - exp(-6.0 * delta))
	_yaw = wrapf(_yaw + _turn * delta, -PI, PI)
	# What it had goes round with it: no sliding aside.
	_goes = _goes.rotated(Vector3.UP, _turn * delta)
	var up: float = lift * (climbs.x if lift > 0.0 else climbs.y)
	var high: float = above()
	up *= lerpf(1.0, high_up, smoothstep(high_from.x, high_from.y, high))
	if high < 3.0 and air_time < 2.5 and lift > -0.1:
		up = maxf(up, 3.0)
	# The slope ahead comes up: climb with it.
	var there: float = _floor(global_position + _goes * 1.3) + 4.0
	if there > global_position.y and _goes.length() > 3.0:
		up = maxf(up, minf((there - global_position.y) * 1.6, climbs.x * 1.4))
	if up < 0.0:
		up = maxf(up, -(0.9 + high * 0.75))
	velocity = Vector3(_goes.x, lerpf(velocity.y, up, 1.0 - exp(-4.0 * delta)), _goes.z)
	var along: float = _goes.dot(ahead())
	dip = lerpf(dip, clampf((goal.dot(ahead()) - along) * 0.022 + along * 0.009, -0.30, 0.38), 1.0 - exp(-4.0 * delta))
	bank = lerpf(bank, _turn * (0.08 + 0.012 * absf(along)), 1.0 - exp(-4.0 * delta))
	_lie()


## Speed that still lets it stop before a wall, m/s.
func _room_ahead() -> float:
	_query.from = global_position + Vector3.UP * 1.5
	_query.to = _query.from + ahead() * 45.0
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_query)
	if hit.is_empty():
		return INF
	return maxf(_query.from.distance_to(hit.position) - 8.0, 0.0) * 0.9


# --- With feeling --------------------------------------------------------------------

func _lean(delta: float) -> void:
	air_time += delta
	dip = lerpf(dip, nose * leans, 1.0 - exp(-3.5 * delta))
	bank = lerpf(bank, -steer * leans * 0.8, 1.0 - exp(-3.5 * delta))
	_turn = lerpf(_turn, -steer * turns * 0.75, 1.0 - exp(-3.0 * delta))
	_yaw = wrapf(_yaw + _turn * delta, -PI, PI)
	var right: Vector3 = ahead().cross(Vector3.UP)
	_goes += (ahead() * sin(dip) - right * sin(bank)) * pushes * (1.35 if full else 1.0) * delta
	_goes *= exp(-drags * delta)
	var up: float = velocity.y + (lift * lifts - velocity.y * lift_drag) * delta
	if above() < 3.0 and air_time < 1.2 and lift > -0.1:
		up = maxf(up, 2.0)
	# Air under the rotor near the ground.
	if above() < 2.5 and up < 0.0:
		up *= exp(-1.6 * delta)
	velocity = Vector3(_goes.x, up, _goes.z)
	_lie()


# --- Both ----------------------------------------------------------------------------

func _lie() -> void:
	global_basis = Basis(Vector3.UP, _yaw)
	# A breath of life while it hangs.
	var sways: float = 0.012 * turning if flying else 0.0
	frame = global_basis * Basis(Vector3.RIGHT, -dip + sways * sin(_clock * 1.3)) * Basis(Vector3.BACK, bank + sways * sin(_clock * 1.7 + 1.0))


func _stay_in_room(delta: float) -> void:
	var here: Vector3 = global_position
	var out: float = room.share_out(here)
	if out > 0.0:
		var home_way: Vector3 = room.way_back(here)
		var outwards: float = -_goes.dot(home_way)
		_goes += home_way * (maxf(outwards, 0.0) * 4.0 + 6.0 * out) * out * delta
		_yaw = wrapf(_yaw + room.turns_back(here, _yaw) * out * delta, -PI, PI)
	velocity.y = minf(velocity.y, lerpf(climbs.x * high_up, -1.0, room.share_up(here)))


func _move() -> void:
	_pass_the_end()
	speed = _goes.length()
	if driver == null:
		velocity.y = maxf(velocity.y, -6.0)
	var wanted: Vector3 = velocity
	move_and_slide()
	for i: int in get_slide_collision_count():
		var out: Vector3 = get_slide_collision(i).get_normal()
		var hard: float = -wanted.dot(out)
		if out.y > 0.7 or hard < 0.5:
			continue
		if kind == Kind.FEELING and hard > bears and driver != null:
			_break()
			return
		_goes += Vector3(out.x, 0, out.z) * (hard * 1.4 + 1.5)
		if hard > 2.0 and _clock - _last_bump > 0.3:
			_last_bump = _clock
			SkillSounds.play(self, sound_bump, global_position, clampf(-8.0 + hard, -8.0, 4.0))
			Rumble.hit(clampf(hard / 15.0, 0.2, 1.0))
			happened.emit(&"bumped")
		break
	_floor_y = _under()
	if above() < 0.06 and wanted.y <= 0.05 and air_time > 0.4:
		_land(-wanted.y)
	elif above() < 1.2 and speed > 4.0:
		_meet_people()


func _land(sinks: float) -> void:
	if kind == Kind.FEELING and sinks > sinks_most and driver != null:
		_break()
		return
	flying = false
	global_position.y = _floor_y
	velocity = Vector3.ZERO
	_at.y = -clampf(sinks * 0.03, 0.0, 0.12)
	SkillSounds.play(self, sound_bump, global_position, clampf(-16.0 + sinks * 2.0, -16.0, 0.0), 0.8)
	Rumble.landing(sinks * 1.5)
	happened.emit(&"landed")
