extends "res://tools/streams_look.gd"
## Open tools/houses_look.tscn and press F6. Pictures of the real houses into .godot/streams_houses_*.png.

## So that two windows can share the work: houses_look.tscn takes 0, houses_look_low.tscn 1.
@export_range(0, 1) var half: int = 0


func _ready() -> void:
	only = again
	@warning_ignore("integer_division")
	views = views.slice(half * (views.size() / 2), (half + 1) * (views.size() / 2))
	super()


## Down in a street the eye needs some air before it: the nearest spot with ten metres to every wall.
func _take(view: Array) -> void:
	WorldTime.use(view[4])
	var named: Vector2 = view[1]
	var turn: float = 0.0
	while view[2] < 10.0 and RealHouses.distance_at(view[1].x, view[1].y) < 10.0:
		turn += 0.5
		view[1] = named + Vector2.from_angle(turn) * turn * 1.5
	await super(view)


func _init() -> void:
	views = [
		["houses_bern", Vector2(601900, 200500), 330.0, Vector2(600500, 199600), 2026, false],
		["houses_zurich", Vector2(682600, 244300), 700.0, Vector2(683400, 247500), 2026, false],
		["houses_grindelwald", Vector2(644700, 163900), 350.0, Vector2(646200, 163700), 2026, false],
		["houses_far", Vector2(676000, 238000), 3500.0, Vector2(684000, 249000), 2026, false],
		["houses_street", Vector2(600425, 199590), 5.0, Vector2(600420, 199495), 2026, false],
		["houses_village", Vector2(645300, 163650), 25.0, Vector2(645700, 163850), 2026, false],
		["houses_farms", Vector2(622000, 205000), 260.0, Vector2(623500, 203500), 2026, false],
		["houses_basel", Vector2(612600, 268900), 500.0, Vector2(611300, 267300), 2026, false],
		["houses_lucerne", Vector2(667300, 210700), 500.0, Vector2(666000, 211700), 2026, false],
		["houses_night", Vector2(682600, 244300), 700.0, Vector2(683400, 247500), 2026, false, 22.0],
		["houses_village_night", Vector2(645300, 163650), 25.0, Vector2(645700, 163850), 2026, false, 21.8],
		["houses_wengen", Vector2(636300, 161600), 400.0, Vector2(637300, 161300), 2026, false]]
@export var again: Array[String] = []
