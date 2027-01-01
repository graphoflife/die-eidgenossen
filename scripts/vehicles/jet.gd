class_name Jet
extends Aeroplane
## The "Alpensegler", a small very fast aeroplane of our own design: 1000 km/h with nothing pressed but the stick,
## up to 3000 with the afterburner, slow enough for a meadow.
## EASY: it flies where one points, turns by banking and holds its height when one lets go.
## FEELING: roll and pull oneself; it levels by itself when one lets go.
## Both: never stalls, pulls up before mountains, roll and loop on one button.

## Which of the two the player flies, also for the jet that comes at a whistle.
static var way: Aeroplane.Kind = Aeroplane.Kind.EASY
## Pulls up by itself before mountains. Box in the F1 menu.
static var minds_mountains: bool = true
## The mouse flies it: the nose goes where one looks. Off: the mouse only looks around.
static var mouse_flies: bool = true

@export_group("Jet: speed, m/s")
@export var cruise: float = 277.8
@export var burns: float = 833.4
@export var slow: float = 70.0
## Share per second in which it gets there: faster, slower.
@export var gets_there := Vector2(0.55, 0.85)
## In a small room, such as the lab, all speeds times this, and the afterburner gives only so much.
@export var small_share: float = 0.33
@export var small_burns: float = 370.0
## So much of the rush of speed is there without the afterburner, 0-1.
@export var usual_rush: float = 0.75
@export_group("Jet: turning")
## Radians per second: slow, without and with the afterburner at its fastest.
@export var turn_rates := Vector3(1.0, 0.52, 0.42)
@export var leans: float = 1.25
## With the mouse it turns so many times as fast.
@export var aim_quick: float = 1.25
## Over the top "ahead" is suddenly behind: its direction, and the camera with it, comes round at most so fast, radians per second.
@export var comes_round: float = 2.6
## Higher = the stick to the side works harder at once.
@export var side_follows: float = 11.0
@export var climbs_most: float = 1.05
@export var dives_most: float = 0.95
## So quickly the nose follows the stick, up and down.
@export var nose_follows := Vector2(3.6, 2.4)
@export_group("Jet: mountains")
## Metres it keeps over the land, unless one lands.
@export var keeps_over: float = 38.0
## And so much more for each m/s.
@export var keeps_faster: float = 0.12
## Looks so far ahead, seconds.
@export var looks: Array[float] = [0.35, 0.8, 1.4, 2.1, 3.0, 4.2, 5.6]
## Faster than usual it looks closer together as well, so that no ridge slips through between two looks.
@export var looks_between: Array[float] = [0.2, 0.55, 1.1, 1.75, 2.5, 3.6, 4.9]
@export var steepest: float = 1.30
@export_group("Jet: landing and tricks")
## With the brake held it comes down by itself from this height.
@export var lands_from: float = 260.0
@export var glides_down: float = 0.24
@export var loop_seconds: float = 3.0
## The ring of cloud appears at this speed.
@export var sound_at: float = 340.0
@export var ring_seconds: float = 0.9

var loops: int = 0

var _loop: float = 0.0
## The stick as the wings follow it: it goes to the side softly, never at one blow.
var _side: float = 0.0
var _was_pointed: bool = false
var _faster_before: bool = false
var _ring := MeshInstance3D.new()
var _ring_time: float = 0.0


func _make_body() -> WingedBody:
	return JetBody.new()


func _make_sound() -> Node3D:
	return JetSound.new(self)


func _init() -> void:
	super()
	kind = way
	aim_turns = 2.2
	throws_up = 16.0
	usual = cruise
	fastest = burns
	closed = true
	seat = Vector3(0, 1.52, -1.68)
	feet = Vector3(-0.05, 1.28, -2.60)
	ways_out = [Vector3(-1.9, 0.3, -2.2), Vector3(1.9, 0.3, -2.2), Vector3(-2.6, 0.3, -1.0), Vector3(2.6, 0.3, -1.0)]
	door_radius = 4.6
	meets_from = 6.6
	camera_far = 9.0
	camera_low = -1.0
	stands_on = 6.0
	highest = 15600.0
	view_widens = 32.0
	flings_most = 330.0
	heart = Vector3(0, 1.45, 0)
	wheels = Vector3(0, 0, 0.6)
	stands_up = 0.0
	gathers = 30.0
	brakes = 24.0
	rolls_out = 6.0
	rolls_to = 60.0
	lifts = Vector2(38.0, 34.0)
	rises_itself = 44.0
	lands_most = 40.0
	hops_from = 9.0
	sinks_most = 16.0
	bears = 45.0
	rolls = 3.4
	pulls = 0.95
	bank_turns = 0.42
	trick_seconds = 0.8
	trick_aside = 26.0
	trails_from = Vector2(90.0, 210.0)
	var form := _hull.shape as CapsuleShape3D
	form.radius = 0.78
	form.height = 10.9
	_hull.position = Vector3(0, 1.42, 0.15)


