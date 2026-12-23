class_name CraftsGround
extends Node3D
## The crafts in the south of the test world: the wood on the hill with its
## clearing, a stake to hit, the chute and the landing below.

const STAKE := Vector2(11.5, 167.0)

var stations: Dictionary = {}
var chute: LogChute
var woodcutter := CraftTeacher.new()
var quarry := RockYard.new()
var quarrywoman := CraftTeacher.new()
var ring := WrestlingRing.new()
var wrestler := Wrestler.new()

var _shape: TerrainShape = TerrainShape.shared()
var _stake := Node3D.new()


func _ready() -> void:
	_wood()
	_rock()
	_swing()
	LandTraces.bring_back(self)


func player() -> Player:
	return get_tree().get_first_node_in_group(&"player")


func _station(id: StringName, at: Vector2, turn: float, title: String, offer: String, start: Callable) -> void:
	var station := Station.new(_shape.on_ground(at), turn, title, offer)
	station.used.connect(start)
	add_child(station)
	stations[id] = station


func _teacher(who: CraftTeacher, at: Vector2, turn: float, look: FigureLook) -> void:
	who.look = look
	who.position = _shape.on_ground(at)
	who.rotation_degrees.y = turn
	add_child(who)


static func _plain_look() -> FigureLook:
	var it := FigureLook.new()
	it.has_cloak = false
	it.armed = false
	it.feather = false
	it.slashed_sleeves = false
	it.garment = FigureLook.Garment.TUNIC
	return it


# --- Felling ------------------------------------------------------------------------

func _wood() -> void:
	StandingTrees.allow(CraftsShape.WOOD, CraftsShape.WOOD_RADIUS + 4.0)
	SkillSounds.prepare([&"chop", &"creak", &"land_dirt", &"land_leaves", &"land_wood", &"thunder_near", &"wind_leaves"])
	chute = LogChute.new(CraftsShape.CHUTE, CraftsShape.LANDING)
	add_child(chute)
	var look: FigureLook = _plain_look()
	look.age = 0.62
	look.face = &"old_man"
	look.hair_style = &"jaw"
	look.beard = 0.95
	look.hair = Color(0.30, 0.27, 0.24)
	look.headwear = FigureLook.Headwear.CAP
	look.main_color = Color(0.150, 0.110, 0.060)
	look.hose_left = Color(0.10, 0.09, 0.07)
	look.hose_right = Color(0.10, 0.09, 0.07)
	_teacher(woodcutter, Vector2(6.4, 161.8), 180.0, look)
	_station(&"felling", Vector2(8.4, 160.6), 180.0, "Woodcutters", "Take the axe", fell)
	_stake.position = _shape.on_ground(STAKE)
	add_child(_stake)
	var sketch := MeshSketch.new()
	sketch.stick(Vector3(0, -0.4, 0), Vector3(0, 1.25, 0), 0.05, 0.042, 8, BuildingParts.CUT_WOOD, true)
	sketch.box(Vector3(0.13, 1.08, 0), Vector3(0.26, 0.17, 0.006), Color(0.52, 0.06, 0.035, 0.35))
	BuildingParts.add_mesh(_stake, sketch)


func fell() -> void:
	var skill := Felling.new()
	skill.stake = _stake.position
	skill.felled.connect(_on_felled)
	player().take_up(skill)
	woodcutter.teach("fell_intro")


## A hit drives the stake into the ground.
func _on_felled(_tree: FallingTree, miss: float) -> void:
	if miss >= 0.0 and miss < 0.75:
		create_tween().tween_property(_stake, "position:y", _stake.position.y - 1.0, 0.12)


# --- Rock ---------------------------------------------------------------------------

func _rock() -> void:
	add_child(quarry)
	var look: FigureLook = _plain_look()
	look.woman = true
	look.face = &"woman_5"
	look.hair_style = &"tied"
	look.beard = 0.0
	look.stubble = 0.0
	look.hair_length = 0.3
	look.garment = FigureLook.Garment.KIRTLE
	look.apron = true
	look.age = 0.45
	look.hair = Color(0.16, 0.09, 0.05)
	look.headwear = FigureLook.Headwear.KERCHIEF
	look.main_color = Color(0.105, 0.125, 0.140)
	look.hose_left = Color(0.13, 0.10, 0.07)
	look.hose_right = Color(0.13, 0.10, 0.07)
	_teacher(quarrywoman, RockYard.door() + Vector2(-2.6, 1.2), 0.0, look)
	_station(&"rock", RockYard.door() + Vector2(2.4, 0.2), 0.0, "Rock", "Take the pickaxe", dig)


func dig() -> void:
	player().take_up(Quarrying.new())
	quarrywoman.teach("rock_intro")


# --- Schwingen -----------------------------------------------------------------------

func _swing() -> void:
	add_child(ring)
	var look: FigureLook = _plain_look()
	look.height = 1.03
	look.face = &"man_2"
	look.hair_style = &"parted"
	look.stoutness = 1.10
	look.age = 0.18
	look.beard = 0.35
	look.hair = Color(0.17, 0.095, 0.045)
	look.headwear = FigureLook.Headwear.NONE
	look.garment = FigureLook.Garment.DOUBLET
	look.main_color = Color(0.46, 0.40, 0.29)
	look.hose_left = Color(0.20, 0.14, 0.08)
	look.hose_right = Color(0.20, 0.14, 0.08)
	_teacher(wrestler, WrestlingRing.MIDDLE + Vector2(0.0, 1.4), 0.0, look)
	_station(&"wrestling", WrestlingRing.MIDDLE + Vector2(-3.4, -4.6), 0.0, "Swinging", "Grip the breeches", swing)


func swing() -> void:
	var skill := Wrestling.new()
	skill.other = wrestler
	skill.ring = ring.middle()
	player().take_up(skill)
	wrestler.teach("swing_intro")
