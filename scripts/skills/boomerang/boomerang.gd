class_name Boomerang
extends Node3D
## The bent wood in the air: flies from goal to goal in a curve or where it is
## steered, strikes everything it passes, takes small things along and always
## comes back to the hand. Walls only send it home earlier.

signal struck(thing: Object, made_of: StringName)
signal fetched(thing: Node3D)
signal is_back

enum State {OUT, STEERED, BACK, DONE}

const TOOL: StringName = &"boomerang"
const ASH := Color(0.62, 0.44, 0.22, 0.0)
const BAND := Color(0.62, 0.14, 0.09, 0.0)
const ARM: float = 0.27
## Half the angle between the arms, radians.
const BEND: float = 0.95
const TRAIL: int = 22
const TRAIL_COLOR := Color(1.0, 0.42, 0.10, 0.75)
## In the air it is drawn larger, or one loses it out of sight.
const LARGER: float = 1.7

@export var speed: float = 17.0
@export var back_speed: float = 22.0
@export var strength: float = 0.9
## So near it strikes, and so near it takes something along, metres.
@export var strikes_within: float = 0.40
@export var takes_within: float = 0.95
## How far a curve swings out, share of its length, and at most metres.
@export var swings: float = 0.28
@export var swings_most: float = 4.5
## Radians a second when it is steered.
@export var turns: float = 5.5
@export var steered_seconds: float = 4.0
## Things up to this weight come along.
@export var light: float = 0.5
@export var most_things: int = 4

var state: State = State.OUT
var velocity := Vector3.ZERO
## Where it is steered to.
var steer_to := Vector3.ZERO

var _player: Player
var _hand: Callable
var _goals: Array[Callable] = []
var _from := Vector3.ZERO
var _t: float = 0.0
var _side: float = 1.0
var _seconds: float = 0.0
var _exclude: Array[RID] = []
var _met: Dictionary = {}
var _carries: Array[Node3D] = []
var _look: Node3D
var _spin: float = 0.0
var _whirr: float = 0.0
var _trail := MeshInstance3D.new()
var _trail_points := PackedVector3Array()
var _query := PhysicsRayQueryParameters3D.new()


static func model() -> Node3D:
	var wood := MeshSketch.new()
	for side: float in [-1.0, 1.0]:
		var turn := Basis(Vector3.UP, side * BEND)
		var way: Vector3 = turn * Vector3.BACK
		wood.box(way * ARM * 0.5, Vector3(0.062, 0.018, ARM), ASH, turn)
		wood.box(way * (ARM + 0.035), Vector3(0.040, 0.016, 0.09), ASH, turn)
		wood.box(way * ARM * 0.80, Vector3(0.066, 0.022, 0.035), BAND, turn)
	wood.box(Vector3(0, 0, 0.0), Vector3(0.075, 0.020, 0.06), ASH)
	return Tools.assemble(null, wood)


## goals: each gives a point of the world whenever it is asked. hand: where it comes back to.
func fly(player: Player, from: Vector3, goals: Array[Callable], hand: Callable, steered: bool) -> void:
	_player = player
	_hand = hand
	_goals = goals
	_exclude = [player.get_rid()]
	state = State.STEERED if steered else State.OUT
	global_position = from
	_from = from
	if steered:
		velocity = (steer_to - from).normalized() * speed


func _ready() -> void:
	top_level = true
	_look = model()
	_look.scale = Vector3.ONE * LARGER
	add_child(_look)
	# What spins so fast is a disc to the eye.
	var blur := CylinderMesh.new()
	blur.top_radius = ARM
	blur.bottom_radius = ARM
	blur.height = 0.004
	blur.radial_segments = 28
	var paint_blur: StandardMaterial3D = BlastShow.see_through(Color(TRAIL_COLOR, 0.30))
	var disc := MeshInstance3D.new()
	disc.mesh = blur
	disc.material_override = paint_blur
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_look.add_child(disc)
	_trail.top_level = true
	_trail.mesh = ImmediateMesh.new()
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail.extra_cull_margin = 30.0
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_trail.material_override = paint
	add_child(_trail)


