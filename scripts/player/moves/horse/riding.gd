class_name Riding
extends OtherWay
## The player in the saddle. Playful and middle: the horse goes where the stick
## points, run: gallop, jump: jump, interact: on and off, also while it moves.
## Real: forward: walk, then trot; with run: canter, then gallop. Back: rein in.
## Left, right: reins. Jump: over what lies ahead. Use: stroke its neck.

@export var mount_seconds: float = 1.45
@export var camera_far: float = 1.5
@export var camera_high: float = 0.80
@export var gallop_view: float = 9.0
@export_group("Playful")
@export var quick_mount: float = 0.42
@export var canter: float = 8.0
## With a weapon the camera stands so much further back, or the horse would be cut off.
@export var armed_far: float = 1.6
@export var trot: float = 3.8
## How far the upper body can turn to aim, radians.
@export var turns_to_aim: float = 1.9

## Tools that work from the saddle, by the name of their class.
const FROM_SADDLE: Array[StringName] = [&"Wielding", &"Archery"]

## Half of the neck with its mane, metres.
const BESIDE_NECK: float = 0.20
const REIN_PIECES: int = 8
const REIN_SAG: float = 0.05
const LEATHER := Color(0.17, 0.075, 0.032)

enum State {MOUNTING, RIDING, LEAVING}

var horse: Horse
var state: State = State.MOUNTING

var _pose: GivenPose
var _time: float = 0.0
## Side it was mounted from and is left to: -1 = left.
var _side: float = -1.0
var _asked: float = 0.0
var _held: float = 0.0
var _hips := Follower.new(3.2, 0.75)
var _trunk := Follower.new(1.9, 0.7)
var _reins: Array[Node3D] = []
var _laid: bool = false
var _seat := Vector3.ZERO
var _from := Vector3.ZERO
var _pat: float = 0.0
var _aims: float = 0.0
var _armed_for: float = 10.0


func _init(animal: Horse) -> void:
	horse = animal
	runs_smooth = true


func _begin() -> void:
	_pose = motion.given
	_pose.plain()
	_side = -1.0 if horse.to_local(player.global_position).x < 0.0 else 1.0
	_from = horse.to_local(player.global_position)
	_from.x = _side * clampf(absf(_from.x), 0.62, 1.1)
	(player.get_node("Shape") as CollisionShape3D).disabled = true
	rig.call("ignore", horse)
	horse.ridden = true
	horse.rider = player
	if horse.light:
		mount_seconds = quick_mount
	else:
		horse.wish = 0.0
	horse.rein = 0.0
	horse.happened.connect(_on_happened)
	for i: int in 2 * REIN_PIECES:
		_reins.append(_make_rein())
	_hips.set_to(Vector3.ZERO)
	_trunk.set_to(Vector3.ZERO)
	SkillSounds.play(self, &"horse/saddle", horse.global_position + Vector3.UP, -3.0)


func _end() -> void:
	horse.ridden = false
	horse.rider = null
	horse.wish = 0.0
	horse.rein = 0.0
	horse.hauling = false
	if horse.happened.is_connected(_on_happened):
		horse.happened.disconnect(_on_happened)
	(player.get_node("Shape") as CollisionShape3D).disabled = false
	figure.rotation = Vector3(0, figure.rotation.y, 0)


func goes_far() -> bool:
	return true


func carries() -> Array[Node3D]:
	return [horse]


func is_steady() -> bool:
	return state == State.RIDING and not horse.flying


## Sword, axe and bow work from the saddle; nobody rides with both hands in a brawl on the real level.
func lets_use(skill: Skill) -> bool:
	return horse.light and state != State.LEAVING and (skill.get_script() as Script).get_global_name() in FROM_SADDLE


