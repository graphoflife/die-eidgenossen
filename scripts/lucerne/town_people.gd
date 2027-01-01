class_name TownPeople
extends RefCounted
## The kinds of people one meets in Lucerne in 1478, with varied height,
## build and dyes. Most wear undyed wool, walnut, weld and woad; strong madder
## red is dear and only for a few who can pay for it.

enum Kind {CRAFTSMAN, WIFE, MERCHANT, BOATMAN, FRIAR, CHILD, ELDER, CARRIER, MAID, JOURNEYMAN}

## How often each kind appears, same order.
const SHARE: Array[int] = [5, 6, 3, 3, 1, 4, 3, 3, 4, 4]

const REDS: Array[Color] = [Color(0.235, 0.040, 0.030), Color(0.260, 0.082, 0.048), Color(0.250, 0.045, 0.050)]
const BLUES: Array[Color] = [Color(0.055, 0.100, 0.165), Color(0.120, 0.170, 0.215), Color(0.055, 0.068, 0.105)]
const YELLOWS: Array[Color] = [Color(0.330, 0.235, 0.095), Color(0.255, 0.175, 0.080), Color(0.360, 0.285, 0.140)]
const GREENS: Array[Color] = [Color(0.130, 0.160, 0.060), Color(0.075, 0.130, 0.075), Color(0.150, 0.175, 0.105)]
## Wool as the sheep wears it.
const GREYS: Array[Color] = [Color(0.185, 0.175, 0.160), Color(0.110, 0.105, 0.100), Color(0.290, 0.270, 0.235), Color(0.360, 0.325, 0.265)]
## Share of maids and wives, of journeymen and of merchants who wear strong red.
const RED_WOMEN: float = 0.10
const RED_JOURNEYMEN: float = 0.15
const RED_MERCHANTS: float = 0.40
## Share of those with a hood who keep it on in spring and summer.
const HOODS_WHEN_WARM: float = 0.22
const BROWNS: Array[Color] = [Color(0.190, 0.092, 0.042), Color(0.270, 0.150, 0.070), Color(0.110, 0.065, 0.045), Color(0.300, 0.215, 0.130)]
const STRAW := Color(0.480, 0.350, 0.150)
const LINENS: Array[Color] = [Color(0.640, 0.580, 0.460), Color(0.560, 0.480, 0.350), Color(0.680, 0.640, 0.550)]
## Black, dark brown, chestnut, light brown, ash blond, golden blond, red, fair, almost black.
const HAIRS: Array[Color] = [Color(0.030, 0.022, 0.018), Color(0.062, 0.036, 0.022), Color(0.105, 0.052, 0.028), Color(0.130, 0.080, 0.046), Color(0.200, 0.150, 0.095), Color(0.300, 0.205, 0.105), Color(0.140, 0.050, 0.022), Color(0.360, 0.270, 0.165), Color(0.045, 0.032, 0.026)]
## Faces of assets/people that townspeople can have.
const MEN: Array[StringName] = [&"man_1", &"man_2", &"man_3", &"man_4", &"man_5", &"man_6", &"man_7"]
const WOMEN: Array[StringName] = [&"woman_1", &"woman_2", &"woman_3", &"woman_4", &"woman_5", &"woman_6"]
## Lines in the faces of women who are no longer young.
const AGES: Dictionary[StringName, float] = {&"woman_3": 0.25, &"woman_5": 0.15, &"woman_6": 0.48}
const OLD_MEN: Array[StringName] = [&"old_man", &"old_man_2"]
const MEN_HAIR: Array[StringName] = [&"parted", &"jaw", &"swept", &"page", &"shaggy", &"bowl"]
const MAID_HAIR: Array[StringName] = [&"one_plait", &"knot", &"shoulder", &"crown", &"two_plaits"]
## Most men were shaved in 1478; one in so many has a beard.
const BEARDED: int = 6
## Who does the same about 1890, in the order of Kind.
const LATER: Array[GlarusPeople.Kind] = [GlarusPeople.Kind.JOURNEYMAN, GlarusPeople.Kind.FARM_WOMAN, GlarusPeople.Kind.CLUB_GENTLEMAN, GlarusPeople.Kind.FORESTER, GlarusPeople.Kind.MASTER,
	GlarusPeople.Kind.BOY, GlarusPeople.Kind.OLD_WOMAN, GlarusPeople.Kind.FARMER, GlarusPeople.Kind.WORKING_WOMAN, GlarusPeople.Kind.JOURNEYMAN]
