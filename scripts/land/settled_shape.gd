class_name SettledShape
extends TrueShape
## A place of the big map with houses, roads and perhaps a shelter. A place
## fills in `zero`, `hamlet` and `shelter_at`, and changes land and woods.

const CART_HALF: float = 1.7
const FOOT_HALF: float = 1.3
## Trees keep so far from houses, metres: from, to.
const CLEARING := Vector2(13.0, 34.0)

## The herders' shelter beside the trail, or INF.
var shelter_at := Vector2.INF


func compute_height(x: float, z: float) -> float:
	var height: float = super(x, z)
	return hamlet.levelled(Vector2(x, z), height) if hamlet != null else height


func building_distance(x: float, z: float) -> float:
	var away: float = minf(hamlet.building_distance(x, z), real_distance(x, z)) if hamlet != null else real_distance(x, z)
	return minf(away, maxf(Vector2(x, z).distance_to(shelter_at) - 3.9, 0.0)) if shelter_at != Vector2.INF else away


func may_dig(x: float, z: float, height: float) -> float:
	var free: float = super(x, z, height) * smoothstep(0.2, 1.6, building_distance(x, z))
	return free * smoothstep(5.6, 7.4, Vector2(x, z).distance_to(shelter_at)) if shelter_at != Vector2.INF else free


func forest_at(x: float, z: float, height: float) -> float:
	return melted(x, z, height, woods_at(x, z, height)) * smoothstep(CLEARING.x, CLEARING.y, building_distance(x, z)) * smoothstep(1.0, 5.0, shores.river_at(x, z).x) \
			* smoothstep(2.0, 14.0, shores.lake_distance(x, z))


## Woods before anybody cleared them for a house. For a place to change.
func woods_at(x: float, z: float, height: float) -> float:
	return wood_at(x, z, height)


func outer_forest_at(x: float, z: float) -> bool:
	return is_dry_far(x, z) and wood_outside(x, z, compute_height(x, z)) > 0.5


func bell_position() -> Vector3:
	return on_ground(hamlet.sites[&"chapel"].at, 7.0) if hamlet != null and hamlet.sites.has(&"chapel") else Vector3.INF


func barns() -> Array[Vector3]:
	var found: Array[Vector3] = []
	if hamlet != null:
		for id: StringName in hamlet.sites:
			if String(id).contains("barn"):
				found.append(on_ground(hamlet.sites[id].at, 1.5))
	return found


func has_valley_life() -> bool:
	return true


func _shape_land() -> void:
	var roads := trails as RoadWays
	if shelter_at != Vector2.INF:
		roads.shelter = shelter_at
		roads._level_shelter(self)
	var grader := WayGrader.new(self)
	roads.lay(grader)
	if hamlet != null:
		for lane: Array in hamlet.lanes:
			var way := GradedWay.new(PackedVector2Array(lane[1]), lane[0], CART_HALF if lane[0] == HamletPlan.CART else FOOT_HALF)
			# A third value: half width of the bare ground, for a mere trail less than nothing.
			if lane.size() > 2:
				way.tread = lane[2]
			grader.grade(way)
			ways.append(way)
		_lay_farmland(grader)
	if shelter_at != Vector2.INF:
		var spur := GradedWay.new(PackedVector2Array([roads.shelter_turn(), shelter_at]), GradedWay.Kind.FOOT, FOOT_HALF)
		grader.grade(spur)
		ways.append(spur)


## For a place whose people farm by rule, see FarmRule.
func _lay_farmland(_grader: WayGrader) -> void:
	pass


func _make_trodden_image() -> Image:
	var picture: Image = Trodden.new().paint(ways, building_distance, hamlet.area() if hamlet != null else Rect2())
	return picture if fields == null else fields.without_grass(picture)


## Natural height before anybody built here; the plots are levelled to it.
func _wild_height(x: float, z: float) -> float:
	return super.compute_height(x, z)