func _ready() -> void:
	super()
	_trails.wide = 0.045
	var cone := CylinderMesh.new()
	cone.top_radius = 1.2
	cone.bottom_radius = 4.6
	cone.height = 2.4
	cone.radial_segments = 40
	cone.cap_top = false
	cone.cap_bottom = false
	_ring.mesh = cone
	var mist := StandardMaterial3D.new()
	mist.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist.cull_mode = BaseMaterial3D.CULL_DISABLED
	mist.albedo_color = Color(1, 1, 1, 0)
	_ring.material_override = mist
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.rotation.x = PI * 0.5
	_ring.visible = false
	Smooth.off(_ring)
	add_child(_ring)


func put_at(at: Vector3, yaw: float) -> void:
	super(at, yaw)
	_loop = 0.0
	_side = 0.0
	_faster_before = false


func flies_by_mouse() -> bool:
	return mouse_flies


func _dips() -> Vector2:
	return Vector2(climbs_most, dives_most)


func trick(side: float) -> void:
	if not flying or _loop > 0.0 or _trick > 0.0:
		return
	if nose < -0.4:
		_loop = 1.0
		loops += 1
		happened.emit(&"looped")
		return
	super(side)


func _process(delta: float) -> void:
	super(delta)
	if _ring_time <= 0.0:
		return
	_ring_time -= delta
	var t: float = 1.0 - maxf(_ring_time / ring_seconds, 0.0)
	_ring.visible = _ring_time > 0.0
	# It slips back along the hull, widens and is gone.
	_ring.position = Vector3(0, 1.45, lerpf(-1.0, 5.5, t))
	_ring.scale = Vector3.ONE * lerpf(0.55, 1.35, t)
	(_ring.material_override as StandardMaterial3D).albedo_color.a = 0.42 * sin(PI * minf(t * 1.15, 1.0))


func _show(delta: float) -> void:
	super(delta)
	var shown := body as JetBody
	shown.folds = flying and above() > 14.0 and not _lands()
	shown.after = 1.0 if full and flying else 0.0


# --- Speed -------------------------------------------------------------------------------

## Most it reaches here, before the share.
func _top() -> float:
	return burns if room.is_country else small_burns


## The usual speed feels fast already, and there is still something to come.
func rush_at(speed: float) -> float:
	var fast: float = speed / _share()
	return usual_rush * smoothstep(18.0, cruise, fast) + (1.0 - usual_rush) * smoothstep(cruise, burns, fast)


## Seconds ahead at which it looks for mountains.
func _looks() -> Array[float]:
	return looks + looks_between if pace > cruise * 1.1 else looks


func _share() -> float:
	return 1.0 if room.is_country else small_share


## Slow and low with the brake held: it wants to land.
func _lands() -> bool:
	return flying and less and not full and above() < lands_from


func _get_faster(delta: float) -> void:
	var top: float = (_top() if full else (slow if less else cruise)) * _share()
	if less:
		top = maxf(top, 42.0)
	pace = lerpf(pace, top, 1.0 - exp(-(gets_there.x if top > pace else gets_there.y) * delta))
	throttle = lerpf(throttle, 1.0 if full else (0.15 if less else 0.65), 1.0 - exp(-3.0 * delta))
	var is_faster: bool = pace > sound_at * _share()
	if is_faster and not _faster_before:
		_ring_time = ring_seconds
		SkillSounds.play(self, &"thunder_near_1", global_position, -4.0, 1.5)
		Rumble.hit(0.5)
		happened.emit(&"sound_broken")
	_faster_before = is_faster


# --- Easy ----------------------------------------------------------------------------------

func _point(delta: float) -> void:
	_get_faster(delta)
	if _loop > 0.0:
		_fly_loop(delta)
		return
	var push: float = _order()
	var goal: float = push * (dives_most if push > 0.0 else climbs_most)
	var fast: float = pace / _share()
	var rate: float = lerpf(turn_rates.x, turn_rates.y, smoothstep(slow, cruise, fast)) if fast < cruise else lerpf(turn_rates.y, turn_rates.z, smoothstep(cruise, burns, fast))
	if aims:
		rate *= aim_quick
	var turn: float = steer
	var here: Vector3 = global_position
	var landing: bool = _lands()
	if landing and absf(push) < 0.3 and absf(steer) < 0.5:
		goal = glides_down
	if minds_mountains or landing:
		var keeps: float = 0.0 if landing else keeps_over + keeps_faster * pace
		for seconds: float in _looks():
			var flat: float = maxf(pace, 40.0) * seconds
			var there: Vector3 = here + ahead().rotated(Vector3.UP, bank / leans * rate * seconds * 0.5) * flat
			var high: float = _floor(there)
			var climbs: float = atan2(here.y - keeps - high, flat)
			# Coming down, flat land far ahead is no hindrance, only what stands higher.
			if not landing or seconds < 1.5 or climbs < 0.0:
				goal = minf(goal, maxf(climbs, -steepest))
			if climbs < -0.95 and seconds > 1.0:
				# A wall: over it, and round it to the lower side.
				turn = -1.0 if _floor(here + ahead().rotated(Vector3.UP, 0.7) * flat) < _floor(here + ahead().rotated(Vector3.UP, -0.7) * flat) else 1.0
	if landing and above() < 9.0:
		# Just over the grass it straightens up and settles.
		var falls: float = atan((_floor(here) - _floor(here + ahead() * 30.0)) / 30.0)
		goal = maxf(minf(goal, 0.05), falls + 0.045)
	dip = lerpf(dip, goal, 1.0 - exp(-(nose_follows.x if goal < dip else nose_follows.y) * delta))
	_side = lerpf(_side, turn, 1.0 - exp(-side_follows * delta))
	bank = lerpf(bank, -_side * leans, 1.0 - exp(-5.5 * delta))
	_yaw = wrapf(_yaw + bank / leans * rate * delta, -PI, PI)
	frame = Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, -dip) * Basis(Vector3.BACK, bank)
	velocity = -frame.z * pace


