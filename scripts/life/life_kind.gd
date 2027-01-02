class_name LifeKind
extends Node3D
## Base of all kinds of animals: lets them appear where nobody looks, moves
## near ones every frame and distant ones rarely, and draws them together.
## Each kind says when it is awake, where it lives and what it does.

const SHADER: Shader = preload("res://shaders/animal.gdshader")
const NOWHERE := Vector3.INF
## Animals far away, beside or behind the viewer move only every so many frames.
const FAR_FRAMES: int = 4
## Cosine of the angle from where the picture surely has ended.
const SIDE: float = 0.45
## Beyond this every second frame is enough, metres.
const HALF_FROM: float = 20.0

## Seconds from the last blow to the smoke, and until the body is gone in it.
const VANISH_AFTER: float = 0.16
const VANISH_TAKES: float = 0.10

## How many frames until the bounds of the drawn animals are measured again.
const MEASURE_FRAMES: int = 12

## Share of the groups in spring, summer, autumn and winter; 0 = not there.
@export var seasons := Vector4.ONE
## Lowest and highest home in metres above the sea, for spring, summer, autumn
## and winter; from data/animals.json. Empty = everywhere.
var home_heights := PackedVector2Array()
## So many groups live near the viewer at once.
@export var groups_wanted: int = 1
@export var group_min: int = 1
@export var group_max: int = 1
@export_group("Distances")
@export var nearest: float = 8.0
@export var furthest: float = 40.0
## Beyond this it is too small to see and is forgotten.
@export var leave: float = 70.0
## From here on nobody sees it appear.
@export var unseen_from: float = 60.0
## An animal settles so much nearer than its place at most, as a squirrel on its trunk.
@export var settles_nearer: float = 1.5
@export var slow_from: float = 40.0
## Kinds whose homes are narrow or rare look at more spots each time.
@export var searches: int = 1
## Bites of a sword that an animal of one metre bears.
@export var bears: float = 2.5
## Bees, butterflies: a blade or an arrow goes through as if nothing were there.
@export var is_insect: bool = false
## Slow kinds move only every so many frames, even close by.
@export var every_frames: int = 1
@export_group("When it is out")
@export var from_hour: float = 5.5
@export var until_hour: float = 18.5
@export var most_wind: float = 7.0
@export var most_rain: float = 0.3
@export var most_cloud: float = 1.1
@export var least_warmth: float = -5.0
@export var most_snow: float = 0.7
@export_group("Size")
@export var size_min: float = 0.92
@export var size_max: float = 1.08
@export var casts_shadow: bool = true
@export_group("Detail")
## Fine mesh up to here, metres.
@export var fine_until: float = 12.0

var sense: Surroundings
var sounds: LifeSounds
var marks: WaterMarks
var groups: Array[LifeGroup] = []
var animals: Array[Animal] = []
## So many groups may still take their places where one has arrived.
var still_to_come: int = 0

## Voice -> is there a sound for it?
static var _voices: Dictionary[StringName, bool] = {}
## Per look: the crowd near by, the crowd further away, and the joints.
var _near: Array[LifeCrowd] = []
var _far: Array[LifeCrowd] = []
var _materials: Array[ShaderMaterial] = []
var _rigs: Array[Dictionary] = []
var _models: Array[AnimalModel] = []
var _looks: Array[Dictionary] = []
## Per look: its share in spring, summer, autumn and winter.
var _looks_when: Array[Vector4] = []
var _free: int = 0
var _next_look: float = randf()
var _frame: int = randi() % 8


## One look of this kind: a model of assets/life. changes: uniforms of
## animal.gdshader that differ from the model. when: how often in each season.
func add_skin(id: StringName, changes: Dictionary = {}, when: Vector4 = Vector4.ONE) -> void:
	_models.append(AnimalModel.open(id))
	_looks.append(changes)
	_looks_when.append(when)


## Called once all values are set.
func prepare() -> void:
	add_to_group(Hit.GROUP)
	_free = ceili(groups_wanted * maxf(maxf(seasons.x, seasons.y), maxf(seasons.z, seasons.w))) * group_max
	for i: int in _models.size():
		var rig: Dictionary = _models[i].rig.duplicate()
		rig.merge(_looks[i], true)
		_rigs.append(rig)
		var material := ShaderMaterial.new()
		material.shader = SHADER
		material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
		for key: StringName in rig:
			if not key in AnimalModel.NOT_FOR_THE_SHADER:
				material.set_shader_parameter(key, rig[key])
		_materials.append(material)
		_near.append(_add_crowd(_models[i].near, material, _models[i].far))
		_far.append(_add_crowd(_models[i].far, material, _models[i].far))


