extends Node3D
## Root of a place. Chooses the land before any other part of the scene exists
## and puts travellers where their road arrives.

## Room a traveller needs: radius and height. Paving may lie so much above the land.
const ROOM := Vector2(0.38, 1.7)
const STEP_UP: float = 0.6
## Nobody is set down nearer than this to water: the edge of a quay is dry too.
const FROM_BRINK: float = 2.0

## Where one comes in from elsewhere: x, z, view direction in degrees.
@export var arrival := Vector3.ZERO
## False: the next place already uses what is shared, see WorldStream.
var forgets: bool = true
## The same for those who come from certain places, by their id.
@export var arrivals: Dictionary[StringName, Vector3] = {}


func _enter_tree() -> void:
	var shape: TerrainShape = TerrainShape.shared()
	Weather.climate_share = shape.climate_share()
	Weather.snow_line = shape.snow_line()
	SunPath.stand_at_home()
	if shape is TrueShape:
		SunPath.stand_at((shape as TrueShape).zero)
		add_child(WorldEdge.new())
	# After a journey the player comes in later, see PlaceLoader.
	if has_node(^"Player"):
		prepare($Player)
		greet($Player)


## Clothes and starting point, before the player is built. During a journey this
## runs on another core: touch only the player and this node.
func prepare(_player: Node3D) -> void:
	pass


## Puts the player where the road arrives. Call it before the player enters the scene.
func greet(player: Node3D) -> void:
	var shape: TerrainShape = TerrainShape.shared()
	player.get_node(^"CameraRig").find_children("*", "Camera3D", true, false)[0].far = shape.view_distance()
	if shape is TrueShape and Journey.arrive_at != Vector2.INF:
		_put_down(player, shape as TrueShape)
		return
	if Journey.came_from == &"" or Journey.came_from == TerrainShape.place:
		return
	var way_in: Vector3 = arrivals.get(Journey.came_from, arrival)
	var at := Vector2(way_in.x, way_in.y)
	if shape is TrueShape and shape.is_wet(at.x, at.y, 0.3):
		at = _dry_spot(at, shape as TrueShape, TerrainShape.HALF - 60.0)
	player.position = Vector3(at.x, 0.0, at.y)
	player.rotation_degrees.y = way_in.z


## On the big map one can arrive anywhere.
func _put_down(player: Node3D, shape: TrueShape) -> void:
	var at: Vector2 = shape.from_swiss(Journey.arrive_at)
	var most: float = TerrainShape.HALF - 60.0
	at = at.clampf(-most, most)
	var swims: bool = Journey.arrives_swimming and shape.water_depth_at(at.x, at.y) > 1.0
	if not swims:
		at = _dry_spot(at, shape, most)
	player.position = Vector3(at.x, maxf(shape.height_at(at.x, at.y), shape.water_level_at(at.x, at.y)) + 0.1, at.y)
	if Journey.arrive_turn != INF:
		player.rotation.y = Journey.arrive_turn
	if not swims:
		_step_free.call_deferred(player)


## The nearest spot where one can stand: dry, not in a wall, not on a cliff.
func _dry_spot(at: Vector2, shape: TrueShape, most: float) -> Vector2:
	# Fine steps near by, coarse ones further out: the middle of a lake is far from any shore.
	var away: float = 0.0
	while away < most * 2.0:
		var steps: int = maxi(ceili(TAU * away / maxf(away * 0.06, 1.5)), 1)
		for step: int in steps:
			var spot: Vector2 = at + Vector2.from_angle(step * TAU / steps) * away
			if maxf(absf(spot.x), absf(spot.y)) < most and _is_dry(spot, shape) and shape.may_arrive(spot.x, spot.y) and shape.building_distance(spot.x, spot.y) > 1.5 \
					and shape.normal_at(spot.x, spot.y).y > 0.86:
				return spot
		away += maxf(away * 0.06, 1.0)
	return at


## Dry here and all around.
func _is_dry(at: Vector2, shape: TrueShape) -> bool:
	if shape.is_wet(at.x, at.y, 0.3):
		return false
	for step: int in 8:
		var near: Vector2 = at + Vector2.from_angle(step * TAU / 8.0) * FROM_BRINK
		if shape.is_wet(near.x, near.y, 0.3):
			return false
	return true


## Trees, walls and benches are only known to the physics: a moment later, still
## behind the dark picture, whoever stands in something steps out of it.
func _step_free(player: CharacterBody3D) -> void:
	for i: int in 3:
		await get_tree().physics_frame
	if not is_instance_valid(player) or not player.is_inside_tree():
		return
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var form := CapsuleShape3D.new()
	form.radius = ROOM.x
	form.height = ROOM.y
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = form
	query.exclude = [player.get_rid()]
	var shape: TrueShape = TerrainShape.shared()
	var from: Vector3 = player.global_position
	for ring: int in 24:
		for step: int in maxi(ring * 6, 1):
			var off: Vector2 = Vector2.from_angle(step * TAU / maxi(ring * 6, 1)) * ring * 0.7
			var spot := Vector2(from.x + off.x, from.z + off.y)
			if shape.is_wet(spot.x, spot.y, 0.3) or not shape.may_arrive(spot.x, spot.y):
				continue
			var low: float = shape.height_at(spot.x, spot.y)
			var ray := PhysicsRayQueryParameters3D.create(Vector3(spot.x, low + STEP_UP, spot.y), Vector3(spot.x, low - 0.5, spot.y))
			ray.exclude = [player.get_rid()]
			var ground: Dictionary = space.intersect_ray(ray)
			var y: float = ground.position.y if not ground.is_empty() else low
			query.transform = Transform3D(Basis.IDENTITY, Vector3(spot.x, y + ROOM.y * 0.5 + 0.12, spot.y))
			if space.intersect_shape(query, 1).is_empty():
				player.global_position = Vector3(spot.x, y + 0.05, spot.y)
				return


func _exit_tree() -> void:
	if not forgets:
		return
	BuildingParts.forget()
	ModernParts.forget()
	Patterns.forget()
