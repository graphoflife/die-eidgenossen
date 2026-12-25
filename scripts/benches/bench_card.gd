class_name BenchCard
extends RefCounted
## What makes one bench different from the others: the field "bench" of its
## region in data/regions/. BenchShape, BenchPlan, BenchThings and BenchSounds
## read it, so a new bench needs hardly any code. Everything may be left out
## except `at` and `turn`.
##
##   at, turn     Swiss coordinates of the bench, and the bearing it looks to
##   points       "polar" (usual): a point is [bearing, metres] seen from the bench;
##                "bench": [x east, z south] from the bench; "square": from the middle
##   knoll        [metres up, radius]: what the 25 m heights cut off below the bench
##   turf_holds   see TerrainShape; lime: 0 acid rock to 1 limestone
##   seat         {style, wide, color}: see BenchMaker
##   paths        [{points, half, tread, open}]; the first one passes the bench.
##                open = true: the place has no path to the bench itself
##   meadow       outline of the open land around the bench; woods by rule beyond
##   edge         metres in which the wood begins there
##   woods        outlines in which the wood is sure to stand
##   tree_line    metres above the sea where woods end, if not as in the northern Alps (1720)
##   larches      0-1: how many trees of the far woods are larches
##   summer_snow  metres above the sea where snow stays closed in summer, if not 2730
##   loose        {bearing, from, to, edge, reach, trees}: on that side the wood ends
##                loosely, from so many metres on
##   lone         chance of a single tree per spot: on the meadow, outside of it
##   grazed       {ahead, radius, share}: short grass in front of the bench
##   arrival      [x east, z south, bearing] of who comes on foot; else beside the bench
##   trees        [[kind, point, size]]
##   houses       [{id, point, size, facing, look}]: look = a key of BenchThings.LOOKS
##   lanes        [{points, tread}]: trails that join the first path
##   water_look   {deep_color, shallow_color}: a lake with its own colour
##   ponds        [[point, height of the surface above the sea, radius]]
##   fences       [{points, kind}]: wire or split
##   falls        [[point, metres long, wide 0-1]]: thin waterfalls on far walls, from their upper end
##   signs        [{point, name, arms: [[text, bearing]]}]
##   boulders     [[point, [wide, high, deep]]]
##   rubble       [[point, radius, how many, largest side in metres]]: loose stones
##   things       [{kind, point, facing}]: shelter, table, box, plate, cairn, bench
##   bells        points where cattle graze that one only hears
##   places       {name: point}: more spots to jump to, for the debug panel
##   sounds       see BenchSounds
##   peaks        [[name, bearing, degrees up, height, kilometres]]: what must be
##                seen; calculated, see docs/BENCHES.md
##   hidden       [[name, bearing, degrees up]]: what must not be seen

var id: StringName
var fields: Dictionary
var middle: Vector2
## The bench in metres of the place, and the way it looks.
var bench: Vector2
var out: Vector2


func _init(region_id: StringName) -> void:
	id = region_id
	var region: Dictionary = Regions.find(id)
	fields = region.bench
	middle = region.middle
	bench = Vector2(float(fields.at[0]) - middle.x, middle.y - float(fields.at[1]))
	out = towards(fields.turn)


static func towards(bearing: float) -> Vector2:
	return Vector2(sin(deg_to_rad(bearing)), -cos(deg_to_rad(bearing)))


func spot(point: Array) -> Vector2:
	match fields.get("points", "polar"):
		"square":
			return Vector2(point[0], point[1])
		"bench":
			return bench + Vector2(point[0], point[1])
	return bench + towards(point[0]) * float(point[1])


func line(points: Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point: Array in points:
		result.append(spot(point))
	return result


func each(field: String) -> Array:
	return fields.get(field, [])
