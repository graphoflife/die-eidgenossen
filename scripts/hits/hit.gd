class_name Hit
extends RefCounted
## One blow, thrust, shot or throw against anything. The one rule of the game:
##
##     Hit.strike(thing, tool, strength, way, at, by) -> what it was made of
##
## Whatever wants to answer has a method take_hit(hit: Hit) -> StringName and
## returns its material (a key of HitFeel.MATERIALS), or MISSED if the blow did
## not meet it. The thing itself or one of its parents may have it. Sound, bits
## and shake then come by themselves; whoever makes its own returns SILENT.
##
## Things without a body (animals and people drawn in crowds) join GROUP and
## answer hit_spots(at, reach) -> Array[HitSpot].

const GROUP: StringName = &"hit_spots"
const MISSED: StringName = &""
const SILENT: StringName = &"silent"
## So many parents of a body are asked.
const PARENTS: int = 5

## What each tool does to a material, 1 = made for it. Not listed: 0.35.
const FITS: Dictionary = {
	&"axe": {&"wood": 1.0, &"flesh": 0.9, &"straw": 1.0, &"clay": 1.0},
	&"pickaxe": {&"stone": 1.0, &"clay": 1.0, &"flesh": 0.8, &"wood": 0.4},
	&"sword": {&"flesh": 1.0, &"straw": 1.0, &"clay": 1.0},
	&"two_hander": {&"flesh": 1.0, &"straw": 1.0, &"clay": 1.0, &"wood": 0.5},
	&"halberd": {&"flesh": 1.0, &"straw": 1.0, &"clay": 1.0, &"wood": 0.6},
	&"spear": {&"flesh": 1.0, &"straw": 0.8, &"clay": 1.0},
	&"dagger": {&"flesh": 0.7, &"straw": 0.7, &"clay": 0.8},
	&"cudgel": {&"flesh": 0.8, &"straw": 0.8, &"clay": 1.0, &"stone": 0.2, &"wood": 0.2},
	&"arrow": {&"flesh": 1.0, &"straw": 1.0, &"clay": 1.0, &"wood": 0.1, &"stone": 0.0},
	&"bolt": {&"flesh": 1.0, &"straw": 1.0, &"clay": 1.0, &"wood": 0.15, &"stone": 0.0},
	&"powder": {&"flesh": 1.0, &"straw": 1.0, &"clay": 1.0, &"wood": 1.0, &"stone": 1.0},
	&"heavy": {&"flesh": 1.0, &"straw": 1.0, &"clay": 1.0, &"wood": 0.3, &"stone": 1.0},
	&"boomerang": {&"flesh": 0.7, &"straw": 0.8, &"clay": 1.0, &"wood": 0.0, &"stone": 0.0},
	&"hoof": {&"flesh": 1.0, &"straw": 1.0, &"clay": 1.0, &"wood": 0.0, &"stone": 0.0},
	&"car": {&"flesh": 1.0, &"straw": 1.0, &"clay": 1.0, &"wood": 0.3, &"stone": 0.0},
	&"fist": {&"flesh": 0.5, &"straw": 0.5, &"clay": 0.8, &"wood": 0.0, &"stone": 0.0},
}

## With these one only knocks people out.
const BLUNT: Array[StringName] = [&"fist", &"cudgel", &"hoof", &"boomerang"]

## The user's switch: true = enough blows and people and animals lie still
## until the next visit, false = they fall and get up again.
static var can_die: bool = true

## Name of the tool, a key of FITS.
var tool: StringName = &"fist"
## 1 = a usual blow of a sword, 2 = a strong one.
var strength: float = 1.0
## Where the blow goes, one metre long.
var way := Vector3.FORWARD
## Where it meets, in the world.
var at := Vector3.ZERO
## Times the usual throw, and: does it throw somebody to the ground, alive?
var push: float = 1.0
var fells: bool = false
## Metres per second upwards: a blast or a bull throws somebody through the air.
var lifts: float = 0.0
## Who did it, or null.
var by: Node3D
## The arrow that sticks, or null.
var missile: Node3D
## Which one of a crowd, see HitSpot.key.
var key: Variant
## Direction out of the surface, for bits.
var out := Vector3.UP


static func make(with: StringName, how_strong: float, where_to: Vector3, meets := Vector3.INF, who: Node3D = null) -> Hit:
	var it := Hit.new()
	it.tool = with
	it.strength = how_strong
	it.way = where_to.normalized() if where_to.length() > 0.001 else Vector3.FORWARD
	it.at = meets
	it.by = who
	it.out = -it.way
	return it


## Strikes one thing, with sound and bits. Everybody may call it.
static func strike(thing: Object, with: StringName, how_strong: float, where_to: Vector3, meets := Vector3.INF, who: Node3D = null) -> StringName:
	return make(with, how_strong, where_to, meets, who).on(thing)


## The same for something that HitFinder found.
static func strike_known(hit: Hit, with: StringName, how_strong: float, where_to: Vector3, who: Node3D = null) -> StringName:
	var it: Hit = make(with, how_strong, where_to, hit.at, who)
	it.key = hit.key
	return it.on(HitFinder.thing(hit))


## The same for a blow that has been made already.
func on(thing: Object) -> StringName:
	if at == Vector3.INF:
		at = (thing as Node3D).global_position + Vector3.UP if thing is Node3D else Vector3.ZERO
	var who: Object = answers(thing)
	var made_of: StringName = who.call(&"take_hit", self) if who != null else _guess(thing)
	if made_of != MISSED and made_of != SILENT and thing is Node:
		HitFeel.show(thing as Node, self, made_of)
	return made_of


## Damage to something of this material: strength times how well the tool fits.
func bite(material: StringName) -> float:
	return strength * float((FITS.get(tool, {}) as Dictionary).get(material, 0.35))


## The thing or the parent that has take_hit(), null = nobody.
static func answers(thing: Object) -> Object:
	if thing == null or thing.has_method(&"take_hit"):
		return thing
	var node := thing as Node
	for i: int in PARENTS:
		if node == null:
			return null
		if node.has_method(&"take_hit"):
			return node
		node = node.get_parent()
	return null


## Walls and ground answer, too, if only with a clack.
func _guess(thing: Object) -> StringName:
	if thing != null and thing.has_meta(&"made_of"):
		return thing.get_meta(&"made_of")
	return &"earth" if out.y > 0.75 else &"stone"
