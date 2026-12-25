class_name KitTown
extends Node3D
## Builds a town of the kit from its file of places.

@export_file("*.json") var places_file: String = "res://data/valley/town_places.json"

## The name of the place in TownStates.
@export var place: StringName = &"valley"

const WELL_STONE := Color(0.345, 0.310, 0.240, 1.0)
const WELL_RADIUS: float = 1.05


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
	for building: Dictionary in places.buildings:
		var at := Vector2(building.at[0], building.at[1])
		var facing: float = deg_to_rad(building.facing)
		var node: Node3D
		if building.kind == "chapel":
			var chapel := Chapel.new()
			chapel.can_enter = not building.get("closed", false)
			chapel.luck = int(building.wish.get("luck", 5))
			node = chapel
			node.transform = Transform3D(Basis(Vector3.UP, facing), Vector3(at.x, building.floor, at.y))
		else:
			var house := KitHouse.new(KitWish.from(TownStates.words(place, building)), at, facing, land, water)
			house.draw()
			node = house.node()
			if house.leaf != null:
				doors[building.name] = house.leaf
			if house.chimney != Vector3.ZERO and house.lived_in and not building.get("smokeless", false):
				var smoke := RoofSmoke.new()
				smoke.position = house.chimney
				add_child(smoke)
		node.name = String(building.name).to_pascal_case()
		add_child(node)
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
