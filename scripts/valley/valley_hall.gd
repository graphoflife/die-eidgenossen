class_name ValleyHall
extends Node3D
## The hall under the water, half way through the outlet: a crack in its roof lets the sun in,
## and in the light below stands a shoal of silver fish.

## Along the passage the crack runs from the point "hall" so far back and on, metres.
@export var crack := Vector2(-2.2, 1.9)
@export var crack_wide: float = 0.36
## The beam falls so far aside, and widens so much down to the bed.
@export var slant: float = 0.9
@export var widens: float = 1.5
@export var lamp_range: float = 9.0
@export var lamp_energy: float = 2.6
@export var spot_energy: float = 9.0
@export var tone := Color(1.0, 0.92, 0.74)
## At night a little light of the sky, enough to find the way out.
@export var night_tone := Color(0.42, 0.60, 1.0)
@export var night_energy: float = 0.9
@export var night_spot: float = 0.8
@export var night_beam: float = 0.10

const SEEN_FROM: float = 45.0
const STEPS: int = 24
## The sheet that shows the crack reaches so far aside, metres, in so many pieces.
const SHEET_HALF: float = 1.05
const ACROSS: int = 8
const DEEP: float = 1.7
const SHEETS: int = 3

var shoal: SilverShoal
## Sunlight through the crack at the moment, 0 to 1.
var light: float = 0.0

var _paint := ShaderMaterial.new()
var _rock := ShaderMaterial.new()
var _lamp := OmniLight3D.new()
var _spot := SpotLight3D.new()
var _middle: Vector2
var _along: Vector2
var _surface: float = ValleyShape.LEVEL + ValleyShape.LAKE_LEVEL


func _ready() -> void:
	var shape := TerrainShape.shared() as ValleyShape
	_middle = ValleyPlan.point("hall")
	var way: CoveredWay = shape.cave_at(_middle)
	if way == null:
		return
	_along = ValleyPlan.point("outlet").direction_to(_middle)
	shoal = SilverShoal.new(Vector3(_middle.x, _surface - 2.3, _middle.y), way, _surface)
	add_child(shoal)
	_paint.shader = preload("res://shaders/crack_light.gdshader")
	_rock.shader = preload("res://shaders/crack_rock.gdshader")
	# After the darkness of the cave, see cave_gloom.gd.
	_rock.render_priority = 102
	_rock.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	_rock.set_shader_parameter(&"water_level", _surface)
	_rock.set_shader_parameter(&"tone", tone)
	_rock.set_shader_parameter(&"along", _along)
	_rock.set_shader_parameter(&"lengthwise", crack.y - crack.x)
	_rock.set_shader_parameter(&"wide", crack_wide)
	_rock.set_shader_parameter(&"deep", DEEP)
	_paint.render_priority = 103
	_paint.set_shader_parameter(&"water_level", _surface)
	_lamp.position = Vector3(_middle.x, _surface + 1.2, _middle.y)
	_lamp.light_color = tone
	# It stands for light from above: mirrored in the water it would be a ball.
	_lamp.light_specular = 0.2
	_lamp.add_to_group(CaveGloom.LAMPS)
	add_child(_lamp)
	_spot.light_color = tone
	_spot.spot_range = 16.0
	_spot.spot_angle = 24.0
	_spot.spot_attenuation = 0.4
	add_child(_spot)
	# The rock of the roof has to stand before one can ask where it is.
	await get_tree().physics_frame
	await get_tree().physics_frame
	_open_crack(way)


