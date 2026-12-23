class_name Riding
extends OtherWay
## The player in the saddle. Forward: walk, then trot; with run: canter, then
## gallop. Back: rein in, step back. Left, right: reins. Jump: over what lies
## ahead. Use: stroke its neck. Interact: get off.

@export var mount_seconds: float = 1.45
@export var camera_far: float = 1.5
@export var camera_high: float = 0.80
@export var gallop_view: float = 9.0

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
var _seat := Vector3.ZERO
var _from := Vector3.ZERO
var _pat: float = 0.0


func _init(animal: Horse) -> void:
	horse = animal


func _begin() -> void:
	_pose = motion.given
	_pose.plain()
	_side = -1.0 if horse.to_local(player.global_position).x < 0.0 else 1.0
	_from = horse.to_local(player.global_position)
	_from.x = _side * clampf(absf(_from.x), 0.62, 1.1)
	(player.get_node("Shape") as CollisionShape3D).disabled = true
	rig.call("ignore", horse)
	horse.ridden = true
	horse.wish = 0.0
	horse.rein = 0.0
	horse.happened.connect(_on_happened)
	for i: int in 2:
		_reins.append(_make_rein())
	_hips.set_to(Vector3.ZERO)
	_trunk.set_to(Vector3.ZERO)
	SkillSounds.play(self, &"gear", horse.global_position + Vector3.UP, 0.0, 0.9)


func _end() -> void:
	horse.ridden = false
	horse.wish = 0.0
	horse.rein = 0.0
	horse.hauling = false
	if horse.happened.is_connected(_on_happened):
		horse.happened.disconnect(_on_happened)
	(player.get_node("Shape") as CollisionShape3D).disabled = false
	figure.rotation = Vector3(0, figure.rotation.y, 0)


func _advance(delta: float) -> void:
	_time += delta
	match state:
		State.MOUNTING:
			_climb(clampf(_time / mount_seconds, 0.0, 1.0))
			if _time >= mount_seconds:
				state = State.RIDING
				_time = 0.0
				did.emit(&"mounted")
		State.RIDING:
			_ask(delta)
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
	rig.set("extra_distance", lerpf(float(rig.get("extra_distance")), camera_far + 0.4 * fast, 1.0 - exp(-2.0 * delta)))
	rig.set("lower", lerpf(float(rig.get("lower")), -camera_high + 0.15 * fast, 1.0 - exp(-2.0 * delta)))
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
	if Input.is_action_just_pressed(&"jump"):
		horse.ask_jump()
	if Input.is_action_just_pressed(&"use") and _pat <= 0.0:
		_pat = 1.1
		horse.stroke()
	_pat = maxf(_pat - delta, 0.0)
	match horse.body.gait.kind:
		HorseGait.Kind.TROT: did.emit(&"trotted")
		HorseGait.Kind.GALLOP: did.emit(&"galloped")
	if horse.hauling and absf(horse.speed) < 0.3 and _time > 3.0:
		did.emit(&"stopped")
	if Input.is_action_just_pressed(&"interact") and _time > 0.6:
		_leave()


func _leave() -> void:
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


func _step_off() -> void:
	var spot: Vector3 = horse.global_transform * _from
	var hit: Dictionary = ground_under(spot, 0.9, 1.0)
	did.emit(&"dismounted")
	player.on_foot()
	player.global_position = (hit.position if not hit.is_empty() else spot) + Vector3.UP * 0.05
	player.velocity = Vector3.ZERO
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
	var into: Transform3D = _place(0.0)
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
			up = 0.085 + 0.016 * sin(beat)
			ahead = -0.10
	if horse.flying:
		up = 0.13
		ahead = -0.12
	_seat = _hips.follow(Vector3(0, up, ahead), delta)
	var hips: Vector3 = into * (HorseBody.SEAT + Vector3(0, 0.105, 0.0) + _seat)
	var pitch: float = horse.body.rotation.x
	var bend: float = 0.05 + 0.50 * fast + (0.12 if kind == HorseGait.Kind.TROT else 0.0) + (0.45 if horse.flying else 0.0) + clampf(pitch, 0.0, 0.5) * 0.8 - 0.20 * float(horse.hauling) * smoothstep(0.5, 4.0, horse.speed)
	var trunk: Vector3 = _trunk.follow(Vector3(bend, clampf(horse.turning * horse.speed * 0.018, -0.2, 0.2), clampf(horse.turning * 0.25, -0.35, 0.35)), delta)
	_pose.hips = hips
	_pose.turn = Quaternion(Vector3.BACK, trunk.y + horse.body.rotation.z * 0.5) * Quaternion(Vector3.RIGHT, -trunk.x * 0.55)
	_pose.curl = rad_to_deg(trunk.x) * 0.55 + 5.0
	_pose.twist = trunk.z * 0.6
	_pose.look = trunk.z
	_pose.head = -rad_to_deg(trunk.x) * 0.85 - 2.0
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		_foot(i, into * (HorseBody.STIRRUP * Vector3(side, 1, 1) + Vector3(0, 0.0, 0.05 * fast)), side)
	motion.grip_weight = Vector2.ONE if _pat <= 0.0 else Vector2(1.0, 0.0)
	if _pat > 0.0:
		_pose.hands[1] = into * (Vector3(0.13, 1.50, -0.62) + Vector3(0, 0.02, 0.09) * sin(_pat * 12.0))
		_pose.elbows[1] = Vector3(0.7, -0.5, 0.4)
		_pose.closed = 0.1


func _foot(i: int, tread: Vector3, side: float) -> void:
	_pose.ankles[i] = tread + Vector3(0, 0.105, 0.075)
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
	var line := MeshSketch.new()
	var color: Color = HorseBody.REIN
	color.a = 0.0
	line.box(Vector3(0, 0.5, 0), Vector3(0.004, 1.0, 0.016), color)
	var part := MeshInstance3D.new()
	part.mesh = line.commit()
	part.material_override = BuildingParts.material()
	rein.add_child(part)
	rein.top_level = true
	add_child(rein)
	return rein


## The hands give way with the head; the reins run from the bit into the fists.
func _hold_reins() -> void:
	var into: Transform3D = figure.global_transform.affine_inverse()
	var saddle: Transform3D = horse.saddle()
	var pulled: float = 0.13 * float(horse.hauling and state == State.RIDING)
	var grips: Array[Transform3D] = []
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var bit: Vector3 = horse.body.global_transform * horse.body.on_head(HorseBody.BIT * Vector3(side, 1, 1))
		var hand: Vector3 = saddle * (Vector3(side * 0.085, 1.74, -0.44) + Vector3(0, _seat.y * 0.6, _seat.z * 0.5 + pulled))
		# Opens the rein on the side it turns to.
		hand += saddle.basis.x * (0.09 * maxf(-side * signf(horse.turning) * minf(absf(horse.turning), 1.0), 0.0) * side)
		var way: Vector3 = into.basis * (hand - bit).normalized()
		var axis: Vector3 = (Vector3.UP + way * 0.45).normalized()
		grips.append(Skill.pointing(into * hand, axis, Vector3.FORWARD))
		var rein: Vector3 = bit - hand
		_reins[i].global_transform = Transform3D(Basis(Quaternion(Vector3.UP, rein.normalized())).scaled_local(Vector3(1, rein.length(), 1)), hand)
	motion.grips = grips