func _advance(delta: float) -> void:
	_time += delta
	_armed_for = 0.0 if player.skill != null else _armed_for + delta
	match state:
		State.MOUNTING:
			if horse.light:
				_ask_light()
			_climb(clampf(_time / mount_seconds, 0.0, 1.0))
			if _time >= mount_seconds:
				state = State.RIDING
				_time = 0.0
				did.emit(&"mounted")
		State.RIDING:
			if horse.light:
				_ask_light()
				_react(delta)
			else:
				_ask(delta)
				_react(delta)
			_sit(delta)
		State.LEAVING:
			horse.wish = 0.0
			_climb(clampf(1.0 - _time / mount_seconds, 0.0, 1.0))
			if _time >= mount_seconds:
				_step_off()
				return
	player.velocity = horse.velocity
	_hold_reins()
	var fast: float = smoothstep(4.0, 10.5, horse.speed)
	ease_camera(delta, &"extra_distance", camera_far + 0.4 * fast + (armed_far if player.skill != null else 0.0), 2.0)
	ease_camera(delta, &"lower", -camera_high + 0.15 * fast, 2.0)
	rig.set("rush", gallop_view * fast)
	if horse.speed > 0.8:
		lead_camera(delta, horse.global_rotation.y, -0.14, 1.1)
	survival.effort = 0.28 * fast + 0.1


## Another pace at once, for stories that put the horse somewhere else.
func rest(pace: float = 0.0) -> void:
	_asked = pace
	horse.speed = pace
	_held = 3.0 if pace > 0.0 else 0.0


# --- Orders -----------------------------------------------------------------------------

func _ask(delta: float) -> void:
	var order: Vector2 = stick()
	var hard: bool = Input.is_action_pressed(&"run")
	horse.hauling = order.y < -0.3
	if order.y > 0.2:
		_held += delta
		var goal: float = HorseGait.SPEED[HorseGait.Kind.WALK]
		if hard:
			goal = HorseGait.SPEED[HorseGait.Kind.CANTER if _held < 2.2 or horse.speed < 5.4 else HorseGait.Kind.GALLOP]
		elif order.y > 0.7 and _held > 0.9:
			goal = HorseGait.SPEED[HorseGait.Kind.TROT]
		_asked = move_toward(_asked, goal, 5.0 * delta)
	elif order.y < -0.3:
		_held = 0.0
		_asked = -0.7 if horse.speed < 0.1 else 0.0
	else:
		# Left alone it keeps its pace for a while and then falls back.
		_held = 0.0
		_asked = move_toward(_asked, 0.0, 0.55 * delta)
	horse.wish = _asked
	horse.rein = -order.x
	if Input.is_action_just_pressed(&"jump") and not Reading.takes(&"jump"):
		horse.ask_jump()


## Where the stick points, as on foot.
func _ask_light() -> void:
	var push: Vector2 = stick()
	var much: float = minf(push.length(), 1.0)
	horse.hauling = false
	if much < 0.15:
		horse.wish = 0.0
		horse.rein = 0.0
	else:
		var off: float = angle_difference(horse.rotation.y, float(rig.get("yaw")) - atan2(push.x, push.y))
		if absf(off) > 2.2 and horse.speed > 3.0:
			# Back: stop first, then turn round.
			horse.hauling = true
			horse.wish = 0.0
			horse.rein = signf(off) * 0.5
		else:
			var pace: float = trot if much < 0.65 else canter
			if Input.is_action_pressed(&"run"):
				pace = horse.fastest
			horse.wish = pace * lerpf(1.0, 0.35, smoothstep(0.5, 1.9, absf(off)))
			horse.rein = clampf(off * 2.4, -1.0, 1.0)
	if Input.is_action_just_pressed(&"jump") and not Reading.takes(&"jump"):
		horse.ask_jump()


func _react(delta: float) -> void:
	if Input.is_action_just_pressed(&"use") and not Reading.takes(&"use") and _pat <= 0.0 and player.skill == null:
		_pat = 1.1
		horse.stroke()
	_pat = maxf(_pat - delta, 0.0)
	match horse.body.gait.kind:
		HorseGait.Kind.TROT: did.emit(&"trotted")
		HorseGait.Kind.GALLOP: did.emit(&"galloped")
	if horse.hauling and absf(horse.speed) < 0.3 and _time > 3.0:
		did.emit(&"stopped")
	var off: bool = Input.is_action_just_pressed(&"interact") and not Talking.has_button()
	off = off or Input.is_action_just_pressed(&"put_away") and _armed_for > 0.3
	if off and _time > (0.15 if horse.light else 0.6):
		_leave()


