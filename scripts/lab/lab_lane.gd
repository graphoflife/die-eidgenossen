class_name LabLane
extends Node3D
## One lane of the lab: one mechanic and only what it needs. Every lane is a
## script of its own in scripts/lab/lanes/ and stands in LabHall.LANES. How to
## make one: docs/LAB.md.

const USUAL_WIDE: float = 16.0
## The plates lie so far inside the lane.
const PLATES: float = -3.0
## For a plate that takes one to where it begins: beside the figure, in the front row.
const UP_PAD := Vector3(2.7, 0, PLATES)
const LETTERS: Array[String] = ["A", "B", "C"]

var id: StringName = &""
var title: String = ""
var title_de: String = ""
## Card of data/howto/ that is shown on the first visit; "" = none.
var card: StringName = &""
var long: float = 60.0
var wide: float = USUAL_WIDE
## Metres of light floor from the way on, -1 = the whole lane. Where the ground is sunk, only up to there.
var paved: float = -1.0

## It is always this season in here, "" = whatever is outside.
var season: StringName = &""

## How far one sees in here in the light of the lab: haze from and to, metres. ZERO = as everywhere.
var haze := Vector2.ZERO

## Set by the hall.
var hall: LabHall
var number: int = 0

var _pads: Dictionary[StringName, LabPad] = {}
## Signs of further plates in both languages: {title, title_de}.
var _pad_words: Dictionary[StringName, Dictionary] = {}
var _name: Label3D
var _board: Label3D
## Holds what put_back() takes away and puts up again.
var _loose := Node3D.new()


# --- What a lane fills in -----------------------------------------------------

## Things that always stay. x -7 to 7, z -4 (near) to -long (far), floor y = 0.
## Runs on another core, before the lane is in the scene.
func furnish() -> void:
	pass


## Ground that is not level or not dry, asked for by TerrainShape; null = the floor.
func land() -> LabGround:
	return null


## Things that can be broken, moved or killed: they come anew with put_back().
func put_up_loose(_to: Node3D) -> void:
	pass


## Somebody comes into the lane, or leaves it.
func arrive(_player: Player) -> void:
	pass


func leave(_player: Player) -> void:
	pass


## True: whoever took off here still belongs here, whatever lies below them.
func keeps(_player: Player) -> bool:
	return false


## [{id, title, title_de}], at most three; empty = there is only one.
func versions() -> Array[Dictionary]:
	return []


func chosen() -> StringName:
	return &""


func choose_version(_version: StringName) -> void:
	pass


## A few numbers that help: [[word, text]].
func numbers() -> Array:
	return []


# --- The same for all lanes ---------------------------------------------------

func player() -> Player:
	return get_tree().get_first_node_in_group(&"player") as Player


func build_ahead() -> void:
	_floor()
	furnish()
	add_child(_loose)
	put_up_loose(_loose)


func _ready() -> void:
	Ahead.finish(self)
	paint_pads()


func put_back() -> void:
	_loose.queue_free()
	_loose = Node3D.new()
	add_child(_loose)
	put_up_loose(_loose)


## words: on an upright sign behind the plate. in_both: {title, title_de}, follows the language.
func add_pad(what: StringName, at: Vector3, letter: String, does: Callable, says: String = "", in_both: Dictionary = {}) -> LabPad:
	if not in_both.is_empty():
		_pad_words[what] = in_both
		says = Words.of(in_both, "title")
	var pad := LabPad.new(at, letter, says)
	pad.stepped_on.connect(does)
	add_child(pad)
	_pads[what] = pad
	return pad


func look_at_pads(who: Player) -> void:
	for pad: LabPad in _pads.values():
		pad.look(who)


func signs_make_way(eye: Vector3, figure: Vector3, delta: float) -> void:
	for pad: LabPad in _pads.values():
		pad.make_way(eye, figure, delta)


func paint_pads() -> void:
	var now: StringName = chosen()
	for one: Dictionary in versions():
		_pads[StringName(one.id)].is_chosen = StringName(one.id) == now


func words() -> String:
	return Words.of({title = title, title_de = title_de}, "title")


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _name != null:
		_name.text = words()
		_board.text = words()
		_name_pads()


## An upright slab with the number, seen from everywhere on the way.
func _sign() -> void:
	var foot := Vector3(-wide * 0.5 + 1.2, 0, 0.0)
	LabParts.box(self, foot, Vector3(1.9, 3.0, 0.22), LabParts.PLAIN)
	LabParts.sign_at(self, str(number), foot + Vector3(0, 1.95, 0.125), 1.0, LabParts.ACCENT)
	_board = LabParts.sign_at(self, words(), foot + Vector3(0, 0.95, 0.125), 0.17)
	_board.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_board.width = 1.6 / _board.pixel_size


## What stands on the signs, in the language of the moment.
func _name_pads() -> void:
	for one: Dictionary in versions():
		_pads[StringName(one.id)].words = Words.of(one, "title") if one.has("title_de") else tr(one.title)
	for what: StringName in _pad_words:
		_pads[what].words = Words.of(_pad_words[what], "title")
	var after: Dictionary = hall.lanes[number % hall.lanes.size()]
	_pads[&"put_back"].words = Words.of({title = "Put back", title_de = "Zurückstellen"}, "title")
	_pads[&"next"].words = Words.of({title = "Next: ", title_de = "Weiter: "}, "title") + Words.of(after, "title")


func _floor() -> void:
	var light: float = long if paved < 0.0 else paved
	add_child(LabParts.slab(Vector3(0, -0.015, -light * 0.5), Vector3(wide - 0.5, 0.05, light), LabParts.WAY))
	# The guiding line of the way branches off to the plates.
	add_child(LabParts.slab(Vector3(0, 0.0, (LabHall.LINE + PLATES) * 0.5), Vector3(LabHall.LINE_WIDE, 0.044, LabHall.LINE - PLATES), LabParts.ACCENT))
	_sign()
	_name = LabParts.floor_words(self, words(), Vector3(0.6, 0, -1.7), 0.40)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_name.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name.width = 4.6 / _name.pixel_size
	var all: Array[Dictionary] = versions()
	for i: int in all.size():
		var version := StringName(all[i].id)
		add_pad(version, Vector3(-6.3 + i * 1.65, 0, PLATES), LETTERS[i], func() -> void: hall.choose(id, version), " ")
	add_pad(&"put_back", Vector3(4.6, 0, PLATES), "↺", func() -> void: hall.put_back(id), " ")
	add_pad(&"next", Vector3(6.3, 0, PLATES), "→", func() -> void: hall.step(1), " ")
	_name_pads()
