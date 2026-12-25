class_name PisteGear
extends Node3D
## Modern skis with waist and shovel, steel edges, binding, and two poles.
## No maker's names. The skis lie along -z, the poles stand along y.

const TOP: float = 0.052  # sole of the boot over the snow
const RACE_LONG: float = 2.14
const FREE_LONG: float = 1.70
const POLE: float = 1.18
## Share of the ski behind the foot.
const BEHIND: float = 0.455
const STEEL := Color(0.42, 0.44, 0.47, 0.0)
const DARK := Color(0.030, 0.032, 0.036, 0.0)

@export var race_colors: Array[Color] = [Color(0.86, 0.85, 0.80, 0.0), Color(0.80, 0.16, 0.05, 0.0)]
@export var free_colors: Array[Color] = [Color(0.055, 0.15, 0.17, 0.0), Color(0.86, 0.60, 0.14, 0.0)]

var skis: Array[Node3D] = []
var poles: Array[Node3D] = []
var long: float = RACE_LONG


func _init(race: bool) -> void:
	long = RACE_LONG if race else FREE_LONG
	var colors: Array[Color] = race_colors if race else free_colors
	var ski: ArrayMesh = _draw_ski(long, colors[0], colors[1], race)
	var pole: ArrayMesh = _draw_pole(race, colors[1])
	for i: int in 2:
		skis.append(_show(ski))
		poles.append(_show(pole))


func _show(mesh: ArrayMesh) -> Node3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = _paint()
	add_child(part)
	return part


static var _lacquer: StandardMaterial3D


static func _paint() -> StandardMaterial3D:
	if _lacquer == null:
		_lacquer = StandardMaterial3D.new()
		_lacquer.vertex_color_use_as_albedo = true
		_lacquer.roughness = 0.34
		_lacquer.metallic_specular = 0.55
		_lacquer.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _lacquer


## Half width at a share of the length, 0 = tail, 1 = tip: 95 / 66 / 84 mm.
static func _half(t: float, race: bool) -> float:
	var w: float = 0.033 if race else 0.036
	w += (0.016 if race else 0.024) * pow(smoothstep(0.42, 0.90, t), 1.6)
	w += (0.010 if race else 0.017) * pow(smoothstep(0.42, 0.0, t), 1.6)
	w *= sqrt(maxf(1.0 - pow(smoothstep(0.925, 1.0, t), 2.0), 0.03))
	return w * lerpf(0.86, 1.0, smoothstep(0.0, 0.02, t))


static func _draw_ski(total: float, main: Color, second: Color, race: bool) -> ArrayMesh:
	var s := MeshSketch.new()
	const PIECES: int = 34
	var tail: float = total * BEHIND
	var rows: Array = []
	for i: int in PIECES + 1:
		var t: float = float(i) / PIECES
		var z: float = lerpf(tail, tail - total, t)
		var low: float = 0.085 * pow(smoothstep(0.88, 1.0, t), 2.0) + 0.012 * pow(smoothstep(0.05, 0.0, t), 2.0)
		var thick: float = lerpf(0.007, 0.017, smoothstep(0.98, 0.62, t) * smoothstep(0.0, 0.30, t))
		var w: float = _half(t, race)
		rows.append([Vector3(-w, low, z), Vector3(w, low, z), Vector3(w, low + 0.004, z), Vector3(w * 0.80, low + thick, z), Vector3(-w * 0.80, low + thick, z), Vector3(-w, low + 0.004, z)])
	for i: int in PIECES:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		var t: float = (i + 0.5) / PIECES
		var top: Color = second if t > 0.80 or t < 0.10 else main
		if t > 0.64 and t < 0.69 or t > 0.72 and t < 0.735:
			top = second
		for k: int in 6:
			var l: int = (k + 1) % 6
			var tone: Color = [DARK, STEEL, top * 0.8, top, top * 0.8, STEEL][k]
			tone.a = 0.0
			s.quad(a[l], b[l], b[k], a[k], tone)
	# Plate and binding: toe piece, heel piece with its lever.
	s.box(Vector3(0, 0.022, 0.02), Vector3(0.058, 0.018, 0.50), DARK * 1.6)
	s.box(Vector3(0, 0.045, -0.205), Vector3(0.066, 0.034, 0.075), second)
	s.box(Vector3(0, 0.058, -0.160), Vector3(0.056, 0.020, 0.030), STEEL)
	s.box(Vector3(0, 0.050, 0.150), Vector3(0.062, 0.046, 0.085), second)
	s.box(Vector3(0, 0.078, 0.185), Vector3(0.040, 0.012, 0.075), DARK * 1.6, Basis(Vector3.RIGHT, -0.5))
	return s.commit()


static func _draw_pole(race: bool, color: Color) -> ArrayMesh:
	var s := MeshSketch.new()
	# Downhill poles bend around the body.
	var way: Array[Vector3] = []
	for i: int in 9:
		var t: float = i / 8.0
		var out: float = (0.10 * sin(t * PI) if race else 0.0)
		way.append(Vector3(0.0, t * POLE, out))
	for i: int in 8:
		s.stick(way[i], way[i + 1], lerpf(0.0055, 0.0085, i / 8.0), lerpf(0.0055, 0.0085, (i + 1) / 8.0), 7, color if i % 4 != 1 else STEEL)
	s.stick(way[0] - Vector3(0, 0.02, 0), way[0] + Vector3(0, 0.02, 0), 0.002, 0.006, 6, STEEL)
	s.stick(Vector3(0, 0.055, 0.02 if race else 0.0), Vector3(0, 0.066, 0.02 if race else 0.0), 0.030, 0.026, 9, DARK * 1.5, true)
	s.stick(Vector3(0, POLE - 0.12, 0.03 if race else 0.0), Vector3(0, POLE + 0.01, 0), 0.0155, 0.0165, 8, DARK * 1.5, true)
	s.stick(Vector3(0, POLE + 0.01, 0), Vector3(0, POLE + 0.022, 0), 0.021, 0.018, 8, DARK * 1.5, true)
	return s.commit()
