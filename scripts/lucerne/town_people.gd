class_name TownPeople
extends RefCounted
## The kinds of people one meets in Lucerne in 1478, with varied height,
## build and dyes: madder, weld, woad, walnut, undyed wool.

enum Kind {CRAFTSMAN, WIFE, MERCHANT, BOATMAN, FRIAR, CHILD, ELDER, CARRIER, MAID, JOURNEYMAN}

## How often each kind appears, same order.
const SHARE: Array[int] = [5, 6, 3, 3, 1, 4, 3, 3, 4, 4]

const REDS: Array[Color] = [Color(0.235, 0.040, 0.030), Color(0.260, 0.082, 0.048), Color(0.250, 0.045, 0.050)]
const BLUES: Array[Color] = [Color(0.055, 0.100, 0.165), Color(0.120, 0.170, 0.215), Color(0.055, 0.068, 0.105)]
const YELLOWS: Array[Color] = [Color(0.360, 0.235, 0.075), Color(0.290, 0.165, 0.062)]
const GREENS: Array[Color] = [Color(0.150, 0.180, 0.055), Color(0.075, 0.130, 0.075)]
const BROWNS: Array[Color] = [Color(0.190, 0.092, 0.042), Color(0.270, 0.150, 0.070), Color(0.110, 0.065, 0.045), Color(0.300, 0.215, 0.130)]
const LINENS: Array[Color] = [Color(0.640, 0.580, 0.460), Color(0.560, 0.480, 0.350), Color(0.680, 0.640, 0.550)]
## Black, dark brown, chestnut, light brown, ash blond, golden blond, auburn.
const HAIRS: Array[Color] = [Color(0.030, 0.022, 0.018), Color(0.062, 0.036, 0.022), Color(0.105, 0.052, 0.028), Color(0.130, 0.080, 0.046), Color(0.200, 0.150, 0.095), Color(0.270, 0.180, 0.085), Color(0.082, 0.041, 0.027)]
## Faces of assets/people that townspeople can have.
const MEN: Array[StringName] = [&"man_1", &"man_2", &"man_3", &"man_4", &"man_5", &"man_6", &"man_7"]
const WOMEN: Array[StringName] = [&"woman_1", &"woman_2", &"woman_3", &"woman_4", &"woman_5", &"woman_6"]
const OLD_MEN: Array[StringName] = [&"old_man", &"old_man_2"]
const MEN_HAIR: Array[StringName] = [&"parted", &"jaw", &"short", &"page", &"curls", &"short"]
const MAID_HAIR: Array[StringName] = [&"tail", &"tied", &"long"]
## Most men were shaved in 1478; one in so many has a beard.
const BEARDED: int = 6
## Share of wives who are old.
const OLD_WIVES: float = 0.2
const EYES: Array[Color] = [Color(0.150, 0.190, 0.150), Color(0.120, 0.180, 0.240), Color(0.130, 0.070, 0.030), Color(0.170, 0.120, 0.050), Color(0.200, 0.230, 0.240)]
const SKINS: Array[Color] = [Color(0.530, 0.370, 0.285), Color(0.500, 0.340, 0.250), Color(0.560, 0.410, 0.330), Color(0.460, 0.300, 0.215)]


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


