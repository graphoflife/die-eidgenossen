class_name MakeWay
extends Node
## People before a fast car step aside, or leap at the last moment, look after
## it and shout. Whoever notices it too late is hit. Children see it long
## before and always get away. Animals run from the noise.

## Seconds before the car comes at which people see it, and at which they leap instead of walking.
@export var sees: float = 1.9
@export var leaps: float = 0.75
## Half the width that has to be free, metres.
@export var broad: float = 1.9
## Seconds from seeing to moving: the quickest, the slowest.
@export var slow := Vector2(0.10, 1.8)
@export var leap_pace: float = 8.5
## Seconds between two shouts.
@export var quiet: float = 5.0
## Slower than this nobody minds, m/s.
@export var harmless: float = 2.0

const CHILD: float = 0.3
const EVERY: float = 0.06

var _car: Vehicle
## Figure: when it noticed the car.
var _noticed: Dictionary = {}
## Figure: when it got out of the way.
var _moved: Dictionary = {}
var _clock: float = 0.0
var _next: float = 0.0
var _next_noise: float = 0.0
static var _next_shout: int = 0
var _query := PhysicsRayQueryParameters3D.new()


func _init(car: Vehicle) -> void:
	_car = car


func _ready() -> void:
	_query.exclude = [_car.get_rid()]


func _physics_process(delta: float) -> void:
	_clock += delta
	_look_after()
	var pace: float = Vector2(_car.velocity.x, _car.velocity.z).length()
	if _car.driver == null or pace < harmless or _clock < _next:
		return
	_next = _clock + EVERY
	var way: Vector3 = Vector3(_car.velocity.x, 0, _car.velocity.z) / pace
	if _clock > _next_noise:
		_next_noise = _clock + 0.3
		# Heard ahead of the car, so that they are gone when it comes.
		Surroundings.make_noise(_car.global_position + way * pace * 0.9, 10.0 + pace * 1.3, 0.4)
	for node: Node in get_tree().get_nodes_in_group(Hit.GROUP):
		var one := node as Figure
		if one != null and one != _car.driver and not one.get_parent() is Player and one.is_visible_in_tree():
			_warn(one, way, pace)


func _warn(one: Figure, way: Vector3, pace: float) -> void:
	var at: Vector3 = one.blow.held().origin if one.blow != null else one.global_position
	var to: Vector3 = at - _car.global_position
	var child: bool = one.look.childlike > CHILD
	var along: float = to.dot(way) - 2.0
	var right: Vector3 = way.cross(Vector3.UP)
	var aside: float = to.dot(right)
	var room: float = broad + (0.9 if child else 0.0)
	var far: float = pace * sees * (1.6 if child else 1.0) + 2.0
	if along < -1.5 or along > far or absf(aside) > room or absf(to.y) > 2.5:
		return
	if one.blow != null and (one.blow.state != FigureBlow.State.WELL or one.blow.will.stays or one.blow.will.is_against()):
		return
	if _moved.has(one) and _clock - _moved[one] < 0.5:
		return
	if not _noticed.has(one) or _clock - _noticed[one] > 6.0:
		_noticed[one] = _clock
	if not child and _clock - _noticed[one] < lerpf(slow.x, slow.y, float(hash(one.get_instance_id()) % 1000) * 0.001):
		return
	var side: float = signf(aside) if absf(aside) > 0.15 else (1.0 if randf() < 0.5 else -1.0)
	if not _is_free(at, right * side):
		side = -side
		if not _is_free(at, right * side):
			# A narrow street: ahead of the car, as quick as the legs go.
			one.wake().flee(at - way)
			_moved[one] = _clock
			return
	var will: FigureWill = one.wake()
	will.flee(at - right * side)
	_moved[one] = _clock
	if along / pace < leaps * (1.7 if child else 1.0):
		# The jump of FigureBlow, but to the side that is free.
		one.blow.hop(right * side * leap_pace)


## They stop as soon as they are out of the way, and look after the car.
func _look_after() -> void:
	for key: Variant in _noticed.keys():
		if not is_instance_valid(key):
			_noticed.erase(key)
	for key: Variant in _moved.keys():
		if not is_instance_valid(key):
			_moved.erase(key)
			continue
		var one: Figure = key
		if one.blow == null or _clock - _moved[one] > 5.0:
			_moved.erase(one)
			_noticed.erase(one)
			continue
		var will: FigureWill = one.blow.will
		var to: Vector3 = _car.global_position - one.blow.held().origin
		if will.wish == FigureWill.Wish.FLEE and one.blow.state == FigureBlow.State.WELL and _clock - _moved[one] > 0.45:
			var right: Vector3 = Vector3(_car.velocity.x, 0, _car.velocity.z).normalized().cross(Vector3.UP)
			if absf(to.dot(right)) > broad + 0.3 or to.dot(_car.velocity) > 0.0 or _car.velocity.length() < harmless:
				will.look_after(_car.global_position)
				var child: bool = one.look.childlike > CHILD
				if one.has_method(&"feel"):
					one.call(&"feel", &"glad" if child else &"angry", 0.8, 5.0)
				_shout("car_child" if child else "car_shout")
		if will.wish == FigureWill.Wish.WAIT:
			will.look_after(_car.global_position)


func _shout(group: String) -> void:
	# Whoever only sees a car coming at a walk says nothing.
	if Time.get_ticks_msec() < _next_shout or _car.velocity.length() < 5.0:
		return
	_next_shout = Time.get_ticks_msec() + int(quiet * 1000.0)
	Lines.say(group, 3.0)


func _is_free(at: Vector3, way: Vector3) -> bool:
	_query.from = at + Vector3.UP * 0.8
	_query.to = _query.from + way * 1.9
	return get_viewport().world_3d.direct_space_state.intersect_ray(_query).is_empty()
