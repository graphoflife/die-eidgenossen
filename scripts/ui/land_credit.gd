class_name LandCredit
extends CanvasLayer
## Whose heights these are, small and quiet in the corner wherever the land is built from measured heights,
## in the places and between them. The licence asks for it: it also stays in landscape mode and
## when signs are hidden. One for the whole game, below Journey.

## Switzerland, and the Alps around it. The whole wording of the second licence stands in the settings and in the README.
const TEXT: String = "©swisstopo, ©DLR/Airbus (Copernicus)"
## From the edges of the picture, pixels at 1080p.
const FROM_EDGE: int = 24
## Looks so often which land it is, seconds.
const LOOKS_EVERY: float = 0.5

var _since: float = LOOKS_EVERY


func _init() -> void:
	name = "LandCredit"
	visible = false


func _ready() -> void:
	var credit: Label = Ink.over_picture(Ink.label(TEXT, Ink.SMALL, Ink.SOFT))
	credit.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, FROM_EDGE)
	credit.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(credit)


func _process(delta: float) -> void:
	_since += delta
	if _since < LOOKS_EVERY:
		return
	_since = 0.0
	# Nobody may ask for the land while a journey builds it; the flight has its own credit.
	if TerrainShape.is_loading:
		return
	visible = get_tree().get_first_node_in_group(&"player") != null and TerrainShape.shared() is TrueShape