func _add_crowd(mesh: Mesh, material: Material, shadow_mesh: Mesh) -> LifeCrowd:
	var crowd := LifeCrowd.new(mesh, material, _free, shadow_mesh if casts_shadow else null)
	add_child(crowd)
	return crowd


## Measure of the model of this animal, for example &"stride_walk".
func measure(animal: Animal, what: StringName, otherwise: Variant) -> Variant:
	return _rigs[animal.skin].get(what, otherwise)


## Small birds step apart by themselves; large animals need room from the start.
func may_begin_here(_animal: Animal) -> bool:
	return true


## From beak to tail, metres.
func length_of(animal: Animal) -> float:
	return _models[animal.skin].far.get_aabb().size.z * animal.size


## Groups at this time of year, before the graphics level.
func groups_now() -> float:
	return groups_wanted * (Season.pick(seasons.x, seasons.y, seasons.z, seasons.w) as float)


# --- Being hit ------------------------------------------------------------------

func hit_spots(at: Vector3, reach: float) -> Array[HitSpot]:
	var spots: Array[HitSpot] = []
	if is_insect:
		return spots
	for animal: Animal in animals:
		if animal.at.distance_squared_to(at) < (reach + 2.5) * (reach + 2.5) and animal.shown > 0.5:
			var long: float = length_of(animal)
			# Small ones are easier to meet than they are large.
			spots.append(HitSpot.make(self, animal.at, maxf(long * 0.36, 0.16), maxf(long * 0.62, 0.3), animal))
	return spots


func take_hit(hit: Hit) -> StringName:
	if is_insect:
		return Hit.MISSED
	var animal := hit.key as Animal
	if animal == null:
		for one: Animal in animals:
			if animal == null or one.at.distance_squared_to(hit.at) < animal.at.distance_squared_to(hit.at):
				animal = one
	if animal == null:
		return Hit.MISSED
	if animal.is_dead():
		return &"flesh"
	Surroundings.make_noise(animal.at, 14.0, 0.8)
	var large: float = clampf(length_of(animal), 0.3, 2.4)
	animal.hurt += hit.bite(&"flesh") / (large * bears)
	if animal.hurt >= 1.0 and Hit.can_die:
		animal.vanishing = 0.0
		return &"flesh"
	be_struck(animal, hit)
	return &"flesh"


## A short jolt, then only smoke is left where it was, on the ground or in the air.
func _vanish(animal: Animal, delta: float) -> void:
	var before: float = animal.vanishing
	animal.vanishing += delta
	animal.going = 0.0
	animal.nod = animal.ease_to(animal.nod, 0.5, 14.0, delta)
	if before < VANISH_AFTER and animal.vanishing >= VANISH_AFTER:
		var large: float = length_of(animal)
		VanishPuff.burst(self, animal.at + Vector3.UP * large * 0.30, large)
	animal.shown = 1.0 - smoothstep(VANISH_AFTER, VANISH_AFTER + VANISH_TAKES, animal.vanishing)
	animal.gone = animal.vanishing > VANISH_AFTER + VANISH_TAKES


## Birds fly off at once; whoever does more says so in its own kind.
func be_struck(animal: Animal, _hit: Hit) -> void:
	animal.fright = 0.0


func _exit_tree() -> void:
	# Animals and groups know each other; this lets both go.
	for group: LifeGroup in groups:
		group.members.clear()


## One arrives: everybody goes, new ones take their places with take_places().
func comes_anew() -> void:
	_forget_all()
	still_to_come = ceili(groups_now())


## Group after group until the time is up, microseconds of the clock; at least one.
func take_places(end: int) -> void:
	while still_to_come > 0:
		still_to_come -= 1
		_try_to_appear(50)
		if Time.get_ticks_usec() > end:
			return