func come_back() -> void:
	if state == State.OUT or state == State.STEERED:
		state = State.BACK
		_from = global_position
		_t = 0.0
		_side = -_side
		# On the way home everything can be met once more.
		_met.clear()


func _physics_process(delta: float) -> void:
	if state == State.DONE:
		return
	if not is_instance_valid(_player):
		queue_free()
		return
	_seconds += delta
	var before: Vector3 = global_position
	var next: Vector3 = before
	match state:
		State.OUT:
			next = _along(_goals[0].call(), speed, delta)
		State.STEERED:
			var to: Vector3 = steer_to - before
			if to.length() > 0.3:
				var now: Vector3 = velocity.normalized()
				var turn: float = now.angle_to(to.normalized())
				if turn > 0.001:
					var axis: Vector3 = now.cross(to.normalized())
					axis = axis.normalized() if axis.length() > 0.001 else Vector3.UP
					now = now.rotated(axis, minf(turn, turns * delta))
				velocity = now * speed
			next = before + velocity * delta
			if _seconds > steered_seconds:
				come_back()
		State.BACK:
			next = _along(_hand.call(), back_speed, delta)
	if state != State.BACK and _hits_wall(before, next):
		return
	global_position = next
	if delta > 0.0 and state != State.STEERED:
		velocity = (next - before) / delta
	_strike(before, next)
	_gather(before, next)
	if _t >= 1.0:
		_arrive()


func _process(delta: float) -> void:
	_spin += delta * 24.0
	var lean: Vector3 = velocity.cross(Vector3.UP).normalized() if velocity.length() > 0.1 else Vector3.RIGHT
	_look.global_basis = Basis(lean if lean.is_normalized() else Vector3.RIGHT, -0.55 * _side) * Basis(Vector3.UP, _spin).scaled(Vector3.ONE * LARGER)
	for i: int in _carries.size():
		if is_instance_valid(_carries[i]):
			var turn: float = _spin * 0.35 + TAU * i / _carries.size()
			_carries[i].global_position = global_position + Vector3(cos(turn) * 0.16, -0.10, sin(turn) * 0.16)
	_whirr -= delta
	if _whirr <= 0.0:
		_whirr = 0.17
		SkillSounds.play(self, &"arms/swish_light", global_position, -7.0, 0.9)
	_draw_trail()


## A curve from where the piece began to its goal, which may move.
func _along(goal: Vector3, pace: float, delta: float) -> Vector3:
	var way: Vector3 = goal - _from
	var out: Vector3 = way.cross(Vector3.UP).normalized() * _side * minf(way.length() * swings, swings_most)
	_t = minf(_t + pace * delta / maxf(way.length() * (1.0 + swings * swings * 2.0), 0.6), 1.0)
	return _from.lerp(goal, _t) + (out + Vector3.UP * out.length() * 0.10) * sin(PI * _t)


func _arrive() -> void:
	if state == State.BACK:
		state = State.DONE
		is_back.emit()
		return
	_goals.pop_front()
	_t = 0.0
	_from = global_position
	_side = -_side
	if _goals.is_empty():
		_side = -_side
		come_back()


func _hits_wall(from: Vector3, to: Vector3) -> bool:
	for i: int in 4:
		_query.from = from
		_query.to = to + (to - from).normalized() * 0.15
		_query.exclude = _exclude
		var seen: Dictionary = get_world_3d().direct_space_state.intersect_ray(_query)
		if seen.is_empty():
			return false
		var body := seen.collider as CollisionObject3D
		var answers: Object = Hit.answers(seen.collider)
		if body is RigidBody3D and answers == null:
			(body as RigidBody3D).sleeping = false
			(body as RigidBody3D).apply_central_impulse(velocity.normalized() * minf(body.mass, 12.0) * 3.0)
		elif answers == null or seen.collider is StaticBody3D and not seen.collider is AnimatableBody3D and not answers is StrawMan:
			_blow(seen.collider, null, seen.position, seen.normal)
			come_back()
			return true
		else:
			_met[[answers, null]] = true
			_blow(seen.collider, null, seen.position, seen.normal)
		_exclude.append(seen.rid)
	return false


