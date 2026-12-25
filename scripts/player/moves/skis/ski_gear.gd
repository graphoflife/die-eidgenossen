class_name SkiGear
extends Node3D
## Two long ash skis with a bent tip, leather loops for the shoes, and the one
## long pole of the early days. No steel edges, no sticks for both hands.

## Metres: ahead of the shoe, behind it, wide at the shoe, thick at the shoe.
const AHEAD: float = 1.36
const BEHIND: float = 0.98
const WIDE: float = 0.082
const THICK: float = 0.026
const TIP: float = 0.17
const POLE: float = 2.05
const ASH := Color(0.46, 0.295, 0.135, 0.0)
const TAR := Color(0.15, 0.078, 0.034, 0.0)
const LEATHER := Color(0.135, 0.062, 0.030, 0.0)

var skis: Array[Node3D] = []
var pole := Node3D.new()

static var _ski_mesh: ArrayMesh
static var _pole_mesh: ArrayMesh
static var _wood: ShaderMaterial
## Parts of a place may be built on several cores at once.
static var _lock := Mutex.new()


func _init() -> void:
	if _ski_mesh == null:
		_ski_mesh = _draw_ski()
		_pole_mesh = _draw_pole()
	for i: int in 2:
		var ski := Node3D.new()
		_show(ski, _ski_mesh)
		skis.append(ski)
		add_child(ski)
	_show(pole, _pole_mesh)
	add_child(pole)


func _show(parent: Node3D, mesh: ArrayMesh) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = wood()
	parent.add_child(part)


## The usual wood, but snow slides off things that move.
static func wood() -> ShaderMaterial:
	Ahead.take(_lock)
	if _wood == null:
		_wood = _make_wood()
	var found: ShaderMaterial = _wood
	_lock.unlock()
	return found


## Apart from the lock: an error in here must not leave it taken for ever.
static func _make_wood() -> ShaderMaterial:
	var made: ShaderMaterial = BuildingParts.material().duplicate()
	made.set_shader_parameter(&"snow_lies", 0.25)
	return made


## Height of the sole of the ski at `z` (ahead = negative): a light arch and the tip.
static func _sole(z: float) -> float:
	var tip: float = smoothstep(-AHEAD + 0.40, -AHEAD, z)
	return TIP * tip * tip + 0.006 * cos(clampf(z / 0.9, -1.0, 1.0) * PI * 0.5)


static func _half(z: float) -> float:
	var ahead: float = clampf(-z / AHEAD, 0.0, 1.0)
	var behind: float = clampf(z / BEHIND, 0.0, 1.0)
	var wide: float = WIDE * (1.0 + 0.16 * smoothstep(0.2, 0.8, ahead) + 0.05 * behind)
	# The tip runs out to a blunt point.
	return wide * 0.5 * sqrt(maxf(1.0 - pow(smoothstep(0.80, 1.02, ahead), 2.0), 0.02))


static func _draw_ski() -> ArrayMesh:
	var s := MeshSketch.new()
	s.grain = Vector3(0, 0, 1)
	const PIECES: int = 26
	var rows: Array = []
	for i: int in PIECES + 1:
		var z: float = lerpf(BEHIND, -AHEAD, pow(float(i) / PIECES, 0.88))
		var thick: float = THICK * lerpf(1.0, 0.38, smoothstep(0.15, 1.0, absf(z) / AHEAD))
		var low: float = _sole(z)
		var half: float = _half(z)
		rows.append([Vector3(-half, low, z), Vector3(half, low, z), Vector3(half, low + thick * 0.55, z), Vector3(half * 0.55, low + thick, z), Vector3(-half * 0.55, low + thick, z), Vector3(-half, low + thick * 0.55, z)])
	for i: int in PIECES:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		for k: int in 6:
			var l: int = (k + 1) % 6
			var tone: Color = TAR if k == 0 else ASH * (0.94 + 0.10 * sin(i * 1.7 + k))
			tone.a = 0.0
			s.quad(a[l], b[l], b[k], a[k], tone)
	s.quad(rows[0][4], rows[0][3], rows[0][1], rows[0][0], ASH)
	s.quad(rows[PIECES][3], rows[PIECES][4], rows[PIECES][0], rows[PIECES][1], ASH)
	# Rough board under the shoe, then a broad loop over the toes and one round the heel.
	s.box(Vector3(0, _sole(0) + THICK + 0.003, 0.02), Vector3(WIDE * 0.92, 0.008, 0.30), TAR)
	var over: Array[Vector3] = []
	for i: int in 9:
		var t: float = PI * i / 8.0
		over.append(Vector3(-cos(t) * 0.056, THICK + 0.004 + sin(t) * 0.085, -0.115))
	for i: int in 8:
		_strap(s, over[i], over[i + 1], Vector3(0, 0, 0.030), LEATHER)
	var heel: Array[Vector3] = []
	for i: int in 11:
		var t: float = PI * i / 10.0
		heel.append(Vector3(-cos(t) * 0.055, THICK + 0.012 + 0.052 * sin(t), -0.09 + sin(t) * 0.235))
	for i: int in 10:
		_strap(s, heel[i], heel[i + 1], Vector3(0, 0.008, 0), LEATHER * 0.8)
	return s.commit()


## A flat band seen from both sides.
static func _strap(s: MeshSketch, a: Vector3, b: Vector3, half: Vector3, color: Color) -> void:
	color.a = 0.0
	s.quad(a - half, a + half, b + half, b - half, color)
	s.quad(b - half, b + half, a + half, a - half, color)


static func _draw_pole() -> ArrayMesh:
	var s := MeshSketch.new()
	s.stick(Vector3(0, 0.09, 0), Vector3(0, POLE, 0), 0.0145, 0.0165, 8, ASH * 0.86, true)
	s.stick(Vector3(0, 0.0, 0), Vector3(0, 0.12, 0), 0.004, 0.0165, 8, Color(0.10, 0.095, 0.09, 0.0))
	s.stick(Vector3(0, 1.28, 0), Vector3(0, 1.44, 0), 0.0185, 0.0185, 8, LEATHER, true)
	return s.commit()
