class_name Quarry
extends ShyBeasts
## Animals that are hunted. They live, feed and run like all others of their
## kind (shy_beasts.gd); here their unease grows and fades with what they
## smell, hear and see, and a hit has consequences. Quiet, without blood.

signal uneasy_changed(how_much: float)
## cause: &"smelled", &"heard", &"seen" or &"shot".
signal fled(cause: StringName)
signal hit(clean: bool)
signal lies_still(at: Vector3)

enum {BOLT = 20, FLIGHT, FALL, LIES}

## How quickly each sense fills the unease, per second at full strength.
@export var smells: float = 1.5
@export var hears: float = 1.4
@export var sees: float = 0.95
@export var calms: float = 0.10
## It overlooks everything but this part behind it (cosine): hares almost all.
@export var eyes: float = -0.75
@export var eye_height: float = 0.8
@export_group("When it is hit")
@export var bolt_seconds: float = 1.3
@export var flight_metres := Vector2(65.0, 100.0)
@export var flight_pace: float = 5.2
## Half the thickness of the lying body, metres.
@export var lies_high: float = 0.13

var title: String = "chamois"
## Kind of print, see trace_print.gdshader; half its width and length; steps, metres.
var print_kind: int = 0
var print_size := Vector2(0.044, 0.062)
var print_step := Vector2(0.075, 0.42)

var place := Vector3.INF
var body := QuarryBody.new()
## The one that was hit.
var struck: Animal
var trail := PackedVector3Array()

var _unease: Dictionary[Animal, float] = {}
var _causes: Dictionary[StringName, float] = {}
## So far the wounded one will run, metres.
var _flight: float = 0.0
var _told: float = -1.0


func _ready() -> void:
	groups_wanted = 1
	nearest = 5000.0
	furthest = 5000.0
	leave = 700.0
	unseen_from = 5000.0
	slow_from = 90.0
	seasons = Vector4.ONE
	habitat = _is_home
	body.quarry = self
	add_child(body)


func is_awake() -> bool:
	return place != Vector3.INF


func groups_now() -> float:
	return 1.0


func find_place() -> Vector3:
	return NOWHERE  # only call_up() brings them


func call_up(at: Vector3) -> void:
	clear()
	place = at
	_begin_group(at, true)


func clear() -> void:
	_forget_all()
	place = Vector3.INF
	struck = null
	_unease.clear()
	_causes.clear()
	trail.clear()
	body.follow(null, 1.0)


func _is_home(x: float, z: float, _y: float) -> bool:
	return Vector2(x - place.x, z - place.z).length() < roam + spread and not sense.shape.is_wet(x, z, 0.2) and sense.shape.forest_at(x, z, 0.0) < 0.6


func unease() -> float:
	var most: float = 0.0
	for animal: Animal in animals:
		if animal != struck:
			most = maxf(most, _unease.get(animal, 0.0))
	return most


func most_uneasy() -> Animal:
	var best: Animal = null
	for animal: Animal in animals:
		if animal != struck and (best == null or _unease.get(animal, 0.0) > _unease.get(best, 0.0)):
			best = animal
	return best


func nearest_to(at: Vector3) -> Animal:
	var best: Animal = null
	for animal: Animal in animals:
		if best == null or animal.at.distance_to(at) < best.at.distance_to(at):
			best = animal
	return best


func live(delta: float) -> void:
	# A jump of the camera must not replace the animal one is following.
	sense.arrived = false
	super(delta)
	var aimed: Animal = nearest_to(sense.person) if struck == null else null
	body.follow(aimed, length_of(aimed) if aimed != null else 1.0)
	var now: float = unease()
	if absf(now - _told) > 0.01:
		_told = now
		uneasy_changed.emit(now)


func act(animal: Animal, delta: float) -> void:
	var hunted: HuntSense = sense
	hunted.running = animal.state == RUN
	hunted.uneasy = _unease.get(animal, 0.0)
	if animal.state < BOLT:
		_feel(animal, hunted, delta)
		super(animal, delta)
		return
	animal.left += delta
	match animal.state:
		BOLT: _bolt(animal, delta)
		FLIGHT: _take_flight(animal, delta)
		FALL, LIES: _fall(animal, delta)


## Instead of a fixed distance: how sure is it that somebody is there?
func _keep_watch(animal: Animal) -> void:
	var now: float = _unease.get(animal, 0.0)
	if now >= 1.0:
		var worst: StringName = &"seen"
		for cause: StringName in _causes:
			if _causes[cause] > _causes.get(worst, 0.0):
				worst = cause
		_alarm(animal)
		fled.emit(worst)
	elif now > 0.35 and animal.state != WATCH:
		animal.state = WATCH
		animal.left = 3.2


