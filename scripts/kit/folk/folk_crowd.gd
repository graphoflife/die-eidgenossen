class_name FolkCrowd
extends Node3D
## The inhabitants of a town of the kit, from the file of its places: they walk to their
## work, to the well, to the inn and home. A quest may send them indoors, see TownStates.

@export_file("*.json") var places_file: String = "res://data/valley/town_places.json"
## The name of the place in TownStates.
@export var place: StringName = &"valley"
@export var pace: float = 1.15
@export var reach: float = 115.0
## Fine faces and springy movements up to here.
@export var smooth_reach: float = 12.0
## Moved in every picture up to here. The others take turns, the most urgent first.
@export var always_reach: float = 5.0
@export var turns_a_picture: int = 2
@export var notice: float = 5.5
## From this rain on people go home.
@export var too_wet: float = 0.45
## The clock may run so many hours between two pictures before everybody is simply there.
@export var jump: float = 0.2

## So many inhabitants in a row of the list have different faces.
const NEIGHBOURS: int = 5
## Children cannot be hurt, see FigureBlow; whoever strikes at one sees it run home for so long, seconds.
const FRIGHT: float = 40.0
const CART_BEHIND: float = 1.55
const SEAT: float = 0.46
## Doors open for whoever is so near, and one sees into a room from so far.
const AT_DOOR: float = 2.1
const IN_ROOM: float = 16.0
const DOOR_CLOSES: float = 0.6
const DOOR_WAITS: float = 12.0
## Within this distance feet ask for steps and floors, not only for the land.
const EXACT: float = 30.0

var people: Array[FolkPerson] = []

var _shape: TerrainShape = TerrainShape.shared()
var _player: Node3D
var _picture: int = 0
var _hour: float = -100.0
var _gone: bool = false
## Who waits to be moved in this picture: [urgency, person, distance].
var _due: Array[Array] = []


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	var places := TownPlaces.new(places_file)
	var rng := RandomNumberGenerator.new()
	for one: Dictionary in places.people:
		var home: Dictionary = places.find(one.home)
		if TownStates.words(place, home).get("state", "open") != "open":
			continue
		rng.seed = int(one.seed)
		var person := FolkPerson.new()
		var look: FigureLook = TownPeople.dress(TownPeople.Kind[(one.who as String).to_upper()], rng)
		look.carries = FigureLook.Carries.NOTHING
		var before: Array[FigureLook] = []
		for other: FolkPerson in people.slice(-NEIGHBOURS):
			before.append(other.figure.look)
		TownPeople.tell_apart(look, before)
		person.day = one.day
		person.home = one.home
		person.pace = pace * rng.randf_range(0.9, 1.15) * lerpf(1.0, 0.6, look.stoop)
		person.figure = Figure.new()
		person.figure.look = look
		person.figure.animate_itself = false
		person.figure.motion_seed = int(one.seed) * 13 + 1
		person.figure.visible = false
		person.figure.name = String(one.name).to_pascal_case()
		person.talker = Talker.give(person.figure, StringName(one.trade))
		people.append(person)
	# Cutting and sewing takes long: all processor cores help.
	FigureParts.shared()
	if not people.is_empty():
		var job: Callable = func(i: int) -> void: people[i].figure.draw()
		WorkerThreadPool.wait_for_group_task_completion(Ahead.add_group(job, people.size(), true))
	for person: FolkPerson in people:
		Ahead.adopt(self, person.figure)
		person.figure.motion.feet.ground = func(p: Vector3) -> float: return _shape.height_at(p.x, p.z)
		if person.figure.look.childlike > 0.3:
			person.figure.struck.connect(func(_hit: Hit) -> void: person.scared = FRIGHT)
		if person.day.any(func(stop: Dictionary) -> bool: return stop.act == "hammer"):
			person.hammer = _hammer()
			person.figure.add_child(person.hammer)
		if person.day.any(func(stop: Dictionary) -> bool: return stop.has("cart")):
			person.cart = _cart()
			add_child(person.cart)


func _hammer() -> Node3D:
	var sketch := MeshSketch.new()
	sketch.stick(Vector3(0, -0.02, 0.10), Vector3(0, 0.0, -0.24), 0.014, 0.016, 6, BuildingParts.CUT_WOOD)
	sketch.box(Vector3(0, 0.0, -0.25), Vector3(0.05, 0.14, 0.055), ShopGoods.IRON)
	var node := Node3D.new()
	BuildingParts.add_mesh(node, sketch)
	return node


