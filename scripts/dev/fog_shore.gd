class_name FogShore
extends Node3D
## Trial of finding by ear: thick fog on the southern shore of the lake, a bell,
## a cow and a boat that creaks. Find the boat. When it is found the fog lifts.

const MIDDLE := Vector2(302.0, 176.0)
const CLEARING: float = 52.0
## Where on the shore, as an angle around the lake: the bell, the boathouse, and
## the places the boat may lie at.
const BELL_AT: float = 0.98
const HOUSE_AT: float = 1.62
const BERTHS: Array[float] = [1.46, 1.80, 2.02]
const HOUSE := Vector3(5.0, 2.5, 6.5)

@export var fog_hour: float = 6.6
## So close to the boat it has been found, metres.
@export var found_at: float = 3.0
## Between the start and the boat at least and at most, metres.
@export var start_away := Vector2(36.0, 58.0)
@export var lifts_in: float = 7.0
## Whoever goes so far away has given up.
@export var gives_up: float = 95.0

var ground: PracticeGround
var boat := RowingBoat.new()
var creak := SoundSpot.new()
var bell := SoundSpot.new()
var cow := FogCow.new()
var rings := SoundRings.new()
var searching: bool = false
var again: Station

var _shape: TerrainShape = TerrainShape.shared()
## [hour, weather] before the fog.
var _before: Array = []
var _blend: float = 10.0
## Gives the weather its usual pace back; begins anew with every search.
var _calm_down := Timer.new()
var _berth: int = -1


func _init(practice: PracticeGround) -> void:
	ground = practice


## A point of the southern shore; out: metres into the lake.
static func shore(angle: float, out: float = 0.0) -> Vector2:
	var way := Vector2(cos(angle), sin(angle))
	var edge: float = 1.0 + 0.09 * sin(3.0 * angle + 1.0) + 0.05 * sin(5.0 * angle + 2.0)
	var at: Vector2 = LakeBay.MIDDLE + way * LakeBay.RADII * edge
	return at - way * out


## No trees here: one would hear them, but not see them.
static func woods(x: float, z: float) -> float:
	return smoothstep(CLEARING, CLEARING + 14.0, Vector2(x, z).distance_to(MIDDLE))


func _ready() -> void:
	_blend = Weather.blend_seconds
	_calm_down.one_shot = true
	_calm_down.timeout.connect(_usual_blend)
	add_child(_calm_down)
	_build_house()
	_build_bell()
	add_child(boat)
	creak.sounds = [&"oar_creak", &"creak", &"oar_creak", &"rope"]
	creak.pause = Vector2(2.4, 6.5)
	creak.loud_db = 3.0
	creak.pitch = 0.85
	creak.position.y = 0.6
	boat.add_child(creak)
	add_child(cow)
	add_child(rings)
	creak.heard.connect(rings.show_sound.bind(0.9))
	bell.heard.connect(rings.show_sound.bind(0.0))
	cow.bell.heard.connect(rings.show_sound.bind(-0.9))
	cow.voice.heard.connect(rings.show_sound.bind(-0.9))
	var board: Station = ground.add_station(&"fog", MIDDLE + Vector2(-3.0, 22.0), 0.0, "Find by ear", "Begin in the fog", begin)
	board.say_below(HandsYard.sign_text("fog_sign_1"))
	var setting: Station = ground.add_station(&"rings", MIDDLE + Vector2(1.4, 22.0), 0.0, "Rings", "Rings for every sound: on or off", _change_rings)
	setting.say_below(HandsYard.sign_text("fog_rings_1"))
	again = ground.add_station(&"fog_again", MIDDLE + Vector2(6.0, 24.0), 0.0, "Once more", "Into the fog again", begin)
	again.visible = false
	again.process_mode = Node.PROCESS_MODE_DISABLED
	_moor(1)
	cow.begin(_shape.on_ground(MIDDLE + Vector2(14.0, 0)))
	_sleep(true)
	ground.when_player_is_here(func(player: Player) -> void:
		var whistling: Whistling = player.get_node(^"Whistling")
		whistling.called.connect(_on_call)
		whistling.answered.connect(_on_answer))


func begin() -> void:
	if _before.is_empty():
		_before = [DayClock.hours, Weather.target_state]
	_calm_down.stop()
	DayClock.set_hours(fog_hour)
	Weather.jump_to(&"thick_fog")
	_sleep(false)
	var berth: int = randi() % BERTHS.size()
	_moor(berth if berth != _berth else (berth + 1) % BERTHS.size())
	again.visible = false
	again.process_mode = Node.PROCESS_MODE_DISABLED
	var player: Player = ground.player()
	var at: Vector2 = _somewhere()
	player.put_at(_shape.on_ground(at, 0.05), randf() * TAU)
	var cow_at: Vector2 = MIDDLE + Vector2.from_angle(randf() * TAU) * 14.0
	cow.begin(_shape.on_ground(cow_at))
	searching = true