func _open_crack(way: CoveredWay) -> void:
	var aside := _along.orthogonal()
	# orthogonal() turns to the left, the shader to the right.
	aside = -aside if aside.dot(Vector2(-_along.y, _along.x)) < 0.0 else aside
	_show(_sheet_below_roof(way, aside), _rock)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var line := PackedVector3Array()
	for i: int in STEPS + 1:
		var part: float = float(i) / STEPS
		line.append(_roof_over(_middle + _along * lerpf(crack.x, crack.y, part) + aside * _bends(part), way))
	# The beam: sheets side by side, and one across.
	var floor_at: float = TerrainShape.shared().height_at(_middle.x, _middle.y)
	var from: Vector3 = line[0]
	var to: Vector3 = line[-1]
	var out := Vector3(aside.x, 0.0, aside.y)
	var ahead: Vector3 = (to - from).normalized()
	for i: int in SHEETS:
		var side: float = (i - (SHEETS - 1) * 0.5) * 0.5
		var low: Vector3 = out * (slant + side * widens * 1.6)
		_sheet(tool, [from + out * side * crack_wide, to + out * side * crack_wide, _down(to, floor_at) + low + ahead * widens, _down(from, floor_at) + low - ahead * widens],
				[Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	var heart: Vector3 = line[STEPS >> 1]
	_sheet(tool, [heart - out * 0.35, heart + out * 0.35, _down(heart, floor_at) + out * (slant + widens), _down(heart, floor_at) + out * (slant - widens)], [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	_show(tool.commit(), _paint)
	_spot.position = heart + Vector3.DOWN * 0.3
	_spot.basis = Basis.looking_at(_down(heart, floor_at) + out * slant - heart, _spot_up())


func _spot_up() -> Vector3:
	return Vector3(_along.x, 0.0, _along.y)


## The line of the crack, metres aside. crack_rock.gdshader knows the same one.
func _bends(part: float) -> float:
	return 0.32 * sin(part * 9.0) + 0.16 * sin(part * 23.0)


## Follows every bump of the roof, just below it.
func _sheet_below_roof(way: CoveredWay, aside: Vector2) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in STEPS + 1:
		for k: int in ACROSS + 1:
			var part: float = float(i) / STEPS
			var off: float = (float(k) / ACROSS * 2.0 - 1.0) * SHEET_HALF
			tool.set_uv(Vector2(part, off))
			tool.add_vertex(_roof_over(_middle + _along * lerpf(crack.x, crack.y, part) + aside * off, way))
	for i: int in STEPS:
		for k: int in ACROSS:
			var a: int = i * (ACROSS + 1) + k
			for corner: int in [a, a + 1, a + ACROSS + 2, a, a + ACROSS + 2, a + ACROSS + 1]:
				tool.add_index(corner)
	return tool.commit()


func _show(what: ArrayMesh, paint: ShaderMaterial) -> void:
	var shown := MeshInstance3D.new()
	shown.mesh = what
	shown.material_override = paint
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shown)


func _down(from: Vector3, to_height: float) -> Vector3:
	return Vector3(from.x, to_height, from.z)


func _roof_over(spot: Vector2, way: CoveredWay) -> Vector3:
	var from := Vector3(spot.x, _surface + 1.0, spot.y)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * 20.0))
	return (hit.position as Vector3) + Vector3.DOWN * 0.07 if not hit.is_empty() else Vector3(spot.x, ValleyShape.LEVEL + way.at(spot).z - 0.2, spot.y)


static func _sheet(tool: SurfaceTool, corners: Array[Vector3], marks: Array[Vector2]) -> void:
	for i: int in [0, 1, 2, 0, 2, 3]:
		tool.set_uv(marks[i])
		tool.add_vertex(corners[i])


func _process(delta: float) -> void:
	var eye: Camera3D = get_viewport().get_camera_3d()
	visible = eye != null and eye.global_position.distance_to(Vector3(_middle.x, _surface, _middle.y)) < SEEN_FROM
	if not visible:
		return
	var sun: float = smoothstep(0.0, 0.4, SunPath.sun(DayClock.hours).y) * (1.0 - 0.75 * Weather.current.cloud_cover)
	light = move_toward(light, sun, delta * 0.7)
	var dark: float = 1.0 - light
	_rock.set_shader_parameter(&"strength", light)
	_paint.set_shader_parameter(&"strength", light + night_beam * dark)
	_paint.set_shader_parameter(&"tone", night_tone.lerp(tone, light))
	_lamp.omni_range = lamp_range * maxf(sqrt(light), 0.95 * dark)
	_lamp.light_energy = lerpf(night_energy, lamp_energy, light)
	_lamp.light_color = night_tone.lerp(tone, light)
	_spot.light_energy = lerpf(night_spot, spot_energy, light)
	_spot.light_color = _lamp.light_color
