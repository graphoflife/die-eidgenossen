class_name GuideBoards
extends Node3D
## Two rows of boards at the start, one for each place of the test world. A
## board brings one there at once, and a board there brings one back.

## The first pair of boards, half the way between the rows, and from pair to pair, metres.
const FIRST: float = 3.0
const ASIDE: float = 3.5
const STEP: float = 3.2
const TURNED_IN: float = 28.0
## Where one comes back to: before the boards.
const START := Vector2(0.0, 8.5)
## The board for the way back stands so far to the right and ahead, metres.
const BACK := Vector2(3.4, 1.2)

var ground: PracticeGround
## Called when somebody arrives, so that horse, ship and stones are there again.
var on_arrival: Dictionary[StringName, Callable] = {}

var _shape: TerrainShape = TerrainShape.shared()
## Season before the snow slope made it winter, "" = nothing to undo.
var _season_before: StringName = &""


func _init(practice: PracticeGround) -> void:
	ground = practice


func _ready() -> void:
	var number: int = 0
	for place: Array in PracticeList.PLACES:
		var id: StringName = place[0]
		_board(StringName("to_" + id), number, place[1], place[2], "Go there", go.bind(id))
		number += 1
		var ahead: Vector2 = (place[4] - place[3]).normalized()
		var at: Vector2 = place[3] + ahead.orthogonal() * -BACK.x + ahead * BACK.y
		var to_arrival: Vector2 = place[3] - at
		ground.add_station(StringName("back_" + id), at, rad_to_deg(atan2(to_arrival.x, to_arrival.y)), "Back", "Back to the start", go_back)
	_board(&"flying", number, "Flying", "F2 anywhere,\nF2 or F to land", "Fly", func() -> void: Flying.toggle(ground.player()))
	_board(&"renew", number + 1, "All new", "trees, rocks and\nthings stand again", "Begin the day again", _renew)


func _board(id: StringName, number: int, title: String, below: String, offer: String, start: Callable) -> void:
	var side: float = -1.0 if number % 2 == 0 else 1.0
	var board: Station = ground.add_station(id, Vector2(side * ASIDE, FIRST - floorf(number * 0.5) * STEP), -side * TURNED_IN, title, offer, start)
	board.say_below(below)


func go(id: StringName) -> void:
	var place: Array = PracticeList.place(id)
	if id in [&"snow", &"piste"]:
		if Season.current != &"winter":
			_season_before = Season.current
			Season.use(&"winter")
	else:
		_undo_winter()
	if on_arrival.has(id):
		on_arrival[id].call()
	_put(place[3], place[4])


func go_back() -> void:
	_undo_winter()
	_put(START, START + Vector2(0, -10))


func _undo_winter() -> void:
	if _season_before != &"" and Season.current == &"winter":
		Season.use(_season_before)
	_season_before = &""


func _put(at: Vector2, look_at_spot: Vector2) -> void:
	var way: Vector2 = look_at_spot - at
	ground.player().put_at(_shape.on_ground(at, 0.05), atan2(-way.x, -way.y))


func _renew() -> void:
	LandTraces.forget()
	get_tree().reload_current_scene.call_deferred()