## The fog goes; with it the reason to listen.
func end(found: bool) -> void:
	searching = false
	Weather.blend_seconds = lifts_in if found else 1.0
	Weather.change_to(_before[1] if _before[1] != &"" and _before[1] != &"thick_fog" else &"clear")
	_calm_down.start(lifts_in + 1.0)
	if not found:
		DayClock.set_hours(_before[0])
		_sleep(true)
	_before = []


func _usual_blend() -> void:
	Weather.blend_seconds = _blend


## Another place is opened in the middle of the search: the fog does not go there, too.
func _exit_tree() -> void:
	_usual_blend()
	if searching:
		searching = false
		DayClock.set_hours(_before[0])
		Weather.jump_to(_before[1] if _before[1] != &"" and _before[1] != &"thick_fog" else &"clear")


func _process(_delta: float) -> void:
	var player: Player = ground.player()
	if player == null:
		return
	var from_here: float = Vector2(player.global_position.x, player.global_position.z).distance_to(MIDDLE)
	if not searching:
		if from_here > gives_up and cow.process_mode != Node.PROCESS_MODE_DISABLED:
			_sleep(true)
		return
	if from_here > gives_up:
		end(false)
	elif player.global_position.distance_to(boat.global_position) < found_at + 1.2 and _distance_to_boat(player.global_position) < found_at:
		_found()


func _found() -> void:
	end(true)
	creak.active = false
	Lines.say("fog_found", 4.5)
	# The world comes back, first to the ears.
	bell.sound_now()
	for one: Array in [[1.2, &"life_blackbird", Vector3(18, 5, 14)], [2.6, &"life_coot", Vector3(-14, 0, -20)], [3.6, &"life_finch", Vector3(-20, 6, 12)], [5.0, &"life_blackbird", Vector3(26, 6, -4)]]:
		get_tree().create_timer(one[0]).timeout.connect(_sing.bind(one[1], one[2]))
	# The one who knew it all along comes to look, too.
	cow.come_to(ground.player())
	var inland: Vector2 = shore(BERTHS[_berth], -5.0)
	var lake: Vector2 = shore(BERTHS[_berth], 5.0)
	again.global_position = _shape.on_ground(inland)
	again.rotation.y = atan2(lake.x - inland.x, lake.y - inland.y)
	again.visible = true
	again.process_mode = Node.PROCESS_MODE_INHERIT


func _sing(what: StringName, aside: Vector3) -> void:
	SkillSounds.play(self, what, ground.player().global_position + aside, 6.0)


## Metres to the side of the boat, not to its middle.
func _distance_to_boat(at: Vector3) -> float:
	var local: Vector3 = boat.to_local(at)
	return Vector2(maxf(absf(local.x) - 0.65, 0.0), maxf(absf(local.z) - 2.3, 0.0)).length()


func _on_call(_at: Vector3) -> void:
	if searching:
		cow.come_to(ground.player())


func _on_answer(from: Vector3, loud_db: float) -> void:
	if cow.process_mode != Node.PROCESS_MODE_DISABLED:
		rings.show_sound(from, loud_db, 0.0)


func _change_rings() -> void:
	Listening.rings = not Listening.rings
	Lines.say("fog_rings_on" if Listening.rings else "fog_rings_off", 2.6)
	if Listening.rings:
		rings.show_sound(ground.player().global_position + (ground.player().get_node("Body") as Node3D).global_basis.z * -6.0 + Vector3.UP, -6.0, 0.9)


func _sleep(yes: bool) -> void:
	for one: Node in [cow, bell, creak]:
		one.process_mode = Node.PROCESS_MODE_DISABLED if yes else Node.PROCESS_MODE_INHERIT
	creak.active = not yes


func _moor(berth: int) -> void:
	_berth = berth
	var at: Vector2 = shore(BERTHS[berth], 2.6)
	var ashore: Vector2 = shore(BERTHS[berth], -3.0)
	boat.position = Vector3(at.x, _shape.water_level_at(at.x, at.y), at.y)
	boat.rotation.y = atan2(at.x - ashore.x, at.y - ashore.y)
	creak.active = true