func _leave() -> void:
	if horse.light:
		_hop_off()
		return
	if absf(horse.speed) > 0.9 or horse.flying:
		Prompt.tell("Stop first")
		return
	for side: float in [-1.0, 1.0]:
		for z: float in [0.05, -0.6, 0.7]:
			var spot: Vector3 = horse.global_transform * Vector3(side * 0.95, 0.0, z)
			if can_stand(spot, 0.9, 1.0, horse) and shape.water_depth_at(spot.x, spot.z) < 1.0:
				_side = side
				_from = Vector3(side * 0.95, 0.0, z)
				state = State.LEAVING
				_time = 0.0
				return
	Prompt.tell("No room to get off here")


## At any speed, to the free side; into the water, or behind the horse if there is no side.
func _hop_off() -> void:
	for side: float in [_side, -_side]:
		for z: float in [0.1, 0.9, -0.8, 1.7]:
			var spot: Vector3 = horse.global_transform * Vector3(side * 1.0, 0.0, z)
			if horse.swimming or can_stand(spot, 1.1, 2.4, horse):
				_side = side
				_from = Vector3(side * 1.0, 0.0, z)
				state = State.LEAVING
				_time = 0.0
				return
	_from = Vector3(0.0, 0.0, 2.0)
	state = State.LEAVING
	_time = 0.0


func _step_off() -> void:
	var spot: Vector3 = horse.global_transform * _from
	var hit: Dictionary = ground_under(spot, 1.2, 2.5) if horse.light else ground_under(spot, 0.9, 1.0)
	var going: Vector3 = level(horse.velocity) * 0.5 if horse.light else Vector3.ZERO
	did.emit(&"dismounted")
	player.on_foot()
	player.global_position = (hit.position if not hit.is_empty() else spot) + Vector3.UP * 0.05
	player.velocity = going
	if not horse.light:
		rig.call("snap")


func _on_happened(what: StringName) -> void:
	did.emit(what)
	if what in [&"refused", &"shied", &"tired"]:
		Lesson.remark("ride_" + what, 3.5)


# --- Figure ------------------------------------------------------------------------------

func _place(turn: float) -> Transform3D:
	player.global_position = horse.global_position + Vector3.UP * 0.45
	figure.global_rotation = Vector3(0, horse.global_rotation.y + turn, 0)
	return figure.global_transform.affine_inverse() * horse.saddle()


## In the saddle: the hips swing with the back, the trunk follows a little later.
func _sit(delta: float) -> void:
	# Whoever aims turns the whole upper body to where the camera looks.
	var aims: float = 0.0
	if player.skill != null and not is_nan(player.facing):
		aims = clampf(angle_difference(horse.global_rotation.y, player.facing), -turns_to_aim, turns_to_aim)
	_aims = lerp_angle(_aims, aims, 1.0 - exp(-12.0 * delta))
	var into: Transform3D = _place(_aims)
	var body: HorseBody = horse.body
	var beat: float = body.phase * TAU
	var kind: HorseGait.Kind = body.gait.kind
	var fast: float = smoothstep(7.0, 10.0, horse.speed)
	var up: float = 0.0
	var ahead: float = 0.0
	match kind:
		HorseGait.Kind.TROT:
			# Rises with one diagonal, sits with the other.
			up = 0.075 * maxf(sin(beat), 0.0)
			ahead = -0.05 * maxf(sin(beat), 0.0)
		HorseGait.Kind.CANTER:
			up = 0.018 * sin(beat + 0.4)
			ahead = -0.045 * sin(beat + 1.4)
		HorseGait.Kind.GALLOP:
			up = 0.040 + 0.014 * sin(beat)
			ahead = -0.05
	if horse.flying:
		up = 0.075
		ahead = -0.09
	_seat = _hips.follow(Vector3(0, up, ahead), delta)
	var hips: Vector3 = into * (HorseBody.SEAT + Vector3(0, 0.105, 0.0) + _seat)
	var pitch: float = horse.body.rotation.x
	var bend: float = minf(0.05 + 0.36 * fast + (0.10 if kind == HorseGait.Kind.TROT else 0.0) + (0.20 if horse.flying else 0.0) + clampf(pitch, 0.0, 0.5) * 0.6, 0.68) - 0.20 * float(horse.hauling) * smoothstep(0.5, 4.0, horse.speed)
	var trunk: Vector3 = _trunk.follow(Vector3(bend, clampf(horse.turning * horse.speed * 0.018, -0.2, 0.2), clampf(horse.turning * 0.25, -0.35, 0.35)), delta)
	_pose.hips = hips
	_pose.saddle = 1.0
	_pose.turn = Quaternion(Vector3.UP, -_aims * 0.7) * Quaternion(Vector3.BACK, trunk.y + horse.body.rotation.z * 0.5) * Quaternion(Vector3.RIGHT, -trunk.x * 0.75)
	# A straight back that leans from the hips.
	_pose.curl = rad_to_deg(trunk.x) * 0.25 + 3.0
	_pose.twist = trunk.z * 0.6 + _aims * 0.7
	_pose.look = trunk.z
	_pose.head = -rad_to_deg(trunk.x) * 0.85 - 2.0
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		_foot(i, into * (HorseBody.STIRRUP * Vector3(side, 1, 1)), side)
	if player.skill == null:
		motion.grip_weight = Vector2.ONE if _pat <= 0.0 else Vector2(1.0, 0.0)
	if _pat > 0.0:
		_pose.hands[1] = into * (Vector3(0.13, 1.50, -0.62) + Vector3(0, 0.02, 0.09) * sin(_pat * 12.0))
		_pose.elbows[1] = Vector3(0.7, -0.5, 0.4)
		_pose.closed = 0.1


