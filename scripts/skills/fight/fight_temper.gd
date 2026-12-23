class_name FightTemper
extends Resource
## What kind of fighter somebody is. The brain (fight_mind.gd) is the same for
## all; these values make it calm, hot or careful.

@export var id: StringName = &"master"
@export var look: FigureLook
@export var weapon: FightWeapon.Kind = FightWeapon.Kind.LONG_SWORD
@export var hits: int = 3
## Seconds in which the body announces a blow: the time to answer.
@export var warning: float = 0.62
@export var least_warning: float = 0.42
@export var pause := Vector2(1.0, 2.2)
## Chance to begin another cut at once, up to so many in a row.
@export var chain: float = 0.0
@export var chain_most: int = 1
## Chance to show one side and strike from another.
@export var feints: float = 0.2
@export var heavy: float = 0.15
@export var thrusts: float = 0.2
## Chance to stop a cut that is seen, and that the stop throws it back.
@export var guards: float = 0.55
@export var parries: float = 0.2
## Chance to step out of a heavy blow.
@export var steps_back: float = 0.4
## How quickly it learns which side you like, 0-1.
@export var learns: float = 0.5
@export var walk: float = 1.7
## Share of the reach at which it likes to stand and wait.
@export var distance: float = 1.12
## Strength that comes back per second, and below what it needs a rest.
@export var breath: float = 0.075
@export var tired_below: float = 0.25
## Runs away with so many hits left, 0 = never.
@export var flees_at: int = 0
## Lowers the weapon with so many hits left when it is tired.
@export var yields_at: int = 0


## Calm: waits, answers, shows every cut clearly.
static func master() -> FightTemper:
	var it := FightTemper.new()
	it.guards = 0.62
	it.parries = 0.30
	it.feints = 0.15
	it.learns = 0.8
	var look_of := _clothes(Color(0.42, 0.40, 0.37), Color(0.085, 0.040, 0.050), Color(0.060, 0.056, 0.052), FigureLook.Headwear.CAP)
	look_of.age = 0.72
	look_of.beard = 0.7
	look_of.face = &"old_man_2"
	look_of.hair_style = &"parted"
	it.look = look_of
	return it


## Hot: comes at once, strikes in rows, tires, forgets his guard, and runs.
static func youth() -> FightTemper:
	var it := FightTemper.new()
	it.id = &"youth"
	it.weapon = FightWeapon.Kind.SWORD_BUCKLER
	it.hits = 4
	it.warning = 0.50
	it.pause = Vector2(0.45, 1.2)
	it.chain = 0.65
	it.chain_most = 3
	it.feints = 0.08
	it.heavy = 0.22
	it.thrusts = 0.10
	it.guards = 0.34
	it.parries = 0.06
	it.steps_back = 0.2
	it.learns = 0.15
	it.walk = 2.2
	it.distance = 1.02
	it.breath = 0.085
	it.tired_below = 0.30
	it.flees_at = 1
	var look_of := _clothes(Color(0.33, 0.17, 0.06), Color(0.30, 0.055, 0.035), Color(0.30, 0.26, 0.19), FigureLook.Headwear.NONE)
	look_of.age = 0.0
	look_of.beard = 0.0
	look_of.stubble = 0.15
	look_of.freckles = 0.5
	look_of.height = 0.97
	look_of.stoutness = 0.93
	look_of.face = &"man_4"
	look_of.hair_style = &"page"
	it.look = look_of
	return it


## His friend, with a dagger: quick, needs to come close, lets the other begin.
static func friend() -> FightTemper:
	var it: FightTemper = youth()
	it.id = &"friend"
	it.weapon = FightWeapon.Kind.DAGGER
	it.hits = 3
	it.warning = 0.52
	it.pause = Vector2(1.0, 2.2)
	it.chain = 0.4
	it.chain_most = 2
	it.thrusts = 0.45
	it.walk = 2.5
	it.distance = 1.35
	var look_of := _clothes(Color(0.10, 0.065, 0.04), Color(0.075, 0.110, 0.055), Color(0.15, 0.085, 0.045), FigureLook.Headwear.COIF)
	look_of.age = 0.05
	look_of.beard = 0.15
	look_of.face = &"man_3"
	look_of.hair_style = &"short"
	it.look = look_of
	return it


## Was at Grandson and Murten. Keeps you at the end of the shaft, wastes
## nothing, and stops as soon as there is nothing left to win.
static func halberdier() -> FightTemper:
	var it := FightTemper.new()
	it.id = &"halberdier"
	it.weapon = FightWeapon.Kind.HALBERD
	it.hits = 4
	it.warning = 0.66
	it.least_warning = 0.48
	it.pause = Vector2(0.9, 1.9)
	it.chain = 0.30
	it.chain_most = 2
	it.feints = 0.32
	it.heavy = 0.28
	it.thrusts = 0.45
	it.guards = 0.48
	it.parries = 0.16
	it.steps_back = 0.65
	it.learns = 0.5
	it.walk = 1.6
	it.distance = 1.0
	it.yields_at = 1
	var look_of := _clothes(Color(0.20, 0.13, 0.08), Color(0.17, 0.115, 0.055), Color(0.055, 0.075, 0.095), FigureLook.Headwear.HOOD)
	look_of.age = 0.42
	look_of.beard = 0.5
	look_of.height = 1.03
	look_of.stoutness = 1.12
	look_of.face = &"man_7"
	look_of.hair_style = &"jaw"
	it.look = look_of
	return it


static func _clothes(hair: Color, coat: Color, hose: Color, hat: FigureLook.Headwear) -> FigureLook:
	var it := FigureLook.new()
	it.hair = hair
	it.main_color = coat
	it.hose_left = hose
	it.hose_right = hose
	it.slashed_sleeves = false
	it.headwear = hat
	it.has_cloak = false
	it.armed = false
	it.feather = false
	return it
