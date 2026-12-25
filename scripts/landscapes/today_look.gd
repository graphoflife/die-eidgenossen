class_name TodayLook
extends RefCounted
## The wanderer in our own time: a plain jumper, trousers, boots and a felt
## hat. No sword, no slashed sleeves.

const JUMPER := Color(0.075, 0.105, 0.080)
const COLLAR := Color(0.330, 0.290, 0.210)
const TROUSERS := Color(0.125, 0.098, 0.068)
const HAT := Color(0.105, 0.088, 0.062)


## Call before the player enters the tree.
static func dress(player: Node) -> void:
	if Options.remembers or OwnPerson.is_made():
		(player.get_node("Body") as Figure).look = OwnPerson.look(&"today")
		return
	var look := FigureLook.new()
	look.armed = false
	look.feather = false
	look.slashed_sleeves = false
	look.has_cloak = false
	look.main_color = JUMPER
	look.second_color = COLLAR
	look.hose_left = TROUSERS
	look.hose_right = TROUSERS
	look.hat_color = HAT
	look.tall_boots = false
	(player.get_node("Body") as Figure).look = look
