class_name RanftShape
extends SettledShape
## Flueeli and the gorge of the Melchaa below it, 1478, on heights measured every
## 2 metres. x = east, z = south.

const MIDDLE := Vector2(663500, 191280)
## The terrace ends here: x of its edge for a few z, west of it the land is farmed.
const EDGE: PackedVector2Array = [Vector2(-30, -512), Vector2(-54, -432), Vector2(-72, -380), Vector2(-82, -330), Vector2(-114, -272), Vector2(-126, -232), Vector2(-126, -192), Vector2(-116, -130), Vector2(-120, -72), Vector2(-144, -32), Vector2(-162, 20), Vector2(-166, 80), Vector2(-148, 128), Vector2(-134, 168), Vector2(-100, 208), Vector2(-118, 248), Vector2(-138, 328), Vector2(-156, 408), Vector2(-150, 512)]
## Steep meadows in the gorge, kept open with the scythe: x, z, open within, wood from.
const CLEARINGS: Array[Vector4] = [Vector4(-20, -6, 13, 23), Vector4(-10, -84, 8, 17), Vector4(-17, -48, 9, 19), Vector4(8, 14, 20, 32), Vector4(48, 96, 13, 24), Vector4(141, 340, 11, 22), Vector4(330, -190, 60, 110), Vector4(-108, -246, 20, 34)]
## Views that no tree top may break: from, to, half their width. From the way
## down onto his roof, over the gorge to the cell, and from the way to Kerns to
## the family house, as Waldheim saw it. Trees that stay below the line remain.
const VIEWS: Array[Array] = [[Vector2(-4, -98), Vector2(-19, -9), 8.0], [Vector2(122, -62), Vector2(-17, -9), 9.0], [Vector2(316, -184), Vector2(-158, -269), 15.0]]
const EYES: float = 1.8
const SEEN_AT: float = 2.5
const TREE_HIGH: float = 25.0
## Fine heights, every 2 metres, with roads and yards of today taken out
## (tools/clean_ranft_ground.py). Outside of them the net of 25 metres goes on.
const FINE: String = "res://data/land/fine/ranft_1478.json"
## So much of the usual bumps is left: the measured ground brings its own.
const BUMPS: float = 0.22

var _groves := FastNoiseLite.new()
## Height of the eye and of what it sees, for each of VIEWS.
var _lines: Array[Vector2] = []


func _prepare() -> void:
	zero = MIDDLE
	fine = FineLand.new(FINE)
	_groves.seed = 1467
	_groves.frequency = 0.013
	super()
	for bridge: Array[Vector2] in [RanftPlan.BRIDGE, RanftPlan.UPPER_BRIDGE]:
		shores.narrows.append((bridge[0] + bridge[1]) * 0.5)
	hamlet = RanftPlan.new()
	hamlet.level_plots(_wild_height)
	for view: Array in VIEWS:
		_lines.append(Vector2(_wild_height(view[0].x, view[0].y) + EYES, _wild_height(view[1].x, view[1].y) + SEEN_AT))


## Metres east of the edge of the terrace, negative on it.
func into_gorge(x: float, z: float) -> float:
	for i: int in EDGE.size() - 1:
		if z <= EDGE[i + 1].y or i == EDGE.size() - 2:
			return x - lerpf(EDGE[i].x, EDGE[i + 1].x, clampf((z - EDGE[i].y) / (EDGE[i + 1].y - EDGE[i].y), 0.0, 1.0))
	return x


func detail_at(x: float, z: float, height: float) -> float:
	return super(x, z, height) * BUMPS


## Stones and narrow walls: the brook is loud everywhere here.
func running_water_near(at: Vector3) -> Vector4:
	var water: Vector4 = super(at)
	# The walls of the gorge throw the sound back: louder than a brook on open land.
	var loud: float = lerpf(1.0, 2.2, smoothstep(-20.0, 40.0, into_gorge(at.x, at.z)))
	return Vector4(water.x, water.y, water.z, loud if water.w > 0.0 else 0.0)


func woods_at(x: float, z: float, height: float) -> float:
	var patches: float = _groves.get_noise_2d(x, z)
	var inside: float = into_gorge(x, z)
	# Too steep to plough: the gorge is wood, the terrace is grass with a few groves.
	var gorge: float = smoothstep(-6.0, 14.0, inside + patches * 16.0) * smoothstep(-0.62, -0.38, patches)
	var terrace: float = wood_at(x, z, height) * smoothstep(-0.05, 0.2, patches) * smoothstep(-190.0, -330.0, inside)
	# Above the farms the land rises to the woods of the Sachsler Berg.
	var hill: float = smoothstep(338.0, 372.0, height + patches * 26.0) * smoothstep(-0.4, -0.2, patches)
	# The eastern side beyond the gorge is farmed again, below Saint Nicholas.
	var east: float = 1.0 - smoothstep(330.0, 420.0, inside + patches * 60.0) * 0.85
	var wood: float = maxf(maxf(gorge * east, terrace), hill if inside < 0.0 else 0.0)
	for open: Vector4 in CLEARINGS:
		wood *= smoothstep(open.z, open.w, Vector2(x - open.x, z - open.y).length() + patches * 12.0)
	return wood * smoothstep(9.0, 26.0, Vector2(x, z).distance_to(RanftPlan.ROCK))


## Inside the gorge the trees come closer to walls than on the farmland.
func forest_at(x: float, z: float, height: float) -> float:
	return melted(x, z, height, woods_at(x, z, height)) * smoothstep(4.0, 13.0, building_distance(x, z)) * smoothstep(1.0, 4.0, shores.river_at(x, z).x) * (0.0 if _breaks_view(x, z, height) else 1.0)


## Beech, ash and maple hold the damp slopes; firs and spruces stand between them.
func leaf_wood_at(x: float, z: float, height: float) -> float:
	var usual: float = super(x, z, height)
	return clampf(lerpf(usual, 0.62 + _groves.get_noise_2d(x + 90.0, z) * 0.5, smoothstep(0.0, 30.0, into_gorge(x, z))), 0.0, 1.0)


func _breaks_view(x: float, z: float, height: float) -> bool:
	for i: int in VIEWS.size():
		var line: Vector2 = VIEWS[i][1] - VIEWS[i][0]
		var off: Vector2 = Vector2(x, z) - VIEWS[i][0]
		var share: float = off.dot(line) / line.length_squared()
		if share > 0.0 and share < 1.0 and absf(off.cross(line.normalized())) < float(VIEWS[i][2]) and height + TREE_HIGH > lerpf(_lines[i].x, _lines[i].y, share):
			return true
	return false


## Hens, dogs and cattle stay with the farms; nobody keeps any at the cell.
func has_farm_life(x: float, z: float) -> bool:
	return into_gorge(x, z) < 0.0


## Fruit trees belong to the farms, not into the gorge.
func has_orchard(x: float, z: float) -> bool:
	return into_gorge(x, z) < 0.0


func has_reeds() -> bool:
	return false


func lone_tree_chance(x: float, z: float) -> float:
	return 0.008 if into_gorge(x, z) < 0.0 else 0.004


func places() -> Dictionary:
	return {"Flüeli": Vector2(-196, -240), "Rock": RanftPlan.ROCK + Vector2(2, 6), "Way down": RanftPlan.DOWN[2], "Cell": Vector2(-27, -15), "Bridge": RanftPlan.TO_BRIDGE[-1], "Mösli": RanftPlan.TO_MOESLI[-1]}


func air() -> Dictionary:
	# The fog lies in the gorge; Flueeli looks down on it.
	var values: Dictionary = super()
	values.fog_lift = 238.0
	return values
