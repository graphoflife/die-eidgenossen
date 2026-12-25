class_name MountainLife
extends Node3D
## What lies on the far slopes: hamlets, alp huts and their smoke, banks of
## mist in the valleys, waterfalls, clouds that cling to the flanks and cover the summits.

@export_group("Mist")
@export var valley_banks: int = 14
@export var flank_banks: int = 22
@export var summit_banks: int = 9
@export_group("Waterfalls")
@export var waterfalls: int = 10
## A fall must drop at least this far, metres.
@export var fall_height: float = 55.0
@export_group("Houses")
@export var hamlets: int = 16
@export var alp_huts: int = 34
## Drawn larger than life, or they would vanish at 1:5.
@export var house_size: float = 1.15
@export var smoking_hamlets: int = 9

const MIST_SHADER: Shader = preload("res://shaders/mountain_mist.gdshader")
const HUT_SHADER: Shader = preload("res://shaders/far_hut.gdshader")
const FALL_SHADER: Shader = preload("res://shaders/far_waterfall.gdshader")
const PLACEMENT_SEED: int = 1478
const TRIES: int = 1600
enum Kind { VALLEY, FLANK, SUMMIT, SMOKE }

var _shape: TerrainShape
var _rng := RandomNumberGenerator.new()
var _noise: Image = NoiseTextures.soft_image()
var _mist := MultiMeshInstance3D.new()
var _material := ShaderMaterial.new()
var _places: Array[Transform3D] = []
var _customs: Array[Color] = []


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	_shape = TerrainShape.shared()
	_rng.seed = PLACEMENT_SEED
	_build_houses()
	_build_waterfalls()
	_place_banks()
	_material.shader = MIST_SHADER
	_material.render_priority = 11  # after the distance fog, which cannot see it
	_material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	_fill(_mist, QuadMesh.new(), _places, _customs, _material)
	add_child(_mist)
	Ahead.listen(Quality.changed, _apply_quality)
	_apply_quality()


func _apply_quality() -> void:
	_mist.visible = Quality.level != &"low"


func _process(_delta: float) -> void:
	if not _mist.visible:
		return
	var weather: WeatherParams = Weather.current
	var hour: float = DayClock.april_hour()
	var dawn: float = smoothstep(4.0, 5.3, hour) * smoothstep(10.5, 7.5, hour)
	var evening: float = 0.35 * smoothstep(17.5, 19.0, hour)
	var closed: float = smoothstep(0.50, 0.95, weather.cloud_cover)
	# After rain the wet forests steam.
	var steam: float = Weather.wetness * (1.0 - 0.5 * weather.precipitation)
	var valley: float = maxf(maxf(dawn, evening) * (1.0 - closed) * 0.75, steam * 0.55)
	var flank: float = maxf(maxf(steam * 0.85, closed * 0.75), dawn * 0.45)
	var summit: float = maxf(closed * 0.95, 0.10 + 0.40 * dawn)
	var smoke: float = 0.34 * smoothstep(8.0, 3.0, weather.wind_speed) + 0.10
	# High fog swallows these banks. From above, those over the summits stay.
	valley *= 1.0 - weather.low_deck
	flank *= 1.0 - weather.low_deck
	smoke *= 1.0 - weather.low_deck
	summit *= 1.0 - Weather.below_deck(Weather.viewer_height())
	_material.set_shader_parameter(&"amounts", Vector4(valley, flank, summit, smoke))
	_material.set_shader_parameter(&"fog_top", weather.fog_top)


func _fill(target: MultiMeshInstance3D, mesh: Mesh, places: Array[Transform3D], customs: Array[Color], material: ShaderMaterial) -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = mesh
	multimesh.instance_count = places.size()
	for i: int in places.size():
		multimesh.set_instance_transform(i, places[i])
		multimesh.set_instance_custom_data(i, customs[i])
	target.multimesh = multimesh
	target.material_override = material
	target.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	target.custom_aabb = AABB(Vector3(-5000, -100, -5000), Vector3(10000, 2000, 10000))


func _random_spot(from: float, to: float) -> Vector3:
	var way: Vector2 = Vector2.from_angle(_rng.randf() * TAU) * lerpf(from, to, pow(_rng.randf(), 1.4))
	return Vector3(way.x, _shape.compute_height(way.x, way.y), way.y)


