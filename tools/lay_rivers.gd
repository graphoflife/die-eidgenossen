extends Node
## Open tools/lay_rivers.tscn and press F6. Lays rivers whose course is known
## better than tools/find_rivers.py can guess it, and writes them into
## data/land/rivers.json with "by_hand": true. That tool then leaves them alone.
## The water falls in steps: calm pools, then a short rapid.

const FILE: String = "res://data/land/rivers.json"
## Metres between the points.
const STEP: float = 8.0
## The surface lies this far below the ground around it.
const SUNK: float = 0.55
## Metres of the way over which the measured ground is smoothed.
const CALM: float = 70.0

## bends: points in Swiss coordinates, upstream first. seek: look for the lowest
## ground so many metres to both sides, 0 = exactly as written. wander: how far
## the river swings, and the length of a swing. into: ends on the surface of
## that river, falling at most so much per metre before it. pools: metres from pool to pool,
## 0 = none. within: only this part of a known river is laid again.
const RIVERS: Array[Dictionary] = [
	{name = "Waldemme", width = 14.0, depth = 0.9, pools = 62.0, wander = Vector2(19.0, 210.0), seek = 0.0, within = Vector2(192150, 190500),
		note = "between north 190500 and 192150 laid by hand: a river before the dams, winding over gravel; elsewhere by rule. Width guessed",
		bends = [Vector2(644125, 190500), Vector2(644122, 190640), Vector2(644116, 190760), Vector2(644098, 190880), Vector2(644078, 191000), Vector2(644058, 191120), Vector2(644044, 191240),
			Vector2(644016, 191340), Vector2(643990, 191440), Vector2(643984, 191540), Vector2(643972, 191640), Vector2(643960, 191740), Vector2(643970, 191840), Vector2(643992, 191920), Vector2(644010, 192030), Vector2(644024, 192150)]},
	{name = "Rotbach", width = 6.0, depth = 0.5, pools = 27.0, wander = Vector2(5.0, 74.0), seek = 45.0, seek_until = 644830.0, into = "Waldemme", into_fall = 0.07,
		note = "course after the lowest ground of today's heights; over the fan to the Waldemme and all widths guessed",
		bends = [Vector2(646660, 192080), Vector2(646610, 191900), Vector2(646585, 191740), Vector2(646555, 191590), Vector2(646480, 191440), Vector2(646400, 191320), Vector2(646310, 191250), Vector2(646210, 191170), Vector2(646140, 191110),
			Vector2(646030, 191150), Vector2(645880, 191170), Vector2(645620, 191150), Vector2(645300, 191110), Vector2(645040, 191100), Vector2(644860, 191115), Vector2(644700, 191132), Vector2(644530, 191190),
			Vector2(644380, 191280), Vector2(644230, 191385), Vector2(644110, 191450), Vector2(643990, 191478)]},
	{name = "Sattelbach", width = 3.6, depth = 0.45, pools = 11.0, wander = Vector2(1.8, 27.0), seek = 24.0, into = "Seebach", into_fall = 0.5,
		note = "small brook from a spring below the Sattel, in the real ravine; name and width invented",
		bends = [Vector2(648028, 190712), Vector2(647900, 190700), Vector2(647740, 190700), Vector2(647600, 190690), Vector2(647480, 190670), Vector2(647330, 190560), Vector2(647150, 190410), Vector2(647010, 190330)]},
	{name = "Seebach", width = 4.5, depth = 0.45, pools = 21.0, wander = Vector2(2.5, 50.0), seek = 40.0, into = "Rotbach", into_fall = 0.5,
		note = "course after the lowest ground of today's heights, width guessed",
		bends = [Vector2(646990, 190320), Vector2(646870, 190460), Vector2(646730, 190620), Vector2(646620, 190750), Vector2(646545, 190890), Vector2(646430, 190975), Vector2(646290, 191005), Vector2(646200, 191070), Vector2(646150, 191108)]},
	{name = "Grosse Melchaa", width = 7.0, depth = 0.6, pools = 19.0, wander = Vector2(1.2, 60.0), seek = 9.0, into = "Sarner Aa", into_fall = 0.05, fine = "res://data/land/fine/ranft_1478.json",
		note = "gorge after the lowest ground of today's heights, at the Ranft every 2 m; width guessed; below the gorge a guess: it was led into Lake Sarnen only later",
		bends = [Vector2(664900, 187600), Vector2(664950, 187800), Vector2(665075, 188100), Vector2(665200, 188300), Vector2(665375, 188600), Vector2(665450, 188800), Vector2(665475, 189100), Vector2(665375, 189300),
			Vector2(665200, 189500), Vector2(665000, 189750), Vector2(664800, 189850), Vector2(664650, 190050), Vector2(664550, 190225), Vector2(664375, 190400), Vector2(664075, 190425), Vector2(663875, 190550),
			Vector2(663693, 190721), Vector2(663681, 190733), Vector2(663675, 190735), Vector2(663661, 190751), Vector2(663661, 190781), Vector2(663653, 190789), Vector2(663653, 190795), Vector2(663641, 190807), Vector2(663627, 190833), Vector2(663607, 190855), Vector2(663579, 190869), Vector2(663563, 190885), Vector2(663559, 190909), Vector2(663545, 190927), Vector2(663547, 191011), Vector2(663553, 191023), Vector2(663561, 191055), Vector2(663589, 191099), Vector2(663589, 191159), Vector2(663575, 191201), Vector2(663555, 191235), Vector2(663553, 191245), Vector2(663547, 191251), Vector2(663545, 191259), Vector2(663547, 191287), Vector2(663573, 191329), Vector2(663573, 191521), Vector2(663619, 191619), Vector2(663623, 191647), Vector2(663627, 191655), Vector2(663627, 191669), Vector2(663637, 191703), Vector2(663637, 191729), Vector2(663647, 191747), Vector2(663647, 191761), Vector2(663685, 191799), Vector2(663687, 191821),
			Vector2(663600, 191950), Vector2(663530, 192150), Vector2(663555, 192350),
			Vector2(663650, 192550), Vector2(663640, 192750), Vector2(663475, 192950), Vector2(663275, 193075), Vector2(662875, 193100), Vector2(662800, 193350), Vector2(662575, 193550), Vector2(662275, 193425), Vector2(661975, 193600),
			Vector2(661900, 193900), Vector2(661900, 194250), Vector2(661890, 194480)]},
]