func _foot(i: int, tread: Vector3, side: float) -> void:
	_pose.ankles[i] = tread + Vector3(0, 0.135, 0.045)
	_pose.tilts[i] = 0.16
	_pose.yaws[i] = -side * 0.22
	_pose.toes[i] = 0.0


## share: 0 = on the ground beside the horse, 1 = in the saddle.
func _climb(share: float) -> void:
	var t: float = smoothstep(0.0, 1.0, share)
	var s: float = _side
	# First he looks at the saddle, then along the neck.
	var into: Transform3D = _place(lerpf(-s * -1.05, 0.0, smoothstep(0.35, 0.95, t)))
	var ground: float = _from.y
	var hips: Vector3 = _way(t, [Vector3(_from.x, ground + 0.88, _from.z), Vector3(s * 0.60, 0.98, -0.02), Vector3(s * 0.42, 1.52, -0.02), Vector3(s * 0.10, 1.72, -0.04), HorseBody.SEAT + Vector3(0, 0.105, 0)])
	_pose.hips = into * hips
	_pose.saddle = smoothstep(0.6, 1.0, t)
	var bend: float = 0.55 * sin(PI * clampf(t * 1.15, 0.0, 1.0))
	_pose.turn = Quaternion(Vector3.RIGHT, -bend * 0.6)
	_pose.curl = 5.0 + 28.0 * bend
	_pose.head = -16.0 * bend
	_pose.twist = 0.0
	_pose.look = 0.0
	var near: int = 0 if s < 0.0 else 1
	var stirrup: Vector3 = HorseBody.STIRRUP
	var near_foot: Vector3 = _way(t, [Vector3(_from.x - s * 0.10, ground, _from.z - 0.12), Vector3(s * 0.52, 0.80, -0.16), stirrup * Vector3(s, 1, 1), stirrup * Vector3(s, 1, 1), stirrup * Vector3(s, 1, 1)])
	var far_foot: Vector3 = _way(t, [Vector3(_from.x + s * 0.06, ground, _from.z + 0.12), Vector3(_from.x, ground + 0.05, _from.z + 0.15), Vector3(s * 0.55, 0.95, 0.55), Vector3(-s * 0.18, 1.62, 0.62), stirrup * Vector3(-s, 1, 1)])
	_foot(near, into * near_foot, -1.0 if near == 0 else 1.0)
	_foot(1 - near, into * far_foot, 1.0 if near == 0 else -1.0)
	_pose.tilts[1 - near] = lerpf(0.0, -0.7, sin(PI * smoothstep(0.3, 1.0, t)))
	# One hand in the mane, one on the board behind.
	motion.grip_weight = Vector2.ZERO if t < 0.85 else Vector2.ONE * (t - 0.85) / 0.15
	_pose.hands[near] = into * Vector3(0.0, 1.60, -0.42)
	_pose.hands[1 - near] = into * _way(t, [Vector3(_from.x, 1.2, 0.2), Vector3(s * 0.05, 1.66, 0.17), Vector3(s * 0.05, 1.66, 0.17), Vector3(-s * 0.05, 1.62, -0.28), Vector3(-s * 0.1, 1.72, -0.40)])
	_pose.closed = 0.8
	_hips.set_to(Vector3.ZERO)