## Share of wives who are old.
const OLD_WIVES: float = 0.2
## From fair to weathered brown.
const SKINS: Array[Color] = [Color(0.565, 0.395, 0.305), Color(0.545, 0.372, 0.280), Color(0.525, 0.355, 0.265), Color(0.470, 0.305, 0.215), Color(0.400, 0.245, 0.160), Color(0.335, 0.195, 0.120)]
## Of the skins above, for people who work out of doors, and for those who do not.
const OUTDOORS := Vector2i(2, 5)
const INDOORS := Vector2i(0, 3)


static func any_kind(rng: RandomNumberGenerator) -> Kind:
	var sum: int = 0
	for share: int in SHARE:
		sum += share
	var left: int = rng.randi() % sum
	for i: int in SHARE.size():
		left -= SHARE[i]
		if left < 0:
			return i as Kind
	return Kind.CRAFTSMAN


## Clothes of the current year.
static func dress(kind: Kind, rng: RandomNumberGenerator) -> FigureLook:
	if GlarusPeople.is_their_time(WorldTime.year):
		return GlarusPeople.dress(LATER[kind], rng)
	return dress_1478(kind, rng)


static func dress_1478(kind: Kind, rng: RandomNumberGenerator) -> FigureLook:
	var look := FigureLook.new()
	look.fine = false
	look.armed = false
	look.feather = false
	look.tall_boots = false
	look.height = rng.randf_range(0.93, 1.03)
	look.stoutness = rng.randf_range(0.95, 1.12)
	look.head_size = rng.randf_range(1.03, 1.08)
	_make_face(look, rng)
	var sun_brown: Vector2i = OUTDOORS if kind in [Kind.BOATMAN, Kind.CARRIER, Kind.ELDER] else INDOORS
	look.skin = SKINS[rng.randi_range(sun_brown.x, sun_brown.y)] * rng.randf_range(0.95, 1.05)
	look.hair = _any(HAIRS, rng)
	look.hair_length = rng.randf_range(0.03, 0.11)
	look.hair_style = _any_name(MEN_HAIR, rng)
	look.beard = 0.5 if rng.randi() % BEARDED == 0 else 0.0
	look.leather = _any(BROWNS, rng) * 0.75
	look.second_color = _any(LINENS, rng)
	look.hose_left = _any([BROWNS, GREYS, BLUES][rng.randi() % 3], rng)
	look.hose_right = look.hose_left
	match kind:
		Kind.CRAFTSMAN:
			look.garment = FigureLook.Garment.TUNIC
			var wool: Array[Color] = [BLUES, BROWNS, GREYS, GREENS, YELLOWS][rng.randi() % 5]
			look.main_color = _any(wool, rng)
			look.headwear = [FigureLook.Headwear.COIF, FigureLook.Headwear.CAP, FigureLook.Headwear.NONE][rng.randi() % 3]
			look.hat_color = _plain(rng)
			# Apron and hems stand out from the tunic.
			look.second_color = _any(LINENS if wool in [BROWNS, YELLOWS] else [LINENS, BROWNS][rng.randi() % 2], rng)
			look.apron = true
		Kind.WIFE:
			_make_woman(look, rng)
			look.main_color = _any(REDS if rng.randf() < RED_WOMEN else [BLUES, GREENS, BROWNS, GREYS][rng.randi() % 4], rng)
			look.headwear = FigureLook.Headwear.VEIL
			if rng.randf() < OLD_WIVES:
				look.face = &"old_woman"
				look.age = 0.9
				look.stoop = rng.randf_range(0.2, 0.6)
				look.hair = Color(0.300, 0.280, 0.255)
			look.stoutness = rng.randf_range(0.98, 1.16)
			look.carries = FigureLook.Carries.HAND_BASKET if rng.randf() < 0.6 else FigureLook.Carries.NOTHING
		Kind.MAID:
			_make_woman(look, rng)
			look.main_color = _any(REDS if rng.randf() < RED_WOMEN else [BROWNS, BLUES, GREENS, YELLOWS][rng.randi() % 4], rng)
			# Unmarried women may go bareheaded with braids.
			look.headwear = FigureLook.Headwear.KERCHIEF if rng.randf() < 0.5 else FigureLook.Headwear.NONE
			look.hair_style = _any_name(MAID_HAIR, rng)
			if look.headwear == FigureLook.Headwear.KERCHIEF and look.hair_style in [&"shoulder", &"crown", &"two_plaits"]:
				look.hair_style = &"knot"
			look.second_color = _any([LINENS, YELLOWS, GREYS][rng.randi() % 3], rng)
			look.hat_color = _plain(rng)
			look.apron = true
			look.carries = FigureLook.Carries.HAND_BASKET if rng.randf() < 0.5 else FigureLook.Carries.NOTHING
		Kind.MERCHANT:
			look.garment = FigureLook.Garment.GOWN
			look.main_color = _any(REDS if rng.randf() < RED_MERCHANTS else [BLUES, GREENS][rng.randi() % 2], rng)
			look.second_color = Color(0.120, 0.070, 0.040)  # fur
			look.headwear = FigureLook.Headwear.CHAPERON if rng.randf() < 0.6 else FigureLook.Headwear.CAP
			look.hat_color = _any([REDS, BLUES, GREYS][rng.randi() % 3], rng) * 0.8
			look.stoutness = rng.randf_range(1.10, 1.28)
			look.beard = 0.0
		Kind.BOATMAN:
			look.garment = FigureLook.Garment.TUNIC
			look.main_color = _any([LINENS, BLUES, GREYS][rng.randi() % 3], rng) * 0.75
			look.headwear = FigureLook.Headwear.STRAW_HAT if rng.randf() < 0.6 else FigureLook.Headwear.HOOD
			look.hat_color = STRAW if look.headwear == FigureLook.Headwear.STRAW_HAT else _plain(rng)
			look.carries = FigureLook.Carries.BOAT_HOOK if rng.randf() < 0.6 else FigureLook.Carries.NOTHING
			look.beard = 0.6 if rng.randf() < 0.5 else 0.0
			look.tall_boots = true
		Kind.FRIAR:
			look.garment = FigureLook.Garment.HABIT
			look.main_color = Color(0.180, 0.125, 0.085)
			look.headwear = FigureLook.Headwear.NONE
			look.hair_length = 0.0
			look.hair_style = &""
			look.beard = 0.0
			look.stoutness = 1.16
		Kind.CHILD:
			look.height = rng.randf_range(0.60, 0.76)
			look.head_size = 1.30
			look.childlike = 1.0
			look.age = 0.0
			look.beard = 0.0
			look.stoutness = 1.0
			if rng.randf() < 0.5:
				_make_woman(look, rng)
				look.face = &"girl"
				look.head_size = 1.30
				look.height = rng.randf_range(0.60, 0.76)
				# Short, to run in.
				look.garment = FigureLook.Garment.TUNIC
				look.headwear = FigureLook.Headwear.KERCHIEF
				look.hat_color = _plain(rng)
			else:
				look.face = &"boy"
				look.hair_style = &"page"
				look.garment = FigureLook.Garment.TUNIC
				look.headwear = [FigureLook.Headwear.NONE, FigureLook.Headwear.CAP, FigureLook.Headwear.HOOD][rng.randi() % 3]
			look.main_color = _any([YELLOWS, GREYS, BLUES, BROWNS, GREENS][rng.randi() % 5], rng)
			look.hat_color = _plain(rng)
		Kind.ELDER:
			look.stoop = rng.randf_range(0.55, 1.0)
			look.age = rng.randf_range(0.85, 1.0)
			look.face = _any_name(OLD_MEN, rng)
			look.hair_style = &"parted"
			look.height = rng.randf_range(0.90, 0.96)
			look.hair = Color(0.300, 0.280, 0.255)
			look.beard = 1.0 if rng.randf() < 0.6 else 0.0
			look.hair_length = 0.10
			look.garment = FigureLook.Garment.GOWN
			look.main_color = _any([BROWNS, BLUES, GREYS][rng.randi() % 3], rng)
			look.headwear = FigureLook.Headwear.CAP if rng.randf() < 0.5 else FigureLook.Headwear.HOOD
			look.hat_color = _plain(rng)
			look.carries = FigureLook.Carries.STICK
			look.cape = rng.randf() < 0.4
			look.cloak_color = _any(BROWNS, rng)
		Kind.CARRIER:
			look.garment = FigureLook.Garment.TUNIC
			look.main_color = _any([BROWNS, GREYS, BLUES][rng.randi() % 3], rng)
			look.headwear = FigureLook.Headwear.HOOD
			look.hat_color = _plain(rng)
			look.stoop = 0.35
			look.carries = FigureLook.Carries.BACK_BASKET
			look.tall_boots = true
		Kind.JOURNEYMAN:
			look.garment = FigureLook.Garment.DOUBLET
			look.main_color = _any(REDS if rng.randf() < RED_JOURNEYMEN else [BLUES, GREENS, YELLOWS][rng.randi() % 3], rng)
			look.second_color = _any(YELLOWS, rng)
			look.hose_left = _any([BLUES, YELLOWS][rng.randi() % 2], rng)
			look.hose_right = look.hose_left if rng.randf() < 0.5 else _any([BROWNS, GREENS, REDS][rng.randi() % 3], rng)
			look.headwear = FigureLook.Headwear.CAP if rng.randf() < 0.7 else FigureLook.Headwear.NONE
			look.hat_color = _plain(rng)
			look.hair_length = [0.03, 0.07, 0.12, 0.12][rng.randi() % 4]
			look.cape = rng.randf() < 0.4
			look.cloak_color = _any([BLUES, BROWNS, GREYS][rng.randi() % 3], rng)
	if look.headwear == FigureLook.Headwear.HOOD and Season.current in [&"spring", &"summer"] and rng.randf() > HOODS_WHEN_WARM:
		_uncover(look, rng)
	return look