func _ready() -> void:
	var land: SwissLand = SwissLand.shared()
	# Lines of rivers that are not laid here stay as they are, to the letter.
	var lines: PackedStringArray = FileAccess.get_file_as_string(FILE).strip_edges().trim_prefix("[").trim_suffix("]").strip_edges().split("\n")
	var known: Array = lines_to_rivers(lines)
	for plan: Dictionary in RIVERS:
		var old: Dictionary = {}
		for river: Dictionary in known:
			if river.name == plan.name:
				old = river
		var points: Array = _lay(plan, land)
		if plan.has("within"):
			points = _put_into(old.points, points, plan.within)
		if plan.has("into"):
			_flow_into(points, known.filter(func(other: Dictionary) -> bool: return other.name == plan.into)[0].points, plan.into_fall)
		var river: Dictionary = {by_hand = true, name = plan.name, width = plan.width, depth = plan.depth, note = plan.note, points = points}
		if old.is_empty():
			known.append(river)
			lines.append(JSON.stringify(river, "", false))
		else:
			lines[known.find(old)] = JSON.stringify(river, "", false)
			known[known.find(old)] = river
		print("%s: %d points, %.1f to %.1f m" % [plan.name, points.size(), points[0][2], points[-1][2]])
	for i: int in lines.size():
		lines[i] = lines[i].trim_suffix(",")
	var file := FileAccess.open(FILE, FileAccess.WRITE)
	file.store_string("[\n" + ",\n".join(lines) + "\n]\n")
	file.close()
	get_tree().quit()


## Finer heights near the river of the moment, or null.
var _fine: FineLand


func _ground_at(land: SwissLand, at: Vector2) -> float:
	return _fine.height_at(at.x, at.y) if _fine != null and _fine.covers(at.x, at.y) else land.smooth_height_at(at.x, at.y)


