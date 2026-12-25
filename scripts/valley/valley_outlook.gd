class_name ValleyOutlook
extends "res://scripts/land/far_towns.gd"
## What one sees from the abyss: a river that catches the low sun, and one town with smoke
## above its roofs. Nobody ever gets there. The hills around it belong to ValleyShape.

@export var house_count: int = 130
@export var town_reach := Vector2(170.0, 92.0)
## Houses are drawn larger than true, or nobody would know them for a town from up there.
@export var town_scale: float = 1.45
@export var smoke_count: int = 5
## Large enough to be found from a kilometre away.
@export var smoke_size: float = 8.0
@export var smoke_rise: float = 75.0
## Height of the sun in degrees at the first and at the last lit window, and their light.
@export var first_window: float = 9.0
@export var last_window: float = -3.0
@export var window_color := Color(2.3, 1.25, 0.2)
@export var row_step: float = 12.0
## How much the river sparkles, and how blue it is where it mirrors nothing.
@export var glitter: float = 3.0
@export var river_blue := Vector3(0.010, 0.055, 0.130)

const SEED: int = 11

var _valley: ValleyShape


func build_ahead() -> void:
	_valley = TerrainShape.shared()
	_add_river()
	_add_far_town(ValleyPlan.point("far_town"))


func _add_river() -> void:
	var line: PackedVector2Array = _valley.far_river()
	var level: float = ValleyShape.LEVEL + ValleyShape.FAR_RIVER_LEVEL
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: int = 0
	for i: int in line.size() - 1:
		var length: float = line[i].distance_to(line[i + 1])
		var here: Vector2 = (line[i + 1] - line[i]) / length
		var next: Vector2 = here if i + 2 >= line.size() else line[i + 1].direction_to(line[i + 2])
		var steps: int = maxi(ceili(length / row_step), 1)
		for k: int in steps:
			var t: float = float(k) / steps
			var at: Vector2 = line[i].lerp(line[i + 1], t)
			var flow: Vector2 = here.lerp(next, t).normalized()
			for side: int in 3:
				var across: float = (side - 1) * ValleyShape.FAR_RIVER_HALF * 1.3
				tool.set_normal(Vector3.UP)
				tool.set_uv(Vector2(at.x - flow.y * across, at.y + flow.x * across))
				tool.set_uv2(Vector2(4.0 * (1 - absi(side - 1)), 0.0))
				# As wide as a lake from up here: broad ripples that break the low sun into sparks.
				tool.set_color(Color(0.5, 0.5, 1.0, 0.0))
				tool.add_vertex(Vector3(at.x - flow.y * across, level, at.y + flow.x * across))
			if rows > 0:
				for side: int in 2:
					var a: int = (rows - 1) * 3 + side
					for index: int in [a, a + 1, a + 4, a, a + 4, a + 3]:
						tool.add_index(index)
			rows += 1
	var river := MeshInstance3D.new()
	river.mesh = tool.commit()
	var water := WaterMaterial.new()
	water.set_shader_parameter(&"glitter", glitter)
	water.set_shader_parameter(&"deep_color", river_blue)
	river.material_override = water
	river.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(river)


func _add_far_town(middle: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var places: Array[Transform3D] = []
	var tints := PackedColorArray()
	for i: int in house_count:
		var at: Vector2 = middle + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * town_reach
		if _valley.far_river_distance(at) < ValleyShape.FAR_RIVER_HALF + 14.0:
			continue
		_stand(places, at, Vector3(rng.randf_range(8, 12), rng.randf_range(10, 15), rng.randf_range(11, 19)), (PI * 0.5 if rng.randf() < 0.4 else 0.0) + rng.randfn(0.3, 0.12))
		tints.append(Color.WHITE * rng.randf_range(0.8, 1.3))
	# The church: a nave, and a slender tower with a pointed roof that one knows from afar.
	_stand(places, middle, Vector3(17, 24, 40), 0.3)
	_stand(places, middle + Vector2(-34, 6), Vector3(12, 74, 12), 0.3)
	tints.append_array([Color(1.35, 1.3, 1.2), Color(1.5, 1.45, 1.35)])
	_show_many(places, tints, _house(TOWN_WALL, TOWN_ROOF))
	_light_windows(places)
	for i: int in smoke_count:
		var smoke := RoofSmoke.new()
		var at: Vector2 = middle + Vector2(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.7, 0.7)) * town_reach
		smoke.position = Vector3(at.x, _valley.compute_height(at.x, at.y) + 11.0, at.y)
		smoke.ready.connect(_make_large.bind(smoke))
		add_child(smoke)


## Candles and hearths: the first while the sun still stands over the hills.
func _light_windows(houses: Array[Transform3D]) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var eye: Vector2 = ValleyPlan.point("abyss")
	var windows: Array[Transform3D] = []
	for house: Transform3D in houses:
		var to_eye: Vector3 = Vector3(eye.x - house.origin.x, 0.0, eye.y - house.origin.z).normalized()
		# On the walls that one sees from the abyss, just before the plaster.
		for wall: Vector3 in [house.basis.x, -house.basis.x, house.basis.z, -house.basis.z]:
			if wall.normalized().dot(to_eye) < 0.3:
				continue
			var aside: Vector3 = wall.cross(Vector3.UP).normalized() * rng.randf_range(-3.5, 3.5)
			windows.append(Transform3D(Basis.IDENTITY, house.origin + wall * 0.56 + aside + Vector3.UP * house.basis.y.length() * rng.randf_range(0.12, 0.30)))
	var lights := TownLights.new(windows)
	lights.first_lamp = first_window
	lights.last_lamp = last_window
	lights.all_night = 0.12
	lights.modulate_all(window_color)
	add_child(lights)


func _make_large(smoke: RoofSmoke) -> void:
	smoke.visibility_range_end = 0.0
	smoke.custom_aabb = AABB(Vector3(-200, -10, -200), Vector3(400, 200, 400))
	var material: ShaderMaterial = smoke.material_override
	material.set_shader_parameter(&"broad", smoke_size)
	material.set_shader_parameter(&"rise", smoke_rise)
	material.set_shader_parameter(&"life_seconds", 40.0)
	material.set_shader_parameter(&"strength", 0.5)


func _stand(places: Array[Transform3D], at: Vector2, size: Vector3, turn: float) -> void:
	places.append(Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(size * town_scale), Vector3(at.x, _valley.compute_height(at.x, at.y) - 0.6, at.y)))
