extends Node3D
## Builds all town houses and their collision. Every block of houses becomes
## several meshes: walls and roofs, the same plainer for the distance, things that
## only show nearby, thin relief that throws no shadow, leaves, and the snow on
## the roofs in winter.

@export var block_size: float = 52.0
## Seen from the air too: the plain blocks of a whole town are only some fifty draw calls.
@export var reach: float = 6000.0
## From here on a block is drawn from plain walls and roofs, metres to its middle.
@export var plain_from: float = 72.0
@export var detail_reach: float = 65.0
@export var fine_reach: float = 36.0
## Shadows of what sticks out of the walls.
@export var shadow_reach: float = 38.0
## Share of these distances per graphics quality.
@export var reach_share: Dictionary[StringName, float] = {&"low": 0.6, &"medium": 0.8, &"high": 1.0, &"very_high": 1.0}
@export var smoking_chimneys: int = 16
## Lines with washing between houses that face each other.
@export var washing_lines: int = 26

## Underside of the floor over an arcade.
const ARCADE_HIGH: float = 2.8

enum Kind { BASE, NEAR, FINE, GREEN, SNOW, FAR }

var _shape: TerrainShape = TerrainShape.shared()
var _blocks: Array[Array] = []
var _origins: Array[Vector3] = []
var _sketches: Array[Array] = []
## Roofs, gables and upper floors of every block as solid faces.
var _roofs: Array[PackedVector3Array] = []
## What only shows nearby, with its reach on High.
var _details: Dictionary[GeometryInstance3D, float] = {}
var _shadows: Array[GeometryInstance3D] = []
## Dry walks under the arcades: from, to, half their width.
var _arcades: Array[Array] = []


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	var houses: Array[Dictionary] = _shape.houses()
	var cells: Dictionary = {}
	for house: Dictionary in houses:
		var key := Vector2i((house.at as Vector2 / block_size).floor())
		if not cells.has(key):
			cells[key] = []
		(cells[key] as Array).append(house)
	for key: Vector2i in cells:
		_blocks.append(cells[key])
		_origins.append(_shape.on_ground((Vector2(key) + Vector2.ONE * 0.5) * block_size))
		_sketches.append([MeshSketch.new(), MeshSketch.new(), MeshSketch.new(), MeshSketch.new(), MeshSketch.new(), MeshSketch.new()])
	_roofs.resize(_blocks.size())
	# Written by the threads, so the places must exist before.
	for house: Dictionary in houses:
		house.chimney = Vector3.ZERO
		house.ridge = Transform3D.IDENTITY
		house.wall_top = 0.0
		house.foot = _street_level(house).y
		house.ground = _ground_around(house)
	var task: int = Ahead.add_group(_draw_block, _blocks.size(), true)
	WorkerThreadPool.wait_for_group_task_completion(task)
	for i: int in _blocks.size():
		_add_block(i)
	_sketches.clear()
	add_child(TownOccluders.new(houses))
	_apply_quality()
	Ahead.listen(Quality.changed, _apply_quality)
	_hang_washing(houses)
	_build_collision(houses)
	_find_arcades(houses)
	for i: int in smoking_chimneys:
		var cloud := RoofSmoke.new()
		cloud.position = houses[(i * 37) % houses.size()].chimney
		add_child(cloud)


## For the rain, see rain.gd.
func roof_lines() -> Array[Array]:
	var eye: Vector3 = get_viewport().get_camera_3d().global_position
	return _arcades.filter(func(walk: Array) -> bool: return eye.distance_squared_to(walk[0]) < 900.0)


func _find_arcades(houses: Array[Dictionary]) -> void:
	add_to_group(&"roofs")
	const LOW: float = 2.8
	for house: Dictionary in houses:
		if not house.arcade:
			continue
		var turn := Basis(Vector3.UP, house.facing)
		var middle: Vector3 = Vector3(house.at.x, house.foot + LOW, house.at.y) + turn.z * (float(house.size.y) - TownHouse.ARCADE_DEPTH) * 0.5
		var side: Vector3 = turn.x * maxf(float(house.size.x) * 0.5 - 0.6, 0.2)
		_arcades.append([middle - side, middle + side, TownHouse.ARCADE_DEPTH * 0.5 + 0.1])


## The doorstep decides how high a house stands.
func _street_level(house: Dictionary) -> Vector3:
	var out := Vector2(sin(house.facing), cos(house.facing)) * (float(house.size.y) * 0.5 + 0.5)
	var at: Vector2 = house.at
	return Vector3(at.x, _shape.on_ground(at + out).y + 0.05, at.y)


## Height of the ground at the four corners over the street: front left, front
## right, back right, back left.
func _ground_around(house: Dictionary) -> PackedFloat32Array:
	var level: float = _street_level(house).y
	var spots: PackedVector2Array = LucernePlan.corners(house.at, house.size, house.facing)
	var heights := PackedFloat32Array()
	for i: int in [3, 2, 1, 0]:
		heights.append(clampf(_shape.height_at(spots[i].x, spots[i].y) - level, -2.4, 1.6))
	return heights


