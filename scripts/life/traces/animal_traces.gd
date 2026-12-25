class_name AnimalTraces
extends Node3D
## Draws what animals have left behind around the viewer. trace_places.gd
## decides where; this node keeps the cells near by and one MultiMesh per kind.
## Time of year, weather and hour are only read.

## Cells in each direction; the furthest trace is seen up to 60 m.
const AROUND: int = 2
const SOLID: Shader = preload("res://shaders/trace.gdshader")
const PRINTS: Shader = preload("res://shaders/trace_print.gdshader")
const WEBS: Shader = preload("res://shaders/spider_web.gdshader")
const ANTS: Shader = preload("res://shaders/ants.gdshader")

## A frame spends no more than this on looking for new traces, milliseconds.
@export var time_per_frame: float = 0.8
## The same until the ground around the traveller has its traces, where one arrives.
@export var time_on_arrival: float = 2.0
@export var ants: int = 110
## Ants come out above this, °C.
@export var ants_from: float = 8.0
## Hours of an April day (see DayClock) in which webs hang full of dew.
@export var dew_from: float = 4.5
@export var dew_until: float = 9.6

var sense: Surroundings
var places := TracePlaces.new()

var _cells: Dictionary[Vector2i, Dictionary] = {}
var _missing: Array[Vector2i] = []
var _middle := Vector2i.MAX
## The cell being filled now, and which kind of trace comes next in it.
var _filling: Dictionary = {}
var _part: int = 0
var _drawn: Dictionary[StringName, MultiMeshInstance3D] = {}
var _web_material := ShaderMaterial.new()
var _ant_material := ShaderMaterial.new()
var _ants := MultiMeshInstance3D.new()
var _changed: bool = false
## Lower quality: seen less far.
var _share: float = 1.0


func prepare() -> void:
	places.sense = sense
	TreeWood.prepare()
	# Name: mesh, values of the shader, casts a shadow.
	var kinds: Dictionary = {
		&"molehill": [TraceMeshes.molehill(), {grain = 9.0, relief = 0.010, buried = 2.0}, true],
		&"ant_hill": [TraceMeshes.ant_hill(), {grain = 16.0, relief = 0.007, buried = 2.0}, true],
		&"fox_den": [TraceMeshes.den(0.30, 61), {grain = 7.0, relief = 0.010, buried = 2.0}, true],
		&"badger_den": [TraceMeshes.den(0.40, 67), {grain = 7.0, relief = 0.012, buried = 2.0}, true],
		&"marmot_den": [TraceMeshes.den(0.23, 71), {grain = 8.0, relief = 0.010, buried = 2.0}, true],
		&"cow_pat": [TraceMeshes.cow_pat(), {grain = 12.0, relief = 0.004, gloss = 0.35, buried = 0.35}, false],
		&"pellets": [TraceMeshes.pellets(), {relief = 0.0, gloss = 0.5, buried = 0.25}, false],
		&"stick_nest": [TraceMeshes.stick_nest(), {grain = 20.0, relief = 0.002, buried = 2.0}, true],
		&"swallow_nest": [TraceMeshes.swallow_nest(), {grain = 30.0, relief = 0.002, buried = 9.0}, false],
		&"gnawed_cones": [TraceMeshes.gnawed_cones(), {relief = 0.0, gloss = 0.2, buried = 0.3}, false],
		&"feather": [TraceMeshes.feather(), {relief = 0.0, barbs = 1.0, gloss = 0.5, thin = 0.35, buried = 0.25}, false],
		&"antler": [TraceMeshes.antler(), {grain = 26.0, relief = 0.004, gloss = 0.4, buried = 0.6}, true],
		&"bones": [TraceMeshes.bones(), {grain = 30.0, relief = 0.0015, gloss = 0.3, buried = 0.5}, false],
		&"snail_shell": [TraceMeshes.snail_shell(), {relief = 0.0, gloss = 0.7, buried = 0.3}, false],
		&"egg_shell": [TraceMeshes.egg_shell(), {relief = 0.0, gloss = 0.6, thin = 0.2, buried = 0.25}, false],
		&"woodpecker_hole": [TraceMeshes.woodpecker_hole(), {grain = 40.0, relief = 0.002, buried = 9.0}, false],
		&"wood_chips": [TraceMeshes.wood_chips(), {relief = 0.0, buried = 0.25}, false],
		&"web_stalks": [TraceMeshes.web_stalks(), {grain = 40.0, relief = 0.001, thin = 0.25, buried = 2.0}, true],
	}
	for id: StringName in kinds:
		var material := ShaderMaterial.new()
		material.shader = SOLID
		material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
		for key: String in kinds[id][1]:
			material.set_shader_parameter(StringName(key), kinds[id][1][key])
		_add(id, kinds[id][0], material, kinds[id][2])
	var flat := QuadMesh.new()
	flat.size = Vector2(2.0, 2.0)
	flat.orientation = PlaneMesh.FACE_Y
	var print_material := ShaderMaterial.new()
	print_material.shader = PRINTS
	print_material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	_add(&"prints", flat, print_material, false)
	var upright := QuadMesh.new()
	upright.size = Vector2(2.0, 2.0)
	_web_material.shader = WEBS
	_web_material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	_add(&"webs", upright, _web_material, false)
	_make_ants()


func _add(id: StringName, mesh: Mesh, material: Material, casts: bool) -> void:
	var drawn := MultiMeshInstance3D.new()
	drawn.name = String(id).to_pascal_case()
	drawn.multimesh = MultiMesh.new()
	drawn.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	drawn.multimesh.use_colors = true
	drawn.multimesh.use_custom_data = true
	drawn.multimesh.mesh = mesh
	drawn.material_override = material
	drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drawn.visible = false
	add_child(drawn)
	_drawn[id] = drawn


