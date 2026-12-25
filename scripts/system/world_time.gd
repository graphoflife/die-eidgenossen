extends Node
## Autoload "WorldTime". The only owner of the year. The time of day belongs to
## DayClock, the time of year to Season. The game always starts in the year of
## the story; other years are chosen in the F1 panel. Lands, waters, regions and
## settlements ask `year` when they are built, see LandPatches and Regions.

signal changed(year: int)

const STORY_YEAR: int = 1478

var year: int = STORY_YEAR


## The land has to be built again afterwards: Journey.visit() or stay() does it.
func use(to: int) -> void:
	if to == year:
		return
	year = to
	SwissLand.forget()
	if TerrainShape.place == &"open" or not TerrainShape.PLACES.has(TerrainShape.place):
		TerrainShape.forget()
	changed.emit(year)


## Is something with these limits there in this year? Both years count.
## Leave a limit out if there is none: {"from": 1807} = since 1807.
func holds(limits: Dictionary, in_year: int = year) -> bool:
	return in_year >= int(limits.get("from", -10000)) and in_year <= int(limits.get("to", 10000))