## Once round in a standing circle; it ends as high as it began.
func _fly_loop(delta: float) -> void:
	_loop = maxf(_loop - delta / loop_seconds, 0.0)
	var angle: float = TAU * (1.0 - _loop)
	bank = lerpf(bank, 0.0, 1.0 - exp(-6.0 * delta))
	dip = 0.0
	frame = Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, angle) * Basis(Vector3.BACK, bank)
	velocity = -frame.z * pace


# --- With feeling ---------------------------------------------------------------------------

func _feel(delta: float) -> void:
	# The mouse only knows the easy way; first it comes the right way up.
	if aims and (_loop > 0.0 or frame.y.y > 0.3 and absf(angle_difference(_yaw, atan2(frame.z.x, frame.z.z))) < 0.1):
		if not _was_pointed and _loop <= 0.0:
			_take_from_frame()
		_was_pointed = true
		_point(delta)
		return
	_was_pointed = false
	_get_faster(delta)
	if _loop > 0.0:
		_fly_loop(delta)
		return
	var push: float = _order()
	var holds: float = smoothstep(20.0, 60.0, pace)
	var side: float = frame.x.y
	var turning: float = -steer * rolls
	if absf(steer) < 0.1:
		turning = (-side if frame.y.y > 0.0 else -signf(side + 0.001)) * levels * 2.6
	_at.z = lerpf(_at.z, turning, 1.0 - exp(-8.0 * delta))
	_at.x = lerpf(_at.x, -push * pulls * holds, 1.0 - exp(-7.0 * delta))
	frame = frame * Basis(Vector3.BACK, _at.z * delta) * Basis(Vector3.RIGHT, _at.x * delta)
	frame = Basis(Vector3.UP, side * bank_turns * holds * delta) * frame
	if absf(push) < 0.1 and frame.y.y > 0.3 and not _lands():
		# Let go, it finds the horizon again.
		_tip(frame.z.y * 0.9 * delta)
	if _lands() and absf(push) < 0.3:
		_tip((frame.z.y - (glides_down if above() > 9.0 else 0.06)) * 2.0 * delta)
	elif minds_mountains:
		_pull_up(delta)
	frame = frame.orthonormalized()
	var front: Vector3 = -frame.z
	velocity = front * pace
	dip = -asin(clampf(front.y, -1.0, 1.0))
	bank = clampf(side, -1.0, 1.0)
	if absf(front.y) < 0.86:
		_yaw = wrapf(rotate_toward(_yaw, atan2(-front.x, -front.z), comes_round * delta), -PI, PI)


## The easy way goes on from exactly how it lies.
func _take_from_frame() -> void:
	var turned: Vector3 = frame.get_euler(EULER_ORDER_YXZ)
	_yaw = turned.y
	dip = -turned.x
	bank = turned.z
	_side = -bank / leans


## Nose up (positive) or down against the horizon, whichever way it lies.
func _tip(angle: float) -> void:
	var axis: Vector3 = (-frame.z).cross(Vector3.UP)
	if axis.length() > 0.05:
		frame = Basis(axis.normalized(), angle) * frame


func _pull_up(delta: float) -> void:
	var lacks: float = 0.0
	for seconds: float in _looks():
		var there: Vector3 = global_position - frame.z * maxf(pace, 40.0) * seconds
		lacks = maxf(lacks, (_floor(there) + keeps_over * 0.7 - there.y) / (seconds + 0.6))
	if lacks > 0.0:
		_tip(minf(lacks / 45.0, 1.0) * 1.7 * delta)


# --- Both -------------------------------------------------------------------------------------

## Fast as it is, the solid ground may be a moment late: the height of the land carries it.
func _move() -> void:
	super()
	if not flying or driver == null:
		return
	var low: float = _floor(global_position)
	if global_position.y < low - 0.25:
		global_position.y = low
		velocity.y = maxf(velocity.y, 0.0)
		if not _lands():
			dip = minf(dip, -0.12)
