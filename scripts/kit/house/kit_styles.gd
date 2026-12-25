class_name KitStyles
extends RefCounted
## Reads data/kit/styles.json and decides from a wish how one house looks.
## The same wish and luck always give the same house.

const FILE: String = "res://data/kit/styles.json"

static var _data: Dictionary = {}
static var _lock := Mutex.new()


static func data() -> Dictionary:
	_lock.lock()
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	var found: Dictionary = _data
	_lock.unlock()
	return found


static func look_for(wish: KitWish, rng: RandomNumberGenerator) -> KitLook:
	var all: Dictionary = data()
	var region: Dictionary = all.regions[wish.region]
	var kind: Dictionary = all.kinds[wish.kind]
	var time: Dictionary = _century(wish.century)
	var look := KitLook.new()
	look.kind = kind
	look.wealth = clampf(wish.wealth + float(kind.get("grand", 0.0)), 0.0, 1.0)
	look.age = wish.age
	look.density = wish.density
	_measure(look, wish, region, kind, time, rng)
	_choose_build(look, wish, region, kind, time, rng)
	_choose_roof(look, wish, region, kind, time, rng)
	_choose_colours(look, wish, time, rng)
	_choose_openings(look, time, rng)
	# One should see the table from outside.
	if wish.room in KitRoom.WAITING:
		look.ground_light = Vector2(0.95, 0.95)
	return look


static func _measure(look: KitLook, wish: KitWish, region: Dictionary, kind: Dictionary, time: Dictionary, rng: RandomNumberGenerator) -> void:
	var share: float = clampf(wish.size + rng.randf_range(-0.08, 0.08), 0.0, 1.0)
	# In a town the houses are narrow and high, on a meadow broad and low.
	look.width = lerpf(kind.width[0], kind.width[1], share) * lerpf(float(region.spread), 0.74, wish.density * wish.density)
	look.depth = lerpf(kind.depth[0], kind.depth[1], share) * lerpf(1.0, 1.08, wish.density)
	var high: float = lerpf(kind.floors[0], kind.floors[1], share) + (wish.density - 0.45) * 1.3 + (look.wealth - 0.5) * 0.7 + rng.randf_range(-0.4, 0.4)
	look.floors = clampi(roundi(high), int(kind.floors[0]), int(kind.floors[1]) + (1 if wish.density > 0.6 else 0))
	look.ground_high = lerpf(2.30, 2.95, look.wealth) + float(time.higher) + rng.randf_range(-0.12, 0.22)
	look.floor_high = lerpf(2.05, 2.55, look.wealth) + float(time.higher) + rng.randf_range(-0.05, 0.05)
	look.bent = lerpf(0.15, 2.0, wish.age * wish.age)


static func _choose_build(look: KitLook, wish: KitWish, region: Dictionary, kind: Dictionary, time: Dictionary, rng: RandomNumberGenerator) -> void:
	var shares: Dictionary = (region.build as Dictionary).duplicate()
	shares.stone = float(shares.stone) * float(time.stone) * lerpf(0.35, 1.9, look.wealth)
	if kind.has("blind"):
		shares = {"logs": shares.logs, "boards": maxf(shares.boards, 0.3), "timber": float(shares.timber) * 0.4, "stone": 0.0}
	var chosen: String = _weighted(shares, rng)
	match wish.build if wish.build != "" else chosen:
		"logs":
			look.build = HouseStyle.Build.BOARDS
			look.lying = true
			look.logs = true
		"boards":
			look.build = HouseStyle.Build.BOARDS
			look.lying = rng.randf() < 0.4
		"timber":
			look.build = HouseStyle.Build.TIMBER
		_:
			look.build = HouseStyle.Build.STONE
	look.braces = (rng.randi() % 4) as HouseStyle.Braces
	look.jetty = rng.randf_range(0.2, 0.42) * float(rng.randf() < float(region.jetty) * lerpf(0.4, 1.3, wish.density) and look.build != HouseStyle.Build.STONE and not look.logs)
	var wants_gallery: float = maxf(float(region.gallery), float(kind.get("gallery", 0.0)))
	look.gallery = look.floors > 1 and look.build != HouseStyle.Build.STONE and not kind.has("blind") and rng.randf() < wants_gallery * float(time.trim)
	look.side_gallery = look.floors > 1 and look.build != HouseStyle.Build.STONE and wish.density < 0.5 and rng.randf() < float(region.side_gallery) * float(time.trim) * lerpf(0.4, 1.4, look.wealth)
	look.oriel = not look.gallery and look.width > 6.0 and rng.randf() < float(region.oriel) * 2.0 * look.wealth
	look.hoist = wish.density > 0.5 and rng.randf() < 0.4


