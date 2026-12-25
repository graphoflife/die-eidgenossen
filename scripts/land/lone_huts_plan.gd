class_name LoneHutsPlan
extends HamletPlan
## Huts and barns that stand alone in the open land, from data/land/huts.json.
## People are there while the cattle are up, from spring to autumn.

const FILE: String = "res://data/land/huts.json"
## Nearer to the end of the square nothing is built: one walks on there.
const BORDER: float = 70.0


## The plan for this square, or null where nobody has built.
static func around(shape: TrueShape) -> LoneHutsPlan:
	var plan := LoneHutsPlan.new()
	plan.lived_in = [&"spring", &"summer", &"autumn"]
	for hut: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(FILE)).huts:
		var at: Vector2 = shape.from_swiss(Vector2(hut.at[0], hut.at[1]))
		if maxf(absf(at.x), absf(at.y)) > TerrainShape.HALF - BORDER or not WorldTime.holds(hut):
			continue
		var way: Vector2 = (shape.trails as RoadWays).nearest_point(at) - at
		plan.sites[StringName("lone_%d" % plan.sites.size())] = {at = at, size = Vector2(hut.size[0], hut.size[1]), facing = rad_to_deg(atan2(way.x, way.y)), like = StringName(hut.kind)}
		if hut.kind == "hut":
			plan.meeting_points.append(at + way.normalized() * 9.0)
			plan.center = at
	if plan.sites.is_empty():
		return null
	if plan.center == Vector2.ZERO:
		plan.center = plan.sites.values()[0].at
	for site: Dictionary in plan.sites.values():
		plan.reach = maxf(plan.reach, plan.center.distance_to(site.at) + 40.0)
	plan.farmed = not plan.meeting_points.is_empty()
	plan.add_up()
	return plan