## The others run; the one that was hit has its own way.
func _alarm(animal: Animal) -> void:
	var its_state: int = struck.state if struck != null else 0
	super(animal)
	if struck != null:
		struck.state = its_state
		struck.left = maxf(struck.left, 0.0)


func _feel(animal: Animal, hunted: HuntSense, delta: float) -> void:
	if animal.state == RUN:
		_unease[animal] = 0.8
		return
	var smell: float = hunted.scent_at(animal.at) * smells
	var sound: float = hunted.noise_at(animal.at) * hears
	var head_down: bool = animal.state == FEED
	var sight: float = hunted.sight_from(animal.at, animal.ahead(), eye_height, eyes, head_down) * sees
	var sum: float = smell + sound + sight
	var now: float = _unease.get(animal, 0.0)
	now = clampf(now + (sum if sum > 0.02 else -calms) * delta, 0.0, 1.0)
	_unease[animal] = now
	_causes[&"smelled"] = _causes.get(&"smelled", 0.0) * exp(-0.4 * delta) + smell * delta
	_causes[&"heard"] = _causes.get(&"heard", 0.0) * exp(-0.4 * delta) + sound * delta
	_causes[&"seen"] = _causes.get(&"seen", 0.0) * exp(-0.4 * delta) + sight * delta


## The bang of the string and the bolt in the grass: all are gone.
func hear_shot(from: Vector3) -> void:
	for animal: Animal in animals:
		if animal != struck and animal.at.distance_to(from) < 80.0 and animal.state != RUN and animal.state < BOLT:
			_unease[animal] = 1.0
			_alarm(animal)


# --- A hit -------------------------------------------------------------------------

func take_shot(clean: bool) -> void:
	var animal: Animal = body.animal
	if animal == null or struck != null:
		return
	struck = animal
	animal.home = animal.at
	animal.steps = 0
	animal.left = 0.0
	animal.velocity = Vector3.ZERO
	animal.state = BOLT if clean else FLIGHT
	_flight = randf_range(flight_metres.x, flight_metres.y)
	trail = PackedVector3Array([animal.at])
	hit.emit(clean)
	hear_shot(animal.at)


## Hit well: a few leaps, and it is over.
func _bolt(animal: Animal, delta: float) -> void:
	animal.face(_way_out(animal), 4.0, delta)
	var share: float = animal.left / bolt_seconds
	animal.sink = 0.0
	animal.nod = 0.0
	_move(animal, run_pace * 0.7 * (1.0 - share * 0.75), 2.0, delta)
	if share >= 1.0:
		_lie_down(animal)


## Hit badly: far away, slower and slower, and then it lies in the grass.
func _take_flight(animal: Animal, delta: float) -> void:
	animal.face(_way_out(animal), 3.0, delta)
	var far: float = 0.0
	for i: int in trail.size() - 1:
		far += trail[i].distance_to(trail[i + 1])
	far += trail[-1].distance_to(animal.at)
	if trail[-1].distance_to(animal.at) > 1.5:
		trail.append(animal.at)
	animal.sink = 0.0
	animal.nod = 0.1
	_move(animal, lerpf(flight_pace * 1.4, flight_pace * 0.35, clampf(far / _flight, 0.0, 1.0)), 2.0, delta)
	if far >= _flight or animal.left > 45.0:
		trail.append(animal.at)
		_lie_down(animal)


func _lie_down(animal: Animal) -> void:
	animal.state = FALL
	animal.left = 0.0
	animal.home = animal.at
	animal.look = 0.0
	animal.velocity.x = -1.0 if animal.luck < 0.5 else 1.0


func _fall(animal: Animal, delta: float) -> void:
	var down: float = smoothstep(0.0, 0.85, animal.left)
	animal.going = move_toward(animal.going, 0.0, delta * 4.0)
	animal.lean = lerpf(animal.lean, 0.0, 1.0 - exp(-6.0 * delta))
	animal.turn = animal.ease_to(animal.turn, 0.0, 4.0, delta)
	animal.nod = animal.ease_to(animal.nod, 0.30, 4.0, delta)
	animal.at = animal.home
	stand_on_ground(animal, 1.0)
	animal.sink = _belly(animal) * 0.35 * down
	animal.roll += animal.velocity.x * 1.42 * down
	animal.at.y += lies_high * animal.size * down
	if animal.state == FALL and animal.left > 1.0:
		animal.state = LIES
		lies_still.emit(animal.at)


func take_away() -> void:
	if struck != null:
		struck.gone = true


# --- Any other blow, see Hit ------------------------------------------------------

## For arrows it has a body of its own, which knows where the heart is.
func hit_spots(at: Vector3, reach: float) -> Array[HitSpot]:
	return super(at, reach).filter(func(spot: HitSpot) -> bool: return body == null or spot.key != body.animal)


func take_hit(hit_by: Hit) -> StringName:
	if hit_by.missile == null:
		take_shot(true)
	return &"flesh"
