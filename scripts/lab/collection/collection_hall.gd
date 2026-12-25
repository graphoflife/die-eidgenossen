class_name CollectionHall
extends Node3D
## The fields of the collection, one for each group, side by side along a way as in
## the lab. Only the field one stands before is built; the one left goes away again.

signal field_changed(index: int)

## In this order along the way. One more group = one more line.
const GROUPS: Array[GDScript] = [
	preload("res://scripts/lab/collection/groups/trees_group.gd"),
	preload("res://scripts/lab/collection/groups/flowers_group.gd"),
	preload("res://scripts/lab/collection/groups/crops_group.gd"),
	preload("res://scripts/lab/collection/groups/rocks_group.gd"),
	preload("res://scripts/lab/collection/groups/animals_group.gd"),
	preload("res://scripts/lab/collection/groups/houses_group.gd"),
	preload("res://scripts/lab/collection/groups/things_group.gd"),
	preload("res://scripts/lab/collection/groups/weapons_group.gd"),
	preload("res://scripts/lab/collection/groups/vehicles_group.gd"),
	preload("res://scripts/lab/collection/groups/people_group.gd"),
]
## From the middle of one field to the next, metres.
const APART: float = 56.0
const FLOOR_HALF: float = 1500.0
const WAY_WIDE: float = 9.0
## One stands so far before a field when one arrives.
const ARRIVES: float = 3.0
const PADS_AT: float = 1.0
## Whoever turns round at a border must not build two fields in turns, metres.
const HOLDS: float = 3.0

var current: int = -1
var field: CollectionField

## Left, but another core still works on them.
var _going: Array[CollectionField] = []
var _pads: Array[LabPad] = []


## The first group lies at x = 0; the land reaches 512 m to each side.
static func middle_of(group: GDScript) -> float:
	return GROUPS.find(group) * APART - (GROUPS.size() - 1) * APART * 0.5


static func arrival(index: int) -> Vector2:
	return Vector2(middle_of(GROUPS[index]), ARRIVES)


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	add_child(LabParts.slab(Vector3(0, -0.55, 0), Vector3(FLOOR_HALF * 2.0, 1.0, FLOOR_HALF * 2.0), LabParts.FLOOR))
	var ground := StaticBody3D.new()
	var plane := CollisionShape3D.new()
	plane.shape = WorldBoundaryShape3D.new()
	ground.add_child(plane)
	add_child(ground)
	var from: float = arrival(0).x - APART * 0.5
	var to: float = arrival(GROUPS.size() - 1).x + APART * 0.5
	add_child(LabParts.slab(Vector3((from + to) * 0.5, -0.015, WAY_WIDE * 0.5), Vector3(to - from, 0.05, WAY_WIDE), LabParts.WAY))
	for i: int in GROUPS.size():
		var x: float = arrival(i).x
		LabParts.floor_words(self, _name_of(i), Vector3(x, 0, -1.4), 0.9)
		if i > 0:
			_pad(Vector3(x - 7.0, 0, PADS_AT), "←", _name_of(i - 1), go_to.bind(i - 1))
		if i < GROUPS.size() - 1:
			_pad(Vector3(x + 7.0, 0, PADS_AT), "→", _name_of(i + 1), go_to.bind(i + 1))
		_pad(Vector3(x + 10.5, 0, PADS_AT), "↓", "To the lab", _leave).is_chosen = true


func _name_of(index: int) -> String:
	return TranslationServer.translate((GROUPS[index].new() as CollectionGroup).word)


func _pad(at: Vector3, letter: String, words: String, does: Callable) -> LabPad:
	var pad := LabPad.new(at, letter, words)
	pad.stepped_on.connect(does)
	add_child(pad)
	_pads.append(pad)
	return pad


func _leave() -> void:
	if not Journey.is_busy():
		Journey.travel(&"lab")


func go_to(index: int) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player != null:
		var at: Vector2 = arrival(index)
		player.put_at(Vector3(at.x, 0.05, at.y), 0.0)


func _physics_process(_delta: float) -> void:
	for one: CollectionField in _going.duplicate():
		if one.is_idle():
			_going.erase(one)
			one.queue_free()
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null:
		return
	_look(player.global_position.x)
	if not Journey.is_busy():
		for pad: LabPad in _pads:
			if absf(pad.position.x - player.global_position.x) < 4.0:
				pad.look(player)


func _look(x: float) -> void:
	var nearest: int = clampi(roundi((x - arrival(0).x) / APART), 0, GROUPS.size() - 1)
	if nearest == current or (current >= 0 and absf(x - arrival(current).x) < APART * 0.5 + HOLDS):
		return
	current = nearest
	if field != null:
		field.stop()
		field.hide()
		_going.append(field)
	field = CollectionField.new(GROUPS[current].new())
	field.position.x = arrival(current).x
	add_child(field)
	field_changed.emit(current)