## A place on dry land, neither too near the boat nor too far.
func _somewhere() -> Vector2:
	var goal := Vector2(boat.position.x, boat.position.z)
	for i: int in 200:
		var at: Vector2 = MIDDLE + Vector2.from_angle(randf() * TAU) * CLEARING * 0.9 * sqrt(randf())
		var far: float = at.distance_to(goal)
		if far > start_away.x and far < start_away.y and LakeBay.ratio(at.x, at.y) > 1.12:
			return at
	return MIDDLE + Vector2(0, 24)


# --- Building ----------------------------------------------------------------------------

## A log house at the water, open to the lake. It muffles, and it answers.
func _build_house() -> void:
	var house := Node3D.new()
	var at: Vector2 = shore(HOUSE_AT, -1.5)
	var out: Vector2 = shore(HOUSE_AT, 6.0) - at
	house.position = _shape.on_ground(at)
	house.position.y = maxf(house.position.y, LakeBay.LEVEL + 0.25)
	house.rotation.y = atan2(out.x, out.y)
	add_child(house)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var sketch := MeshSketch.new()
	var body := StaticBody3D.new()
	house.add_child(body)
	var rows: int = 11
	for i: int in rows:
		var y: float = (i + 0.5) * HOUSE.y / rows
		for x: float in [-1.0, 1.0]:
			sketch.box(Vector3(x * HOUSE.x * 0.5, y, 0), Vector3(0.18, HOUSE.y / rows - 0.012, HOUSE.z), BuildingParts.shade(BuildingParts.OLD_LOG, rng))
		sketch.box(Vector3(0, y, -HOUSE.z * 0.5), Vector3(HOUSE.x, HOUSE.y / rows - 0.012, 0.18), BuildingParts.shade(BuildingParts.OLD_LOG, rng))
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			sketch.stick(Vector3(x * HOUSE.x * 0.5, -1.4, z * HOUSE.z * 0.5), Vector3(x * HOUSE.x * 0.5, HOUSE.y, z * HOUSE.z * 0.5), 0.13, 0.12, 8, BuildingParts.OLD_LOG)
		BuildingParts.add_box(body, Vector3(x * HOUSE.x * 0.5, HOUSE.y * 0.5, 0), Vector3(0.2, HOUSE.y, HOUSE.z))
		var side := EchoWall.new()
		side.wide = HOUSE.z
		side.position = Vector3(x * HOUSE.x * 0.5, 1.4, 0)
		side.rotation.y = PI * 0.5
		house.add_child(side)
	BuildingParts.add_box(body, Vector3(0, HOUSE.y * 0.5, -HOUSE.z * 0.5), Vector3(HOUSE.x, HOUSE.y, 0.2))
	BuildingParts.weighted_roof(sketch, HOUSE.x, HOUSE.z, HOUSE.y, 1.5, 0.5, 0.45, rng)
	BuildingParts.add_mesh(house, sketch)
	var back := EchoWall.new()
	back.wide = HOUSE.x
	back.position = Vector3(0, 1.4, -HOUSE.z * 0.5)
	house.add_child(back)


## A bell on a frame at the landing, for boats in fog.
func _build_bell() -> void:
	var foot: Vector3 = _shape.on_ground(shore(BELL_AT, -2.0))
	var frame := Node3D.new()
	frame.position = foot
	add_child(frame)
	var sketch := MeshSketch.new()
	for x: float in [-0.7, 0.7]:
		sketch.stick(Vector3(x * 1.3, -0.4, 0), Vector3(x, 2.6, 0), 0.10, 0.08, 8, BuildingParts.OLD_LOG)
	sketch.box(Vector3(0, 2.6, 0), Vector3(1.8, 0.14, 0.14), BuildingParts.OLD_LOG)
	BuildingParts.add_mesh(frame, sketch)
	var bronze := MeshSketch.new()
	var tone := Color(0.42, 0.31, 0.15)
	bronze.stick(Vector3(0, 2.52, 0), Vector3(0, 2.40, 0), 0.06, 0.14, 12, tone)
	bronze.stick(Vector3(0, 2.40, 0), Vector3(0, 2.14, 0), 0.14, 0.19, 12, tone)
	bronze.stick(Vector3(0, 2.14, 0), Vector3(0, 2.05, 0), 0.19, 0.25, 12, tone)
	frame.add_child(Tools.assemble(bronze, null, tone, 0.4))
	bell.sounds = [&"chapel_bell"]
	bell.pause = Vector2(11.0, 11.0)
	bell.loud_db = 4.0
	bell.size = 9.0
	bell.pitch = 1.12
	bell.position = Vector3(0, 2.3, 0)
	frame.add_child(bell)
