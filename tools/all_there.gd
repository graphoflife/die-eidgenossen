extends RefCounted
## Looks what is missing or coarse within 300 m of the player right now, in space: whoever flies 1 km up needs nothing.
## Asked by all_there_test.gd in every picture. Collision is asked of the physics itself, by rays.

const WITHIN: float = 300.0
## Points of the country, metres apart, always the same ones: their heights are kept. In the middle of the
## squares, never on the line between two tiles.
const STEP: float = 32.0
## Grass is drawn so far, see grass.gd: farther away the ground is painted, everywhere.
const GRASS: float = 70.0
const GRASS_STEP: float = 10.0
## A tree or house can stand anywhere, but on so steep land no grass grows.
const GREEN: float = 0.86
const WHAT: Array[String] = ["ground", "touch", "trees", "coarse trees", "houses", "grass"]

var _stream: WorldStream = Journey.stream
var _heights: Dictionary[Vector2i, float] = {}
var _green: Dictionary[Vector2i, bool] = {}
var _heights_of: StringName = &""


## What is missing -> how near, metres. Nothing in it = all there.
func missing(who: Player) -> Dictionary[String, float]:
	var found: Dictionary[String, float] = {}
	var land: TrueShape = _stream.land_now()
	if land == null:
		return {"ground": 0.0}
	var eye: Vector3 = who.global_position
	var here: Vector2 = land.to_swiss(eye.x, eye.z)
	var place: Rect2 = _stands(land)
	var woods: StreamSquares = _woods()
	var layers: TrueLayers = _layers()
	var space: PhysicsDirectSpaceState3D = who.get_world_3d().direct_space_state
	var first := Vector2i(((here - Vector2.ONE * WITHIN) / STEP).ceil())
	for row: int in int(WITHIN * 2.0 / STEP) + 1:
		for column: int in int(WITHIN * 2.0 / STEP) + 1:
			var spot: Vector2i = first + Vector2i(column, row)
			var at: Vector2 = land.from_swiss((Vector2(spot) + Vector2(0.5, 0.5)) * STEP)
			var y: float = _height(land, spot, at)
			var away: float = eye.distance_to(Vector3(at.x, y, at.y))
			if away > WITHIN:
				continue
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x, y + 150.0, at.y), Vector3(at.x, y - 150.0, at.y))).is_empty():
				_note(found, "touch in" if place.has_point(at) else "touch", away)
			if place.has_point(at):
				continue
			if not _is_fine(layers, (Vector2(spot) + Vector2(0.5, 0.5)) * STEP):
				_note(found, "ground", away)
			if woods == null:
				_note(found, "coarse trees", away)
			else:
				_look_at_trees(found, woods, at, away)
	_look_for_houses(found, eye, place)
	_look_for_grass(found, land, eye, here, place)
	return found


static func _note(found: Dictionary[String, float], what: String, away: float) -> void:
	found[what] = minf(found.get(what, INF), away)


## The square of the place that is seen, in the numbers of the world.
func _stands(land: TrueShape) -> Rect2:
	var half: float = 0.0
	if _stream.state == WorldStream.State.HOME or _stream.is_changed():
		half = land.half
	elif _stream.land.shape.inner != null:
		half = _stream.land.shape.inner.half
	elif _stream.is_shown():
		half = TerrainShape.built().half
	return Rect2(-Vector2.ONE * half, Vector2.ONE * half * 2.0)


func _woods() -> StreamSquares:
	var woods: StreamSquares = _stream.land.woods if is_instance_valid(_stream.land.woods) else null
	return woods if woods != null and woods.is_visible_in_tree() else null


func _layers() -> TrueLayers:
	if not is_instance_valid(_stream.land.far_land) or not _stream.land.far_land.is_inside_tree():
		return null
	return _stream.land.far_land.true_layers()


## Heights every 2 m on the card, faded in, and a net fine enough to show them. Without a window nobody can say.
func _is_fine(layers: TrueLayers, swiss: Vector2) -> bool:
	if DisplayServer.get_name() == "headless":
		return true
	if layers == null or not is_instance_valid(_stream.land.far_land._fine) or not _stream.land.far_land._fine.visible:
		return false
	var tile: Vector3i = TrueHeights.tile_at(swiss.x, swiss.y, 0)
	return not layers._heights.has_tile(tile) or layers._lies(tile) and layers._table[TrueLayers._layer_of(tile)].z >= 1.0


func _look_at_trees(found: Dictionary[String, float], woods: StreamSquares, at: Vector2, away: float) -> void:
	var here: Vector2 = at - Vector2(woods.position.x, woods.position.z)
	if woods.hole.has_point(here):
		return
	var square := Vector2i((woods.shape.to_swiss(here.x, here.y) / StreamSquares.SIDE).floor())
	var near: NearWoods = woods._near
	var is_whole: bool = near.visible and near.until().x >= here.distance_to(woods._flier) \
			and near._cells.has(Vector2i((near.shape.to_swiss(here.x, here.y) / NearWoods.SIDE).floor()))
	if is_whole:
		return
	_note(found, "coarse trees" if woods._trunks.has(square) else "trees", away)


func _look_for_houses(found: Dictionary[String, float], eye: Vector3, place: Rect2) -> void:
	var towns: StreamTowns = _stream.land.wide_towns if is_instance_valid(_stream.land.wide_towns) else null
	if towns == null or not towns.visible or _stream.state == WorldStream.State.HOME:
		return
	var here := Vector2(eye.x - towns.position.x, eye.z - towns.position.z)
	for i: int in towns._all.size():
		var away: float = towns._middle(i).distance_to(here)
		if away < WITHIN and towns._towns.get(i) == null and not place.has_point(towns._middle(i) + Vector2(towns.position.x, towns.position.z)):
			_note(found, "houses", away)


## Meadow near by without a blade: outside of a place nothing plants any.
func _look_for_grass(found: Dictionary[String, float], land: TrueShape, eye: Vector3, here: Vector2, place: Rect2) -> void:
	if place.size.x > GRASS * 2.0 and place.grow(-GRASS).has_point(Vector2(eye.x, eye.z)):
		return
	var carpet: Node = _stream.land.ground.get_node_or_null(^"StreamGrass") if is_instance_valid(_stream.land.ground) else null
	var first := Vector2i(((here - Vector2.ONE * GRASS) / GRASS_STEP).ceil())
	for row: int in int(GRASS * 2.0 / GRASS_STEP) + 1:
		for column: int in int(GRASS * 2.0 / GRASS_STEP) + 1:
			var spot: Vector2i = first + Vector2i(column, row)
			var at: Vector2 = land.from_swiss(Vector2(spot) * GRASS_STEP)
			if place.has_point(at) or not _is_meadow(land, spot, at):
				continue
			var away: float = eye.distance_to(Vector3(at.x, land.height_at(at.x, at.y), at.y))
			if away < GRASS * 0.7 and (carpet == null or not carpet.call(&"is_green_at", at)):
				_note(found, "grass", away)


func _is_meadow(land: TrueShape, spot: Vector2i, at: Vector2) -> bool:
	if not _green.has(spot):
		_green[spot] = not land.is_wet(at.x, at.y) and land.normal_at(at.x, at.y).y > GREEN and land.bare_at(at.x, at.y) < 0.3
	return _green[spot]


func _height(land: TrueShape, spot: Vector2i, at: Vector2) -> float:
	if _heights_of != TerrainShape.place:
		_heights.clear()
		_heights_of = TerrainShape.place
	if not _heights.has(spot):
		_heights[spot] = land.height_at(at.x, at.y)
	return _heights[spot]