func _lay(plan: Dictionary, land: SwissLand) -> Array:
	_fine = FineLand.new(plan.fine) if plan.has("fine") else null
	var line: PackedVector2Array = GradedWay.even_steps(GradedWay.round_off(PackedVector2Array(plan.bends)), STEP)
	if plan.seek > 0.0:
		line = _lowest(line, land, plan.seek, plan.get("seek_until", 0.0))
	line = GradedWay.even_steps(_winding(line, plan.wander), STEP)
	# Height of the ground along the river, always falling.
	var ground := PackedFloat32Array()
	for i: int in line.size():
		var side: Vector2 = _side(line, i) * (plan.width * 0.5 + 6.0)
		ground.append(minf(_ground_at(land, line[i]), minf(_ground_at(land, line[i] + side), _ground_at(land, line[i] - side))))
	var calm := PackedFloat32Array()
	var window: int = int(CALM * 0.5 / STEP)
	for i: int in ground.size():
		var reach: int = mini(window, mini(i, ground.size() - 1 - i))
		var sum: float = 0.0
		for k: int in range(i - reach, i + reach + 1):
			sum += ground[k]
		calm.append(minf(sum / (reach * 2 + 1), calm[-1] - 0.01 if i > 0 else INF))
	# Pools and rapids: the same fall, but not evenly spread.
	var points: Array = []
	for i: int in line.size():
		var level: float = calm[i]
		var rapid: float = 0.5
		if plan.pools > 0.0:
			var turn: float = i * STEP / float(plan.pools) * TAU + 1.3 * sin(i * STEP / float(plan.pools) * 1.7)
			var at: float = clampf(i + plan.pools / STEP / TAU * 0.92 * sin(turn), 0.0, line.size() - 1.001)
			level = lerpf(calm[int(at)], calm[int(at) + 1], at - int(at))
			rapid = 0.5 + 0.5 * cos(turn)
		level = minf(level - SUNK, points[-1][2] - 0.004 if i > 0 else INF)
		points.append([snappedf(line[i].x, 0.1), snappedf(line[i].y, 0.1), snappedf(level, 0.001),
				snappedf(plan.width * lerpf(0.86, 1.22, rapid), 0.1), snappedf(plan.depth * lerpf(1.7, 0.5, rapid), 0.01)])
	return points


func lines_to_rivers(lines: PackedStringArray) -> Array:
	var rivers: Array = []
	for line: String in lines:
		rivers.append(JSON.parse_string(line.trim_suffix(",")))
	return rivers


func _flow_into(points: Array, other: Array, fall: float) -> void:
	var end := Vector2(points[-1][0], points[-1][1])
	var nearest: Array = other[0]
	for p: Array in other:
		if Vector2(p[0], p[1]).distance_squared_to(end) < Vector2(nearest[0], nearest[1]).distance_squared_to(end):
			nearest = p
	var most: float = nearest[2] + 0.01
	for i: int in range(points.size() - 1, -1, -1):
		points[i][2] = snappedf(minf(points[i][2], most), 0.001)
		most += fall * STEP
		fall = minf(fall * 1.05, 1.0)


func _side(line: PackedVector2Array, i: int) -> Vector2:
	return (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized().orthogonal()


func _lowest(line: PackedVector2Array, land: SwissLand, reach: float, until: float) -> PackedVector2Array:
	var found: PackedVector2Array = line.duplicate()
	for i: int in line.size():
		var best: float = INF
		for k: int in range(-10, 11):
			var spot: Vector2 = line[i] + _side(line, i) * reach * k / 10.0
			var height: float = _ground_at(land, spot) + absf(k) * 0.12
			if height < best and line[i].x > until:
				best = height
				found[i] = spot
	for turn: int in 6:
		var before: PackedVector2Array = found.duplicate()
		for i: int in range(1, line.size() - 1):
			found[i] = (before[i - 1] + before[i] * 2.0 + before[i + 1]) * 0.25
	return found


func _winding(line: PackedVector2Array, swing: Vector2) -> PackedVector2Array:
	var result: PackedVector2Array = line.duplicate()
	for i: int in line.size():
		var s: float = i * STEP / swing.y * TAU
		var ends: float = smoothstep(0.0, 8.0, minf(i, line.size() - 1 - i))
		result[i] += _side(line, i) * swing.x * ends * (0.72 * sin(s + 0.6 * sin(s * 0.37)) + 0.28 * sin(s * 2.3 + 1.0))
	return result


## Keeps the known course north and south of the new piece.
func _put_into(old: Array, piece: Array, within: Vector2) -> Array:
	var before: Array = old.filter(func(p: Array) -> bool: return p[1] < within.y)
	var after: Array = old.filter(func(p: Array) -> bool: return p[1] > within.x)
	# Upstream is south; the levels must keep falling where the pieces meet.
	var result: Array = before + piece + after
	for i: int in range(1, result.size()):
		result[i][2] = minf(result[i][2], result[i - 1][2] - 0.002)
	return result
