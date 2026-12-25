class_name GlarusPeople
extends RefCounted
## People of Glarus in the winter of 1892/93: a small town with cotton mills,
## workshops and farms above it. Dark factory wool and home-knitted things, few
## bright colours. What is documented and what is plausible: docs/HISTORY.md.

enum Kind {APPRENTICE, MASTER, JOURNEYMAN, FORESTER, CLUB_GENTLEMAN, FARMER, FARM_WOMAN, WORKING_WOMAN, TOWNSWOMAN, OLD_WOMAN, SKIING_WOMAN, BOY, GIRL}

## How often each kind appears in the street, same order. The hero and the skiing woman only appear on purpose.
const SHARE: Array[int] = [0, 1, 4, 1, 2, 4, 3, 4, 3, 1, 0, 2, 2]
## Share of the mountain farmers who have their snowshoes on in winter.
const SNOWSHOES: float = 0.35
const FROM_YEAR: int = 1880
const TO_YEAR: int = 1905

const WOOLS: Array[Color] = [Color(0.052, 0.050, 0.052), Color(0.095, 0.088, 0.080), Color(0.105, 0.072, 0.046), Color(0.060, 0.070, 0.085), Color(0.150, 0.132, 0.108), Color(0.078, 0.085, 0.064)]
const TWEEDS: Array[Color] = [Color(0.190, 0.155, 0.105), Color(0.140, 0.125, 0.100), Color(0.125, 0.130, 0.095), Color(0.165, 0.115, 0.075)]
const SKIRTS: Array[Color] = [Color(0.055, 0.052, 0.058), Color(0.075, 0.085, 0.115), Color(0.120, 0.078, 0.055), Color(0.100, 0.092, 0.088), Color(0.105, 0.045, 0.045), Color(0.070, 0.090, 0.070)]
const LINENS: Array[Color] = [Color(0.560, 0.530, 0.460), Color(0.400, 0.440, 0.480), Color(0.500, 0.430, 0.340), Color(0.430, 0.400, 0.370)]
const YARNS: Array[Color] = [Color(0.380, 0.345, 0.285), Color(0.200, 0.190, 0.175), Color(0.130, 0.122, 0.115), Color(0.065, 0.085, 0.120), Color(0.130, 0.042, 0.038), Color(0.075, 0.095, 0.068), Color(0.175, 0.122, 0.066)]
const APRONS: Array[Color] = [Color(0.120, 0.155, 0.200), Color(0.075, 0.095, 0.130), Color(0.420, 0.400, 0.350)]
const BLACK_LEATHER := Color(0.045, 0.034, 0.028)
const BROWN_LEATHER := Color(0.095, 0.050, 0.028)
const MEN_HAIR: Array[StringName] = [&"short", &"short", &"curls"]
const WOMEN_HAIR: Array[StringName] = [&"tied", &"tied", &"crown"]
## Share of grown men with a moustache, and of those without who have a full beard.
const MOUSTACHES: float = 0.65
const BEARDS: float = 0.35


static func is_their_time(year: int) -> bool:
	return year >= FROM_YEAR and year <= TO_YEAR


static func any_kind(rng: RandomNumberGenerator) -> Kind:
	return rng.rand_weighted(PackedFloat32Array(SHARE)) as Kind


## The hero of "Seventy pairs": invented, about nineteen, learns with the
## cabinetmaker Jakober. at_work: in shirt and apron, else dressed for the snow.
static func hero(at_work: bool = false) -> FigureLook:
	var look := FigureLook.new()
	look.armed = false
	look.feather = false
	look.has_cloak = false
	look.tall_boots = false
	look.slashed_sleeves = false
	look.face = &"apprentice"
	look.height = 0.985
	look.stoutness = 0.96
	look.age = 0.0
	look.skin = Color(0.560, 0.395, 0.310)
	look.hair = Color(0.205, 0.128, 0.066)
	look.hair_style = &"curls"
	look.eyes = Color(0.075, 0.105, 0.075)
	look.stubble = 0.15
	look.freckles = 0.42
	look.ruddy = 1.0
	look.leather = BROWN_LEATHER
	look.second_color = Color(0.560, 0.530, 0.460)
	look.hose_left = Color(0.130, 0.092, 0.060)
	look.hose_right = Color(0.300, 0.265, 0.205)
	look.trim_color = Color(0.150, 0.044, 0.034)
	look.mitten_color = Color(0.300, 0.265, 0.205)
	look.hat_color = Color(0.075, 0.098, 0.130)
	if at_work:
		look.garment = FigureLook.Garment.WAISTCOAT
		look.main_color = Color(0.090, 0.105, 0.120)
		look.rolled_sleeves = true
		look.headwear = FigureLook.Headwear.NONE
		look.apron = true
		look.apron_color = APRONS[0]
	else:
		look.garment = FigureLook.Garment.JACKET
		look.main_color = Color(0.110, 0.128, 0.140)
		look.headwear = FigureLook.Headwear.KNIT_CAP
		look.legs = FigureLook.Legs.KNICKERBOCKERS
		look.scarf = true
		look.mittens = true
	return look


