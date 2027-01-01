extends Node
## Open tools/waters_test.tscn and press F6. Checks the standing water of the country: lakes that must be there in
## 2025, reservoirs that must not in 1478, their levels, and that nobody stands or grows in them.
## Also works with --headless.

## Name, and a point on the water in Swiss coordinates (LV03).
const LAKES: Dictionary = {
	"Lac de Derborence": Vector2(582873, 125317), "Oeschinensee": Vector2(622000, 149680), "Bachalpsee": Vector2(644513, 169013),
	"Stellisee": Vector2(628068, 95827), "Riffelsee": Vector2(625068, 92473), "Märjelensee": Vector2(650205, 143490),
	"Seealpsee": Vector2(748476, 237157), "Fählensee": Vector2(749819, 235309), "Blausee": Vector2(617354, 153488),
	"Lago Ritóm": Vector2(695564, 155055), "Lej da Staz": Vector2(786538, 152337), "Lag la Cauma": Vector2(741651, 187095),
	"Lac de Taney": Vector2(553800, 132853), "Golzernsee": Vector2(699371, 181345),
	"Lake Geneva, Swiss": Vector2(535000, 145000), "Lake Geneva, French": Vector2(530000, 140000), "Lake Neuchatel": Vector2(554500, 194400),
}
const DAMS: Dictionary = {
	"Göscheneralpsee": Vector2(680500, 166687), "Grimselsee": Vector2(666371, 157549), "Sihlsee": Vector2(702500, 219593), "Lac des Dix": Vector2(596661, 100501),
	"Oberaarsee": Vector2(662551, 155045), "Lac d'Emosson": Vector2(559361, 103701), "Lac de Mauvoisin": Vector2(593469, 91609), "Wägitaler See": Vector2(712602, 216203),
	"Lac de la Gruyère": Vector2(572832, 168409), "Schiffenensee": Vector2(578434, 188719), "Lago di Lei": Vector2(753846, 146089), "Lago di Livigno": Vector2(809466, 163247),
	"Lai da Marmorera": Vector2(768706, 152049), "Zervreilasee": Vector2(727307, 158657), "Lago del Sambuco": Vector2(692747, 146761), "Lago di Luzzone": Vector2(718427, 158861),
}
## Fields, woods, a car park and a wide river: no lake.
const LAND: Dictionary = {"Grosses Moos": Vector2(577000, 204000), "airfield of Payerne": Vector2(561000, 188500), "Bern": Vector2(600300, 199700), "Brienzer Rothorn": Vector2(646800, 182100)}

var _failures: int = 0


func _ready() -> void:
	var before: int = Time.get_ticks_msec()
	var known: int = StandingWater.lakes().size()
	print("table of %d lakes read in %d ms" % [known, Time.get_ticks_msec() - before])
	_check("a table of lakes", known > 1000, str(known))
	WorldTime.year = 2025
	SwissLand.forget()
	before = Time.get_ticks_msec()
	var land: SwissLand = SwissLand.big()
	print("big map of 2025 in %d ms" % (Time.get_ticks_msec() - before))
	for list: Dictionary in [LAKES, DAMS]:
		var missing := PackedStringArray()
		var tilted := PackedStringArray()
		for called: String in list:
			var at: Vector2 = list[called]
			if not land.is_water(at.x, at.y):
				missing.append(called)
				continue
			var ground: float = TrueHeights.shared().height_at(at.x, at.y) if TrueHeights.shared() != null else land.water_level_at(at.x, at.y)
			if ground > 100.0 and absf(ground - land.water_level_at(at.x, at.y)) > 3.0:
				tilted.append("%s %.1f, ground %.1f" % [called, land.water_level_at(at.x, at.y), ground])
		_check("%d lakes are water in 2025" % list.size(), missing.is_empty(), "missing %s" % [missing])
		_check("at the height of the ground", tilted.is_empty(), str(tilted))
	var wrong := PackedStringArray()
	for called: String in LAND:
		if land.is_water((LAND[called] as Vector2).x, (LAND[called] as Vector2).y):
			wrong.append(called)
	_check("land stays land", wrong.is_empty(), str(wrong))
	_check("no wood on the Göscheneralpsee", CoverMap.kind_at(680500, 166687) == CoverMap.Kind.RESERVOIR, str(CoverMap.kind_at(680500, 166687)))
	_test_walking(land)
	if TrueHeights.shared() != null:
		_test_filled(land)
	WorldTime.year = 1478
	SwissLand.forget()
	before = Time.get_ticks_msec()
	land = SwissLand.big()
	print("big map of 1478 in %d ms" % (Time.get_ticks_msec() - before))
	wrong.clear()
	for called: String in DAMS:
		var at: Vector2 = DAMS[called]
		if land.is_water(at.x, at.y) or land.is_lake_roughly(at.x, at.y) or CoverMap.kind_at(at.x, at.y) >= CoverMap.Kind.LAKE:
			wrong.append(called)
	_check("no reservoir in 1478", wrong.is_empty(), str(wrong))
	wrong.clear()
	for called: String in LAKES:
		if land.is_water((LAKES[called] as Vector2).x, (LAKES[called] as Vector2).y) == (called == "Lac de Derborence"):
			wrong.append(called)
	_check("natural lakes in 1478, Derborence not yet", wrong.is_empty(), str(wrong))
	print("waters test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## Real water with a bed on the open land beside a lake.
func _test_walking(land: SwissLand) -> void:
	var before: int = Time.get_ticks_msec()
	var shores := ShoreMap.new(land, DAMS["Göscheneralpsee"])
	print("shores around one point in %d ms" % (Time.get_ticks_msec() - before))
	_check("deep water in the middle of the Göscheneralpsee", shores.has_lake and shores.lake_distance(0, 0) < -50.0, "%.0f m" % shores.lake_distance(0, 0))
	_check("its level", absf(shores.lake_level(0, 0) + TrueShape.SEA_LEVEL_OF_ZERO - 1789.5) < 0.3, "%.2f" % (shores.lake_level(0, 0) + TrueShape.SEA_LEVEL_OF_ZERO))
	shores = ShoreMap.new(land, LAKES["Lac de Derborence"])
	_check("and in that of Derborence", shores.has_lake and shores.lake_distance(0, 0) < -20.0, "%.0f m" % shores.lake_distance(0, 0))
	shores = ShoreMap.new(land, LAKES["Riffelsee"])
	_check("a small lake does not dry up", shores.lake_distance(0, 0) < -9.0, "%.0f m" % shores.lake_distance(0, 0))


## Reservoirs that stood empty when they were measured: filled in the measured heights too, near and far.
func _test_filled(land: SwissLand) -> void:
	for one: Array in [["Lago di Vogorno", Vector2(709461, 118965), 470.0], ["Gigerwaldsee", Vector2(747400, 197800), 1335.0], ["Chapfensee", Vector2(747792, 212560), 1029.0]]:
		var at: Vector2 = one[1]
		var near: float = TrueHeights.shared().height_at(at.x, at.y)
		var far: float = TrueHeights.shared().height_at(at.x, at.y, 3)
		_check("%s is full" % one[0], land.is_water(at.x, at.y) and absf(near - one[2]) < 0.1 and absf(far - one[2]) < 0.1, "%.1f m, from afar %.1f m" % [near, far])


func _check(what: String, is_good: bool, detail: String) -> void:
	_failures += int(not is_good)
	print("%s  %s  (%s)" % ["ok  " if is_good else "FAIL", what, detail])
