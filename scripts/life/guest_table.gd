class_name GuestTable
extends Node3D
## A table with two benches and people who want something to drink. It has a
## murmur of its own that gets clear when one is near, and it reacts as one body.
## Origin on the floor in the middle, benches along x.

const LONG: float = 2.0
const DEEP: float = 0.72
const HIGH: float = 0.74
const BENCH: float = 0.66
const SEAT: float = 0.44

## Where they sit: x along the bench, and side -1 or 1.
@export var seats: Array[Vector2] = [Vector2(-0.5, 1), Vector2(0.5, 1), Vector2(-0.5, -1), Vector2(0.5, -1)]
## Number of the one who does not drink, -1 = nobody.
@export var abstains: int = -1
@export var tone: float = 1.0
@export var random_seed: int = 3
@export_group("Murmur")
@export var clear_at: float = 1.7
@export var dull_at: float = 4.0
@export var murmur_db: float = -13.0

var guests: Array[SeatedGuest] = []
var body := StaticBody3D.new()

var _murmur: AudioStreamPlayer3D
var _quiet: float = 0.0
var _clear: float = 0.0


func _ready() -> void:
	add_to_group(Tray.WANTS)
	SkillSounds.prepare([&"crowd_oh", &"crowd_laugh", &"clay_clink"])
	_build()
	_murmur = Sounds.player_3d(self, &"murmur", -60.0, 1.8, Sounds.NEAR, true)
	_murmur.position.y = 1.1
	_murmur.pitch_scale = tone
	_murmur.max_distance = 22.0
	_murmur.play(random_seed * 3.7)


# --- What a tray asks -----------------------------------------------------------------

func wants(thing: Carried) -> bool:
	return thing is WineJug and (thing as WineJug).full > 0.9 and guests.any(func(one: SeatedGuest) -> bool: return one.wants_jug)


## In front of the thirsty one who is nearest.
func place_for(thing: Carried) -> Vector3:
	var who: SeatedGuest = _thirsty(thing.global_position)
	return _spot(who) if who != null else Vector3.INF


func given(thing: Carried) -> void:
	var who: SeatedGuest = _thirsty(thing.global_position)
	if who != null:
		who.receive(thing as WineJug)


func _thirsty(near: Vector3) -> SeatedGuest:
	var best: SeatedGuest = null
	for one: SeatedGuest in guests:
		if one.wants_jug and (best == null or _spot(one).distance_to(near) < _spot(best).distance_to(near)):
			best = one
	return best


func _spot(who: SeatedGuest) -> Vector3:
	return who.to_global(Vector3(0.17, HIGH + 0.026, SeatedGuest.HIPS_BACK - BENCH + 0.23))


# --- One body -----------------------------------------------------------------------------

func say_oh(at: Vector3) -> void:
	_react(&"crowd_oh", at, 1.0, -3.0)


func laugh(at: Vector3) -> void:
	_react(&"crowd_laugh", at, 2.2, -4.0)


## Fists on the table.
func drum() -> void:
	for i: int in 7:
		get_tree().create_timer(0.17 * i + randf() * 0.03).timeout.connect(func() -> void:
			SkillSounds.play(self, &"step_wood", to_global(Vector3(randf_range(-0.8, 0.8), HIGH, 0)), -2.0, 0.8))


## Nobody is near: not even the murmur runs.
func hush(on: bool) -> void:
	_murmur.stream_paused = on


func _react(sound: StringName, at: Vector3, seconds: float, db: float) -> void:
	_quiet = seconds
	SkillSounds.play(self, sound, to_global(Vector3(0, 1.1, 0)), db, tone)
	for one: SeatedGuest in guests:
		one.glance(at, seconds + randf() * 0.5)


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	var ear: Vector3 = player.global_position if player != null else camera.global_position
	var out: Vector3 = (to_local(ear).abs() - Vector3(LONG, 9, DEEP) * 0.5).max(Vector3.ZERO)
	_clear = lerpf(_clear, smoothstep(dull_at, clear_at, Vector2(out.x, out.z).length()), 1.0 - exp(-4.0 * delta))
	_quiet -= delta
	_murmur.volume_db = lerpf(_murmur.volume_db, murmur_db + 11.0 * _clear - (16.0 if _quiet > 0.0 else 0.0), 1.0 - exp(-9.0 * delta))
	_murmur.attenuation_filter_db = -30.0 * (1.0 - _clear)
	_murmur.attenuation_filter_cutoff_hz = lerpf(500.0, 12000.0, _clear * _clear)


