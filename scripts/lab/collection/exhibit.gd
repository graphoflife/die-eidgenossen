class_name Exhibit
extends RefCounted
## One thing of the collection: its name, and how it is made.

const SHOWN_FROM: float = 0.32
const TIMES: Array[float] = [2.0, 3.0, 5.0, 10.0, 20.0, 50.0]

## Id of its name in data/words/, "group.thing"; what stands there also names it for tests.
var word: String
## Its name, if the list it comes from has one already.
var given: String = ""
## Returns the thing. Runs on another core, before it is in the scene.
var make: Callable
## Turned so that one sees its best side from the front, radians.
var turn: float = 0.0
## Stands with its own origin on the plinth; else its lowest point does.
var rooted: bool = false
## Moves by itself. Everything else rests: no tool can be taken, no car driven away.
var alive: bool = false
## Has walls or a trunk of its own to bump into.
var own_body: bool = false
## Breadth and depth of the plinth, ZERO = as the thing needs.
var foot := Vector2.ZERO
## Its size, if it cannot be measured by its meshes.
var box := AABB()

# --- Filled in when it stands ----------------------------------------------------
var stand: Node3D
## The floor it takes with its plinth, in the field: x and z.
var area := Rect2()
## So many times larger than in the game.
var times: float = 1.0


func _init(id: String, how: Callable) -> void:
	word = id
	make = how


## So that several values fit into one line.
func with(values: Dictionary) -> Exhibit:
	for value: String in values:
		set(value, values[value])
	return self


func has_name() -> bool:
	return given != "" or String(TranslationServer.translate(word)) != word


## New things without a word yet show their id.
func title() -> String:
	if given != "":
		return TranslationServer.translate(given)
	return String(TranslationServer.translate(word)) if has_name() else word.get_slice(".", 1).capitalize()


## What is tiny stands there larger, and its sign says so.
static func enlarged(biggest: float) -> float:
	if biggest >= SHOWN_FROM or biggest <= 0.0:
		return 1.0
	for one: float in TIMES:
		if biggest * one >= SHOWN_FROM:
			return one
	return TIMES[-1]
