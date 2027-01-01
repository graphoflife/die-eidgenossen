extends Node
## Open tools/alps_test.tscn and press F6. The land outside of Switzerland: are the mountains where they are, does it join
## without a step, is there water in the lakes, do near and far heights agree? Works with --headless.

## Name, Swiss coordinates, real height. Of a sharp summit heights every 32 m lose up to `lost`.
@export var summits: Array[Array] = [
	["Mont Blanc", Vector2(555436, 75825), 4806.0], ["Barre des Ecrins", Vector2(514761, -24971), 4102.0],
	["Marmolada", Vector2(938917, 152094), 3343.0], ["Grossglockner", Vector2(998847, 227050), 3798.0],
	["Triglav", Vector2(1091702, 156418), 2864.0], ["Wildspitze", Vector2(861239, 198396), 3768.0]]
@export var lost: float = 170.0
## Name, a point on it, level.
@export var lakes: Array[Array] = [
	["Garda", Vector2(850938, 58288), 65.0], ["Como", Vector2(741000, 95000), 198.0], ["Annecy", Vector2(502038, 79038), 447.0], ["Mediterranean", Vector2(650000, -190000), 0.0]]
@export var dry: Array[Vector2] = [Vector2(745500, 95000), Vector2(780000, -20000), Vector2(998847, 227050)]
## Lines over the seams: from, to.
@export var seams: Array[Array] = [
	["the frame of the Swiss heights, east", Vector2(820000, 190000), Vector2(850000, 190000)],
	["the same, south", Vector2(700000, 90000), Vector2(700000, 60000)],
	["the same, west", Vector2(500000, 100000), Vector2(465000, 100000)],
	["the border at Chiavenna", Vector2(755000, 140000), Vector2(750000, 115000)]]

var _failures: int = 0


func _ready() -> void:
	WorldTime.use(2026)
	var land: SwissLand = SwissLand.big()
	var shape: StreamShape = StreamShape.around(Vector2(650000, 200000), land, null)
	var known: bool = TrueHeights.shared() != null
	for summit: Array in summits:
		var near: float = -INF
		var far: float = -INF
		for x: int in range(-12, 13):
			for y: int in range(-12, 13):
				var at: Vector2 = (summit[1] as Vector2) + Vector2(x, y) * 40.0
				near = maxf(near, _at(shape, at))
				far = maxf(far, land.wide_height_at(at.x, at.y, true))
		_check(near > summit[2] - (lost if known else 450.0) and near < summit[2] + 40.0 and far > summit[2] - 450.0, "%s: %.0f m near by, %.0f m from afar, really %.0f" % [summit[0], near, far, summit[2]])
	for lake: Array in lakes:
		var at: Vector2 = lake[1]
		var level: float = _at(shape, at)
		_check(land.is_water(at.x, at.y) and absf(level - lake[2]) < 6.0, "%s is water at %.1f m, really %.0f" % [lake[0], level, lake[2]])
	for at: Vector2 in dry:
		_check(not land.is_water(at.x, at.y), "dry at %s" % at)
	for seam: Array in seams:
		var worst: float = 0.0
		var apart: float = 0.0
		var length: float = (seam[1] as Vector2).distance_to(seam[2])
		var before: float = NAN
		var i: int = 0
		while i * 8.0 < length:
			var at: Vector2 = (seam[1] as Vector2).lerp(seam[2], i * 8.0 / length)
			var here: float = _at(shape, at)
			if not is_nan(before):
				worst = maxf(worst, absf(here - before))
			apart = maxf(apart, absf(here - land.wide_height_at(at.x, at.y, true)))
			before = here
			i += 1
		_check(worst < 24.0 and apart < 260.0, "%s: steepest step %.1f m on 8 m, near and far at most %.0f m apart" % [seam[0], worst, apart])
	var all: Rect2 = AlpsLand.area()
	_check(all.size == Vector2(1008000, 672000) and all.has_point(Vector2(520000, -230000)), "the land reaches from %s to %s" % [all.position, all.end])
	print("alps test: %d failure(s)" % _failures)
	Journey.farewell.quit(1 if _failures > 0 else 0)


func _at(shape: StreamShape, at: Vector2) -> float:
	var there: Vector2 = shape.from_swiss(at)
	return shape.compute_height(there.x, there.y, true) + TrueShape.SEA_LEVEL_OF_ZERO


func _check(ok: bool, what: String) -> void:
	print("ok   " if ok else "FAIL ", what)
	_failures += int(not ok)
