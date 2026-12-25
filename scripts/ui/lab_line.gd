class_name LabLine
extends CanvasLayer
## In the lab: one quiet line at the upper edge. Left the lane and its versions, the
## chosen one in orange, right a few numbers. Also shows the card and the buttons of a
## lane. Everything comes from the hall, the node in the group "lab"; elsewhere there
## is nothing.

## On the light plate: the orange of the lab, a little darker to be read.
const CHOSEN := Color(0.80, 0.27, 0.03)
const OTHERS := Color(0.047, 0.043, 0.051, 0.55)
const PLATE := Color(0.98, 0.985, 0.99, 0.92)

@export var edge: float = 40.0
@export var top: float = 26.0
@export var fade_seconds: float = 0.25
## Numbers are read so often per second.
@export var looks: float = 8.0

var _row := HBoxContainer.new()
var _lane: Label = Ink.label("", 26, Ink.DARK)
var _versions := HBoxContainer.new()
var _numbers: Label = Ink.label("", 21, Ink.DARK)
var _more := HintRow.new([], 28.0, 19)
var _hall: LabHall
var _next_look: float = 0.0
## A version was chosen in the menu: its card comes when the menu closes.
var _waits: bool = false
## Every card comes by itself only once.
var _shown: Dictionary[StringName, bool] = {}


func _ready() -> void:
	layer = 10
	_more.on_light = true
	_more.show_pairs([[&"lab_list", "lab.all_lanes"]])
	process_mode = Node.PROCESS_MODE_ALWAYS
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_row.offset_left = edge
	_row.offset_right = -edge
	_row.offset_top = top
	_row.add_theme_constant_override(&"separation", 34)
	_row.modulate.a = 0.0
	_row.visible = false
	_versions.add_theme_constant_override(&"separation", 24)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_child(_half([_lane, _versions]))
	_row.add_child(gap)
	_row.add_child(_half([_numbers, _more]))
	add_child(_row)
	Pause.closed.connect(func() -> void:
		if _waits and is_instance_valid(_hall):
			_explain())


func _half(parts: Array[Control]) -> PanelContainer:
	var half := PanelContainer.new()
	var plate := StyleBoxFlat.new()
	plate.bg_color = PLATE
	plate.set_corner_radius_all(6)
	plate.shadow_color = Color(Ink.DARK, 0.16)
	plate.shadow_size = 5
	half.add_theme_stylebox_override(&"panel", plate)
	half.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: StringName in [&"margin_left", &"margin_right"]:
		margin.add_theme_constant_override(side, 22)
	for side: StringName in [&"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, 9)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 34)
	for part: Control in parts:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(part)
	margin.add_child(row)
	half.add_child(margin)
	return half


static func hall_of(tree: SceneTree) -> LabHall:
	return tree.get_first_node_in_group(&"lab") as LabHall


func _process(delta: float) -> void:
	var hall: LabHall = hall_of(get_tree())
	if hall != _hall:
		_hall = hall
		if hall != null:
			hall.lane_changed.connect(_on_lane)
			hall.version_changed.connect(_on_version)
			_write()
	var wanted: bool = _hall != null and Prompt.visible and not Prompt.covers_top() and not get_tree().paused and not Journey.is_busy()
	_row.modulate.a = move_toward(_row.modulate.a, 1.0 if wanted else 0.0, delta / fade_seconds)
	_row.visible = _row.modulate.a > 0.0
	_next_look -= delta
	if _row.visible and _hall != null and _next_look <= 0.0:
		_next_look = 1.0 / looks
		_read_numbers()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"lab_list") and hall_of(get_tree()) != null and Pause.can_open() and not DebugPanel.is_open:
		get_viewport().set_input_as_handled()
		Pause.open("", LabPage.new(hall_of(get_tree())))


## A lane as the hall describes it; {} = none.
static func lane_of(hall: LabHall, id: StringName) -> Dictionary:
	for one: Dictionary in hall.lanes:
		if one.id == id:
			return one
	return {}


## The card of the chosen version, else the one of the lane; "" = none.
static func card_of(hall: LabHall, id: StringName) -> StringName:
	var lane: Dictionary = lane_of(hall, id)
	for one: Dictionary in lane.get("versions", []):
		if one.id == hall.chosen(id) and one.get("card", "") != "":
			return StringName(one.card)
	return StringName(lane.get("card", ""))


func _on_lane(_id: StringName) -> void:
	_write()
	_explain()


func _on_version(_id: StringName, _version: StringName) -> void:
	_write()
	_explain()


## The first time a card, always the buttons of this lane and no other.
func _explain() -> void:
	var card: StringName = card_of(_hall, _hall.current) if _hall.current != &"" else &""
	if card == &"" or HowTo.find(card).is_empty():
		return
	_waits = get_tree().paused
	if _waits:
		return
	if HowTo.is_new(card) and not _shown.has(card) and Pause.can_open():
		_shown[card] = true
		await HowTo.show(card)
	# Whoever sits on skis or swims has been told by the lane itself.
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null or player.other_way != null:
		return
	if is_instance_valid(_hall) and _hall.current != &"" and card_of(_hall, _hall.current) == card:
		Prompt.hints(HowTo.pairs(HowTo.find(card)))


func _write() -> void:
	for old: Node in _versions.get_children():
		_versions.remove_child(old)
		old.queue_free()
	var lane: Dictionary = lane_of(_hall, _hall.current)
	_lane.text = Words.of(lane, "title") if not lane.is_empty() else tr("lab.title")
	var chosen: StringName = _hall.chosen(_hall.current) if not lane.is_empty() else &""
	for one: Dictionary in lane.get("versions", []):
		_versions.add_child(Ink.label(Words.of(one, "title"), 21, CHOSEN if one.id == chosen else OTHERS))
	_read_numbers()


func _read_numbers() -> void:
	var parts: PackedStringArray = []
	if _hall.current != &"":
		for one: Array in _hall.numbers(_hall.current):
			parts.append("%s %s" % [tr(str(one[0])), one[1]])
	_numbers.text = "     ".join(parts)
	_numbers.visible = not parts.is_empty()
