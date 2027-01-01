class_name FarFalls
extends MeshInstance3D
## Waterfalls on far walls, all in one mesh without shadows. A fall begins narrow, spreads and tears open on its way
## down; where the slope is gentler it is a thin brook, and below a high wall spray hangs in the air.
## How it looks: far_waterfall.gdshader.

const FALL_SHADER: Shader = preload("res://shaders/far_waterfall.gdshader")
const GENTLE: float = 0.45       ## slope below which the water runs, and does not fall
const SHEER: float = 1.1         ## slope above which it falls freely
const SPREADS: float = 0.040     ## metres it gets wider with each metre of free fall
const WIDEST: float = 4.0        ## times as wide as at the top, at most
const BROOK: float = 0.45        ## width of a brook, of that at the top
const FADES: float = 45.0        ## metres over which both ends melt into the land
const SPRAY_FROM: float = 25.0   ## metres of free fall that throw up spray
const CORNERS: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]
const WIDTH_UNIT: float = 64.0   ## metres of a full colour value

var _tool := SurfaceTool.new()


func _init() -> void:
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)


## way = points on the ground from the lip down, wide = metres at the lip, into_water = it ends in a lake.
func add_fall(way: PackedVector3Array, wide: float, into_water: bool = false) -> void:
	if way.size() < 3:
		return
	var alongs: Array[float] = [0.0]
	var falls: Array[float] = []
	var widths: Array[float] = []
	var fallen: float = 0.0
	for i: int in way.size():
		var from: Vector3 = way[maxi(i - 1, 0)]
		var to: Vector3 = way[mini(i + 1, way.size() - 1)]
		var steep: float = (from.y - to.y) / maxf(Vector2(from.x - to.x, from.z - to.z).length(), 0.1)
		falls.append(smoothstep(GENTLE, SHEER, steep))
		if i > 0:
			alongs.append(alongs[-1] + way[i - 1].distance_to(way[i]))
			if falls[i] >= 0.4:
				fallen += maxf(way[i - 1].y - way[i].y, 0.0)
			else:
				if fallen > SPRAY_FROM:
					_add_spray(way[i - 1], minf(20.0 + fallen * 0.32, 60.0))
				fallen *= 0.3  # on a ledge it gathers again
		widths.append(wide * lerpf(BROOK, minf(1.0 + fallen * SPREADS, WIDEST), falls[i]))
	_smooth(falls)
	_smooth(widths)
	for i: int in way.size() - 1:
		for corner: Vector2i in CORNERS:
			var at: int = i + corner.y
			var solid: float = smoothstep(0.0, FADES, alongs[at]) * (1.0 if into_water else smoothstep(0.0, FADES, alongs[-1] - alongs[at]))
			_tool.set_color(Color(widths[at] / WIDTH_UNIT, solid, falls[at]))
			_tool.set_uv(Vector2(corner.x, alongs[at]))
			_tool.set_uv2(Vector2.ZERO)
			_tool.set_normal((way[mini(at + 1, way.size() - 1)] - way[maxi(at - 1, 0)]).normalized())
			_tool.add_vertex(way[at])


func _smooth(values: Array[float]) -> void:
	for pass_nr: int in 2:
		var last: float = values[0]
		for i: int in range(1, values.size() - 1):
			var here: float = values[i]
			values[i] = (last + here * 2.0 + values[i + 1]) * 0.25
			last = here


## To be called once, after the last fall.
func finish() -> void:
	mesh = _tool.commit()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if mesh.get_surface_count() == 0:
		return
	var material := ShaderMaterial.new()
	material.shader = FALL_SHADER
	material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	material_override = material


## A cloud that always turns to the eye. UV2 = 1 and its size.
func _add_spray(at: Vector3, size: float) -> void:
	for corner: Vector2i in CORNERS:
		_tool.set_color(Color.WHITE)
		_tool.set_normal(Vector3.DOWN)
		_tool.set_uv(Vector2(corner))
		_tool.set_uv2(Vector2(1.0, size))
		_tool.add_vertex(at)
