class_name InstrumentHold
extends Node3D
## The instrument itself in the hands of a figure: its shape, where the hands
## hold it, and what they do when a note sounds. Also used by people who play.

## Lips of the standing figure.
const LIPS := Vector3(0.0, 1.612, -0.108)

var skill_figure: Figure
var _paint := StandardMaterial3D.new()
var _time: float = 0.0
## Fades from 1 after each note.
var _struck: float = 0.0
var _last: int = 4


static func make(id: StringName) -> InstrumentHold:
	match id:
		&"fife": return FifeHold.new()
		&"truempi": return TruempiHold.new()
		&"oergeli": return OergeliHold.new()
		_: return AlphornHold.new()


func _ready() -> void:
	top_level = true
	_paint.vertex_color_use_as_albedo = true
	_paint.roughness = 0.8
	# Light reaches a little around thin round wood, or its shaded side turns blue.
	_paint.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	_paint.metallic_specular = 0.25
	add_part(self, _draw_shape())


## Oiled wood, bone and iron: the material of houses would grow moss on them.
func add_part(parent: Node3D, sketch: MeshSketch) -> void:
	if sketch.is_empty():
		return
	var part := MeshInstance3D.new()
	part.mesh = sketch.commit()
	part.material_override = _paint
	parent.add_child(part)


func on_note(note: int, _loud: float) -> void:
	_struck = 1.0
	_last = note


## Puts hands and instrument in place. Call every frame.
func pose(delta: float, motion: FigureMotion, voice: InstrumentVoice) -> void:
	_time += delta
	_struck = move_toward(_struck, 0.0, delta * 5.0)
	var place: Transform3D = _place(motion, voice)
	global_transform = skill_figure.global_transform * place
	motion.grips = _hands(place, motion)
	motion.grip_weight = Vector2.ONE


## Skeleton space, which bodies of other sizes stretch, into the figure's own.
func lips(motion: FigureMotion) -> Vector3:
	return _bones().transform * motion.on_head(LIPS)


func _bones() -> Skeleton3D:
	return skill_figure.find_children("*", "Skeleton3D", true, false)[0]


# --- What each instrument fills in --------------------------------------------------

func _draw_shape() -> MeshSketch:
	return MeshSketch.new()


func _place(_motion: FigureMotion, _voice: InstrumentVoice) -> Transform3D:
	return Transform3D.IDENTITY


func _hands(_at: Transform3D, _motion: FigureMotion) -> Array[Transform3D]:
	return []