static func _choose_roof(look: KitLook, wish: KitWish, region: Dictionary, kind: Dictionary, time: Dictionary, rng: RandomNumberGenerator) -> void:
	look.steepness = rng.randf_range(region.steepness[0], region.steepness[1])
	var out: float = 1.0 - 0.45 * wish.density
	look.eaves = rng.randf_range(region.eaves[0], region.eaves[1]) * out
	look.gable_out = rng.randf_range(region.gable_out[0], region.gable_out[1]) * out
	look.gable_to_street = rng.randf() < float(region.gable_front) or look.width < 5.6
	look.stepped = look.build == HouseStyle.Build.STONE and look.gable_to_street and rng.randf() < float(region.stepped)
	look.hipped = not look.stepped and rng.randf() < float(region.hipped)
	var cover: Dictionary = region.cover
	var shingled: float = maxf(float(cover.shingles), float(time.shingles)) * lerpf(1.3, 0.6, look.wealth)
	var dice: float = rng.randf()
	if wish.roof == "weighted" or wish.roof == "" and dice < float(cover.weighted) * (1.0 if wish.century < 18.5 else 0.4):
		look.steepness = minf(look.steepness, 0.29)
		look.cover = KitLook.Cover.WEIGHTED
		look.hipped = false
		look.gable_to_street = true
	elif wish.roof == "shingles" or wish.roof == "" and (rng.randf() < shingled or (cover.tiles == 0.0 and wish.century < 18.0)):
		look.cover = KitLook.Cover.SHINGLES
	else:
		look.cover = KitLook.Cover.TILES
	look.pent_roofs = look.gable_to_street and look.floors > 1 and look.jetty == 0.0 and not look.gallery and not kind.has("blind") and rng.randf() < float(region.pent_roofs) * float(time.trim) * lerpf(0.3, 1.5, look.wealth)


static func _choose_colours(look: KitLook, wish: KitWish, time: Dictionary, rng: RandomNumberGenerator) -> void:
	var all: Dictionary = data()
	var mood: Dictionary = all.moods[wish.mood]
	var tint: Color = _colour(mood.wood, 1.0)
	# Wood is honey when new, brown after years, nearly black or silver in old age.
	var woods: Dictionary = all.woods
	# Neighbours of the same age have had more or less sun and smoke.
	var years: float = clampf(look.age + rng.randf_range(-0.18, 0.18), 0.0, 1.0)
	var wood: Color = _colour(woods.new, 0.0).lerp(_colour(woods.used, 0.0), smoothstep(0.0, 0.4, years))
	wood = wood.lerp(_colour(woods.old if rng.randf() < 0.55 else woods.silver, 0.0), smoothstep(0.35, 0.95, years) * 0.9)
	look.boards = _tinted(BuildingParts.shade(wood, rng, 0.12), tint, 0.0)
	look.beam = _tinted(BuildingParts.shade(wood * 0.62, rng, 0.12), tint, 0.0)
	var strong: float = float(time.colour) * lerpf(0.2, 1.6, look.wealth) * lerpf(1.0, 0.72, look.age)
	var lime := Color(0.86, 0.80, 0.67, 1.0)
	look.wall = BuildingParts.shade(lime.lerp(_pick_of(mood.plaster, rng, 1.0), clampf(strong, 0.0, 1.0)), rng, 0.04)
	if wish.paint != "":
		# Paint that was wished stays clear, only the years make it paler.
		look.wall = BuildingParts.shade(_colour(all.paints[wish.paint], 1.0).lerp(lime, 0.30 * look.age), rng, 0.03)
	look.stone = BuildingParts.shade(_pick_of(all.stones, rng, 1.0), rng, 0.08)
	look.shutter = _pick_of(mood.shutters, rng, 0.0).lerp(look.boards, clampf(1.0 - strong * 1.1, 0.0, 0.85))
	look.shutter.a = 0.0
	var roof: Color = _pick_of(mood.tiles, rng, 0.5)
	if look.cover != KitLook.Cover.TILES:
		roof = _colour(all.shingles.new, 0.5).lerp(_colour(all.shingles.old, 0.5), smoothstep(0.0, 0.5, look.age))
	roof = roof.lerp(_colour(all.moss, 0.5), 0.6 * smoothstep(0.4, 1.0, look.age))
	look.tile = BuildingParts.shade(roof, rng, 0.10)
	var kind_stone: float = float(look.kind.get("stone_ground", float(all.regions[wish.region].stone_ground) * lerpf(0.5, 1.6, look.wealth)))
	var plastered: bool = rng.randf() < lerpf(0.05, 1.0, look.wealth) or wish.paint != ""
	if look.build == HouseStyle.Build.STONE or rng.randf() < kind_stone:
		look.ground = look.wall if plastered else look.stone
	else:
		look.ground = look.boards if look.build == HouseStyle.Build.BOARDS else look.wall


