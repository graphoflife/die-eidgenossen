class_name OergeliHold
extends InstrumentHold
## The Handörgeli of the later 19th century: two small boxes of pearwood with
## brass and inlays, a red bellows between them that breathes with the music.

const WOOD := Color(0.20, 0.075, 0.03)
const INLAY := Color(0.40, 0.23, 0.07)
const BONE := Color(0.80, 0.76, 0.66)
const RED := Color(0.28, 0.025, 0.02)
const BOX := Vector3(0.095, 0.27, 0.15)
const FOLDS: int = 9
## Bellows closed and open, metres.
const NARROW: float = 0.12
const WIDE: float = 0.40
## Metres per second at full loudness.
const DRAW: float = 0.17

var _right := Node3D.new()
var _left := Node3D.new()
var _folds: Array[Node3D] = []
var _open: float = 0.2
var _way: float = 1.0


func _ready() -> void:
	super()
	for i: int in 2:
		var side: float = 1.0 if i == 0 else -1.0
		var sketch := MeshSketch.new()
		sketch.box(Vector3(side * BOX.x * 0.5, 0, 0), BOX, WOOD)
		for edge: float in [-0.5, 0.5]:
			sketch.box(Vector3(side * BOX.x * 0.5, edge * (BOX.y - 0.012), 0), Vector3(BOX.x + 0.004, 0.012, BOX.z + 0.004), INLAY)
			sketch.box(Vector3(side * BOX.x * 0.5, 0, edge * (BOX.z + 0.003)), Vector3(BOX.x * 0.55, BOX.y * 0.62, 0.002), INLAY.darkened(0.25))
		# Buttons in two rows on the outer side.
		for k: int in 20:
			var at := Vector3(side * (BOX.x + 0.002), -0.105 + (k >> 1) * 0.0235, -0.045 + (k % 2) * 0.022)
			sketch.stick(at, at + Vector3(side * 0.007, 0, 0), 0.0065, 0.0055, 8, BONE, true)
		var box: Node3D = _right if i == 0 else _left
		add_child(box)
		add_part(box, sketch)
	for i: int in FOLDS:
		var fold := Node3D.new()
		var sketch := MeshSketch.new()
		sketch.box(Vector3.ZERO, Vector3(0.55, BOX.y * 0.97, BOX.z * 0.96), RED)
		sketch.box(Vector3(0.40, 0, 0), Vector3(0.45, BOX.y * 0.90, BOX.z * 0.88), RED.darkened(0.55))
		add_part(fold, sketch)
		add_child(fold)
		_folds.append(fold)


func _place(motion: FigureMotion, voice: InstrumentVoice) -> Transform3D:
	if voice.note() >= 0:
		_open += _way * DRAW * lerpf(0.35, 1.0, voice.loudness()) * get_process_delta_time()
		if _open > WIDE or _open < NARROW:
			_way = -_way
			_open = clampf(_open, NARROW, WIDE)
	_right.position.x = _open * 0.5
	_left.position.x = -_open * 0.5
	for i: int in FOLDS:
		_folds[i].position.x = ((i + 0.5) / FOLDS - 0.5) * _open
		_folds[i].scale.x = _open / FOLDS
	motion.look_at = Vector2(-0.15, -0.30)
	motion.look_weight = 0.8
	motion.smile = 0.35
	motion.twist = 0.05 * sin(_time * 1.7) * (1.0 if voice.note() >= 0 else 0.0)
	var chest: Vector3 = lips(motion) + Vector3(0.0, -0.42, -0.21)
	return Transform3D(Basis(Vector3.RIGHT, -0.12), chest)


func _hands(at: Transform3D, _motion: FigureMotion) -> Array[Transform3D]:
	var tap: float = 0.010 * _struck
	return [at.translated_local(Vector3(-_open * 0.5 - BOX.x - 0.030, -0.01, 0.01)), at.translated_local(Vector3(_open * 0.5 + BOX.x + 0.030 - tap, 0.01 + (_last - 4) * 0.012, 0.01))]
