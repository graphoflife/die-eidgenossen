class_name NewGrowth
extends Node
## Bushes, flowers, dead wood and rocks exist only in a place. For whoever comes from outside of one they
## come up out of the ground, near ones first, instead of standing there all at once. Hangs in the
## place and goes when all is grown. Whoever takes part is in GROUP and has grow_to(metres) and
## grows_until(); with stands_ready() it also says when there is something to grow.

const GROUP: StringName = &"grows_in"
## What stands at once: below the feet nobody sees it through the melting picture.
const FROM: float = 8.0
## The circle gets so many times larger each second.
const QUICKER: float = 3.6
## Whoever is not ready after so long grows all the same, seconds.
const PATIENCE: float = 4.0

## Part -> how far it has grown, metres.
var _grown: Dictionary[Node, float] = {}
var _waited: float = 0.0


## Lays out what a place that still sleeps has around the eye, in its own numbers: then all of it stands in the
## very picture in which the place is first seen. parts: see of(). Every frame.
static func lay(parts: Array[Node], eye: Vector3) -> void:
	for part: Node in parts:
		if is_instance_valid(part) and part.has_method(&"lay_around"):
			part.call(&"lay_around", eye)


## Everything in a place that takes part.
static func of(place: Node) -> Array[Node]:
	return place.get_tree().get_nodes_in_group(GROUP).filter(func(part: Node) -> bool: return place.is_ancestor_of(part))


## in_a_place: one stood in another place, with bushes and rocks. Then nothing comes up: the old ones melt into the new ones.
static func begin(place: Node, has_grass: bool, in_a_place: bool) -> void:
	if in_a_place:
		return
	var growth := NewGrowth.new()
	growth.process_mode = Node.PROCESS_MODE_ALWAYS
	for part: Node in of(place):
		# Grass is replaced by grass: it need not come up once more.
		if not (has_grass and part.name == &"Grass"):
			growth._grown[part] = FROM
			part.call(&"grow_to", FROM)
	place.add_child(growth)


func _process(delta: float) -> void:
	# A long picture must not become a jump.
	var step: float = minf(delta, 0.05)
	_waited += delta
	for part: Node in _grown.keys():
		if not is_instance_valid(part):
			_grown.erase(part)
			continue
		if part.has_method(&"stands_ready") and _grown[part] <= FROM and _waited < PATIENCE and not part.call(&"stands_ready"):
			continue
		_grown[part] *= pow(QUICKER, step)
		if _grown[part] < float(part.call(&"grows_until")):
			part.call(&"grow_to", _grown[part])
		else:
			part.call(&"grow_to", INF)
			_grown.erase(part)
	if _grown.is_empty():
		queue_free()
