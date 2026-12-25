class_name KitLook
extends HouseStyle
## One house of the kit with everything decided: what the drawing of the town
## houses knows, and what houses of the country need besides.

enum Cover { TILES, SHINGLES, WEIGHTED }

var kind: Dictionary
var width: float
var depth: float
var floors: int
var cover: Cover
var eaves: float
var gable_out: float
## How far the ridge has sunk and the walls lean, 1 = as usual.
var bent: float = 1.0
## Small roofs over the rows of windows, against the rain.
var pent_roofs: bool = false
var side_gallery: bool = false
var wealth: float
var age: float
var density: float
## Walls of whole logs, not of boards on a frame.
var logs: bool = false
## Windows of the ground floor.
var ground_light := Vector2(0.62, 0.68)
## Share of the windows with shutters.
var shutters: float = 1.0
var chimneys: int = 1
## Ground floor to walk into, see KitWish.ROOMS; "" = the door stays shut.
var room: String = ""
## Nobody at home: all shutters closed. Nailed: they will not come back.
var closed: bool = false
var nailed: bool = false
## The gate of the front stands open on a workshop, see KitForge.
var open_gate: bool = false


func is_blind() -> bool:
	return kind.has("blind")


func ground_is_wood() -> bool:
	return ground.a < 0.3
