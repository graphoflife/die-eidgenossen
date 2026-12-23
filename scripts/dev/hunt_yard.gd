class_name HuntYard
extends Node3D
## The hunting ground of the test world: an old hunter, a game trail that
## forks, and two meadows by the forest where the animals may feed.

const HUNTER := Vector2(59.0, -71.5)
## Where they feed: at the end of the left and of the right way.
const MEADOWS: Array[Vector2] = [Vector2(18, -132), Vector2(140, -66)]
## Ricks of hay and walls to hide behind: [place, turn in degrees, wall?].
const COVER: Array[Array] = [
	[Vector2(48, -121), 20.0, false], [Vector2(36, -119), 75.0, true], [Vector2(33, -137), 10.0, false],
	[Vector2(114, -88), 40.0, false], [Vector2(119, -73), 100.0, true], [Vector2(127, -86), 60.0, false]]

var field := HuntField.new()
var stations: Dictionary[StringName, Station] = {}

var _shape: TerrainShape = TerrainShape.shared()
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 1450
	add_to_group(&"hunt_yard")
	add_child(field)
	_station(&"chamois", Vector2(63.0, -72.5), 20.0, "Hunt: chamois", "Take the crossbow", hunt.bind(&"chamois"))
	_station(&"hare", Vector2(55.0, -72.5), -20.0, "Hunt: hare", "Take the crossbow", hunt.bind(&"hare"))
	_hunter()
	_cover()


func _station(id: StringName, at: Vector2, turn: float, title: String, offer: String, start: Callable) -> void:
	var station := Station.new(_shape.on_ground(at), turn, title, offer)
	station.used.connect(start)
	add_child(station)
	stations[id] = station


## side: 0 = they went left, 1 = right, -1 = by chance.
func hunt(kind: StringName, side: int = -1) -> Hunting:
	if side < 0:
		side = randi() % 2
	var skill := Hunting.new()
	skill.field = field
	field.begin(kind, DevShape.game_trails[0], DevShape.game_trails[1 + side], DevShape.game_trails[2 - side], _shape.on_ground(MEADOWS[side]))
	(get_tree().get_first_node_in_group(&"player") as Player).take_up(skill)
	return skill


func _hunter() -> void:
	var look := FigureLook.new()
	look.face = &"man_5"
	look.hair_style = &"jaw"
	look.hair = Color(0.30, 0.27, 0.24)
	look.beard = 0.8
	look.age = 0.6
	look.main_color = Color(0.085, 0.095, 0.050)
	look.hose_left = Color(0.13, 0.085, 0.050)
	look.hose_right = look.hose_left
	look.slashed_sleeves = false
	look.headwear = FigureLook.Headwear.HOOD
	look.has_cloak = true
	look.armed = false
	look.feather = false
	var hunter := Figure.new()
	hunter.look = look
	hunter.motion_seed = 77
	hunter.position = _shape.on_ground(HUNTER)
	hunter.rotation.y = PI
	add_child(hunter)
	var talk := Interactable.new()
	talk.text = "Ask the hunter"
	talk.position = hunter.position
	talk.radius = 2.0
	talk.used.connect(func() -> void: Lines.say(["hunt_start", "hunt_leave", "hunt_wind"].pick_random(), 5.0))
	add_child(talk)
	var body := StaticBody3D.new()
	add_child(body)
	BuildingParts.add_box(body, hunter.position + Vector3.UP * 0.9, Vector3(0.5, 1.8, 0.5))


func _cover() -> void:
	var sketch := MeshSketch.new()
	var body := StaticBody3D.new()
	add_child(body)
	for one: Array in COVER:
		var foot: Vector3 = _shape.on_ground(one[0])
		var turn := Basis(Vector3.UP, deg_to_rad(one[1]))
		if one[2]:
			var half: Vector3 = turn.z * 2.6
			var a: Vector3 = _shape.on_ground(Vector2(foot.x - half.x, foot.z - half.z))
			var b: Vector3 = _shape.on_ground(Vector2(foot.x + half.x, foot.z + half.z))
			FightYard.dry_wall(sketch, body, a, b, _rng)
		else:
			StreetProps.hay(sketch, Transform3D(turn, foot), _rng, 1.5)
			BuildingParts.add_box(body, foot + Vector3.UP * 0.65, Vector3(1.7, 1.3, 1.7), turn)
	BuildingParts.add_mesh(self, sketch)
