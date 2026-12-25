class_name People1950
extends RefCounted
## Clothes of about 1950 on the figures we have: suits, shirts, summer dresses,
## caps and hats. Where the wardrobe has no fitting piece yet, the nearest one is
## taken; garments with the names below are used as soon as they exist.

enum Kind {GENTLEMAN, SHIRT, LADY, GIRL, BOY, ELDER, SAILOR, POSTMAN, POLICEMAN}

const SHARE: Array[int] = [6, 4, 9, 2, 2, 2, 1, 1, 1]
const SUITS: Array[Color] = [Color(0.060, 0.066, 0.080), Color(0.120, 0.092, 0.066), Color(0.105, 0.110, 0.108), Color(0.230, 0.190, 0.130), Color(0.075, 0.092, 0.120)]
const DRESSES: Array[Color] = [Color(0.420, 0.075, 0.060), Color(0.110, 0.230, 0.360), Color(0.440, 0.330, 0.100), Color(0.180, 0.300, 0.150), Color(0.460, 0.220, 0.200), Color(0.520, 0.480, 0.390)]
const SHIRTS: Array[Color] = [Color(0.600, 0.590, 0.550), Color(0.360, 0.440, 0.520), Color(0.560, 0.500, 0.380)]
const NAVY := Color(0.026, 0.036, 0.066)


static func any_kind(rng: RandomNumberGenerator) -> Kind:
	var sum: int = 0
	for share: int in SHARE:
		sum += share
	var left: int = rng.randi() % sum
	for i: int in SHARE.size():
		left -= SHARE[i]
		if left < 0:
			return i as Kind
	return Kind.GENTLEMAN


static func dress(kind: Kind, rng: RandomNumberGenerator) -> FigureLook:
	var base: TownPeople.Kind = TownPeople.Kind.JOURNEYMAN
	match kind:
		Kind.LADY: base = TownPeople.Kind.WIFE
		Kind.GIRL, Kind.BOY: base = TownPeople.Kind.CHILD
		Kind.ELDER: base = TownPeople.Kind.ELDER
	var look: FigureLook = TownPeople.dress(base, rng)
	# The child comes as girl or boy by chance.
	while base == TownPeople.Kind.CHILD and look.woman != (kind == Kind.GIRL):
		look = TownPeople.dress(base, rng)
	look.trimmed = false
	look.apron = false
	look.cape = false
	look.tall_boots = false
	look.slashed_sleeves = false
	look.carries = FigureLook.Carries.NOTHING
	look.leather = Color(0.055, 0.030, 0.018)
	look.headwear = FigureLook.Headwear.NONE
	if look.woman:
		_woman(look, kind, rng)
	else:
		_man(look, kind, rng)
	return look


static func _woman(look: FigureLook, kind: Kind, rng: RandomNumberGenerator) -> void:
	look.garment = _garment("SUMMER_DRESS", FigureLook.Garment.TUNIC)
	look.main_color = DRESSES[rng.randi() % DRESSES.size()] * rng.randf_range(0.85, 1.15)
	look.second_color = Color(0.620, 0.600, 0.540)
	look.trimmed = rng.randf() < 0.3
	look.stoutness = rng.randf_range(0.94, 1.06)
	look.hair_style = [&"tied", &"tail", &"curls"][rng.randi() % 3]
	look.hose_left = Color(0.440, 0.290, 0.200)
	look.hose_right = look.hose_left
	if kind == Kind.LADY and rng.randf() < 0.45:
		look.headwear = FigureLook.Headwear.STRAW_HAT
		look.hat_color = Color(0.560, 0.430, 0.220)
	if kind == Kind.LADY and rng.randf() < 0.35:
		look.carries = FigureLook.Carries.HAND_BASKET


static func _man(look: FigureLook, kind: Kind, rng: RandomNumberGenerator) -> void:
	look.garment = _garment("JACKET", FigureLook.Garment.DOUBLET)
	var suit: Color = SUITS[rng.randi() % SUITS.size()] * rng.randf_range(0.85, 1.15)
	look.main_color = suit
	look.second_color = suit * 0.92
	look.hose_left = suit * 0.95
	look.beard = 0.0
	look.hair_style = [&"short", &"parted"][rng.randi() % 2]
	look.hair_length = 0.03
	match kind:
		Kind.GENTLEMAN, Kind.ELDER:
			look.set(&"tie", true)
			if rng.randf() < 0.7:
				look.headwear = FigureLook.Headwear.FELT_HAT
				look.hat_color = suit * 1.1
		Kind.SHIRT:
			look.garment = _garment("SHIRT", FigureLook.Garment.DOUBLET)
			look.main_color = SHIRTS[rng.randi() % SHIRTS.size()]
			look.second_color = look.main_color * 0.95
			look.set(&"rolled_sleeves", true)
			look.headwear = _hat("PEAKED_CAP", FigureLook.Headwear.CAP) if rng.randf() < 0.5 else FigureLook.Headwear.NONE
			look.hat_color = suit
		Kind.BOY:
			look.garment = _garment("SHIRT", FigureLook.Garment.DOUBLET)
			look.main_color = SHIRTS[rng.randi() % SHIRTS.size()]
			look.second_color = look.main_color
		Kind.SAILOR, Kind.POSTMAN, Kind.POLICEMAN:
			look.main_color = NAVY * (1.0 if kind != Kind.POSTMAN else 1.5)
			look.second_color = look.main_color
			look.hose_left = look.main_color
			look.headwear = _hat("PEAKED_CAP", FigureLook.Headwear.CAP)
			look.hat_color = Color(0.62, 0.60, 0.54) if kind == Kind.SAILOR else NAVY
	look.hose_right = look.hose_left


static func _garment(wanted: String, instead: FigureLook.Garment) -> FigureLook.Garment:
	return FigureLook.Garment.get(wanted, instead)


static func _hat(wanted: String, instead: FigureLook.Headwear) -> FigureLook.Headwear:
	return FigureLook.Headwear.get(wanted, instead)
