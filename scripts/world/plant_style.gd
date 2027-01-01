class_name PlantStyle
extends RefCounted
## Two looks of all plants. Painted: crowns of round clouds of leaves, firs in
## skirts, broad tufts of grass, many flowers, a softer edge of the paths. The painted
## trees and bushes stand everywhere; grass, flowers and paths of all other places keep the
## finer, older look.

## false = trees and bushes only in the painted places, elsewhere the older ones of flat twigs.
const PAINTED_TREES_EVERYWHERE: bool = true
## The places with painted plants. One more place = one more name.
const PAINTED_PLACES: Array[StringName] = [&"valley", &"lab_meadow", &"lab_high", &"lab_shore", &"lab_gorge", &"lab_village", &"lab_collection"]
## Height and width of a blade of grass, metres.
const BLADE := Vector2(0.38, 0.028)
## Share of tufts with a flowering stalk, by season.
const STALKS := Vector4(0.08, 0.20, 0.18, 0.22)
## At least so many tries for a flower per cell.
const FLOWERS: int = 200


## Is the land that is being built or walked now one of them?
static func painted() -> bool:
	return PAINTED_PLACES.has(TerrainShape.place)


## The same for trees and bushes.
static func trees_painted() -> bool:
	return PAINTED_TREES_EVERYWHERE or painted()
