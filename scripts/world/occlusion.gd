class_name Occlusion
## Hiding what stands behind houses or hills costs the processor a little, so
## it only runs while somebody has put up something to hide behind.

static var _users: int = 0


static func begin(node: Node) -> void:
	_users += 1
	node.get_viewport().use_occlusion_culling = true


static func end(node: Node) -> void:
	_users -= 1
	if _users <= 0:
		node.get_viewport().use_occlusion_culling = false
