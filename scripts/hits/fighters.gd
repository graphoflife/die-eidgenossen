class_name Fighters
extends RefCounted
## People who carry a weapon for a living, or to take what others have:
## clothes and what they strike with. For practice, robbers on a road, a watch.

enum Kind {MERCENARY, ROBBER, GUARD}

const WEAPONS: Dictionary[Kind, Array] = {
	Kind.MERCENARY: [&"two_hander", &"sword", &"halberd"],
	Kind.ROBBER: [&"cudgel", &"axe", &"dagger"],
	Kind.GUARD: [&"halberd", &"spear"],
}
const STRONG: Array[Color] = [Color(0.20, 0.022, 0.016), Color(0.27, 0.155, 0.025), Color(0.030, 0.058, 0.115), Color(0.045, 0.085, 0.035)]
const DULL: Array[Color] = [Color(0.115, 0.075, 0.045), Color(0.085, 0.095, 0.060), Color(0.100, 0.090, 0.085)]
## Lucerne's colours, for a watch of the town.
const TOWN_BLUE := Color(0.022, 0.060, 0.155)
const TOWN_WHITE := Color(0.50, 0.46, 0.39)


static func make(kind: Kind, rng: RandomNumberGenerator) -> Figure:
	var one := Figure.new()
	one.look = dress(kind, rng)
	one.motion_seed = rng.randi()
	return one


static func any_weapon(kind: Kind, rng: RandomNumberGenerator) -> StringName:
	return WEAPONS[kind][rng.randi() % WEAPONS[kind].size()]


static func dress(kind: Kind, rng: RandomNumberGenerator) -> FigureLook:
	var look: FigureLook = TownPeople.dress(TownPeople.Kind.JOURNEYMAN, rng)
	look.childlike = 0.0
	look.stoop = 0.0
	look.apron = false
	look.cape = false
	look.has_cloak = false
	look.carries = FigureLook.Carries.NOTHING
	look.height = rng.randf_range(0.98, 1.06)
	look.stoutness = rng.randf_range(1.04, 1.16)
	look.age = rng.randf_range(0.15, 0.40)
	look.garment = FigureLook.Garment.DOUBLET
	look.tall_boots = true
	match kind:
		Kind.MERCENARY:
			look.armed = true
			look.slashed_sleeves = true
			look.feather = true
			look.headwear = FigureLook.Headwear.FELT_HAT
			var first: int = rng.randi() % STRONG.size()
			look.main_color = STRONG[first]
			look.second_color = STRONG[(first + 1) % STRONG.size()] * 1.5
			look.hose_left = STRONG[(first + 1) % STRONG.size()]
			look.hose_right = STRONG[(first + 2) % STRONG.size()]
			look.beard = 0.5 if rng.randf() < 0.5 else 0.0
		Kind.ROBBER:
			look.armed = false
			look.garment = FigureLook.Garment.TUNIC
			look.trimmed = false
			look.main_color = DULL[rng.randi() % DULL.size()]
			look.hose_left = DULL[rng.randi() % DULL.size()] * 0.7
			look.hose_right = look.hose_left
			look.headwear = [FigureLook.Headwear.HOOD, FigureLook.Headwear.NONE, FigureLook.Headwear.CAP][rng.randi() % 3]
			look.hat_color = DULL[rng.randi() % DULL.size()] * 0.8
			look.stubble = 1.0
			look.beard = 0.7 if rng.randf() < 0.6 else 0.0
			look.hair_style = &"jaw"
		Kind.GUARD:
			look.armed = true
			look.main_color = TOWN_BLUE
			look.second_color = TOWN_WHITE
			look.hose_left = TOWN_BLUE
			look.hose_right = TOWN_WHITE
			look.trimmed = true
			look.headwear = FigureLook.Headwear.CAP
			look.hat_color = TOWN_BLUE * 0.6
	return look
