extends SiteBuilder
## Gardens, fences, hay, carts and the trough of the old village.

const HAY: Array[Vector2] = [Vector2(-32, -62), Vector2(110, 4), Vector2(122, 162), Vector2(-176, -300), Vector2(136, -176), Vector2(276, -50), Vector2(250, 60), Vector2(330, 250), Vector2(-30, 84)]
## x, z, direction in degrees.
const CARTS: Array[Vector3] = [Vector3(-26, -4, 65), Vector3(96, 84, -40), Vector3(208, 131, 20)]
const TIMBER: Array[Vector3] = [Vector3(-58, -47, 60), Vector3(222, 158, 30)]
const TROUGH_WOOD := Color(0.135, 0.105, 0.075, 0.0)
const TROUGH_SIZE := Vector3(0.75, 0.55, 2.6)


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	for garden: Dictionary in HamletPlan.current().gardens:
		_garden(garden)
	for orchard: PackedVector2Array in GoldauPlan.ORCHARDS:
		YardParts.enclose(at(orchard[0]), orchard, 1, 2.4)
	for rail: Vector4 in GoldauPlan.RAILS:
		YardParts.rails(at(Vector2(rail.x, rail.y)), Vector2(rail.x, rail.y), Vector2(rail.z, rail.w))
	for spot: Vector2 in HAY:
		YardParts.hay_pole(at(spot), spot, 1.15)
	for cart: Vector3 in CARTS:
		var spot := Vector2(cart.x, cart.y)
		var turn := Basis(Vector3.UP, deg_to_rad(cart.z))
		StreetProps.handcart(at(spot).near, at(spot).local(Transform3D(turn, _shape.on_ground(spot))), at(spot).rng)
		at(spot).solid(_shape.on_ground(spot, 0.5), Vector3(1.1, 1.2, 1.5), turn)
	for stack: Vector3 in TIMBER:
		YardParts.timber_stack(at(Vector2(stack.x, stack.y)), Vector2(stack.x, stack.y), deg_to_rad(stack.z), 6.0)
	YardParts.wayside_cross(at(GoldauPlan.CROSS), GoldauPlan.CROSS, deg_to_rad(-60.0))
	_trough(GoldauPlan.TROUGH, 32.0)
	show_all()


func _garden(garden: Dictionary) -> void:
	var sketch := MeshSketch.new()
	var green := MeshSketch.new()
	var site: SiteSketch = at(garden.at)
	KitchenGarden.new().draw(sketch, green, garden, site.rng)
	BuildingParts.add_mesh(self, sketch).visibility_range_end = detail_reach
	add_child(BuildingParts.leaf_instance(green.commit(), Vector3.ZERO, detail_reach))
	site.solid(_shape.on_ground(garden.at, 0.4), Vector3(garden.size.x, 1.0, garden.size.y), Basis(Vector3.UP, deg_to_rad(garden.facing)))


## A hollowed trunk that a spout fills.
func _trough(spot: Vector2, facing: float) -> void:
	var site: SiteSketch = at(spot)
	var turn := Basis(Vector3.UP, deg_to_rad(facing))
	var foot: Vector3 = _shape.on_ground(spot)
	var half: Vector3 = TROUGH_SIZE * 0.5
	for side: float in [-1.0, 1.0]:
		site.block(foot + turn * Vector3(side * (half.x - 0.06), half.y + 0.1, 0), Vector3(0.12, TROUGH_SIZE.y, TROUGH_SIZE.z), site.shade(TROUGH_WOOD), turn)
		site.block(foot + turn * Vector3(0, half.y + 0.1, side * (half.z - 0.08)), Vector3(TROUGH_SIZE.x, TROUGH_SIZE.y, 0.16), site.shade(TROUGH_WOOD), turn)
	site.block(foot + turn * Vector3(0, TROUGH_SIZE.y * 0.82, 0), Vector3(TROUGH_SIZE.x - 0.2, 0.04, TROUGH_SIZE.z - 0.25), Color(0.045, 0.075, 0.085, 0.0), turn)
	var post: Vector3 = foot + turn * Vector3(0, 0, half.z + 0.25)
	site.pile(post - Vector3.UP * 0.4, post + Vector3.UP * 1.35, 0.11, site.shade(BuildingParts.OLD_LOG))
	site.post(post + Vector3.UP * 1.05 + turn * Vector3(0, 0, 0.15), post + Vector3.UP * 0.98 - turn * Vector3(0, 0, 0.62), 0.045, site.shade(TROUGH_WOOD))
	site.solid(foot + Vector3.UP * 0.4, TROUGH_SIZE + Vector3(0, 0.3, 0.2), turn)
