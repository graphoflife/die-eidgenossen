class_name RiverMill
extends Node3D
## One of the mills in the Reuss: a house on piles, its wheel turned by the
## current, and a plank way to the covered bridge.

const SIZE := Vector2(6.6, 8.0)       ## along the local x and z of the roof
const FLOOR: float = 1.4              ## height over the water
const WHEEL_RADIUS: float = 2.1
const WHEEL_WIDTH: float = 1.3

@export var current: float = 1.5      ## speed of the water at the mills, m/s
@export_range(0.0, 1.0) var slip: float = 0.65   ## share of it that the paddles keep

var plan := Vector3.ZERO              ## x, z, turn
## Course of the covered bridge that leads to the mill.
var bridge: PackedVector2Array = LucernePlan.SPREUERBRUECKE
var _wheel := Node3D.new()


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	var shape: TerrainShape = TerrainShape.shared()
	position = Vector3(plan.x, shape.water_line() + FLOOR, plan.y)
	var site := SiteSketch.new(position, shape)
	site.rng.seed = int(plan.x * -7.0)
	_draw_house(site, Transform3D(Basis(Vector3.UP, plan.z), position))
	site.finish()
	for mesh: ArrayMesh in site.meshes:
		var instance := MeshInstance3D.new()
		instance.mesh = mesh
		instance.material_override = BuildingParts.material()
		instance.visibility_range_end = 90.0 if mesh == site.near_mesh else 0.0
		add_child(instance)
	var body := StaticBody3D.new()
	add_child(body)
	for i: int in site.box_places.size():
		BuildingParts.add_box(body, site.box_places[i].origin - position, site.box_sizes[i], site.box_places[i].basis)
	_make_wheel()


## The lower paddles run with the water, to the west.
func _process(delta: float) -> void:
	_wheel.rotate_object_local(Vector3.BACK, current * slip / WHEEL_RADIUS * delta)


func _draw_house(site: SiteSketch, place: Transform3D) -> void:
	# The ridge runs across the river, so the house is turned by a quarter.
	var house := Transform3D(place.basis * Basis(Vector3.UP, PI * 0.5), place.origin)
	var eaves: float = 4.7
	var bed: float = site.shape.height_at(plan.x, plan.y) - site.shape.water_line() - FLOOR - 0.8
	for x: float in [-3.4, 0.0, 3.4]:
		for z: float in [-2.9, 2.9]:
			site.pile(place * Vector3(x, bed, z), place * Vector3(x, -0.1, z), 0.24, site.shade(BuildingParts.OLD_LOG * 0.65))
		site.block(place * Vector3(x, -0.18, 0), Vector3(0.3, 0.32, 7.0), TownParts.BEAM * 1.3, place.basis)
		site.base.stick(place * Vector3(x, -2.4, -2.9) - site.origin, place * Vector3(x, -0.4, 2.9) - site.origin, 0.10, 0.10, 5, BuildingParts.OLD_LOG * 0.7)
	site.block(place * Vector3(0, -0.02, 0), Vector3(8.8, 0.16, 7.4), site.shade(BuildingParts.OLD_LOG), place.basis)
	FarmBuildings._walls(site, house, SIZE, 0.05, 2.3, site.shade(BuildingParts.OLD_LOG, 0.08))
	FarmBuildings._walls(site, house, SIZE, 2.3, eaves, FarmBuildings.LOAM)
	FarmBuildings._gables(site, house, SIZE, eaves, 3.1, site.shade(BuildingParts.PLANK * 0.9))
	FarmBuildings.saddle(site, house, SIZE, eaves, 3.1, 0.8, 0.0, TownParts.OLD_TILE)
	for side: int in 4:
		var turn: Basis = house.basis.rotated(Vector3.UP, side * PI * 0.5)
		var wide: float = SIZE.x if side % 2 == 0 else SIZE.y
		var out: float = (SIZE.y if side % 2 == 0 else SIZE.x) * 0.5
		for y: float in [0.2, 2.3, eaves - 0.1]:
			site.block(house.origin + turn * Vector3(0, y, out), Vector3(wide, 0.22, 0.14), TownParts.BEAM, turn)
		for i: int in 5:
			site.block(house.origin + turn * Vector3((i / 4.0 - 0.5) * (wide - 0.2), eaves * 0.5, out), Vector3(0.2, eaves, 0.14), TownParts.BEAM, turn)
		for x: float in [-0.25, 0.25]:
			FarmBuildings._opening(site, house, house.basis.inverse() * (turn * Vector3(x * wide * 1.0 + 0.45, 3.35, out)), Vector2(0.7, 0.8), side, false)
	StreetProps.sacks(site.near, site.local(place * Transform3D(Basis.IDENTITY, Vector3(3.9, 0.08, 1.2))), site.rng)
	site.solid(place * Vector3(0, 1.0, 0), Vector3(8.2, 8.0, 6.8), place.basis)
	_draw_gangway(site, place)
	# Beams that carry the axle of the wheel.
	for x: float in [-0.95, 0.95]:
		site.pile(place * Vector3(x, bed, -5.0), place * Vector3(x, 0.35, -5.0), 0.15, site.shade(BuildingParts.OLD_LOG * 0.7))
		site.block(place * Vector3(x * 1.6, -0.2, -4.2), Vector3(0.22, 0.24, 2.2), TownParts.BEAM * 1.3, place.basis)


