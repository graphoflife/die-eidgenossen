class_name OwnShapes
extends RefCounted
## What makes one head differ from the next: soft pushes on nose, mouth, jaw and
## brows, packed into every face as blend shapes (FigureParts.OWN). At 1 a push
## has the size below; -1 is the opposite. The skull stays, so hair and hats fit.

## Metres, or a share of the width.
const JAW: float = 0.075
const CHIN: float = 0.0055
const CHEEKS: float = 0.0035
const NOSE: float = 0.0040
const NOSTRILS: float = 0.17
const MOUTH: float = 0.10
const BROWS: float = 0.0030

var _nose: Vector3
var _mouth: float
var _chin: float


## points and uvs of the skin; on the lips uv runs from -1 to 1.
func _init(points: PackedVector3Array, uvs: PackedVector2Array, layers: PackedVector2Array) -> void:
	_nose = Vector3(0.0, 0.0, 1.0)
	_chin = 9.0
	var lips: int = 0
	for i: int in points.size():
		var p: Vector3 = points[i]
		var up: float = p.y - FigureHats.EYES
		if layers[i].y < 0.0 or p.z > -0.07:
			continue
		if absf(p.x) < 0.006:
			if up < -0.025 and up > -0.060 and p.z < _nose.z:
				_nose = p
			if p.z < -0.085:
				_chin = minf(_chin, p.y)
		if absf(uvs[i].x) < 0.9 and absf(uvs[i].y) < 0.5 and up < -0.045:
			_mouth += p.y
			lips += 1
	_mouth /= maxi(lips, 1)


func marks() -> String:
	return "nose %.3f, mouth %.3f, chin %.3f under the eyes" % [FigureHats.EYES - _nose.y, FigureHats.EYES - _mouth, FigureHats.EYES - _chin]


func push(what: StringName, p: Vector3) -> Vector3:
	var front: float = smoothstep(0.015, -0.045, p.z)
	var up: float = p.y - FigureHats.EYES
	# Nothing moves in the neck.
	var above_neck: float = smoothstep(_chin - 0.028, _chin - 0.002, p.y)
	var side: float = signf(p.x) * smoothstep(0.0, 0.03, absf(p.x))
	match what:
		&"own_jaw":
			return Vector3(p.x * JAW * smoothstep(-0.025, -0.075, up) * above_neck * front, 0.0, 0.0)
		&"own_chin":
			return Vector3(0.0, -CHIN * smoothstep(_mouth + 0.012, _chin + 0.008, p.y) * above_neck * front, 0.0)
		&"own_cheeks":
			return Vector3(side * CHEEKS * _bump(up + 0.034, 0.020) * front, 0.0, 0.0)
		&"own_nose":
			var much: float = _bump(p.y - _nose.y, 0.015) * _bump(p.x, 0.016) * smoothstep(_nose.z + 0.035, _nose.z + 0.010, p.z)
			return Vector3(0.0, -0.75, -0.65) * NOSE * much
		&"own_nostrils":
			return Vector3(p.x * NOSTRILS * _bump(p.y - _nose.y + 0.004, 0.013) * _bump(p.x, 0.020) * front, 0.0, 0.0)
		&"own_mouth":
			return Vector3(p.x * MOUTH * _bump(p.y - _mouth, 0.016) * _bump(p.x, 0.045) * front, 0.0, 0.0)
		&"own_brows":
			return Vector3(0.0, BROWS * _bump(up - 0.026, 0.009) * front, 0.0)
	return Vector3.ZERO


static func _bump(off: float, wide: float) -> float:
	return exp(-off * off / (wide * wide))
