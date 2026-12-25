extends Node3D
## The Schal, the market hall of the council, stood in the middle of the Wine
## Market until about 1481. Meat and bread were sold there. Only its place and
## its end are known; the shape is a guess: open below, a store under shingles.

@export var size := Vector2(7.6, 13.0)
@export var turn_degrees: float = 60.0
## From the middle of the Wine Market.
@export var offset := Vector2(-7.5, 4.5)
@export var open_high: float = 3.1
@export var eaves: float = 5.7

const HEAVY := Color(0.200, 0.105, 0.050, 0.0)
const PLANKS := Color(0.300, 0.150, 0.065, 0.0)
const SHINGLES := Color(0.330, 0.255, 0.180, 0.5)


var _roof: Array = []


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	add_to_group(&"roofs")
	var shape: TerrainShape = TerrainShape.shared()
	var at: Vector2 = Plan1478.square("Weinmarkt") + offset
	var place := Transform3D(Basis(Vector3.UP, deg_to_rad(turn_degrees)), shape.on_ground(at))
	var site := SiteSketch.new(place.origin, shape)
	site.rng.seed = 1481
	_roof = [place * Vector3(0, open_high + 0.2, size.y * -0.5 + 2.4), place * Vector3(0, open_high + 0.2, size.y * 0.5 - 2.4), size.x * 0.5 + 0.35]
	var half: Vector2 = size * 0.5
	for x: float in [-1.0, 1.0]:
		for i: int in 5:
			var z: float = (i / 4.0 - 0.5) * (size.y - 0.4)
			var foot: Vector3 = place * Vector3(x * (half.x - 0.2), 0, z)
			site.block(foot + Vector3.UP * 0.1, Vector3(0.62, 0.7, 0.62), TownParts.STONE, place.basis)
			site.block(foot + Vector3.UP * open_high * 0.5, Vector3(0.32, open_high, 0.32), site.shade(HEAVY, 0.1), place.basis)
			site.solid(foot + Vector3.UP * open_high * 0.5, Vector3(0.5, open_high, 0.5), place.basis)
			for way: float in [-1.0, 1.0]:
				site.base.stick(foot + place.basis * Vector3(0, open_high - 0.95, 0) - site.origin, foot + place.basis * Vector3(0, open_high - 0.1, way * 0.85) - site.origin, 0.09, 0.09, 4, HEAVY)
		site.block(place * Vector3(x * (half.x - 0.2), open_high, 0), Vector3(0.34, 0.32, size.y + 0.3), HEAVY, place.basis)
	for i: int in 5:
		site.block(place * Vector3(0, open_high - 0.02, (i / 4.0 - 0.5) * (size.y - 0.4)), Vector3(size.x + 0.5, 0.26, 0.26), HEAVY, place.basis)
	site.block(place * Vector3(0, open_high + 0.2, 0), Vector3(size.x + 0.2, 0.1, size.y + 0.2), PLANKS * 0.8, place.basis)
	site.base.grain = place.basis.z
	FarmBuildings._walls(site, place, size, open_high + 0.2, eaves, PLANKS)
	site.base.grain = Vector3.ZERO
	FarmBuildings._gables(site, place, size, eaves, 2.7, PLANKS * 0.9)
	FarmBuildings.saddle(site, place, size, eaves, 2.7, 0.95, 0.0, SHINGLES)
	for side: int in 4:
		FarmBuildings._opening(site, place, Vector3(0, eaves - 1.1, half.y + 0.02).rotated(Vector3.UP, side * PI * 0.5) if side % 2 == 0 else Vector3(0, eaves - 1.1, half.x + 0.02).rotated(Vector3.UP, side * PI * 0.5), Vector2(0.8, 0.8), side, false)
	# Benches of the butchers and bakers along both rows of posts.
	for x: float in [-1.0, 1.0]:
		for i: int in 4:
			if i == 1 and x > 0.0:
				continue
			var bench: Vector3 = place * Vector3(x * (half.x - 0.75), 0.82, (i / 3.0 - 0.5) * (size.y - 3.6))
			if _in_a_street(Vector2(bench.x, bench.z)):
				continue
			site.near.box(bench - site.origin, Vector3(0.75, 0.12, 2.1), site.shade(PLANKS * 1.3, 0.12), place.basis)
			for z: float in [-0.85, 0.85]:
				site.near.box(bench + place.basis * Vector3(0, -0.42, z) - site.origin, Vector3(0.6, 0.8, 0.1), HEAVY, place.basis)
			site.solid(bench - Vector3.UP * 0.4, Vector3(0.75, 0.9, 2.1), place.basis)
			StreetProps.basket(site.near, site.local(Transform3D(place.basis, bench + place.basis * Vector3(0, 0.07, -0.5))), site.rng)
	site.finish()
	var body := StaticBody3D.new()
	add_child(body)
	for mesh: ArrayMesh in site.meshes:
		var instance := MeshInstance3D.new()
		instance.mesh = mesh
		instance.material_override = BuildingParts.material()
		instance.position = site.origin
		instance.visibility_range_end = 70.0 if mesh == site.near_mesh else 0.0
		add_child(instance)
	for i: int in site.box_places.size():
		BuildingParts.add_box(body, site.box_places[i].origin, site.box_sizes[i], site.box_places[i].basis)


## Three streets run through under the hall; no bench may bar them.
func _in_a_street(at: Vector2) -> bool:
	const BENCH: float = 1.1
	for street: Array in Plan1478.streets():
		var way: PackedVector2Array = GradedWay.round_off(street[2])
		for i: int in way.size() - 1:
			if at.distance_to(Geometry2D.get_closest_point_to_segment(at, way[i], way[i + 1])) < BENCH + float(street[1]) * 0.55 + 0.36:
				return true
	return false


## For the rain, see rain.gd: dry between the posts.
func roof_lines() -> Array[Array]:
	return [_roof] as Array[Array]