## Planks from the nearest point of the bridge to the door of the mill.
func _draw_gangway(site: SiteSketch, place: Transform3D) -> void:
	var line: PackedVector2Array = bridge
	var door: Vector3 = place * Vector3(4.3, 0.06, 0.9)
	var best := Vector2.INF
	for i: int in line.size() - 1:
		var p: Vector2 = Geometry2D.get_closest_point_to_segment(Vector2(door.x, door.z), line[i], line[i + 1])
		if p.distance_to(Vector2(door.x, door.z)) < best.distance_to(Vector2(door.x, door.z)):
			best = p
	var from := Vector3(best.x, site.shape.water_line() + 2.6, best.y)
	from = from.move_toward(Vector3(door.x, from.y, door.z), 1.75)
	var along: Vector3 = door - from
	var turn := Basis.looking_at(along)
	var boards: int = int(along.length() / 0.32)
	for i: int in boards:
		site.near.box(from.lerp(door, (i + 0.5) / boards) - site.origin, Vector3(1.15, 0.07, 0.30), site.shade(BuildingParts.OLD_LOG, 0.25), turn)
	for side: float in [-0.5, 0.5]:
		site.base.stick(from + turn.x * side - Vector3.UP * 0.12 - site.origin, door + turn.x * side - Vector3.UP * 0.12 - site.origin, 0.10, 0.10, 5, site.shade(BuildingParts.OLD_LOG))
		site.base.stick(from + turn.x * side * 1.1 + Vector3.UP * 0.95 - site.origin, door + turn.x * side * 1.1 + Vector3.UP * 0.95 - site.origin, 0.05, 0.05, 4, site.shade(BuildingParts.OLD_LOG))
		for i: int in int(along.length() / 2.6) + 1:
			var p: Vector3 = from.lerp(door, minf(i * 2.6 / along.length(), 1.0)) + turn.x * side * 1.1
			site.post(p - Vector3.UP * 0.15, p + Vector3.UP * 1.0, 0.05, BuildingParts.OLD_LOG)
			if i > 0 and i * 2.6 < along.length() - 1.0:
				site.pile(Vector3(p.x, site.shape.height_at(p.x, p.z) - 0.6, p.z), p - Vector3.UP * 0.1, 0.13, site.shade(BuildingParts.OLD_LOG * 0.7))
	site.solid((from + door) * 0.5 - Vector3.UP * 0.1, Vector3(1.2, 0.3, along.length()), turn)


func _make_wheel() -> void:
	var sketch := MeshSketch.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	const SPOKES: int = 8
	const PADDLES: int = 16
	for z: float in [-0.5, 0.5]:
		for i: int in SPOKES:
			var spin := Basis(Vector3.BACK, TAU * i / SPOKES)
			sketch.box(spin * Vector3(0, WHEEL_RADIUS * 0.46, z * WHEEL_WIDTH), Vector3(0.12, WHEEL_RADIUS * 0.92, 0.09), BuildingParts.shade(BuildingParts.OLD_LOG * 0.8, rng), spin)
		for i: int in PADDLES:
			# The rim, piece by piece.
			var spin := Basis(Vector3.BACK, TAU * (i + 0.5) / PADDLES)
			sketch.box(spin * Vector3(0, WHEEL_RADIUS * 0.86, z * WHEEL_WIDTH), Vector3(TAU * WHEEL_RADIUS * 0.86 / PADDLES + 0.05, 0.20, 0.10), BuildingParts.shade(BuildingParts.OLD_LOG * 0.75, rng), spin)
	for i: int in PADDLES:
		var spin := Basis(Vector3.BACK, TAU * i / PADDLES)
		sketch.box(spin * Vector3(0, WHEEL_RADIUS * 0.94, 0), Vector3(0.06, 0.52, WHEEL_WIDTH + 0.1), BuildingParts.shade(BuildingParts.OLD_LOG * 0.6, rng), spin)
	sketch.stick(Vector3(0, 0, 1.7), Vector3(0, 0, -1.3), 0.19, 0.19, 9, BuildingParts.OLD_LOG)
	# The axle lies so that the lowest paddles dip into the water.
	_wheel.position = Basis(Vector3.UP, plan.z) * Vector3(0, WHEEL_RADIUS - 0.45 - FLOOR, -4.25)
	_wheel.rotation.y = plan.z
	add_child(_wheel)
	BuildingParts.add_mesh(_wheel, sketch)
