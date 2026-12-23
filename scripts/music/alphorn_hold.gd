class_name AlphornHold
extends InstrumentHold
## A long horn of spruce, two hollowed halves bound with root and bark, the bell
## from the crooked foot of a tree. Mouth at the origin, the tube runs along +y.

const WOOD := Color(0.66, 0.42, 0.17)
const BARK := Color(0.22, 0.13, 0.07)
const LONG: float = 2.75
## Distance of the bell from the feet, metres.
const BELL_AHEAD: float = 2.95
const RADII := Vector2(0.013, 0.036)

var _tilt := Follower.new(1.4, 0.8)


func _draw_shape() -> MeshSketch:
	var sketch := MeshSketch.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1527
	sketch.stick(Vector3(0, -0.004, 0), Vector3(0, 0.012, 0), 0.0125, 0.0115, 12, WOOD.darkened(0.45), true)
	sketch.stick(Vector3(0, 0.012, 0), Vector3(0, 0.055, 0), 0.0075, RADII.x, 12, WOOD.darkened(0.3), true)
	const PIECES: int = 11
	for i: int in PIECES:
		var a: float = i / float(PIECES)
		var b: float = (i + 1) / float(PIECES)
		sketch.stick(Vector3(0, maxf(a * LONG, 0.055), 0), Vector3(0, b * LONG, 0), lerpf(RADII.x, RADII.y, a), lerpf(RADII.x, RADII.y, b), 12, BuildingParts.shade(WOOD, rng, 0.12))
		var ring: float = lerpf(RADII.x, RADII.y, b) + 0.0035
		sketch.stick(Vector3(0, b * LONG - 0.018, 0), Vector3(0, b * LONG + 0.018, 0), ring, ring, 12, BARK, true)
	# The bell bends upwards (+z) and opens.
	var at := Vector3(0, LONG, 0)
	const BENDS: int = 9
	for i: int in BENDS:
		var angle: float = (i + 0.5) / BENDS * 1.45
		var next: Vector3 = at + Vector3(0, cos(angle), sin(angle)) * 0.062
		sketch.stick(at, next, _bell(i / float(BENDS)), _bell((i + 1) / float(BENDS)), 16, WOOD)
		at = next
	var out := Vector3(0, cos(1.45), sin(1.45))
	sketch.disc(at - out * 0.004, out, _bell(1.0) * 0.93, 16, Color(0.05, 0.03, 0.02))
	return sketch


static func _bell(t: float) -> float:
	return 0.036 + 0.062 * pow(t, 1.8)


## The bell rests on the ground, wherever that is in front of the player.
func _place(motion: FigureMotion, voice: InstrumentVoice) -> Transform3D:
	var mouth: Vector3 = lips(motion)
	var far: Vector3 = skill_figure.global_transform * Vector3(0, 0, -BELL_AHEAD)
	var ground: float = TerrainShape.shared().height_at(far.x, far.z) - skill_figure.global_position.y
	var goal := Vector3(0, clampf(ground, -1.6, 1.1) + 0.085, 0)
	var foot := Vector3(0, _tilt.follow(goal, get_process_delta_time()).y, -BELL_AHEAD)
	motion.look_at = Vector2(0.0, -0.10 + (0.02 * sin(_time * 0.9) if voice.note() >= 0 else 0.10))
	motion.look_weight = 1.0
	var along: Vector3 = (foot - mouth).normalized()
	var z: Vector3 = (Vector3.UP - along * along.y).normalized()
	return Transform3D(Basis(along.cross(z), along, z), mouth + along * 0.012)


func _hands(at: Transform3D, _motion: FigureMotion) -> Array[Transform3D]:
	var turned := Transform3D(Basis(Vector3.RIGHT, PI), Vector3.ZERO)
	return [at.translated_local(Vector3(0, 0.46, 0)) * turned, at.translated_local(Vector3(0, 0.20, 0)) * turned]