func _cart() -> Node3D:
	var sketch := MeshSketch.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	StreetProps.handcart(sketch, Transform3D.IDENTITY, rng)
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	BuildingParts.add_mesh(body, sketch)
	BuildingParts.add_box(body, Vector3(0, 0.55, 0), Vector3(1.0, 0.8, 1.3))
	body.set_meta(&"far", INF)
	return body


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or people.is_empty():
		return
	if _player == null:
		_find_doors()
		_player = get_tree().get_first_node_in_group(&"player")
	_picture += 1
	# By the bell, not by the sun: in winter the day is short, but work and the inn stay.
	var hour: float = DayClock.hours
	var jumped: bool = absf(angle_difference(_hour * TAU / 24.0, hour * TAU / 24.0)) * 24.0 / TAU > jump
	_hour = hour
	var sent: String = TownStates.people_of(place)
	var stay_in: bool = sent != "usual" or Weather.current.precipitation > too_wet
	_gone = sent == "away"
	var eye: Vector3 = camera.global_position
	var view: Vector3 = -camera.global_basis.z
	for i: int in people.size():
		_live(people[i], i, delta, hour, jumped, stay_in, eye, view)
	if _due.size() > turns_a_picture:
		_due.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for i: int in mini(_due.size(), turns_a_picture):
		_move(_due[i][1], _due[i][2])
	_due.clear()


func _live(person: FolkPerson, i: int, delta: float, hour: float, jumped: bool, stay_in: bool, eye: Vector3, view: Vector3) -> void:
	var figure: Figure = person.figure
	if person.talker.is_down():
		_lies(person, delta, eye)
		return
	person.unwalked += delta
	person.skipped += delta
	person.scared = maxf(person.scared - delta, 0.0)
	# Who is out of sight walks on in larger steps, everybody in another picture.
	if not jumped and not figure.visible and (_picture + i) % 8 != 0:
		return
	var struck: bool = figure.blow != null and figure.blow.busy()
	if not struck and not person.talker.is_busy():
		_plan(person, hour, jumped, stay_in)
		person.walk(minf(person.unwalked, 1.0), person.talker.flees() or person.scared > 0.0)
	else:
		person.now = move_toward(person.now, 0.0, person.unwalked * 5.0)
	person.home_for = person.home_for + person.unwalked if person.is_indoors() else 0.0
	person.unwalked = 0.0
	var away := Vector3(person.at.x, eye.y, person.at.y) - eye
	var far: float = away.length()
	var seen: bool = far < reach and not _gone and (not person.is_indoors() or _waits_in_hall(person) or far < IN_ROOM and person.here().has("room"))
	if figure.visible != seen:
		figure.visible = seen
	if person.cart != null:
		_pull_cart(person, far)
	if not seen:
		person.shown = false
		return
	if not person.has_arrived() and far < EXACT * 2.0:
		for door: Array in person.doors:
			if person.at.distance_to(door[0]) < AT_DOOR:
				(door[1] as SwingDoor).hold_open()
	if not person.shown or struck or far < always_reach:
		_move(person, far)
		return
	# So many seconds may pass between two movements.
	var rests: float = 0.016 if far < smooth_reach else (0.032 if far < smooth_reach * 2.0 else (0.065 if far < smooth_reach * 4.0 else 0.13))
	if away.dot(view) < far * 0.2:
		# Behind the camera people only throw shadows.
		rests = 0.2
	if person.skipped >= rests:
		_due.append([person.skipped / rests, person, far])


func _move(person: FolkPerson, far: float) -> void:
	_show(person, minf(person.skipped, 0.25), far)
	person.skipped = 0.0
	person.shown = true


func _plan(person: FolkPerson, hour: float, jumped: bool, stay_in: bool) -> void:
	var part: int = person.part_at(hour)
	if person.stop < 0 or jumped:
		person.begin(part, true)
	elif person.stop != part:
		if person.sent:
			# Already at home: only the word for it changes, and the way begins at the door.
			if stay_in or not person.has_arrived():
				return
		person.begin(part, false)
	if stay_in or person.talker.flees() or person.scared > 0.0:
		person.send_home(jumped or not person.shown)
	elif person.sent and person.has_arrived() and not _just_fled(person):
		person.begin(part, false)
		person._walk(_from_home(person, part), false)


func _just_fled(person: FolkPerson) -> bool:
	return person.talker.since(&"death") < 120.0


## From the own door to a part of the day: the way home the other way round.
func _from_home(person: FolkPerson, part: int) -> PackedVector2Array:
	var way: PackedVector2Array = TownPlaces._points(person.day[part].get("back", person.day[part].way))
	if person.day[part].has("back"):
		way.reverse()
	return way


func _lies(person: FolkPerson, delta: float, eye: Vector3) -> void:
	var near: bool = person.figure.global_position.distance_to(eye) < reach
	person.figure.visible = near
	if near:
		person.figure.animate(delta)