## A body of three drops with six legs, 9 mm long.
func _make_ants() -> void:
	var s := TraceSketch.new(73)
	var black := Color(0.018, 0.012, 0.010)
	var red := Color(0.150, 0.040, 0.016)
	s.tube([Vector3(0, 0.0028, 0.0052), Vector3(0, 0.0032, 0.003), Vector3(0, 0.0028, 0.0006), Vector3(0, 0.0026, -0.0014), Vector3(0, 0.0030, -0.0032), Vector3(0, 0.0024, -0.0050)], [0.0, 0.0017, 0.0005, 0.0009, 0.0013, 0.0], 5, [black, black, black, red, red, red])
	for i: int in 6:
		var side: float = 1.0 if i % 2 == 0 else -1.0
		var along: float = -0.0022 + (i >> 1) * 0.0014
		s.stick(Vector3(0, 0.0026, along), Vector3(side * 0.0036, 0.0, along + ((i >> 1) - 1) * 0.0022), 0.0003, 0.0002, black, 3)
	_ant_material.shader = ANTS
	_ant_material.set_shader_parameter(&"hill", TraceMeshes.HILL)
	_ants.multimesh = MultiMesh.new()
	_ants.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_ants.multimesh.use_custom_data = true
	_ants.multimesh.mesh = s.commit()
	_ants.multimesh.instance_count = ants
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i: int in ants:
		_ants.multimesh.set_instance_transform(i, Transform3D.IDENTITY)
		_ants.multimesh.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), 0.0))
	_ants.custom_aabb = AABB(Vector3(-1.6, -0.3, -1.6), Vector3(3.2, 1.2, 3.2))
	_ants.material_override = _ant_material
	_ants.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ants.visible = false
	add_child(_ants)


func live(_delta: float) -> void:
	if sense.arrived:
		_cells.clear()
		_middle = Vector2i.MAX
	var here := Vector2i(floori(sense.eye.x / TracePlaces.CELL), floori(sense.eye.z / TracePlaces.CELL))
	if here != _middle:
		_middle = here
		_choose_cells()
	# On arrival or after a jump in a few pictures, later a little in every one.
	var end: int = Time.get_ticks_usec() + int((time_per_frame if _cells.has(_middle) else time_on_arrival) * 1000.0)
	while not _missing.is_empty():
		places.fill_part(_missing[-1], _part, _filling)
		_part += 1
		if _part >= places.parts():
			_cells[_missing.pop_back()] = _filling
			_filling = {}
			_part = 0
			_changed = true
		if Time.get_ticks_usec() > end:
			break
	if not is_equal_approx(_share, SmallLife.share()):
		_share = SmallLife.share()
		_changed = true
	if _changed and _missing.is_empty():
		_changed = false
		for id: StringName in _drawn:
			_lay_out(id)
	_follow_weather()


func _choose_cells() -> void:
	for cell: Vector2i in _cells.keys():
		if maxi(absi(cell.x - _middle.x), absi(cell.y - _middle.y)) > AROUND + 1:
			_cells.erase(cell)
	_missing.clear()
	_filling = {}
	_part = 0
	for dz: int in range(-AROUND, AROUND + 1):
		for dx: int in range(-AROUND, AROUND + 1):
			var cell: Vector2i = _middle + Vector2i(dx, dz)
			if not _cells.has(cell):
				_missing.append(cell)


func _lay_out(id: StringName) -> void:
	var drawn: MultiMeshInstance3D = _drawn[id]
	var all: Array = []
	for cell: Dictionary in _cells.values():
		all.append_array(cell.get(id, []))
	drawn.visible = not all.is_empty()
	drawn.multimesh.instance_count = all.size()
	if all.is_empty():
		return
	var box := AABB((all[0][0] as Transform3D).origin, Vector3.ZERO)
	for i: int in all.size():
		drawn.multimesh.set_instance_transform(i, all[i][0])
		var custom: Color = all[i][1]
		custom.a *= _share
		drawn.multimesh.set_instance_custom_data(i, custom)
		drawn.multimesh.set_instance_color(i, all[i][2])
		box = box.expand((all[i][0] as Transform3D).origin)
	drawn.custom_aabb = box.grow(2.0)


func _follow_weather() -> void:
	var dew: float = dew_now()
	_web_material.set_shader_parameter(&"dew", dew)
	_drawn[&"webs"].visible = _drawn[&"webs"].multimesh.instance_count > 0 and dew > 0.02
	var warm: float = smoothstep(ants_from, ants_from + 8.0, Weather.temperature_at(sense.eye.y)) * (1.0 - Weather.rainfall_at(sense.eye.y))
	_ants.visible = false
	if warm < 0.02 or Season.current == &"winter":
		return
	for cell: Dictionary in _cells.values():
		for hill: Array in cell.get(&"ant_hill", []):
			var place: Transform3D = hill[0]
			if place.origin.distance_to(sense.eye) < 8.0:
				_ants.visible = true
				_ants.global_transform = place
				_ant_material.set_shader_parameter(&"busy", warm)
				return


## Still, damp mornings: 0 = dry, 1 = every web full of drops.
func dew_now() -> float:
	var hour: float = DayClock.april_hour()
	var early: float = smoothstep(dew_from, dew_from + 0.6, hour) * (1.0 - smoothstep(dew_until - 1.6, dew_until, hour))
	return early * (1.0 - smoothstep(4.0, 8.0, Weather.current.wind_speed)) * (1.0 - smoothstep(0.05, 0.3, Weather.current.precipitation))


## All traces of one kind near by, for tests: [Transform3D, custom, colour] each.
func near(id: StringName) -> Array:
	var all: Array = []
	for cell: Dictionary in _cells.values():
		all.append_array(cell.get(id, []))
	return all