static func dress(kind: Kind, rng: RandomNumberGenerator) -> FigureLook:
	if kind == Kind.APPRENTICE:
		var hero_look: FigureLook = hero()
		hero_look.fine = false
		return hero_look
	# Body, face, skin and hair as for everybody else.
	var body: TownPeople.Kind = TownPeople.Kind.JOURNEYMAN
	if kind in [Kind.BOY, Kind.GIRL]:
		body = TownPeople.Kind.CHILD
	elif kind == Kind.OLD_WOMAN:
		body = TownPeople.Kind.WIFE
	elif kind in [Kind.FARM_WOMAN, Kind.WORKING_WOMAN, Kind.TOWNSWOMAN, Kind.SKIING_WOMAN]:
		body = TownPeople.Kind.MAID
	var look: FigureLook = TownPeople.dress_1478(body, rng)
	look.cape = false
	look.apron = false
	look.trimmed = false
	look.carries = FigureLook.Carries.NOTHING
	look.leather = BLACK_LEATHER
	look.trim_color = _any(YARNS, rng)
	look.mitten_color = _any(YARNS, rng)
	look.mittens = _cold() and rng.randf() < 0.8
	if kind in [Kind.BOY, Kind.GIRL]:
		_dress_child(look, kind == Kind.GIRL, rng)
	elif look.woman:
		_dress_woman(look, kind, rng)
	else:
		_dress_man(look, kind, rng)
	return look


static func _dress_man(look: FigureLook, kind: Kind, rng: RandomNumberGenerator) -> void:
	look.hair_style = MEN_HAIR[rng.randi() % MEN_HAIR.size()]
	look.moustache = rng.randf() < MOUSTACHES
	look.beard = 0.0 if look.moustache or rng.randf() > BEARDS else 0.5
	look.main_color = _any(WOOLS, rng)
	look.second_color = _any(LINENS, rng)
	look.hose_left = _any(WOOLS, rng)
	look.hose_right = _any(YARNS, rng) * 0.8
	look.hat_color = _any(WOOLS, rng)
	look.garment = FigureLook.Garment.JACKET
	match kind:
		Kind.MASTER:
			look.garment = FigureLook.Garment.WAISTCOAT
			look.face = &"man_7"
			look.age = 0.45
			look.hair = Color(0.200, 0.180, 0.155)
			look.moustache = false
			look.beard = 0.9
			look.rolled_sleeves = true
			look.mittens = false
			look.headwear = FigureLook.Headwear.NONE
			look.apron = true
			look.apron_color = APRONS[1]
		Kind.JOURNEYMAN:
			look.headwear = FigureLook.Headwear.PEAKED_CAP
			look.scarf = _cold() and rng.randf() < 0.7
			if not _cold():
				look.garment = FigureLook.Garment.WAISTCOAT if rng.randf() < 0.5 else FigureLook.Garment.SHIRT
				look.rolled_sleeves = rng.randf() < 0.6
		Kind.FORESTER:
			look.main_color = Color(0.085, 0.105, 0.068)
			look.hose_left = Color(0.120, 0.110, 0.085)
			look.legs = FigureLook.Legs.KNICKERBOCKERS
			look.gaiters = true
			look.trim_color = Color(0.150, 0.135, 0.100)
			look.headwear = FigureLook.Headwear.FELT_HAT
			look.hat_color = Color(0.085, 0.090, 0.062)
			look.beard = 0.9
			look.moustache = false
			look.carries = FigureLook.Carries.STICK
		Kind.CLUB_GENTLEMAN:
			look.main_color = _any(TWEEDS, rng)
			look.hose_left = look.main_color * 0.95
			look.second_color = Color(0.640, 0.620, 0.570)
			look.legs = FigureLook.Legs.KNICKERBOCKERS
			look.gaiters = rng.randf() < 0.5
			look.leather = BROWN_LEATHER
			look.tie = rng.randf() < 0.6
			look.scarf = not look.tie
			look.headwear = [FigureLook.Headwear.FELT_HAT, FigureLook.Headwear.KNIT_CAP, FigureLook.Headwear.PEAKED_CAP][rng.randi() % 3]
		Kind.FARMER:
			look.main_color = [Color(0.150, 0.110, 0.070), Color(0.170, 0.160, 0.140), Color(0.080, 0.070, 0.062)][rng.randi() % 3]
			look.headwear = FigureLook.Headwear.FELT_HAT if rng.randf() < 0.5 else FigureLook.Headwear.KNIT_CAP
			look.gaiters = _cold()
			look.snowshoes = look.gaiters and rng.randf() < SNOWSHOES
			look.trim_color = Color(0.200, 0.180, 0.145)
			look.stoop = rng.randf_range(0.0, 0.35)
			look.skin = TownPeople.SKINS[rng.randi_range(3, 4)]
			look.carries = FigureLook.Carries.BACK_BASKET if rng.randf() < 0.3 else FigureLook.Carries.NOTHING


