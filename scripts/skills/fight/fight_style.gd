class_name FightStyle
extends Resource
## How fighting feels in the hand. Three characters to compare; the board "Feel"
## of the fencing ground and the F1 panel change them while one plays. Rules and
## people stay the same, so that only the feel differs.

@export var id: StringName = &"middle"
## 0 = the slow cuts of the first version, 1 = a light blow lands after about 0.15 s.
@export_range(0.0, 1.25) var quickness: float = 1.0
## How long both stand still at a hit, how far the camera is pushed, how far a body is thrown: 1 = as built.
@export_range(0.0, 2.0) var stop: float = 1.0
@export_range(0.0, 2.0) var push: float = 1.0
@export_range(0.0, 2.0) var thrown: float = 1.0
## Help with distance and direction, 0 = none.
@export_range(0.0, 1.5) var help: float = 1.0
## How many hits the others bear, times what their temper says.
@export_range(0.5, 3.0) var toughness: float = 2.0
## Bodies answer from the side of the blow, a third cut ends the row, an answer after a parry hits harder.
@export var rows: bool = true
@export var effort: float = 0.75
## Seconds a button pressed too early is remembered.
@export var remembers: float = 0.18

static var now: FightStyle = middle()


static func before() -> FightStyle:
	var it := FightStyle.new()
	it.id = &"before"
	it.quickness = 0.0
	it.help = 0.0
	it.toughness = 1.0
	it.rows = false
	it.effort = 1.0
	it.remembers = 0.0
	return it


static func middle() -> FightStyle:
	return FightStyle.new()


static func light() -> FightStyle:
	var it := FightStyle.new()
	it.id = &"light"
	it.quickness = 1.2
	it.stop = 1.25
	it.push = 1.3
	it.thrown = 1.45
	it.help = 1.4
	it.effort = 0.5
	return it


## The next of the three, for the board.
static func change() -> FightStyle:
	match now.id:
		&"before": now = middle()
		&"middle": now = light()
		_: now = before()
	return now


## Lifting, falling, coming back: seconds of a weapon in this character.
func beat(of: Vector3, heavy: bool) -> Vector3:
	return of * (Vector3.ONE - quickness * (Vector3(0.35, 0.28, 0.25) if heavy else Vector3(0.70, 0.38, 0.30)))