func _show(person: FolkPerson, delta: float, far: float) -> void:
	var figure: Figure = person.figure
	var motion: FigureMotion = figure.motion
	var act: String = person.act() if person.has_arrived() else ""
	var busy: bool = person.talker.is_busy()
	var goal: float = atan2(-person.ahead.x, -person.ahead.y)
	if act != "" and act != "play":
		goal = deg_to_rad(person.here().facing)
	var sits: bool = act in ["sit", "inn"]
	if busy and not sits:
		goal = person.talker.turn_to_partner(figure.global_position)
	figure.rotation.y = lerp_angle(figure.rotation.y, goal, 1.0 - exp(-5.0 * delta)) if person.shown else goal
	figure.position = _floor(person, far)
	motion.simple = far > smooth_reach
	motion.velocity = -figure.basis.z * person.now
	figure.set_near(far < smooth_reach, far < smooth_reach * 2.0)
	if not person.shown:
		figure.settle()
	var works: bool = FolkWork.moves(act) and not busy
	if sits:
		person.seat.seat = SEAT / figure.look.height
		person.seat.down = 1.0
		motion.seated = person.seat
		motion.act = &"rest"
		motion.act_time = 1.0
	elif works:
		FolkWork.pose(act, motion.given, motion.time)
		motion.act = &"given"
		motion.act_time = 1.0
	elif motion.act != &"":
		motion.act = &""
	if person.hammer != null:
		person.hammer.visible = works and act == "hammer" and far < smooth_reach * 3.0
		if person.hammer.visible:
			person.hammer.transform = FolkWork.hammer_place(motion.given)
	_look_about(person, works)
	motion.gestures = far < smooth_reach and act in ["", "stand"]
	person.talker.pose(delta)
	figure.animate(delta)


## Every person knows the doors they go through: their own and that of the inn.
func _find_doors() -> void:
	for node: Node in get_tree().get_nodes_in_group(KitTown.GROUP):
		var town := node as KitTown
		if town.place != place:
			continue
		var places := TownPlaces.new(places_file)
		for i: int in people.size():
			for house: String in [people[i].home, "inn"]:
				if town.doors.has(house):
					var at: Array = places.find(house).door
					people[i].doors.append([Vector2(at[0], at[2]), town.doors[house]])


## Inside, but one would still see them vanish through the open door.
func _waits_in_hall(person: FolkPerson) -> bool:
	if person.home_for < DOOR_CLOSES:
		return true
	return person.figure.visible and person.home_for < DOOR_WAITS and not person.doors.is_empty() and not (person.doors[0][1] as SwingDoor).is_closed()


func _spot(person: FolkPerson) -> Vector2:
	var at: Array = person.here().at
	return Vector2(at[0], at[1])


func _floor(person: FolkPerson, far: float) -> Vector3:
	var on: Vector3 = _shape.on_ground(person.at)
	if person.act() == "inn" and person.has_arrived():
		on.y = person.here().seat
	elif person.here().has("floor") and (person.at.distance_to(_spot(person)) < AT_DOOR if person.act() == "home" else person.has_arrived()):
		on.y = maxf(on.y, person.here().floor)
	elif far < EXACT:
		# Steps before a door and floors of rooms are no land.
		var ray := PhysicsRayQueryParameters3D.create(on + Vector3.UP * 1.9, on + Vector3.DOWN * 0.3, 1)
		if person.cart != null:
			ray.exclude = [(person.cart as AnimatableBody3D).get_rid()]
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty() and hit.normal.y > 0.6 and not hit.collider is CharacterBody3D:
			on.y = maxf(on.y, hit.position.y)
	return on


## The cart follows its shafts and stands where it was left.
func _pull_cart(person: FolkPerson, far: float) -> void:
	var cart: Node3D = person.cart
	cart.visible = far < reach or cart.position.distance_to(person.figure.position) > 5.0
	var pulls: bool = person.day[person.stop].has("cart") and not person.sent
	if not pulls and cart.has_meta(&"stands"):
		return
	if pulls:
		cart.remove_meta(&"stands")
	else:
		cart.set_meta(&"stands", true)
		if not person.has_arrived() and cart.position != Vector3.ZERO:
			return
	# After a jump of the clock it stands where the last trip ended.
	var shafts: Vector2 = person.at if pulls else person.last_trip()
	var behind := Vector2(cart.position.x, cart.position.z) - shafts
	if behind.length() < 0.5 or behind.length() > CART_BEHIND * 2.0:
		behind = -person.ahead
	var spot: Vector2 = shafts + behind.normalized() * CART_BEHIND
	var here: Vector3 = _shape.on_ground(spot)
	var front: Vector3 = _shape.on_ground(shafts)
	cart.transform = Transform3D(Basis.looking_at((front - here).normalized()), here)


func _look_about(person: FolkPerson, works: bool) -> void:
	var motion: FigureMotion = person.figure.motion
	motion.look_weight = 0.0
	motion.warmth = 0.0
	if _player == null:
		return
	var to: Vector3 = _player.global_position - person.figure.global_position
	var near: float = Vector2(to.x, to.z).length()
	if near > notice or near < 0.3:
		return
	var aside: float = angle_difference(person.figure.rotation.y, atan2(-to.x, -to.z))
	if absf(aside) < 1.9:
		motion.look_at = Vector2(aside, atan2(to.y + 1.6 - 1.6 * person.figure.look.height, near))
		motion.warmth = smoothstep(notice * 0.8, notice * 0.4, near)
		motion.look_weight = smoothstep(notice, notice * 0.6, near) * (0.45 if works else 0.95)
