class_name FishPond
extends Node3D
## Fish that one sees swimming before one of them bites. Stands at the middle of
## the water; whoever fishes asks it for one that comes. What is caught comes
## anew after a while. Works in any water that TerrainShape knows.

const GROUP: StringName = &"fish_pond"
## From so many kilos on it is a real fight.
const BIG: float = 6.0
## [kind, least and most kilos], drawn evenly.
const SMALL: Array[Array] = [[&"trout", 1.2, 3.0], [&"perch", 1.0, 1.9], [&"chub", 1.5, 3.4], [&"whitefish", 1.2, 2.5]]
const LARGE: Array[Array] = [[&"pike", 8.0, 15.0], [&"trout", 7.0, 9.5]]
const AGAIN: float = 6.0
const BIG_COMES: float = 0.2

## Half the size of the water, metres.
var half: Vector2
var many: int
var large: int
var fish: Array[PondFish] = []

var _rng := RandomNumberGenerator.new()
var _back_in: Array[float] = []


func _init(half_size: Vector2 = Vector2(6, 6), small_ones: int = 8, large_ones: int = 1) -> void:
	half = half_size
	many = small_ones
	large = large_ones
	add_to_group(GROUP)


## May run on another core.
func build() -> void:
	for i: int in many + large:
		_add(i >= many)


func _add(big: bool) -> PondFish:
	var draw: Array = (LARGE if big else SMALL).pick_random()
	var one := PondFish.new(FishKind.named(draw[0]), _rng.randf_range(draw[1], draw[2]))
	one.position = _somewhere()
	one.rotation.y = _rng.randf() * TAU
	fish.append(one)
	add_child(one)
	return one


func _somewhere() -> Vector3:
	return Vector3(_rng.randf_range(-half.x, half.x), _rng.randf_range(-0.75, -0.40), _rng.randf_range(-half.y, half.y))


## The one that is closest, null = none so near.
func nearest(at: Vector3, reach: float, with_big: bool = true) -> PondFish:
	var best: PondFish = null
	for one: PondFish in fish:
		var far: float = _flat(one.global_position, at)
		if one.mood == PondFish.Mood.ROAMS and far < reach and (with_big or not one.is_big()):
			reach = far
			best = one
	return best


## Somebody bites here soon, for sure: if all are far away a new one comes out of the
## deep. A big one only now and then; who wants it must cast to it.
func call_one(at: Vector3) -> PondFish:
	var one: PondFish = nearest(at, 9.0, _rng.randf() < BIG_COMES)
	if one == null:
		one = _add(false)
		one.global_position = at + Vector3(_rng.randf_range(-3, 3), -0.8, -3.0)
	one.mood = PondFish.Mood.COMES
	return one


## Out of the water. The next one comes after a while.
func take_out(one: PondFish) -> void:
	fish.erase(one)
	one.queue_free()
	if fish.size() < many + large:
		_back_in.append(AGAIN)


func startle(at: Vector3) -> void:
	for one: PondFish in fish:
		if one.mood == PondFish.Mood.ROAMS and _flat(one.global_position, at) < 1.6:
			one.goal = one.global_position + ((one.global_position - at) * Vector3(1, 0, 1)).normalized() * 2.0
			one.speed = 5.0
			one.roams_on = 0.5


func _process(delta: float) -> void:
	for i: int in range(_back_in.size() - 1, -1, -1):
		_back_in[i] -= delta
		if _back_in[i] <= 0.0:
			_back_in.remove_at(i)
			_add(not fish.any(func(one: PondFish) -> bool: return one.is_big()) and large > 0)
	for one: PondFish in fish:
		if one.mood == PondFish.Mood.HOOKED:
			continue
		if one.mood == PondFish.Mood.ROAMS:
			_roam(one, delta)
		one.swim(delta)


func _roam(one: PondFish, delta: float) -> void:
	one.roams_on -= delta
	if one.roams_on > 0.0 and _flat(one.global_position, one.goal) > 0.4:
		return
	one.roams_on = _rng.randf_range(3.0, 7.0)
	one.speed = _rng.randf_range(0.5, 1.3)
	for i: int in 6:
		one.goal = global_position + _somewhere()
		if TerrainShape.shared().water_depth_at(one.goal.x, one.goal.z) > 1.0:
			return
	one.goal = one.global_position


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