func _draw_block(index: int) -> void:
	var base: MeshSketch = _sketches[index][Kind.BASE]
	var near: MeshSketch = _sketches[index][Kind.NEAR]
	for house: Dictionary in _blocks[index]:
		var drawn := TownHouse.new()
		drawn.snow = _sketches[index][Kind.SNOW]
		drawn.far = _sketches[index][Kind.FAR]
		var mouth: Vector3 = drawn.draw(base, near, _sketches[index][Kind.FINE], _sketches[index][Kind.GREEN], house, _street_level(house) - _origins[index])
		# The walls bend a little, and all that stands on them moves along.
		var smoke: Vector3 = _origins[index] + mouth
		house.chimney = smoke + MeshSketch.bent_by(smoke, 9.0)
		# For birds, see perches.gd.
		var seat: Transform3D = drawn.ridge.translated(_origins[index])
		house.ridge = seat.translated(MeshSketch.bent_by(seat.origin, 9.0))
		house.wall_top = _street_level(house).y + drawn.wall_top
	_roofs[index] = RoofSolid.faces_of(_sketches[index][Kind.FAR], Transform3D(Basis.IDENTITY, _origins[index]))


func _apply_quality() -> void:
	for detail: GeometryInstance3D in _details:
		detail.visibility_range_end = _details[detail] * reach_share[Quality.level]
	for shadow: GeometryInstance3D in _shadows:
		shadow.visible = Quality.level != &"low"


func _add_block(index: int) -> void:
	var plain: MeshInstance3D = BuildingParts.add_mesh(self, _sketches[index][Kind.FAR])
	plain.position = _origins[index]
	plain.visibility_range_begin = plain_from
	plain.visibility_range_end = reach
	for kind: int in [Kind.BASE, Kind.NEAR, Kind.FINE]:
		var instance: MeshInstance3D = BuildingParts.add_mesh(self, _sketches[index][kind])
		instance.position = _origins[index]
		instance.visibility_range_end = [plain_from, detail_reach, fine_reach][kind]
		if kind != Kind.BASE:
			_details[instance] = instance.visibility_range_end
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if kind == Kind.NEAR:
			# The shadows of shutters and beams only count in the same street.
			var shadow := instance.duplicate() as MeshInstance3D
			shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			shadow.visibility_range_end = shadow_reach
			add_child(shadow)
			_shadows.append(shadow)
	RoofSnow.add_to(self, _sketches[index][Kind.SNOW], _origins[index], reach)
	var green: MeshSketch = _sketches[index][Kind.GREEN]
	if not green.is_empty():
		var leaves: GeometryInstance3D = BuildingParts.leaf_instance(green.commit(), _origins[index], detail_reach)
		_details[leaves] = detail_reach
		add_child(leaves)


## Looks for houses that face each other over a narrow street.
func _hang_washing(houses: Array[Dictionary]) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 61
	var hung: int = 0
	for house: Dictionary in houses:
		if hung >= washing_lines or house.arcade or house.floors < 3 or rng.randf() < 0.35:
			continue
		var out := Vector2(sin(house.facing), cos(house.facing))
		var from: Vector2 = house.at + out * (float(house.size.y) * 0.5 + 0.35)
		for other: Dictionary in houses:
			if other == house or other.floors < 3 or from.distance_to(other.at) > 16.0:
				continue
			var hit: Variant = _hit_front(from, out, other)
			if hit == null:
				continue
			var sketch := MeshSketch.new()
			var high: float = _street_level(house).y + rng.randf_range(4.7, 5.5)
			var a := Vector3(from.x, high, from.y)
			sketch.begin_house(-5.0, 0.0)
			StreetProps.washing(sketch, Vector3.ZERO, Vector3(hit.x, high + rng.randf_range(-0.2, 0.3), hit.y) - a, rng)
			var line: MeshInstance3D = BuildingParts.add_mesh(self, sketch)
			line.position = a
			line.visibility_range_end = detail_reach
			hung += 1
			break


## Where a line straight over the street meets the front of the other house.
func _hit_front(from: Vector2, out: Vector2, other: Dictionary) -> Variant:
	var facing := Vector2(sin(other.facing), cos(other.facing))
	if facing.dot(out) > -0.9:
		return null
	var middle: Vector2 = other.at + facing * (float(other.size.y) * 0.5 + 0.35)
	var side: Vector2 = Vector2(facing.y, -facing.x) * (float(other.size.x) * 0.5 - 0.4)
	return Geometry2D.segment_intersects_segment(from, from + out * 9.5, middle - side, middle + side)


func _build_collision(houses: Array[Dictionary]) -> void:
	var body := StaticBody3D.new()
	for house: Dictionary in houses:
		var foot: Vector3 = _street_level(house)
		# Up to the eaves; over them lies the roof as it is drawn.
		var high: float = float(house.wall_top) - foot.y
		var turn := Basis(Vector3.UP, house.facing)
		var w: float = house.size.x
		var d: float = house.size.y
		if house.arcade:
			var deep: float = TownHouse.ARCADE_DEPTH
			BuildingParts.add_box(body, foot + turn * Vector3(0, 0.0, -deep * 0.5), Vector3(w, 5.6, d - deep), turn)
			BuildingParts.add_box(body, foot + turn * Vector3(0, (ARCADE_HIGH + high) * 0.5, 0), Vector3(w, high - ARCADE_HIGH, d), turn)
			var count: int = maxi(roundi(w / 3.0), 2)
			for i: int in count + 1:
				var x: float = clampf((float(i) / count - 0.5) * w, -w * 0.5 + 0.18, w * 0.5 - 0.18)
				BuildingParts.add_box(body, foot + turn * Vector3(x, 0.0, d * 0.5 - 0.28), Vector3(0.72 if i > 0 and i < count else 0.36, 5.6, 0.56), turn)
		else:
			BuildingParts.add_box(body, foot + Vector3.UP * (high * 0.5 - 1.5), Vector3(w, high + 3.0, d), turn)
	add_child(body)
	add_child(RoofBodies.new(_roofs, _origins))
	_roofs = []
