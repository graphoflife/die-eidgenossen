class_name Trip
extends RefCounted
## Where a journey goes and what it is like there. What is not set stays as it is.

## A region of the big map, &"open", or one of Journey.SCENES.
var to: StringName = &"open"
## Swiss coordinates; INF = where the road of the place arrives.
var point := Vector2.INF
var year: int = WorldTime.year
var season: StringName = &""
## Day of the year, below 1 = the usual one of the season.
var day: int = 0
var weather: StringName = &""
## Below 0 = as long as the way takes.
var hour: float = -1.0
## Direction of the view on arriving, radians; INF = as the place says.
var turn: float = INF
## The middle of open land lies so far beyond `point`, metres.
var ahead := Vector2.ZERO
## One simply walks on over a border: short, and one may be swimming.
var walks_on: bool = false
var swims: bool = false
## A mission or landscape that begins there, see Cards.
var card: Dictionary = {}
var words: String = ""


func region() -> Dictionary:
	return Regions.find(to)


## A spot in Switzerland, so that one can fly there; practice world and title are not.
func is_on_the_map() -> bool:
	return to == &"open" and point != Vector2.INF or not region().is_empty()


## Year, season and weather, once the old place is gone.
func change_time() -> void:
	WorldTime.use(year)
	if season != &"":
		Season.use(season)
	if day > 0:
		Season.set_day(day)
	if weather != &"":
		Weather.jump_to(weather)


## Open land is cut out around the goal.
func choose_land() -> void:
	if to == &"open":
		OpenShape.choose(point + ahead)