static func _choose_openings(look: KitLook, time: Dictionary, rng: RandomNumberGenerator) -> void:
	look.light = Vector2(time.light[0], time.light[1]) * lerpf(0.88, 1.12, look.wealth)
	look.light.y = minf(look.light.y, look.floor_high - 1.0)
	look.sill = minf(time.sill, look.floor_high - look.light.y - 0.36)
	look.ground_light = Vector2(look.light.x * 1.15, minf(look.light.y, look.ground_high - 1.55))
	if look.kind.has("blind"):
		look.ground_light = Vector2(0.4, 0.4)
	look.shutters = float(time.shutters) * smoothstep(0.02, 0.45, look.wealth)
	look.chimneys = int(look.kind.chimneys) if rng.randf() < float(time.chimneys) else 0
	var dice: float = rng.randf()
	if dice < float(time.groups) * lerpf(0.5, 1.2, look.wealth):
		look.windows = HouseStyle.Windows.RIBBON if rng.randf() < 0.4 else HouseStyle.Windows.PAIRS
	else:
		look.windows = HouseStyle.Windows.SINGLE


## Numbers between two known centuries lie between theirs.
static func _century(century: float) -> Dictionary:
	var table: Dictionary = data().centuries
	var known: Array = table.keys()
	known.sort_custom(func(a: String, b: String) -> bool: return float(a) < float(b))
	if century <= float(known[0]):
		return table[known[0]]
	for i: int in known.size() - 1:
		if century > float(known[i + 1]):
			continue
		var t: float = inverse_lerp(float(known[i]), float(known[i + 1]), century)
		var mixed: Dictionary = {}
		for key: String in table[known[i]]:
			var a: Variant = table[known[i]][key]
			var b: Variant = table[known[i + 1]][key]
			if a is Array:
				mixed[key] = [lerpf(a[0], b[0], t), lerpf(a[1], b[1], t)]
			else:
				mixed[key] = lerpf(a, b, t)
		return mixed
	return table[known[-1]]


static func _weighted(shares: Dictionary, rng: RandomNumberGenerator) -> String:
	var sum: float = 0.0
	for key: String in shares:
		sum += float(shares[key])
	var dice: float = rng.randf() * sum
	for key: String in shares:
		dice -= float(shares[key])
		if dice < 0.0:
			return key
	return shares.keys()[-1]


static func _colour(rgb: Array, alpha: float) -> Color:
	return Color(rgb[0], rgb[1], rgb[2], alpha)


static func _pick_of(colours: Array, rng: RandomNumberGenerator, alpha: float) -> Color:
	return _colour(colours[rng.randi() % colours.size()], alpha)


static func _tinted(colour: Color, tint: Color, alpha: float) -> Color:
	return Color(colour.r * tint.r, colour.g * tint.g, colour.b * tint.b, alpha)