## Crowds, people and animals have no bodies.
func _strike(from: Vector3, to: Vector3) -> void:
	for spot: HitSpot in HitFinder.spots(self, (from + to) * 0.5, from.distance_to(to) * 0.5 + 1.2):
		# Trees are met by their trunks, and what is light comes along.
		if spot.height > 3.0 or _is_light(spot.thing) or spot.thing in _carries or _met.has([spot.thing, spot.key]):
			continue
		var pair: PackedVector3Array = Geometry3D.get_closest_points_between_segments(from, to, spot.foot + Vector3.UP * spot.radius * 0.5, spot.foot + Vector3.UP * maxf(spot.height - spot.radius * 0.5, 0.1))
		if pair[0].distance_to(pair[1]) < spot.radius + strikes_within:
			_met[[spot.thing, spot.key]] = true
			_blow(spot.thing, spot.key, pair[1], -velocity.normalized())


func _blow(thing: Object, key: Variant, at: Vector3, out: Vector3) -> void:
	var hit: Hit = Hit.make(TOOL, strength, velocity * Vector3(1, 0.2, 1), at, _player.get_node(^"Body"))
	hit.key = key
	hit.out = out
	struck.emit(thing, hit.on(thing))


func _is_light(thing: Object) -> bool:
	if thing is Carried:
		var one := thing as Carried
		return one.state == Carried.State.STANDS and one.weight <= light and one.can_ride()
	return thing is LoosePiece and (thing as LoosePiece).can_be_fetched()


func _gather(from: Vector3, to: Vector3) -> void:
	if _carries.size() >= most_things:
		return
	for one: Node in get_tree().get_nodes_in_group(Carried.GROUP) + get_tree().get_nodes_in_group(Blast.LOOSE):
		var thing := one as Node3D
		if thing in _carries or _carries.size() >= most_things or not _is_light(thing):
			continue
		if Geometry3D.get_closest_point_to_segment(thing.global_position, from, to).distance_to(thing.global_position) > takes_within:
			continue
		_carries.append(thing)
		if thing is Carried:
			(thing as Carried).be_taken(_player.hands)
		else:
			(thing as LoosePiece).be_fetched()
		SkillSounds.play(self, &"tools/gear", thing.global_position, -4.0, 1.4)
		fetched.emit(thing)


## What it brings, for whoever catches it. Afterwards nobody holds it any more.
func hand_over() -> Array[Node3D]:
	var all: Array[Node3D] = []
	for thing: Node3D in _carries:
		if is_instance_valid(thing):
			all.append(thing)
	_carries.clear()
	return all


func _draw_trail() -> void:
	_trail_points.append(global_position)
	while _trail_points.size() > TRAIL:
		_trail_points.remove_at(0)
	var ribbon := _trail.mesh as ImmediateMesh
	ribbon.clear_surfaces()
	_trail.global_transform = Transform3D.IDENTITY
	if _trail_points.size() < 3:
		return
	# Its flat side always towards the eye.
	var eye: Vector3 = get_viewport().get_camera_3d().global_position
	ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in _trail_points.size():
		var share: float = float(i) / (_trail_points.size() - 1)
		var way: Vector3 = _trail_points[mini(i + 1, _trail_points.size() - 1)] - _trail_points[maxi(i - 1, 0)]
		var side: Vector3 = way.cross(_trail_points[i] - eye).normalized() * 0.15 * share
		ribbon.surface_set_color(Color(TRAIL_COLOR, TRAIL_COLOR.a * share * share))
		ribbon.surface_add_vertex(_trail_points[i] + side)
		ribbon.surface_set_color(Color(TRAIL_COLOR, TRAIL_COLOR.a * share * share))
		ribbon.surface_add_vertex(_trail_points[i] - side)
	ribbon.surface_end()
