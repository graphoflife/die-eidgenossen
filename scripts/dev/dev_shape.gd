class_name DevShape
extends TerrainShape
## The practice ground: a level meadow with a pond, one hill to run, slide and
## roll on, and quiet hills around. Not part of the story.

const LEVEL: float = 10.0
const POND := Vector2(60.0, 0.0)
const POND_RADII := Vector2(22.0, 16.0)
const POND_DEPTH: float = 4.2
const POND_LEVEL: float = 9.6
## A round hill: gentle in the south, steep in the north.
const HILL := Vector2(-120.0, -50.0)
const HILL_HEIGHT: float = 21.0
const HILL_REACH: float = 62.0

## Trampled ground: [middle, half size].
const YARDS: Array[Array] = [
	[Vector2(-27, -26), Vector2(20, 24)], [Vector2(22, 10), Vector2(6, 5)], [Vector2(-13, 11), Vector2(6.5, 6.5)],
	[Vector2(6, 27), Vector2(4, 4)], [Vector2(20, -14), Vector2(5, 2)], [Vector2(0, 8), Vector2(2.5, 10)], [Vector2(0, -12.5), Vector2(2.6, 15.0)],
	[Vector2(-14, 34.8), Vector2(5.0, 3.0)], [Vector2(-4.2, 9.5), Vector2(1.4, 5.0)],
	[Vector2(-49, 31), Vector2(8.5, 11.5)], [Vector2(-50, 11), Vector2(4.2, 7.0)],
	[Vector2(-97, 65), Vector2(7, 8)], [Vector2(-116, 69), Vector2(4, 3)]]

## Narrow ways of the game: up to the fork, then left and right. Not a
## constant: Godot 4.7.2 returns broken points from constant lists of packed arrays.
static var game_trails: Array[PackedVector2Array] = [
	PackedVector2Array([Vector2(63, -76), Vector2(66, -84), Vector2(73, -92), Vector2(80, -100)]),
	PackedVector2Array([Vector2(80, -100), Vector2(79, -108), Vector2(73, -115), Vector2(65, -118), Vector2(58, -120)]),
	PackedVector2Array([Vector2(80, -100), Vector2(88, -103), Vector2(97, -101), Vector2(103, -95), Vector2(106, -88)])]
## Turf of such a way: short in the middle, as if a lane were so far away, metres.
const TRAIL_BARE: float = 0.95
## Grazed short, so that one sees what feeds there: [middle, radius].
const GRAZED: Array[Array] = [[Vector2(18, -132), 21.0], [Vector2(140, -66), 21.0]]
const GRAZED_SHORT: float = 1.62


func compute_height(x: float, z: float) -> float:
	var away: float = Vector2(x, z).length()
	var height: float = LEVEL
	height += _broad.get_noise_2d(x, z) * 9.0 * smoothstep(120.0, 260.0, away)
	height += _detail.get_noise_2d(x, z) * 0.35 * smoothstep(60.0, 120.0, away)
	height += 420.0 * smoothstep(380.0, 2600.0, away) * (0.55 + 0.45 * _ridges.get_noise_2d(x, z))
	var from_hill := Vector2(x, z) - HILL
	# The north side is steeper.
	var stretched := Vector2(from_hill.x, from_hill.y * (1.45 if from_hill.y < 0.0 else 1.0))
	height += HILL_HEIGHT * smoothstep(HILL_REACH, 6.0, stretched.length())
	height += CraftsShape.height(x, z)
	height += MusicShape.height(x, z)
	height = lerpf(height, LEVEL, PisteSlope.run_out(x, z))
	height += SnowSlope.height(x, z) + SledgeRun.height(x, z) + PisteSlope.height(x, z)
	height = LakeBay.shape(x, z, height)
	return height - POND_DEPTH * smoothstep(1.02, 0.35, pond_ratio(x, z))


## 0 in the middle of the pond, 1 at its edge.
static func pond_ratio(x: float, z: float) -> float:
	return ((Vector2(x, z) - POND) / POND_RADII).length()


func water_level_at(x: float, z: float) -> float:
	return maxf(POND_LEVEL - maxf(pond_ratio(x, z) - 1.15, 0.0) * 12.0, LakeBay.level_at(x, z))


