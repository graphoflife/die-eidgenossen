class_name TruempiHold
extends InstrumentHold
## A jew's harp: a forged iron bow with a steel tongue, as small as a key. The left
## hand holds it to the teeth, a finger of the right one plucks. Points along -z.

const IRON := Color(0.20, 0.19, 0.18)
const STEEL := Color(0.42, 0.42, 0.44)


func _draw_shape() -> MeshSketch:
	var sketch := MeshSketch.new()
	var ring := PackedVector3Array()
	for i: int in 13:
		var angle: float = lerpf(0.42, TAU - 0.42, i / 12.0)
		ring.append(Vector3(-cos(angle) * 0.016 - 0.022, sin(angle) * 0.013, 0.0))
	for i: int in 12:
		sketch.stick(ring[i], ring[i + 1], 0.0026, 0.0026, 6, IRON, true)
	for side: float in [-1.0, 1.0]:
		sketch.stick(Vector3(-0.036, side * 0.0055, 0), Vector3(0.028, side * 0.0028, 0), 0.0024, 0.0014, 6, IRON, true)
	sketch.box(Vector3(-0.004, 0, 0), Vector3(0.068, 0.0016, 0.0008), STEEL)
	sketch.stick(Vector3(0.030, 0, 0), Vector3(0.034, 0, -0.016), 0.0009, 0.0009, 5, STEEL, true)
	return sketch


## The bow lies in the left hand, its two arms at the teeth.
func _place(motion: FigureMotion, voice: InstrumentVoice) -> Transform3D:
	# The mouth takes the shape of the note: wide open for low ones.
	var open: float = lerpf(0.55, 0.12, _last / 8.0) * (1.0 if voice.note() >= 0 else 0.5)
	motion.mouth_open = lerpf(motion.mouth_open, open, 0.3)
	motion.look_at = Vector2(0.0, -0.12)
	motion.look_weight = 0.8
	return Transform3D(Basis(Vector3.UP, 0.15), lips(motion) + Vector3(-0.006, -0.004, -0.004))


func _hands(at: Transform3D, _motion: FigureMotion) -> Array[Transform3D]:
	var left: Transform3D = Skill.pointing(at.origin + Vector3(-0.072, -0.030, -0.030), Vector3(0.70, 0.70, 0.0), Vector3(0, 0, -1))
	# The finger springs away with each pluck.
	var away: float = 0.055 * sin(_struck * PI) if _struck > 0.0 else 0.0
	var right: Transform3D = Skill.pointing(at.origin + Vector3(0.098 + away * 0.6, -0.050, -0.050 - away), Vector3(-0.35, 0.92, 0.0), Vector3(0, 0, -1))
	return [left, right]