static func dress(kind: Kind, rng: RandomNumberGenerator) -> FigureLook:
	var look := FigureLook.new()
	look.fine = false
	look.armed = false
	look.feather = false
	look.tall_boots = false
	look.slashed_sleeves = false
	look.height = rng.randf_range(0.93, 1.03)
	look.stoutness = rng.randf_range(0.95, 1.12)
	look.head_size = rng.randf_range(1.03, 1.08)
	_make_face(look, rng)
	look.skin = _any(SKINS, rng)
	look.hair = _any(HAIRS, rng)
	look.hair_length = rng.randf_range(0.03, 0.11)
	look.hair_style = _any_name(MEN_HAIR, rng)
	look.beard = 0.5 if rng.randi() % BEARDED == 0 else 0.0
	look.leather = _any(BROWNS, rng) * 0.75
	look.second_color = _any(LINENS, rng)
	look.hose_left = _any([BROWNS, REDS, BLUES][rng.randi() % 3], rng)
	look.hose_right = look.hose_left
	match kind:
		Kind.CRAFTSMAN:
			look.garment = FigureLook.Garment.TUNIC
			look.trimmed = rng.randf() < 0.5
			look.main_color = _any([BLUES, BROWNS, REDS, YELLOWS][rng.randi() % 4], rng)
			look.headwear = [FigureLook.Headwear.COIF, FigureLook.Headwear.CAP, FigureLook.Headwear.NONE][rng.randi() % 3]
			look.hat_color = _any(REDS, rng)
			look.second_color = _any([LINENS, BROWNS][rng.randi() % 2], rng)
			look.apron = true
		Kind.WIFE:
			_make_woman(look, rng)
			look.main_color = _any([REDS, BLUES, GREENS][rng.randi() % 3], rng)
			look.headwear = FigureLook.Headwear.VEIL
			if rng.randf() < OLD_WIVES:
				look.face = &"old_woman"
				look.age = 0.9
				look.stoop = rng.randf_range(0.2, 0.6)
				look.hair = Color(0.300, 0.280, 0.255)
			look.trimmed = rng.randf() < 0.6
			look.stoutness = rng.randf_range(0.98, 1.16)
			look.carries = FigureLook.Carries.HAND_BASKET if rng.randf() < 0.6 else FigureLook.Carries.NOTHING
		Kind.MAID:
			_make_woman(look, rng)
			look.main_color = _any([BROWNS, BLUES, YELLOWS][rng.randi() % 3], rng)
			# Unmarried women may go bareheaded with braids.
			look.headwear = FigureLook.Headwear.KERCHIEF if rng.randf() < 0.5 else FigureLook.Headwear.NONE
			look.hair_style = _any_name(MAID_HAIR, rng)
			look.second_color = _any([LINENS, YELLOWS, REDS][rng.randi() % 3], rng)
			look.apron = true
			look.carries = FigureLook.Carries.HAND_BASKET if rng.randf() < 0.5 else FigureLook.Carries.NOTHING
		Kind.MERCHANT:
			look.garment = FigureLook.Garment.GOWN
			look.main_color = _any([REDS, BLUES, GREENS][rng.randi() % 3], rng)
			look.second_color = Color(0.120, 0.070, 0.040)  # fur
			look.headwear = FigureLook.Headwear.CHAPERON if rng.randf() < 0.6 else FigureLook.Headwear.CAP
			look.hat_color = _any([REDS, BLUES][rng.randi() % 2], rng) * 0.8
			look.stoutness = rng.randf_range(1.10, 1.28)
			look.beard = 0.0
		Kind.BOATMAN:
			look.garment = FigureLook.Garment.TUNIC
			look.main_color = _any([LINENS, BLUES][rng.randi() % 2], rng) * 0.75
			look.headwear = FigureLook.Headwear.STRAW_HAT if rng.randf() < 0.6 else FigureLook.Headwear.HOOD
			look.hat_color = Color(0.560, 0.390, 0.150) if look.headwear == FigureLook.Headwear.STRAW_HAT else _any(REDS, rng)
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
				look.height = rng.randf_range(0.60, 0.76)
				look.headwear = FigureLook.Headwear.KERCHIEF
			else:
				look.face = &"boy"
				look.hair_style = &"page"
				look.garment = FigureLook.Garment.TUNIC
				look.headwear = [FigureLook.Headwear.NONE, FigureLook.Headwear.CAP, FigureLook.Headwear.HOOD][rng.randi() % 3]
			look.main_color = _any([YELLOWS, REDS, BLUES, BROWNS][rng.randi() % 4], rng)
			look.hat_color = _any(REDS, rng)
		Kind.ELDER:
			look.trimmed = true
			look.stoop = rng.randf_range(0.55, 1.0)
			look.age = rng.randf_range(0.85, 1.0)
			look.face = _any_name(OLD_MEN, rng)
			look.hair_style = &"parted"
			look.height = rng.randf_range(0.90, 0.96)
			look.hair = Color(0.300, 0.280, 0.255)
			look.beard = 1.0 if rng.randf() < 0.6 else 0.0
			look.hair_length = 0.10
			look.garment = FigureLook.Garment.GOWN
			look.main_color = _any([BROWNS, BLUES][rng.randi() % 2], rng)
			look.headwear = FigureLook.Headwear.CAP if rng.randf() < 0.5 else FigureLook.Headwear.HOOD
			look.hat_color = _any([BROWNS, REDS][rng.randi() % 2], rng)
			look.carries = FigureLook.Carries.STICK
			look.cape = rng.randf() < 0.4
			look.cloak_color = _any(BROWNS, rng)
		Kind.CARRIER:
			look.garment = FigureLook.Garment.TUNIC
			look.main_color = _any([BROWNS, REDS, BLUES][rng.randi() % 3], rng)
			look.headwear = FigureLook.Headwear.HOOD
			look.hat_color = _any([REDS, BLUES, YELLOWS][rng.randi() % 3], rng)
			look.stoop = 0.35
			look.carries = FigureLook.Carries.BACK_BASKET
			look.tall_boots = true
		Kind.JOURNEYMAN:
			look.garment = FigureLook.Garment.DOUBLET
			look.main_color = _any([REDS, BLUES, YELLOWS][rng.randi() % 3], rng)
			look.second_color = _any(YELLOWS, rng)
			look.hose_left = _any([BLUES, YELLOWS][rng.randi() % 2], rng)
			look.hose_right = look.hose_left if rng.randf() < 0.5 else _any(REDS, rng)
			look.headwear = FigureLook.Headwear.CAP if rng.randf() < 0.7 else FigureLook.Headwear.NONE
			look.hat_color = _any([REDS, BLUES][rng.randi() % 2], rng)
			look.hair_length = [0.03, 0.07, 0.12, 0.12][rng.randi() % 4]
			look.cape = rng.randf() < 0.4
			look.cloak_color = _any([BLUES, BROWNS][rng.randi() % 2], rng)
	return look


static func _make_woman(look: FigureLook, rng: RandomNumberGenerator) -> void:
	look.woman = true
	look.garment = FigureLook.Garment.KIRTLE
	look.height = rng.randf_range(0.88, 0.96)
	look.beard = 0.0
	look.face = _any_name(WOMEN, rng)
	look.age = 0.0 if rng.randf() < 0.7 else rng.randf_range(0.1, 0.35)
	look.hair_style = &"tied"


static func _make_face(look: FigureLook, rng: RandomNumberGenerator) -> void:
	look.face = _any_name(MEN, rng)
	look.age = rng.randf_range(0.0, 0.35)
	look.freckles = rng.randf_range(0.0, 0.35)
	look.ruddy = rng.randf_range(0.6, 0.95)
	look.eyes = EYES[rng.randi() % EYES.size()]
	look.stubble = rng.randf_range(0.2, 0.8)


static func _any_name(names: Array[StringName], rng: RandomNumberGenerator) -> StringName:
	return names[rng.randi() % names.size()]


static func _any(colors: Array[Color], rng: RandomNumberGenerator) -> Color:
	return colors[rng.randi() % colors.size()] * rng.randf_range(0.88, 1.12)