func forest_at(x: float, z: float, _height: float) -> float:
	var away: float = Vector2(x, z).length()
	if CraftsShape.is_near(x, z):
		return CraftsShape.forest(x, z)
	return smoothstep(170.0, 215.0, away + 60.0 * _forest.get_noise_2d(x, z)) * SnowSlope.woods(x, z) * LakeBay.woods(x, z) * MusicShape.woods(x, z) * FogShore.woods(x, z) * PisteSlope.woods(x, z)


func planted_trees() -> Array[Array]:
	return CraftsShape.TREES


func lone_tree_chance(x: float, z: float) -> float:
	return 0.004 if Vector2(x, z).length() > 105.0 and SnowSlope.woods(x, z) * LakeBay.woods(x, z) * FogShore.woods(x, z) * PisteSlope.woods(x, z) > 0.5 else 0.0


func building_distance(x: float, z: float) -> float:
	var nearest: float = CraftsShape.yard_distance(x, z)
	for yard: Array in YARDS:
		var out: Vector2 = (Vector2(x, z) - (yard[0] as Vector2)).abs() - (yard[1] as Vector2)
		nearest = minf(nearest, out.max(Vector2.ZERO).length())
	return nearest


func places() -> Dictionary:
	return {"Start": Vector2(0, 14), "Moves": Vector2(-27, 2), "Pond": Vector2(50, 18), "Hill": Vector2(-120, -44), "Snow slope": Vector2(70, -366), "Piste 2026": PisteSlope.TOP + Vector2(0, 4), "Sledges": SledgeRun.at(4.0), "Lake": Vector2(166, 66), "Fights": Vector2(-13, 23), "Hunt": Vector2(60, -66), "Woodcutters": Vector2(10, 163), "Rock": Vector2(40, 82), "Swinging": Vector2(-29, 80), "Music": MusicShape.MIDDLE}


func far_reach() -> float:
	return 2800.0


func _make_trodden_image() -> Image:
	var image: Image = Trodden.new().paint(ways, building_distance, Rect2(-60, -60, 116, 160))
	for i: int in game_trails.size():
		_wear_along(image, game_trails[i])
	_wear_along(image, SledgeRun.line(), SledgeRun.HALF_WIDE)
	_wear(image, Rect2(PisteSlope.TOP - Vector2(42, 16), Vector2(84, 486)), PisteSlope.mown)
	for one: Array in GRAZED:
		var middle: Vector2 = one[0]
		_wear(image, Rect2(middle, Vector2.ZERO).grow(one[1] + 12.0), func(at: Vector2) -> float:
			# A ragged edge, as animals leave it.
			return maxf(at.distance_to(middle) - (one[1] as float) + 5.0 * _detail.get_noise_2d(at.x * 4.0, at.y * 4.0), 0.0) + GRAZED_SHORT)
	return image


## half: so far from the middle it is as bare as in the middle, metres.
func _wear_along(image: Image, line: PackedVector2Array, half: float = 0.0) -> void:
	for i: int in line.size() - 1:
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		_wear(image, Rect2(a, Vector2.ZERO).expand(b).grow(4.0), func(at: Vector2) -> float:
			return maxf(Geometry2D.get_closest_point_to_segment(at, a, b).distance_to(at) - half, 0.0) + TRAIL_BARE)


## Lays more trodden ground over the picture. away: metres to it.
func _wear(image: Image, area: Rect2, away: Callable) -> void:
	for pz: int in range(int((area.position.y + Trodden.HALF) * Trodden.PER_METRE), int((area.end.y + Trodden.HALF) * Trodden.PER_METRE)):
		for px: int in range(int((area.position.x + Trodden.HALF) * Trodden.PER_METRE), int((area.end.x + Trodden.HALF) * Trodden.PER_METRE)):
			var old: Color = image.get_pixel(px, pz)
			old.r = maxf(old.r, clampf(1.0 - (away.call(Vector2(px + 0.5, pz + 0.5) / Trodden.PER_METRE - Vector2.ONE * Trodden.HALF) as float) / Trodden.REACH, 0.0, 1.0))
			image.set_pixel(px, pz, old)