func live(delta: float) -> void:
	_frame += 1
	_next_look -= delta
	if _next_look <= 0.0:
		_next_look = randf_range(0.5, 1.0)
		if is_awake():
			_forget_those_behind()
			_try_to_appear(6)
		else:
			for animal: Animal in animals:
				animal.leaving = true
	for group: LifeGroup in groups:
		group.calm += delta
		group.age += delta
		lead(group, delta)
	for i: int in range(animals.size() - 1, -1, -1):
		var animal: Animal = animals[i]
		var away: float = animal.at.distance_to(sense.eye)
		animal.late += delta
		# Distant ones and those out of the picture need fewer steps.
		var pause: int = FAR_FRAMES if away > slow_from or (animal.at - sense.eye).dot(sense.ahead) < away * SIDE - 2.0 else maxi(every_frames, 2 if away > HALF_FROM else 1)
		# Who runs must see every stone in its way.
		if animal.going <= 1.0 and (_frame + i) % pause != 0:
			continue
		animal.shown = minf(animal.shown + animal.late * 0.5, 1.0)
		animal.clock += animal.late
		if animal.is_dead():
			_vanish(animal, animal.late)
		else:
			act(animal, animal.late)
		animal.late = 0.0
		if animal.gone or away > leave:
			_forget(animal)
		else:
			_show(animal, away)
	if _frame % MEASURE_FRAMES == 0:
		for i: int in _near.size():
			_near[i].measure()
			_far[i].measure()


func is_awake() -> bool:
	if groups_now() <= 0.0:
		return false
	var hour: float = DayClock.april_hour()
	var in_time: bool = hour > from_hour and hour < until_hour if from_hour < until_hour else hour > from_hour or hour < until_hour
	return in_time and Weather.current.wind_speed <= most_wind and Weather.current.precipitation <= most_rain \
			and Weather.current.cloud_cover <= most_cloud and Weather.temperature_at(sense.eye.y) >= least_warmth \
			and Weather.snow_cover_at(sense.eye.y) <= most_snow


func _try_to_appear(tries: int) -> void:
	if not is_awake() or groups.size() >= maxi(roundi(groups_now() * SmallLife.share()), 1):
		return
	for i: int in tries * searches:
		var place: Vector3 = find_place()
		if place == NOWHERE or not sense.is_inside_land(place.x, place.z) or not fits_height(place):
			continue
		var unseen: bool = sense.arrived or sense.hidden(place, 1.5)
		if unseen or place.distance_to(sense.eye) > unseen_from + settles_nearer:
			_begin_group(place, unseen)
			return


func _begin_group(place: Vector3, at_full_size: bool) -> void:
	var group := LifeGroup.new()
	group.home = place
	group.goal = place
	for i: int in randi_range(group_min, group_max):
		if _free <= 0:
			break
		_free -= 1
		var animal := Animal.new()
		animal.group = group
		animal.home = place
		animal.at = place
		animal.yaw = randf() * TAU
		animal.size = randf_range(size_min, size_max)
		animal.shown = 1.0 if at_full_size else 0.0
		animal.skin = _choose_season_look()
		group.members.append(animal)
		animals.append(animal)
		settle(animal, i)
		if at_full_size and not sense.arrived and not sense.hidden(animal.at, 0.6):
			# Its own place can be seen: it comes from the hidden one.
			animal.at = place
			animal.state = 0
			animal.pitch = 0.0
			animal.gone = animal.gone or not may_begin_here(animal)
			if animal.gone:
				animal.shown = 0.0
	groups.append(group)
	for animal: Animal in group.members:
		_show(animal, animal.at.distance_to(sense.eye))


## Winter coat or summer dress.
func _choose_season_look() -> int:
	var total: float = 0.0
	for when: Vector4 in _looks_when:
		total += Season.pick(when.x, when.y, when.z, when.w) as float
	var pick: float = randf() * total
	for i: int in _looks_when.size():
		pick -= Season.pick(_looks_when[i].x, _looks_when[i].y, _looks_when[i].z, _looks_when[i].w) as float
		if pick < 0.0:
			return i
	return 0


## Does it live as high up as the ground of this place, at this time of year?
func fits_height(place: Vector3) -> bool:
	if home_heights.is_empty():
		return true
	var here: float = sense.shape.sea_height(sense.shape.height_at(place.x, place.z))
	var home: Vector2 = home_heights[Season.pick(0, 1, 2, 3)]
	return here >= home.x and here <= home.y


