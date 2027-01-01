class_name Winch
extends Node3D
## Rope and hook under a helicopter. One button: down, and up again. The hook
## swings, finds whoever waits for help by itself, and brings them up.

## Whoever wants to be fetched: a Node3D in this group, see RescuePerson.
const WAITING: StringName = &"waits_for_rope"

signal hooked(who: Node3D)
signal aboard(who: Node3D)

enum State {IN, DOWN, UP}

@export var longest: float = 32.0
@export var pays_out: float = 11.0
@export var winds_in: float = 9.0
@export var winds_in_loaded: float = 6.0
## It is drawn to whoever waits from here on, metres, and holds them from here on.
@export var feels: float = 6.0
@export var holds: float = 1.7
## The camera shows them from here on, metres aside.
@export var notices: float = 18.0

var state: State = State.IN
var length: float = 0.0
## On the hook now.
var who: Node3D

var _of: Helicopter
var _hook := Node3D.new()
var _rope: MeshInstance3D
var _at := Vector3.ZERO
var _goes := Vector3.ZERO
var _query := PhysicsRayQueryParameters3D.new()


func _init(of: Helicopter) -> void:
	_of = of
	top_level = true


func _ready() -> void:
	_query.exclude = [_of.get_rid()]
	var steel: StandardMaterial3D = CarBody._stuff(Color(0.10, 0.10, 0.11), 0.5, 0.0)
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.018
	mesh.bottom_radius = 0.018
	mesh.height = 1.0
	mesh.radial_segments = 6
	_rope = CarBody._add(self, mesh, Vector3.ZERO, steel)
	add_child(_hook)
	var ball := SphereMesh.new()
	ball.radius = 0.08
	ball.height = 0.16
	CarBody._add(_hook, ball, Vector3(0, 0.17, 0), CarBody._stuff(Color(0.95, 0.70, 0.05), 0.5, 0.0))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.055
	ring.outer_radius = 0.085
	CarBody._add(_hook, ring, Vector3(0, 0.02, 0), steel).rotation.x = PI * 0.5
	wind_in_now()


func toggle() -> void:
	if not _of.flying and state == State.IN:
		return
	state = State.UP if state == State.DOWN else State.DOWN
	SkillSounds.play(self, &"piste_click", _from(), 0.0, 0.7)


func wind_in_now() -> void:
	state = State.IN
	length = 0.0
	who = null
	_goes = Vector3.ZERO
	visible = false


## Where the rope leaves the arm, in the world.
func _from() -> Vector3:
	return _of.body.arm()


## Zero has moved, see WorldStream.
func shift(by: Vector3) -> void:
	_at += by


func hook_at() -> Vector3:
	return _at


## Metres down to the hook, or to whoever waits close by; 0 = nobody there.
func depth_wanted() -> float:
	var deep: float = length if state != State.IN else 0.0
	for one: Node3D in get_tree().get_nodes_in_group(WAITING):
		var to: Vector3 = _of.global_position - one.global_position
		if to.y > 3.0 and Vector2(to.x, to.z).length() < notices:
			deep = maxf(deep, minf(to.y, longest))
	return deep


func _physics_process(delta: float) -> void:
	if state == State.IN:
		_at = _from()
		return
	var begins: bool = not visible
	visible = true
	var from: Vector3 = _from()
	if state == State.DOWN:
		length = minf(length + pays_out * delta, minf(longest, maxf(_deep(from) - 0.9, 0.6)))
		if who == null:
			_seek(delta)
	else:
		length = maxf(length - (winds_in if who == null else winds_in_loaded) * delta, 0.0)
	# Swings: weight, a little air, and the rope that holds it.
	_goes += (Vector3.DOWN * 12.0 - _goes * (1.4 if _of.kind == Helicopter.Kind.EASY else 0.6)) * delta
	_at += _goes * delta
	var off: Vector3 = _at - from
	if off.length() > length:
		var straight: Vector3 = off.normalized()
		_at = from + straight * length
		_goes -= straight * maxf(_goes.dot(straight), 0.0)
		# The rope pulls it along when the helicopter moves or winds.
		_goes = _goes.limit_length(26.0)
	if who != null:
		who.call(&"hang", _at, _of.heading())
	if state == State.UP and length <= 0.9:
		_take_in()
	_draw(from)
	if begins:
		Smooth.jump(self)


func _deep(from: Vector3) -> float:
	_query.from = from
	_query.to = from + Vector3.DOWN * (longest + 4.0)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_query)
	return from.distance_to(hit.position) if not hit.is_empty() else longest + 4.0


func _seek(delta: float) -> void:
	for one: Node in get_tree().get_nodes_in_group(WAITING):
		var there: Vector3 = (one as Node3D).global_position + Vector3.UP * 1.4
		var to: Vector3 = there - _at
		var flat := Vector3(to.x, 0, to.z)
		if absf(to.y) > 5.0 or flat.length() > feels:
			continue
		_goes += (flat * 5.0 - Vector3(_goes.x, 0, _goes.z) * 2.5) * delta
		if to.length() < holds:
			who = one
			who.remove_from_group(WAITING)
			state = State.UP
			SkillSounds.play(self, &"piste_click", _at, 4.0)
			Rumble.hit(0.4)
			hooked.emit(who)
			return


func _take_in() -> void:
	var taken: Node3D = who
	wind_in_now()
	SkillSounds.play(self, &"car_door", _from(), -2.0)
	if taken != null:
		aboard.emit(taken)


func _draw(from: Vector3) -> void:
	_hook.global_position = _at
	var long: float = maxf(from.distance_to(_at), 0.02)
	_rope.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, (from - _at).normalized())) * Basis.from_scale(Vector3(1, long, 1)), (from + _at) * 0.5)