# --- Building --------------------------------------------------------------------------------

func _build() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = random_seed
	var wood := MeshSketch.new()
	add_child(body)
	for k: int in 4:
		wood.box(Vector3(0, HIGH, -DEEP * 0.375 + k * DEEP * 0.25), Vector3(LONG, 0.05, DEEP * 0.25 - 0.008), BuildingParts.shade(BuildingParts.PLANK, rng))
	for x: float in [-0.8, 0.8]:
		wood.box(Vector3(x, 0.36, 0), Vector3(0.08, 0.72, DEEP * 0.8), BuildingParts.OLD_LOG)
	BuildingParts.add_box(body, Vector3(0, HIGH * 0.5, 0), Vector3(LONG, HIGH + 0.05, DEEP))
	for side: float in [-1.0, 1.0]:
		wood.box(Vector3(0, SEAT - 0.022, side * BENCH), Vector3(LONG, 0.044, 0.27), BuildingParts.shade(BuildingParts.PLANK, rng))
		for x: float in [-0.8, 0.8]:
			wood.box(Vector3(x, 0.21, side * BENCH), Vector3(0.06, 0.42, 0.22), BuildingParts.OLD_LOG)
		BuildingParts.add_box(body, Vector3(0, SEAT * 0.5, side * BENCH), Vector3(LONG, SEAT, 0.27))
	BuildingParts.add_mesh(self, wood)
	for i: int in seats.size():
		var one := SeatedGuest.new()
		one.look = grey_look(rng)
		one.seat_height = SEAT
		one.abstains = i == abstains
		var side: float = seats[i].y
		one.position = Vector3(seats[i].x, 0, side * (BENCH - SeatedGuest.HIPS_BACK))
		one.rotation.y = 0.0 if side > 0.0 else PI
		add_child(one)
		guests.append(one)
		# Nobody walks through a back; what leans out of it is only an elbow.
		BuildingParts.add_box(body, Vector3(seats[i].x, 0.85, side * (BENCH + 0.01)), Vector3(0.44, 0.85, 0.28))


## Plain people in grey, for a trial.
static func grey_look(rng: RandomNumberGenerator) -> FigureLook:
	var look := FigureLook.new()
	var grey: float = rng.randf_range(0.12, 0.26)
	look.woman = rng.randf() < 0.4
	look.face = StringName("%s_%d" % ["woman" if look.woman else "man", rng.randi_range(1, 4)])
	look.hair_style = &"tied" if look.woman else ([&"short", &"page"] as Array)[rng.randi() % 2]
	look.garment = FigureLook.Garment.KIRTLE if look.woman else FigureLook.Garment.TUNIC
	look.headwear = FigureLook.Headwear.NONE
	look.height = rng.randf_range(0.92, 1.0)
	look.beard = 0.0 if look.woman or rng.randf() < 0.5 else 0.6
	look.stubble = 0.0 if look.woman else 0.5
	for key: StringName in [&"main_color", &"second_color", &"hose_left", &"hose_right", &"hat_color"]:
		look.set(key, Color(grey, grey, grey * 1.04) * rng.randf_range(0.75, 1.25))
	look.main_color.a = 1.0
	look.hair = Color(0.17, 0.10, 0.05) * rng.randf_range(0.6, 1.8)
	look.armed = false
	look.feather = false
	look.has_cloak = false
	look.slashed_sleeves = false
	look.tall_boots = false
	return look
