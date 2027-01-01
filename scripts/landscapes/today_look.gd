class_name TodayLook
extends RefCounted
## The player in a place of our own time: in the clothes chosen for today.


## Call before the player enters the tree.
static func dress(player: Node) -> void:
	(player.get_node("Body") as Figure).look = OwnPerson.look(&"today")