static func _dress_woman(look: FigureLook, kind: Kind, rng: RandomNumberGenerator) -> void:
	look.hair_style = WOMEN_HAIR[rng.randi() % WOMEN_HAIR.size()]
	look.main_color = _any(SKIRTS, rng)
	look.second_color = _any(LINENS, rng)
	look.top_color = _any(WOOLS, rng) * 1.2
	look.hat_color = _any(YARNS, rng) * 0.8
	look.garment = FigureLook.Garment.KNIT_JACKET if _cold() else FigureLook.Garment.SKIRT
	match kind:
		Kind.FARM_WOMAN, Kind.OLD_WOMAN:
			look.headwear = FigureLook.Headwear.HEADSCARF
			look.shawl = _cold()
			look.apron = true
			look.apron_color = APRONS[rng.randi() % 2]
			look.carries = FigureLook.Carries.HAND_BASKET if rng.randf() < 0.4 else FigureLook.Carries.NOTHING
			if kind == Kind.OLD_WOMAN:
				look.face = &"old_woman"
				look.age = 0.9
				look.stoop = rng.randf_range(0.3, 0.7)
				look.hair = Color(0.300, 0.280, 0.255)
				look.hair_style = &"tied"
		Kind.WORKING_WOMAN:
			look.headwear = FigureLook.Headwear.HEADSCARF if rng.randf() < 0.4 else FigureLook.Headwear.NONE
			look.shawl = _cold() and rng.randf() < 0.7
			look.top_color = _any(YARNS, rng) * 0.8
		Kind.TOWNSWOMAN:
			look.garment = FigureLook.Garment.WINTER_COAT if _cold() else FigureLook.Garment.SKIRT
			look.hair_style = &"tied"
			look.headwear = FigureLook.Headwear.LADY_HAT
			look.hat_color = look.top_color * 0.9
			look.trim_color = Color(0.085, 0.050, 0.032) if _cold() else _any(YARNS, rng)
		Kind.SKIING_WOMAN:
			# Nobody is known by name; women on skis wore their wool skirts.
			look.garment = FigureLook.Garment.KNIT_JACKET
			look.main_color = Color(0.070, 0.080, 0.105)
			look.top_color = Color(0.300, 0.265, 0.205)
			look.headwear = FigureLook.Headwear.KNIT_CAP
			look.hat_color = Color(0.300, 0.265, 0.205)
			look.trim_color = Color(0.075, 0.110, 0.150)
			look.scarf = true
			look.mittens = true


static func _dress_child(look: FigureLook, girl: bool, rng: RandomNumberGenerator) -> void:
	look.trim_color = _any(YARNS, rng)
	look.hat_color = _any(YARNS, rng)
	look.second_color = _any(LINENS, rng)
	look.scarf = _cold() and rng.randf() < 0.7
	if girl:
		look.woman = true
		look.face = &"girl"
		look.garment = FigureLook.Garment.KNIT_JACKET if _cold() else FigureLook.Garment.SKIRT
		look.main_color = _any(SKIRTS, rng)
		look.top_color = _any(YARNS, rng)
		look.hair_style = &"tail"
		look.headwear = FigureLook.Headwear.HEADSCARF if _cold() and not look.scarf else (FigureLook.Headwear.KNIT_CAP if _cold() else FigureLook.Headwear.NONE)
	else:
		look.woman = false
		look.face = &"boy"
		look.hair_style = &"short"
		look.garment = FigureLook.Garment.JACKET if _cold() else FigureLook.Garment.SHIRT
		look.main_color = _any(WOOLS, rng) * 1.2
		look.hose_left = _any(WOOLS, rng)
		look.hose_right = _any(YARNS, rng) * 0.8
		look.legs = FigureLook.Legs.KNICKERBOCKERS
		look.headwear = FigureLook.Headwear.KNIT_CAP if _cold() else FigureLook.Headwear.PEAKED_CAP


static func _cold() -> bool:
	return Season.current in [&"winter", &"autumn"]


static func _any(colors: Array[Color], rng: RandomNumberGenerator) -> Color:
	return colors[rng.randi() % colors.size()] * rng.randf_range(0.88, 1.12)
