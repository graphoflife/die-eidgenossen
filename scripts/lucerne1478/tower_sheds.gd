extends Node3D
## Two sheds of boards on piles between the chapel bridge and the water tower,
## as on the woodcut of 1507: the way in for the watch.

@export var size := Vector2(4.6, 5.0)
@export var eaves: float = 3.2

const SHINGLES := Color(0.330, 0.250, 0.175, 0.5)
const PLANKS := Color(0.260, 0.135, 0.062, 0.0)


func _ready() -> void:
	var shape: TerrainShape = TerrainShape.shared()
	var tower: Vector2 = Plan1478.site("wasserturm")
	var line: PackedVector2Array = Plan1478.bridge("kapellbruecke")
	var near := Vector2.INF
	for i: int in line.size() - 1:
		var spot: Vector2 = Geometry2D.get_closest_point_to_segment(tower, line[i], line[i + 1])
		if spot.distance_to(tower) < near.distance_to(tower):
			near = spot
	var way: Vector2 = (tower - near).normalized()
	var from: Vector2 = near + way * 1.75
	var to: Vector2 = tower - way * 4.9
	var middle: Vector2 = (from + to) * 0.5
	var deck: float = shape.water_line() + 2.7
	var place := Transform3D(Basis(Vector3.UP, atan2(way.x, way.y)), Vector3(middle.x, deck, middle.y))
	var long: float = from.distance_to(to)
	var site := SiteSketch.new(place.origin, shape)
	site.rng.seed = 1507
	for part: int in 2:
		# The second, lower one leans against the first.
		var wide: float = size.x if part == 0 else 2.6
		var here := place.translated_local(Vector3(0.0 if part == 0 else (size.x + 2.6) * 0.5, 0.0 if part == 0 else -0.5, 0.0))
		var high: float = eaves if part == 0 else 2.3
		var foot := Vector2(wide, long)
		for x: float in [-0.5, 0.5]:
			for z: float in [-0.35, 0.35]:
				var top: Vector3 = here * Vector3(x * (wide - 0.4), 0.0, z * long)
				site.pile(Vector3(top.x, shape.height_at(top.x, top.z) - 0.6, top.z), top, 0.2, site.shade(BuildingParts.OLD_LOG * 0.65))
		site.block(here * Vector3(0, -0.12, 0), Vector3(wide + 0.3, 0.26, long + 0.1), TownParts.BEAM * 1.3, here.basis)
		FarmBuildings._walls(site, here, foot, 0.0, high, site.shade(PLANKS, 0.1))
		FarmBuildings._gables(site, here, foot, high, wide * 0.42, PLANKS)
		FarmBuildings.saddle(site, here, foot, high, wide * 0.42, 0.5, 0.0, SHINGLES)
		site.solid(here * Vector3(0, high * 0.5, 0), Vector3(wide, high + 0.4, long), here.basis)
	site.finish()
	var body := StaticBody3D.new()
	add_child(body)
	for mesh: ArrayMesh in site.meshes:
		var instance := MeshInstance3D.new()
		instance.mesh = mesh
		instance.material_override = BuildingParts.material()
		instance.position = site.origin
		add_child(instance)
	for i: int in site.box_places.size():
		BuildingParts.add_box(body, site.box_places[i].origin, site.box_sizes[i], site.box_places[i].basis)
