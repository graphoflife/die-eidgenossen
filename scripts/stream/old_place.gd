class_name OldPlace
extends RefCounted
## The place one comes from: hides in the picture of the change and is taken away a few parts per frame, either as a
## whole when the next one stands, or all but what flies along.

## These of it fly along.
const KEPT: Array[String] = ["Sky", "Player", "Rain", "Snowfall", "Soundscape", "DebugPanel", "World"]

var node: Node3D
## Found before the change: to search a whole place takes 10 ms, too long for the change itself.
var _layers: Array[Node] = []


func _init(place: Node3D) -> void:
	node = place


func watch() -> void:
	_layers = node.find_children("*", "CanvasLayer", true, false)
	node.get_tree().node_added.connect(_note_layer)


func unwatch() -> void:
	node.get_tree().node_added.disconnect(_note_layer)


func _note_layer(part: Node) -> void:
	if part is CanvasLayer:
		_layers.append(part)


## It is still there, but nobody sees it, and nothing in it goes on. In the picture of the change itself PictureMelt
## still covers everything: the 8 ms of hiding can wait for the next one.
func hide() -> void:
	_hide_soon()
	node.process_mode = Node.PROCESS_MODE_DISABLED
	if node is PlaceRoot:
		(node as PlaceRoot).forgets = false
	for layer: Variant in _layers:
		if is_instance_valid(layer) and node.is_ancestor_of(layer):
			(layer as CanvasLayer).visible = false
	_layers.clear()


func _hide_soon() -> void:
	var tree: SceneTree = node.get_tree()
	# The first of these still comes before the picture of the change is drawn.
	await tree.process_frame
	await tree.process_frame
	if is_instance_valid(node):
		node.visible = false


func take_away(budget_ms: float) -> void:
	Ahead.next_stands = true
	await _take(node, budget_ms)
	Ahead.next_stands = false


## Everything but what the player and the simple land need.
func empty(who: Player, land: TravellingLand, budget_ms: float) -> void:
	var tree: SceneTree = node.get_tree()
	var along: Array[Node] = ComesAlong.of(who)
	for one: Node in along:
		if one.get_parent() != node:
			one.reparent(node)
	var world: Node3D = node.get_node(^"World")
	world.visible = false
	land.close_over_place()
	var craft: Aircraft = Arriving.craft_of(who)
	var parts: Array[Node] = node.get_children().filter(func(child: Node) -> bool:
		return not String(child.name) in KEPT and not land.owns(child) and child != craft and not child is OtherWay and not child in along)
	parts.append_array(world.get_children())
	# All bodies of a place at once would make one long picture.
	var began: int = Time.get_ticks_usec()
	for i: int in parts.size():
		if is_instance_valid(parts[i]):
			parts[i].process_mode = Node.PROCESS_MODE_DISABLED
		if Time.get_ticks_usec() - began > budget_ms * 1000.0:
			await tree.process_frame
			began = Time.get_ticks_usec()
	# Dust and sounds end by themselves meanwhile: one that is gone must not stop the rest.
	for i: int in parts.size():
		if is_instance_valid(parts[i]):
			await _take(parts[i], budget_ms)


func _take(part: Node, budget_ms: float) -> void:
	part.process_mode = Node.PROCESS_MODE_DISABLED
	if part is Node3D:
		(part as Node3D).visible = false
	var loader := PlaceLoader.new()
	Journey.stream.add_child(loader)
	loader.budget_ms = budget_ms
	await loader.take_down(part)
	loader.queue_free()
