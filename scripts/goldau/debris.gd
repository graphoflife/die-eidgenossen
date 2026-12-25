extends Node3D
## Blocks of conglomerate from the Rossberg, from the size of a head to the size
## of a church. One MultiMesh per shape and cell. What is higher than a knee
## stops the player; the flat ones can be climbed.

@export var cell_size: float = 128.0
## Half widths in metres, how many tries, and how far away they still show.
@export var huge := Vector2(2.2, 8.5)
@export var huge_count: int = 420
@export var large := Vector2(0.65, 2.2)
@export var large_count: int = 5200
@export var small := Vector2(0.16, 0.65)
@export var small_count: int = 24000
@export var huge_reach: float = 1500.0
@export var large_reach: float = 420.0
@export var small_reach: float = 90.0
@export var solid_from: float = 0.55
## Free space beside roads and houses.
@export var beside_way: float = 2.6

const SPREAD: float = 505.0

var _shape: GoldauAfterShape = TerrainShape.shared()
var _rng := RandomNumberGenerator.new()
var _material := ShaderMaterial.new()
var _places: Dictionary[Vector4i, Array] = {}
var _customs: Dictionary[Vector4i, Array] = {}
var _bodies: Dictionary[Vector2i, StaticBody3D] = {}
## Points of all ways, sorted into cells.
var _road: Dictionary[Vector2i, PackedVector2Array] = {}


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	_rng.seed = 1806
	_material.shader = preload("res://shaders/boulder.gdshader")
	_material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	_material.set_shader_parameter(&"pattern_tex", Patterns.stack())
	_material.set_shader_parameter(&"height_tex", _shape.height_texture)
	_material.set_shader_parameter(&"land_pixels", float(TerrainShape.RES))
	_material.set_shader_parameter(&"conglomerate", 1.0)
	_sort_ways()
	_lay_giant()
	_strew(huge_count, huge, 0, 1.6)
	_strew(large_count, large, 1, 2.6)
	_strew(small_count, small, 2, 2.0)
	for body: StaticBody3D in _bodies.values():
		add_child(body)
	_show()


func _sort_ways() -> void:
	for way: GradedWay in _shape.ways:
		for point: Vector2 in way.line:
			var key := Vector2i((point / 16.0).floor())
			var list: PackedVector2Array = _road.get(key, PackedVector2Array())
			list.append(point)
			_road[key] = list


func _way_distance(at: Vector2) -> float:
	var nearest: float = 100.0
	var here := Vector2i((at / 16.0).floor())
	for iz: int in range(-1, 2):
		for ix: int in range(-1, 2):
			for point: Vector2 in _road.get(here + Vector2i(ix, iz), PackedVector2Array()):
				nearest = minf(nearest, point.distance_to(at))
	return nearest


## Mostly small ones: the higher `steep`, the fewer large ones.
func _strew(count: int, sizes: Vector2, group: int, steep: float) -> void:
	for i: int in count:
		var at := Vector2(_rng.randf_range(-SPREAD, SPREAD), _rng.randf_range(-SPREAD, SPREAD))
		var size: float = lerpf(sizes.x, sizes.y, pow(_rng.randf(), steep))
		# Rock lies in heaps, seldom on the plains of mud.
		var wanted: float = _shape.bare_at(at.x, at.y) * (1.0 - 0.85 * _shape.clay_at(at.x, at.y))
		if _rng.randf() > wanted or _way_distance(at) < size * 1.35 + beside_way or _shape.building_distance(at.x, at.y) < size * 1.3 + 2.0 \
				or _near_water(at, size) or at.distance_to(GoldauAfterPlan.CROSS) < size + 7.0 or _on_giant(at, size):
			continue
		var kind := RockShapes.Kind.BLOCK if _rng.randf() < 0.80 else (RockShapes.Kind.SLAB if _rng.randf() < 0.55 else RockShapes.Kind.SPLINTER)
		var stretch := Vector3(_rng.randf_range(0.8, 1.35), _rng.randf_range(0.75, 1.15), _rng.randf_range(0.8, 1.2))
		var turn := Basis.from_euler(Vector3(_rng.randfn(0.0, 0.22), _rng.randf() * TAU, _rng.randfn(0.0, 0.22)))
		var up: float = RockShapes.half_height(kind) * size * stretch.y * _rng.randf_range(0.1, 0.62)
		_put(kind, _rng.randi() % RockShapes.PER_KIND, group, Transform3D(turn * Basis.from_scale(stretch * size), _lowest(at, size * 0.6 if size > 1.0 else 0.0) + Vector3.UP * up), size)


