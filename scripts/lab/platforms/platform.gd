extends "res://scripts/travel/place.gd"
## Root of every platform of the lab: a block of wild land on the white floor. Each
## is a scene of its own that is only built when somebody goes through its door.
## The script of a platform extends this one and names its land in _init().

@export var start_hour: float = 16.2
@export var season: StringName = &"summer"
## The day of the year, 160 = the ninth of June, before the first hay is cut.
@export var day: int = 160
@export var weather: StringName = &"clear"


func _ready() -> void:
	Season.use(season)
	Season.set_day(day)
	DayClock.set_hours(start_hour)
	Weather.auto_change = false
	Weather.jump_to(weather)


func greet(player: Node3D) -> void:
	super(player)
	var shape := TerrainShape.shared() as IslandShape
	var at: Vector2 = shape.deck().get_center()
	player.position = Vector3(at.x, shape.deck_height() + 0.1, at.y - 1.6)
	player.rotation_degrees.y = shape.first_look()