## Mean and highest land on a circle around the spot.
func _around(at: Vector3, radius: float) -> Vector2:
	var sum: float = 0.0
	var highest: float = -INF
	for i: int in 8:
		var y: float = _shape.compute_height(at.x + cos(i * TAU / 8.0) * radius, at.z + sin(i * TAU / 8.0) * radius)
		sum += y / 8.0
		highest = maxf(highest, y)
	return Vector2(sum, highest)


func _place_banks() -> void:
	var left: Dictionary = {Kind.VALLEY: valley_banks, Kind.FLANK: flank_banks, Kind.SUMMIT: summit_banks}
	for i: int in TRIES:
		var at: Vector3 = _random_spot(900.0, 4200.0)
		var land: Vector2 = _around(at, 230.0)
		var big: float = _rng.randf_range(0.8, 1.35) * remap(Vector2(at.x, at.z).length(), 900.0, 4200.0, 0.8, 1.5)
		if left[Kind.VALLEY] > 0 and land.x > at.y + 45.0:
			left[Kind.VALLEY] -= 1
			_add_bank(at + Vector3.UP * 16.0, Vector2(520.0, 74.0) * big, Kind.VALLEY, 0.7)
		elif left[Kind.SUMMIT] > 0 and at.y > 330.0 and land.y < at.y + 18.0 and land.x < at.y - 60.0:
			left[Kind.SUMMIT] -= 1
			_add_bank(at + Vector3.DOWN * 8.0, Vector2(700.0, 170.0) * big, Kind.SUMMIT, 0.35)
		elif left[Kind.FLANK] > 0 and at.y > 90.0 and at.y < 330.0 and land.y > at.y + 90.0:
			left[Kind.FLANK] -= 1
			_add_bank(at + Vector3.UP * 22.0, Vector2(480.0, 120.0) * big, Kind.FLANK, 1.0)


func _add_bank(at: Vector3, size: Vector2, kind: Kind, drift: float) -> void:
	_places.append(Transform3D(Basis.from_scale(Vector3(size.x, size.y, 1.0)), at))
	_customs.append(Color(kind, _rng.randf(), _rng.randf(), drift))


## Open ground without trees, neither steep nor under water.
func _is_building_ground(at: Vector3) -> bool:
	var patches: float = _noise.get_pixel(posmod(int(at.x * 0.0019 * NoiseTextures.SIZE), NoiseTextures.SIZE),
			posmod(int(at.z * 0.0019 * NoiseTextures.SIZE), NoiseTextures.SIZE)).r
	if patches > 0.31 or maxf(absf(at.x), absf(at.z)) < 590.0 or not _shape.outer_forest_at(at.x, at.z):
		return false
	return _around(at, 9.0).y - at.y < 4.2


func _build_houses() -> void:
	var places: Array[Transform3D] = []
	var customs: Array[Color] = []
	var villages_left: int = hamlets
	var huts_left: int = alp_huts
	var smokes_left: int = smoking_hamlets
	for i: int in TRIES * 2:
		var at: Vector3 = _random_spot(620.0, 2600.0)
		if at.y > 300.0 / _shape.climb() or not _is_building_ground(at):
			continue
		if at.y < 120.0 and villages_left > 0:
			villages_left -= 1
			for house: int in _rng.randi_range(3, 7):
				var spot: Vector3 = at + Vector3(_rng.randf_range(-42.0, 42.0), 0.0, _rng.randf_range(-42.0, 42.0))
				spot.y = _shape.compute_height(spot.x, spot.z)
				if _is_building_ground(spot):
					_add_house(places, customs, spot, _rng.randf_range(0.8, 1.25), 0.22)
			if smokes_left > 0:
				smokes_left -= 1
				_add_bank(at + Vector3.UP * 26.0, Vector2(34.0, 52.0), Kind.SMOKE, 0.0)
		elif at.y >= 120.0 and huts_left > 0:
			huts_left -= 1
			_add_house(places, customs, at, 0.75, 0.0)
	var houses := MultiMeshInstance3D.new()
	var material := ShaderMaterial.new()
	material.shader = HUT_SHADER
	material.set_shader_parameter(&"climb", _shape.climb())
	_fill(houses, _house_mesh(), places, customs, material)
	add_child(houses)