func _near_water(at: Vector2, size: float) -> bool:
	for i: int in 5:
		var spot: Vector2 = at + (Vector2.from_angle(i * TAU / 4.0) * size * 1.3 if i < 4 else Vector2.ZERO)
		if _shape.is_wet(clampf(spot.x, -510.0, 510.0), clampf(spot.y, -510.0, 510.0), 0.3):
			return true
	return false


## The lowest ground around a spot, so that no block hovers over a hollow.
func _lowest(at: Vector2, around: float) -> Vector3:
	var foot: Vector3 = _shape.on_ground(at)
	if around > 0.0:
		for i: int in 6:
			var spot: Vector2 = at + Vector2.from_angle(i * TAU / 6.0) * around
			foot.y = minf(foot.y, _shape.height_at(spot.x, spot.y))
	return foot


func _on_giant(at: Vector2, size: float) -> bool:
	var off: Vector2 = (at - (GoldauAfterPlan.GIANT.at as Vector2)).abs()
	return off.length() < 30.0 + size


func _lay_giant() -> void:
	var half: Vector3 = GoldauAfterPlan.GIANT.half
	var turn := Basis.from_euler(Vector3(0.04, deg_to_rad(GoldauAfterPlan.GIANT.turn), -0.07))
	var fits := half / Vector3(1.25, 0.72, 1.05)
	_put(RockShapes.Kind.BLOCK, 1, 0, Transform3D(turn * Basis.from_scale(fits), _lowest(GoldauAfterPlan.GIANT.at, half.z) + Vector3.UP * half.y * 0.35), half.x)


func _put(kind: RockShapes.Kind, number: int, group: int, place: Transform3D, size: float) -> void:
	if group == 2:
		number = 0
	var key := Vector4i(floori(place.origin.x / cell_size), floori(place.origin.z / cell_size), kind * RockShapes.PER_KIND + number, group)
	(_places.get_or_add(key, [] as Array[Transform3D]) as Array[Transform3D]).append(place)
	# In the first years nothing grows on them.
	(_customs.get_or_add(key, [] as Array[Color]) as Array[Color]).append(Color(_rng.randf_range(0.78, 1.22), 0.0, _rng.randf(), 0.0))
	if size < solid_from:
		return
	var cell := Vector2i(key.x, key.y)
	if not _bodies.has(cell):
		_bodies[cell] = StaticBody3D.new()
	var body: StaticBody3D = _bodies[cell]
	var form := ConvexPolygonShape3D.new()
	form.points = Transform3D(place.basis, Vector3.ZERO) * RockShapes.hull(kind, number)
	var holder: int = body.create_shape_owner(body)
	body.shape_owner_set_transform(holder, Transform3D(Basis.IDENTITY, place.origin))
	body.shape_owner_add_shape(holder, form)


func _show() -> void:
	for key: Vector4i in _places:
		var origin := Vector3((key.x + 0.5) * cell_size, 0.0, (key.y + 0.5) * cell_size)
		origin.y = _shape.height_at(origin.x, origin.z)
		@warning_ignore("integer_division")
		var form: ArrayMesh = RockShapes.mesh((key.z / RockShapes.PER_KIND) as RockShapes.Kind, key.z % RockShapes.PER_KIND, [2, 2, 0][key.w])
		var instance: MultiMeshInstance3D = Planting.make(form, _places[key], _customs[key], origin, _material)
		instance.visibility_range_end = [huge_reach, large_reach, small_reach][key.w] + cell_size * 0.7
		if key.w < 2:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(instance)
	_places.clear()
	_customs.clear()
