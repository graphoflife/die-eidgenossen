class_name MusicPasture
extends Node3D
## A few cows and a dog that know the horn. Long notes of an alphorn bring the
## cows closer, step by step; high held notes make the dog howl.

const MIDDLE := Vector2(-132.0, 92.0)
const RADIUS: float = 17.0
const DOG := MusicYard.FIRE + Vector2(-4.5, -3.5)
const DOG_RADIUS: float = 2.6

## Seconds of horn within the last half minute until the herd understands.
@export var understands_after: float = 2.5
## They stop so far from the player, metres.
@export var stops_at: float = 4.5
@export var hears_until: float = 120.0
@export var step_length: float = 5.5
## A dog howls with notes above this pitch that are held so long.
@export var howl_hz: float = 850.0
@export var howl_after: float = 1.3
@export var howl_pause: float = 9.0

var cows := HomeHerd.new(MIDDLE, RADIUS)
var dogs := HomeHerd.new(DOG, DOG_RADIUS)
## How much the horn has called by now, seconds.
var called: float = 0.0
var howls: int = 0

var _sense := Surroundings.new()
var _sounds := LifeSounds.new()
var _next_step: Dictionary[Animal, float] = {}
var _howl: float = 0.0
var _rest: float = 0.0
var _place := Vector3.INF


func _ready() -> void:
	add_child(_sounds)
	_put_in(cows, [&"cow_lead", &"cow_dark", &"cow_pied", &"cow_fawn"], {group_min = 4, group_max = 4, nearest = 1.0, furthest = 90.0, leave = 220.0, unseen_from = 150.0, slow_from = 80.0, fine_until = 28.0, from_hour = 5.0, until_hour = 20.5,
		walk_pace = 0.95, spread = 7.0, roam = 13.0, steps_aside = 1.5, notices = 8.0, lies = 0.2, solid = Vector2(0.62, 0.30), voice = &"cow", voice_db = 0.0, call_pause = 45.0, seasons = Vector4(1, 1, 1, 0)})
	cows.habitat = func(x: float, z: float, _y: float) -> bool: return Vector2(x, z).distance_to(MIDDLE) < RADIUS and _is_free(x, z)
	_put_in(dogs, [&"dog"], {nearest = 1.0, furthest = 60.0, leave = 120.0, unseen_from = 80.0, slow_from = 60.0, fine_until = 18.0, from_hour = 5.0, until_hour = 22.0, walk_pace = 0.95, spread = 1.0, roam = 4.0,
		steps_aside = 1.0, notices = 9.0, lies = 0.2, sits = 0.6, chews = false, solid = Vector2(0.26, 0.13), voice = &"dog", voice_db = -5.0, call_pause = 90.0})
	dogs.habitat = func(x: float, z: float, _y: float) -> bool: return Vector2(x, z).distance_to(DOG) < DOG_RADIUS and _is_free(x, z)


func _put_in(kind: Herd, skins: Array[StringName], values: Dictionary) -> void:
	for key: StringName in values:
		kind.set(key, values[key])
	for skin: StringName in skins:
		kind.add_skin(skin)
	kind.sense = _sense
	kind.sounds = _sounds
	add_child(kind)
	kind.prepare()


func _is_free(x: float, z: float) -> bool:
	return _sense.shape.normal_at(x, z).y > 0.90 and not _sense.shape.is_wet(x, z, 0.1)


func _process(delta: float) -> void:
	if not _sense.update(self, delta):
		return
	cows.live(minf(delta, 0.05))
	dogs.live(minf(delta, 0.05))
	_sounds.live(delta)
	var effect := get_tree().get_first_node_in_group(MusicEffect.GROUP) as MusicEffect
	if effect == null:
		return
	_call_cows(effect, delta)
	_howl_along(effect, delta)


func _call_cows(effect: MusicEffect, delta: float) -> void:
	if effect.instrument == &"alphorn" and effect.held > 0.0 and effect.player_place().distance_to(_middle_of_herd()) < hears_until:
		called = minf(called + delta, 14.0)
		_place = effect.player_place()
	else:
		called = maxf(called - delta * 0.12, 0.0)
	if called < understands_after or _place == Vector3.INF:
		return
	for cow: Animal in cows.animals:
		if not _next_step.has(cow):
			# Each one takes its time to understand.
			_next_step[cow] = randf_range(0.5, 5.0)
			cow.state = Herd.LOOK
			cow.left = 6.0
		_next_step[cow] -= delta
		if _next_step[cow] < 0.0 and cow.state != Herd.STEP:
			_come_closer(cow)


func _middle_of_herd() -> Vector3:
	var sum := Vector3.ZERO
	for cow: Animal in cows.animals:
		sum += cow.at
	return sum / maxf(cows.animals.size(), 1.0) if not cows.animals.is_empty() else Vector3.INF


func _come_closer(cow: Animal) -> void:
	var way: Vector3 = (_place - cow.at) * Vector3(1, 0, 1)
	_next_step[cow] = randf_range(0.2, 1.6)
	cow.home = cow.at
	if way.length() < stops_at + 0.8 * cow.luck * 3.0:
		cow.state = Herd.LOOK
		cow.left = randf_range(5.0, 9.0)
		_next_step[cow] = 5.0
		return
	if cow.sink > 0.2:
		cow.state = Herd.LOOK
		return
	for i: int in 7:
		var side: float = (1.0 if i % 2 == 0 else -1.0) * i * 0.28 + (cow.luck - 0.5) * 0.4
		var go: Vector3 = way.normalized().rotated(Vector3.UP, side) * minf(step_length, way.length() - stops_at + 0.6)
		var goal: Vector3 = _sense.on_ground(cow.at.x + go.x, cow.at.z + go.z)
		if _has_room(cow, goal) and _sense.is_way_open(cow.at, goal + go.normalized() * 0.9, 0.35, 0.2, 0.9):
			cow.goal = goal
			cow.state = Herd.STEP
			cow.left = 14.0
			cow.look = 0.0
			if randf() < 0.5:
				SkillSounds.play(self, &"cowbell", cow.at + Vector3.UP, -8.0)
			return


func _has_room(cow: Animal, goal: Vector3) -> bool:
	return _is_free(goal.x, goal.z) and cows.animals.all(func(other: Animal) -> bool:
		return other == cow or other.at.distance_to(goal) > 1.9 and (other.state != Herd.STEP or other.goal.distance_to(goal) > 1.9))


## It sits down, points its nose at the sky and joins in.
func _howl_along(effect: MusicEffect, delta: float) -> void:
	_rest = maxf(_rest - delta, 0.0)
	if _howl <= 0.0 and _rest <= 0.0 and effect.held > howl_after and effect.hz > howl_hz and effect.loud > 0.5 and not dogs.animals.is_empty() and effect.heard_at(dogs.animals[0].at) > 0.4:
		_howl = 4.5
		_rest = howl_pause
		howls += 1
		_sounds.say(&"howl", 0, dogs.animals[0].at + Vector3.UP * 0.5, -6.0)
	if _howl <= 0.0:
		return
	_howl -= delta
	for dog: Animal in dogs.animals:
		dog.state = Herd.SIT
		dog.left = 2.0
		dog.look = 0.0
		dog.nod = lerpf(dog.nod, -0.55, 1.0 - exp(-9.0 * delta))