## Smooth way through five points.
static func _way(t: float, points: Array[Vector3]) -> Vector3:
	var at: float = clampf(t, 0.0, 1.0) * (points.size() - 1)
	var i: int = mini(int(at), points.size() - 2)
	return points[i].cubic_interpolate(points[i + 1], points[maxi(i - 1, 0)], points[mini(i + 2, points.size() - 1)], at - i)


# --- Reins --------------------------------------------------------------------------------

func _make_rein() -> Node3D:
	var rein := Node3D.new()
	var strap := BoxMesh.new()
	strap.size = Vector3(0.004, 1.02, 0.012)
	var leather := StandardMaterial3D.new()
	leather.albedo_color = LEATHER
	leather.roughness = 0.6
	strap.material = leather
	var part := MeshInstance3D.new()
	part.mesh = strap
	part.position.y = 0.5
	rein.add_child(part)
	rein.top_level = true
	Smooth.on(rein)
	add_child(rein)
	return rein


## Beside the neck, not through the mane, with a slight sag.
func _lay_rein(which: int, side: float, hand: Vector3, bit: Vector3) -> void:
	var into: Transform3D = horse.body.global_transform
	var neck: Vector3 = into.affine_inverse() * hand.lerp(bit, 0.45)
	neck.x = side * maxf(absf(neck.x), BESIDE_NECK)
	neck = into * neck
	var before: Vector3 = hand
	for k: int in REIN_PIECES:
		var t: float = (k + 1.0) / REIN_PIECES
		# A bow that goes through the point beside the neck in its middle.
		var bend: Vector3 = neck * 2.0 - (hand + bit) * 0.5
		var at: Vector3 = hand.lerp(bend, t).lerp(bend.lerp(bit, t), t) + Vector3.DOWN * REIN_SAG * sin(PI * t)
		var way: Vector3 = at - before
		_reins[which * REIN_PIECES + k].global_transform = Transform3D(Basis(Quaternion(Vector3.UP, way.normalized())).scaled_local(Vector3(1, way.length(), 1)), before)
		before = at


## The hands give way with the head; the reins run from the bit into the fists.
func _hold_reins() -> void:
	var into: Transform3D = figure.global_transform.affine_inverse()
	var saddle: Transform3D = horse.saddle()
	var pulled: float = 0.13 * float(horse.hauling and state == State.RIDING)
	var grips: Array[Transform3D] = []
	var armed: bool = player.skill != null
	# Whoever leans forward gives the rein along the neck.
	var gives: float = clampf(_pose.curl / 13.0, 0.0, 1.0) if state == State.RIDING else 0.0
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var bit: Vector3 = horse.body.global_transform * horse.body.on_head(HorseBody.BIT * Vector3(side, 1, 1))
		var hand: Vector3 = saddle * (Vector3(side * 0.10, 1.74 + 0.05 * gives, -0.44 - 0.22 * gives) + Vector3(0, _seat.y * 0.6, _seat.z * 0.5 + pulled))
		# Opens the rein on the side it turns to.
		hand += saddle.basis.x * (0.09 * maxf(-side * signf(horse.turning) * minf(absf(horse.turning), 1.0), 0.0) * side)
		var way: Vector3 = into.basis * (hand - bit).normalized()
		var axis: Vector3 = (Vector3.UP + way * 0.45).normalized()
		grips.append(Skill.pointing(into * hand, axis, Vector3.FORWARD))
		if armed:
			# Both reins in the left hand.
			hand = saddle * Vector3(-0.05, 1.72, -0.40)
		_lay_rein(i, side, hand, bit)
	if not _laid:
		_laid = true
		for piece: Node3D in _reins:
			Smooth.jump(piece)
	if not armed:
		motion.grips = grips
