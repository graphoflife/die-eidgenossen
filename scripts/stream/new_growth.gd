class_name NewGrowth
extends Node
## Grass, bushes, flowers, dead wood and rocks exist only in a place. When the next one is shown they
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


static func begin(place: Node) -> void:
	var growth := NewGrowth.new()
	growth.process_mode = Node.PROCESS_MODE_ALWAYS
	for part: Node in place.get_tree().get_nodes_in_group(GROUP):
		if place.is_ancestor_of(part):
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
