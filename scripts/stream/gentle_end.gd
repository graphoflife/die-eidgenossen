class_name GentleEnd
extends RefCounted
## Takes away what is no longer needed, a little in each picture. A hundred squares of trees or ground that
## go at the same moment make one picture long, and whoever moves feels it. What is let go is unseen at once.
## Whoever has other cores work for them says in is_idle() when they have finished.

## Milliseconds per picture, for everything together. One piece may take longer.
const BUDGET_MS: float = 1.0
## The more waits, the more goes: after so many pictures all of it has gone.
const PICTURES: int = 60

const GOES: StringName = &"goes"

static var _line: Array[Node] = []


## Instead of queue_free(). What hangs below it goes first, piece by piece.
static func let_go(node: Node) -> void:
	if not is_instance_valid(node) or node.is_queued_for_deletion() or node.has_meta(GOES):
		return
	node.set_meta(GOES, true)
	if not node.is_inside_tree():
		node.queue_free()
		return
	node.set_process(false)
	node.set_physics_process(false)
	if node is Node3D:
		(node as Node3D).visible = false
	var tree: SceneTree = node.get_tree()
	if not tree.process_frame.is_connected(_go_on):
		tree.process_frame.connect(_go_on)
	_line.append(node)


## Tests: does something still wait?
static func is_done() -> bool:
	return _line.is_empty()


static func _go_on() -> void:
	var end: int = Time.get_ticks_usec() + int(BUDGET_MS * 1000.0)
	@warning_ignore("integer_division")
	var least: int = _line.size() / PICTURES
	while not _line.is_empty() and (least > 0 or Time.get_ticks_usec() < end):
		var last: Node = _line[-1] if is_instance_valid(_line[-1]) else null
		if last == null or last.is_queued_for_deletion():
			_line.pop_back()
		elif last.get_child_count() > 0:
			_line.append(last.get_child(-1))
		elif last.has_method(&"is_idle") and not last.call(&"is_idle"):
			# Another core still works for it: waiting here would stop the picture.
			return
		else:
			_line.pop_back()
			last.free()
			least -= 1
	if _line.is_empty():
		(Engine.get_main_loop() as SceneTree).process_frame.disconnect(_go_on)