## In fine weather the hood stays at home.
static func _uncover(look: FigureLook, rng: RandomNumberGenerator) -> void:
	look.headwear = [FigureLook.Headwear.STRAW_HAT, FigureLook.Headwear.CAP, FigureLook.Headwear.NONE][rng.randi() % 3]
	if look.headwear == FigureLook.Headwear.STRAW_HAT:
		look.hat_color = STRAW


## Caps and hoods of ordinary people.
static func _plain(rng: RandomNumberGenerator) -> Color:
	return _any([BROWNS, GREYS, BLUES, GREENS, YELLOWS][rng.randi() % 5], rng)


static func _make_woman(look: FigureLook, rng: RandomNumberGenerator) -> void:
	look.woman = true
	look.garment = FigureLook.Garment.KIRTLE
	look.head_size = rng.randf_range(1.06, 1.10)
	look.height = rng.randf_range(0.88, 0.96)
	look.beard = 0.0
	look.face = _any_name(WOMEN, rng)
	look.age = AGES.get(look.face, 0.0) + rng.randf_range(0.0, 0.10)
	look.hair_style = &"knot"


static func _make_face(look: FigureLook, rng: RandomNumberGenerator) -> void:
	look.face = _any_name(MEN, rng)
	look.age = rng.randf_range(0.0, 0.35)
	look.freckles = rng.randf_range(0.0, 0.35)
	look.ruddy = rng.randf_range(0.6, 0.95)
	look.eyes = FigureHead.EYES[rng.randi() % FigureHead.EYES.size()]
	look.stubble = rng.randf_range(0.2, 0.8)


## No twins side by side: whoever has the face of somebody near gets another one of the same kind.
static func tell_apart(look: FigureLook, near: Array[FigureLook]) -> void:
	for kinds: Array[StringName] in [MEN, WOMEN, OLD_MEN]:
		var first: int = kinds.find(look.face)
		if first < 0:
			continue
		for i: int in kinds.size():
			var face: StringName = kinds[(first + i) % kinds.size()]
			if not near.any(func(other: FigureLook) -> bool: return other.face == face):
				if kinds == WOMEN:
					look.age += AGES.get(face, 0.0) - AGES.get(look.face, 0.0)
				look.face = face
				return


static func _any_name(names: Array[StringName], rng: RandomNumberGenerator) -> StringName:
	return names[rng.randi() % names.size()]


static func _any(colors: Array[Color], rng: RandomNumberGenerator) -> Color:
	return colors[rng.randi() % colors.size()] * rng.randf_range(0.88, 1.12)