## Threads of water that follow the steepest way down from a hollow.
func _build_waterfalls() -> void:
	const PARTS: int = 9
	const PART_LENGTH: float = 6.0
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var left: int = waterfalls
	for i: int in TRIES:
		var at: Vector3 = _random_spot(700.0, 2300.0)
		if left <= 0:
			break
		if at.y < 90.0 or _around(at, 22.0).x < at.y + 1.0:
			continue
		var way: Array[Vector3] = [at]
		for part: int in PARTS:
			var last: Vector3 = way.back()
			var fall := Vector2(_shape.compute_height(last.x - 6.0, last.z) - _shape.compute_height(last.x + 6.0, last.z),
					_shape.compute_height(last.x, last.z - 6.0) - _shape.compute_height(last.x, last.z + 6.0))
			var next: Vector2 = Vector2(last.x, last.z) + fall.normalized() * PART_LENGTH
			way.append(Vector3(next.x, _shape.compute_height(next.x, next.y), next.y))
		if at.y - way.back().y < fall_height:
			continue
		left -= 1
		_add_thread(tool, way, _rng.randf_range(0.45, 1.0))
	var falls := MeshInstance3D.new()
	falls.mesh = tool.commit()
	falls.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if falls.mesh.get_surface_count() > 0:
		var material := ShaderMaterial.new()
		material.shader = FALL_SHADER
		material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
		falls.material_override = material
	add_child(falls)


## Colour red = width, green = how solid; it thins out at both ends.
func _add_thread(tool: SurfaceTool, way: Array[Vector3], wide: float) -> void:
	var along: float = 0.0
	for i: int in way.size() - 1:
		var next: float = along + way[i].distance_to(way[i + 1])
		for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
			var ends: float = 0.0 if i + corner.y == 0 or i + corner.y == way.size() - 1 else 1.0
			tool.set_color(Color(wide, ends, 0.0))
			tool.set_uv(Vector2(corner.x, next if corner.y == 1 else along))
			tool.add_vertex(way[i + corner.y])
		along = next


func _add_house(places: Array[Transform3D], customs: Array[Color], at: Vector3, size: float, white_share: float) -> void:
	var turned := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * size * house_size)
	places.append(Transform3D(turned, at + Vector3.DOWN * 0.8))
	var wood: Color = Color(0.135, 0.078, 0.042) * _rng.randf_range(0.8, 1.7)
	customs.append(Color(0.44, 0.41, 0.35) if _rng.randf() < white_share else wood)


## A box with a low gable roof that reaches over the walls.
func _house_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ends: Array[float] = [-4.5, 4.5]
	var profile: Array[Vector2] = [Vector2(-3.4, 0.0), Vector2(-3.4, 3.6), Vector2(0.0, 6.1), Vector2(3.4, 3.6), Vector2(3.4, 0.0)]
	for side: int in 2:
		var x: float = ends[side]
		for i: int in range(1, 4):
			var corners: Array[Vector2] = [profile[0], profile[i], profile[i + 1]]
			_add_triangle(tool, corners.map(func(p: Vector2) -> Vector3: return Vector3(x, p.y, p.x)), side == 1, 0.0)
	for wall: float in [-3.4, 3.4]:
		_add_quad(tool, Vector3(ends[0], 0.0, wall), Vector3(ends[1], 3.6, wall), wall < 0.0, 0.0)
	for wall: float in [-4.6, 4.6]:
		var low := Vector3(ends[0] - 1.0, 3.2, wall)
		var high := Vector3(ends[1] + 1.0, 6.3, 0.0)
		_add_quad(tool, low, high, wall < 0.0, 1.0)
	tool.generate_normals()
	return tool.commit()


## A rectangle between two opposite corners, level along x.
func _add_quad(tool: SurfaceTool, low: Vector3, high: Vector3, turned: bool, roof: float) -> void:
	var low_far := Vector3(high.x, low.y, low.z)
	var high_near := Vector3(low.x, high.y, high.z)
	_add_triangle(tool, [low, high_near, high], turned, roof)
	_add_triangle(tool, [low, high, low_far], turned, roof)


func _add_triangle(tool: SurfaceTool, corners: Array, turned: bool, roof: float) -> void:
	if turned:
		corners.reverse()
	for corner: Vector3 in corners:
		tool.set_color(Color(roof, 0.0, 0.0))
		tool.add_vertex(corner)
