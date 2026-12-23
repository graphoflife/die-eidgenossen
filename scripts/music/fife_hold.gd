class_name FifeHold
extends InstrumentHold
## A soldier's fife: one piece of boxwood with six holes, held across to the right.
## Its own y axis runs along the tube, the mouth hole is at the origin.

const WOOD := Color(0.46, 0.24, 0.07)
const DARK := Color(0.06, 0.035, 0.02)
const LONG: float = 0.46
const RADIUS: float = 0.0105


func _draw_shape() -> MeshSketch:
	var sketch := MeshSketch.new()
	sketch.stick(Vector3(0, -0.055, 0), Vector3(0, LONG, 0), RADIUS, RADIUS * 0.92, 12, WOOD, true)
	for y: float in [-0.045, 0.045, LONG - 0.02]:
		sketch.stick(Vector3(0, y - 0.004, 0), Vector3(0, y + 0.004, 0), RADIUS * 1.12, RADIUS * 1.12, 12, WOOD.darkened(0.35), true)
	# Holes on the upper side.
	sketch.disc(Vector3(0, 0, RADIUS * 1.02), Vector3(0, 0, 1), 0.0045, 8, DARK)
	for i: int in 6:
		sketch.disc(Vector3(0, 0.17 + i * 0.030 + (0.014 if i > 2 else 0.0), RADIUS), Vector3(0, 0, 1), 0.0033, 8, DARK)
	return sketch


func _place(motion: FigureMotion, voice: InstrumentVoice) -> Transform3D:
	motion.look_at = Vector2(0.20, -0.06 + 0.02 * sin(_time * 1.3))
	motion.look_weight = 1.0
	motion.mouth_open = 0.0
	motion.twist = 0.10
	var nod: float = 0.012 * _struck + (0.004 * sin(_time * 6.0) if voice.note() >= 0 else 0.0)
	var along := Vector3(0.93, -0.16 - nod, -0.26).normalized()
	var up := Vector3(0.10, 0.86, 0.10)
	var z: Vector3 = (up - along * up.dot(along)).normalized()
	return Transform3D(Basis(along.cross(z), along, z), lips(motion) + Vector3(0, -0.010, -0.012))


## The left hand comes from the front, the right one from below and outside.
func _hands(at: Transform3D, _motion: FigureMotion) -> Array[Transform3D]:
	var ripple: float = 0.004 * sin(_last * 2.1) * _struck
	return [at.translated_local(Vector3(0, 0.185 + ripple, 0)), at.translated_local(Vector3(0, 0.315 - ripple, 0))]
