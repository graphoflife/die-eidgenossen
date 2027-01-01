class_name Parachute
extends Node3D
## A modern canopy of nine cells over whoever hangs below it. It opens in half a
## second. Origin: the shoulders of the person, looking along -z.

const CELLS: int = 9
const SPAN: float = 7.4
const DEEP: float = 2.7
const HIGH: float = 5.6
const ARC: float = 0.62
const TONES: Array[Color] = [Color(0.86, 0.24, 0.03), Color(0.93, 0.90, 0.82)]

@export var opens_in: float = 0.55

## It grows in the beat of the screen; whoever hangs below moves the parachute itself.
var _all := Node3D.new()
var _canopy := MeshInstance3D.new()
var _lines := MeshInstance3D.new()
var _time: float = 0.0


func _init() -> void:
	var cloth := StandardMaterial3D.new()
	cloth.vertex_color_use_as_albedo = true
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	cloth.roughness = 0.75
	cloth.backlight_enabled = true
	cloth.backlight = Color(0.3, 0.2, 0.15)
	_canopy.mesh = _cells()
	_canopy.material_override = cloth
	var cord := StandardMaterial3D.new()
	cord.albedo_color = Color(0.10, 0.10, 0.11)
	_lines.mesh = _cords()
	_lines.material_override = cord
	_all.add_child(_canopy)
	_all.add_child(_lines)
	add_child(_all)
	_grow(0.0)


func _process(delta: float) -> void:
	_time += delta
	var t: float = clampf(_time / opens_in, 0.0, 1.0)
	# Past its size and back, as air fills it.
	_grow(1.0 - pow(1.0 - t, 3.0) + 0.12 * sin(PI * t) * t)


func _grow(share: float) -> void:
	_all.scale = Vector3(lerpf(0.12, 1.0, share), lerpf(0.55, 1.0, minf(share * 1.4, 1.0)), lerpf(0.3, 1.0, share))


## across -1 to 1 along the span, back 0 to 1, above or below the wing.
static func _at(across: float, back: float, top: bool) -> Vector3:
	var a: float = across * ARC
	var round_: float = SPAN * 0.5 / ARC
	var thick: float = (0.42 * sqrt(back) * (1.0 - back) * 2.1 + 0.02) if top else 0.0
	var r: float = round_ + thick
	return Vector3(sin(a) * r, HIGH + cos(a) * r - round_, (back - 0.35) * DEEP * (1.0 - 0.10 * absf(across)))


static func _cells() -> ArrayMesh:
	const BACK: int = 8
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c: int in CELLS:
		tool.set_color(TONES[c % 2])
		for half: int in 4:
			var u0: float = (c + half * 0.25) / CELLS * 2.0 - 1.0
			var u1: float = (c + (half + 1) * 0.25) / CELLS * 2.0 - 1.0
			# Each cell bulges between its ribs.
			var b0: float = 0.09 * sin(PI * half * 0.25)
			var b1: float = 0.09 * sin(PI * (half + 1) * 0.25)
			for top: bool in [true, false]:
				for k: int in BACK:
					var v0: float = float(k) / BACK
					var v1: float = float(k + 1) / BACK
					var way: float = 1.0 if top else -0.5
					var p: Array[Vector3] = [_at(u0, v0, top) + Vector3.UP * b0 * way, _at(u1, v0, top) + Vector3.UP * b1 * way, _at(u1, v1, top) + Vector3.UP * b1 * way, _at(u0, v1, top) + Vector3.UP * b0 * way]
					for corner: int in ([0, 1, 2, 0, 2, 3] if top else [0, 2, 1, 0, 3, 2]):
						tool.add_vertex(p[corner])
	tool.generate_normals()
	return tool.commit()


static func _cords() -> ArrayMesh:
	var s := MeshSketch.new()
	for i: int in 6:
		var u: float = (i / 5.0) * 1.8 - 0.9
		for back: float in [0.12, 0.72]:
			s.stick(Vector3(0.20 * signf(u), 0.25, 0.0), _at(u, back, false), 0.007, 0.007, 4, Color.BLACK)
	return s.commit()
