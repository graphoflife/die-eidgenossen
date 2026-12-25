class_name KitTown
extends Node3D
## Builds a town of the kit from its file of places.

@export_file("*.json") var places_file: String = "res://data/valley/town_places.json"

## The name of the place in TownStates.
@export var place: StringName = &"valley"

const WELL_STONE := Color(0.345, 0.310, 0.240, 1.0)
const WELL_RADIUS: float = 1.05
## Age of a chapel from which plaster is missing.
const CHAPEL_WORN_FROM: float = 0.8


const GROUP: StringName = &"kit_towns"

## Name of a house: the leaf of its front door, for whoever goes in and out.
var doors: Dictionary[String, SwingDoor] = {}

var _heavy: Array[Dictionary] = []


func _ready() -> void:
	add_to_group(GROUP)
	Ahead.finish(self)
	# Real bodies need the scene around them.
	for i: int in _heavy.size():
		var thing: Dictionary = _heavy[i]
		HeavyThings.put_up(self, thing.kind, Transform3D(Basis(Vector3.UP, deg_to_rad(thing.facing)), Vector3(thing.at[0], 0, thing.at[1])), i)
	_heavy.clear()


func build_ahead() -> void:
	var shape: TerrainShape = TerrainShape.shared()
	var land := func(at: Vector2) -> float: return shape.height_at(at.x, at.y)
	var water := func(at: Vector2) -> float: return shape.water_level_at(at.x, at.y)
	var places := TownPlaces.new(places_file)
	# Every core draws a house; they enter in the order of the file.
	var words: Array[Dictionary] = []
	for building: Dictionary in places.buildings:
		words.append({} if building.kind == "chapel" else TownStates.words(place, building))
	var houses: Array[KitHouse] = []
	houses.resize(words.size())
	var nodes: Array[Node3D] = []
	nodes.resize(words.size())
	Ahead.wait_for_group(Ahead.add_group(func(i: int) -> void:
		var building: Dictionary = places.buildings[i]
		var at := Vector2(building.at[0], building.at[1])
		var facing: float = deg_to_rad(building.facing)
		if building.kind == "chapel":
			nodes[i] = _chapel(building, Transform3D(Basis(Vector3.UP, facing), Vector3(at.x, building.floor, at.y)))
		else:
			houses[i] = KitHouse.new(KitWish.from(words[i]), at, facing, land, water)
			houses[i].draw()
			nodes[i] = houses[i].node()
		Ahead.build(nodes[i]), words.size()))
	for i: int in nodes.size():
		var building: Dictionary = places.buildings[i]
		var house: KitHouse = houses[i]
		if house != null and house.leaf != null:
			doors[building.name] = house.leaf
		if house != null and house.chimney != Vector3.ZERO and house.lived_in and not building.get("smokeless", false):
			var smoke := RoofSmoke.new()
			smoke.position = house.chimney
			add_child(smoke)
		nodes[i].name = String(building.name).to_pascal_case()
		add_child(nodes[i])
	for one: Dictionary in places.rock_doors:
		var closing := KitRockDoor.new()
		closing.opening = Vector2(one.opening[0], one.opening[1])
		closing.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(one.facing)), Vector3(one.at[0], one.at[1], one.at[2]))
		closing.name = String(one.name).to_pascal_case() + "Door"
		add_child(closing)
	var yard := KitYard.new(land)
	for thing: Dictionary in places.things:
		if HeavyThings.ROOM.has(thing.kind):
			_heavy.append(thing)
		else:
			yard.draw(thing)
	var around := Node3D.new()
	around.name = "Yards"
	around.set_meta(&"maker", "kit_yard")
	add_child(around)
	yard.add_to(around)
	if not places.square.is_empty():
		_well(places.square, land)


func _chapel(building: Dictionary, stands: Transform3D) -> Chapel:
	var chapel := Chapel.new()
	chapel.can_enter = not building.get("closed", false)
	chapel.luck = int(building.wish.get("luck", 5))
	# People look after their chapel longer than after their houses.
	chapel.kept = 1.0 if float(building.wish.get("age", 0.4)) < CHAPEL_WORN_FROM else 0.98
	chapel.transform = stands
	return chapel


func _well(square: PackedVector2Array, land: Callable) -> void:
	var middle := Vector2.ZERO
	for corner: Vector2 in square:
		middle += corner / square.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var sketch := MeshSketch.new()
	var foot := Vector3(middle.x, land.call(middle), middle.y)
	StreetProps.well(sketch, Transform3D(Basis(Vector3.UP, 0.35), foot), rng, WELL_STONE, true)
	BuildingParts.add_mesh(self, sketch)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var ring := CylinderShape3D.new()
	ring.radius = WELL_RADIUS
	ring.height = 1.1
	shape.shape = ring
	shape.position = foot + Vector3.UP * 0.4
	body.add_child(shape)
	add_child(body)
