class_name MusicYard
extends Node3D
## The music corner of the test world: a fire with two logs to sit on, three
## instruments to pick up, and further down the pasture.

const FIRE := Vector2(-98.0, 62.0)
const HORN := Vector2(-116.0, 70.0)

var stations: Dictionary = {}
var teachers: Dictionary = {}
var pasture := MusicPasture.new()
var dancers := Dancers.new()
var seats: Array[MusicSeat] = []

var _shape: TerrainShape = TerrainShape.shared()
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 1527
	_fireside()
	_station(&"fife", FIRE + Vector2(4.2, 2.6), -120.0, "Fife", "Take the fife")
	_station(&"truempi", FIRE + Vector2(4.6, -2.2), -60.0, "Trümpi", "Take the jew's harp")
	_station(&"alphorn", HORN + Vector2(3.4, 1.6), -90.0, "Alphorn", "Lift the alphorn")
	# For the years from about 1885; here in the test world it always lies ready.
	_station(&"oergeli", FIRE + Vector2(6.6, 0.4), -90.0, "Handörgeli", "Take the Handörgeli")
	add_child(MusicEffect.new())
	add_child(pasture)
	dancers.position = _shape.on_ground(FIRE + Vector2(-1.5, 7.5))
	add_child(dancers)
	_teacher(&"lhomme_arme", FIRE + Vector2(-2.4, -2.6), -140.0, {face = &"man_1", hair_style = &"parted", garment = FigureLook.Garment.DOUBLET, headwear = FigureLook.Headwear.CAP, main_color = Color(0.20, 0.055, 0.03), beard = 0.3, hair = Color(0.22, 0.13, 0.06)}, "Learn \"L'homme armé\" from the piper")
	_teacher(&"evening_call", HORN + Vector2(-0.6, -2.6), 95.0, {face = &"man_5", hair_style = &"jaw", garment = FigureLook.Garment.TUNIC, headwear = FigureLook.Headwear.CAP, main_color = Color(0.34, 0.27, 0.17), beard = 0.9, hair = Color(0.12, 0.09, 0.07), age = 0.5}, "Learn the evening call from the herdsman")


func player() -> Player:
	return get_tree().get_first_node_in_group(&"player")


func _station(id: StringName, at: Vector2, turn: float, title: String, offer: String) -> void:
	var station := Station.new(_shape.on_ground(at), turn, title, offer)
	station.used.connect(func() -> void: player().take_up(Playing.new(id)))
	add_child(station)
	stations[id] = station


func _fireside() -> void:
	var fire := HearthFire.new()
	fire.position = _shape.on_ground(FIRE, 0.02)
	add_child(fire)
	var stones := MeshSketch.new()
	for i: int in 9:
		var angle: float = TAU * i / 9.0
		var at: Vector3 = fire.position + Vector3(cos(angle), 0.03, sin(angle)) * 0.62
		stones.box(at, Vector3(0.24, 0.18, 0.17) * _rng.randf_range(0.8, 1.2), BuildingParts.shade(BuildingParts.STONE, _rng), Basis(Vector3.UP, -angle + PI * 0.5) * Basis(Vector3.RIGHT, _rng.randf_range(-0.3, 0.3)))
	var body := StaticBody3D.new()
	add_child(body)
	for angle: float in [0.15, 2.2]:
		var way := Vector3(sin(angle), 0, cos(angle))
		var along: Vector3 = way.cross(Vector3.UP)
		var middle: Vector3 = _shape.on_ground(FIRE + Vector2(way.x, way.z) * 1.75)
		stones.cut_log(middle - along * 0.95 + Vector3.UP * 0.21, middle + along * 0.95 + Vector3.UP * 0.21, 0.225, BuildingParts.OLD_LOG, BuildingParts.PLANK, 12)
		BuildingParts.add_box(body, middle + Vector3.UP * 0.2, Vector3(0.40, 0.40, 1.9), Basis(Vector3.UP, atan2(along.x, along.z)))
		var seat := MusicSeat.new()
		seat.height = 0.44
		seat.position = middle
		seat.rotation.y = atan2(way.x, way.z)
		add_child(seat)
		seats.append(seat)
	BuildingParts.add_mesh(self, stones)


func _teacher(tune: StringName, at: Vector2, turn: float, values: Dictionary, offer: String) -> void:
	var look := FigureLook.new()
	for key: StringName in values:
		look.set(key, values[key])
	look.armed = false
	look.feather = false
	look.has_cloak = false
	var teacher := MusicTeacher.new(tune, look)
	teacher.position = _shape.on_ground(at)
	teacher.rotation_degrees.y = turn
	add_child(teacher)
	teachers[tune] = teacher
	var spot := Interactable.new()
	spot.text = offer
	spot.radius = 1.9
	spot.used.connect(func() -> void: teacher.teach(player()))
	teacher.add_child(spot)