func _forget(animal: Animal) -> void:
	forgotten(animal)
	if animal.crowd != null:
		animal.crowd.let_go(animal)
	_free += 1
	animals.erase(animal)
	animal.group.members.erase(animal)
	if animal.group.members.is_empty():
		groups.erase(animal.group)


## Groups the viewer has walked away from make room for others.
func _forget_those_behind() -> void:
	for group: LifeGroup in groups.duplicate():
		var behind: bool = group.members.all(func(a: Animal) -> bool:
			return a.at.distance_to(sense.eye) > maxf(furthest, 12.0) * 1.15 and sense.out_of_view(a.at, 2.0))
		if behind:
			for animal: Animal in group.members.duplicate():
				_forget(animal)


func _forget_all() -> void:
	for i: int in range(animals.size() - 1, -1, -1):
		_forget(animals[i])


func _show(animal: Animal, away: float) -> void:
	var size: float = maxf(animal.size * animal.shown * smoothstep(leave, leave * 0.85, away), 0.0001)
	var turned := Basis.from_euler(Vector3(animal.pitch, animal.yaw, animal.roll))
	animal.drawn = Transform3D(turned.scaled(Vector3.ONE * size), animal.at)
	# A metre of overlap, so that nobody flickers between fine and simple.
	var is_near: bool = animal.crowd == _near[animal.skin]
	is_near = away < fine_until * SmallLife.share() + (1.0 if is_near else 0.0)
	(_near if is_near else _far)[animal.skin].take_in(animal)
	animal.crowd.draw(animal)


## Lies on the slope with all feet; birds keep their body upright all the same.
func stand_on_ground(animal: Animal, share: float) -> void:
	# The slope is asked for again only after a few centimetres.
	if absf(animal.at.x - animal.stood.x) + absf(animal.at.z - animal.stood.z) > 0.05:
		animal.slope = sense.shape.normal_at(animal.at.x, animal.at.z)
		animal.stood = Vector3(animal.at.x, sense.shape.height_at(animal.at.x, animal.at.z), animal.at.z)
	var up: Vector3 = animal.slope
	animal.at.y = animal.stood.y - ((animal.at.x - animal.stood.x) * up.x + (animal.at.z - animal.stood.z) * up.z) / up.y
	var ahead: Vector3 = animal.ahead()
	animal.pitch = lerp_angle(animal.pitch, atan2(-up.dot(ahead), up.y), share)
	animal.roll = lerp_angle(animal.roll, -atan2(up.dot(ahead.cross(Vector3.UP)), up.y) * 0.9, share)


## Where to look for a home. After an arrival mostly in front of the viewer,
## later mostly ahead of them, so far off that nobody sees it begin.
func somewhere() -> Vector3:
	if sense.arrived:
		return sense.in_front(nearest, furthest * 0.8) if randf() < 0.75 else sense.around(sense.eye, nearest, furthest)
	return sense.in_front(unseen_from, unseen_from * 1.3) if randf() < 0.6 else sense.around(sense.eye, nearest, furthest)


# --- What each kind fills in ---------------------------------------------------

## A spot where a group could live, or NOWHERE.
func find_place() -> Vector3:
	return NOWHERE


## Gives a new animal its place in the group.
func settle(_animal: Animal, _number: int) -> void:
	pass


## Moves the group as a whole.
func lead(_group: LifeGroup, _delta: float) -> void:
	pass


func act(_animal: Animal, _delta: float) -> void:
	pass


## Its last moment.
func forgotten(_animal: Animal) -> void:
	pass


## A call, if this voice exists already.
func say(id: StringName, count: int, at: Vector3, volume_db: float) -> void:
	if id != &"" and _has_voice(id):
		sounds.say(id, count, at, volume_db)


## Calculated sounds and real recordings lie in two folders.
static func _has_voice(id: StringName) -> bool:
	if not _voices.has(id):
		_voices[id] = false
		for folder: String in [Sounds.FOLDER, Sounds.FOLDER + "recorded/"]:
			for ending: String in ["wav", "ogg", "mp3"]:
				_voices[id] = _voices[id] or ResourceLoader.exists("%slife_%s_1.%s" % [folder, id, ending])
	return _voices[id]
