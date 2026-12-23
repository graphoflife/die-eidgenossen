extends Node3D
## Root of a place. Chooses the land before any other part of the scene exists
## and puts travellers where their road arrives.

## Where one comes in from elsewhere: x, z, view direction in degrees.
@export var arrival := Vector3.ZERO
## The same for those who come from certain places, by their id.
@export var arrivals: Dictionary[StringName, Vector3] = {}


func _enter_tree() -> void:
	var shape: TerrainShape = TerrainShape.shared()
	Weather.climate_share = shape.climate_share()
	($Player/CameraRig as Node).find_children("*", "Camera3D", true, false)[0].far = shape.view_distance()
	SunPath.stand_at_home()
	if shape is TrueShape:
		SunPath.stand_at((shape as TrueShape).zero)
		add_child(WorldEdge.new())
		if Journey.arrive_at != Vector2.INF:
			_put_down(shape as TrueShape)
			return
	if Journey.came_from == &"" or Journey.came_from == TerrainShape.place:
		return
	var player: Node3D = $Player
	var way_in: Vector3 = arrivals.get(Journey.came_from, arrival)
	player.position = Vector3(way_in.x, 0.0, way_in.y)
	player.rotation_degrees.y = way_in.z


## On the big map one can arrive anywhere.
func _put_down(shape: TrueShape) -> void:
	var at: Vector2 = shape.from_swiss(Journey.arrive_at)
	var most: float = TerrainShape.HALF - 60.0
	at = _dry_spot(at.clampf(-most, most), shape, most)
	var player: Node3D = $Player
	player.position = Vector3(at.x, maxf(shape.height_at(at.x, at.y), shape.water_level_at(at.x, at.y)) + 0.1, at.y)
	if Journey.arrive_turn != INF:
		player.rotation.y = Journey.arrive_turn


## The nearest spot where one can stand: dry, not in a wall, not on a cliff.
func _dry_spot(at: Vector2, shape: TrueShape, most: float) -> Vector2:
	for ring: int in 60:
		for step: int in maxi(ring * 6, 1):
			var spot: Vector2 = at + Vector2.from_angle(step * TAU / maxi(ring * 6, 1)) * ring * 8.0
			if maxf(absf(spot.x), absf(spot.y)) < most and not shape.is_wet(spot.x, spot.y, 0.3) and shape.building_distance(spot.x, spot.y) > 1.5 \
					and shape.normal_at(spot.x, spot.y).y > 0.86:
				return spot
	return at


func _exit_tree() -> void:
	BuildingParts.forget()
	Patterns.forget()
