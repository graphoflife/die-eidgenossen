class_name HeavyThings
extends RefCounted
## Small groups of things to move, for towns and packages. Each piece finds its
## own height on the land and lies as the slope lies. When a place is loaded they
## stand where they stood at first: nothing can be shut or lost for good.
##
##     HeavyThings.put_up(town, "crates", place, 3)

## Ground each group needs, width and depth in metres.
const ROOM: Dictionary[String, Vector2] = {"crates": Vector2(2.6, 2.4), "barrels": Vector2(2.6, 1.9), "cart": Vector2(1.6, 2.4)}
## Kind, x, z, and how many lie below it.
const GROUPS: Dictionary[String, Array] = {
	"crates": [[HeavyThing.Kind.CRATE, -0.65, 0.0, 0], [HeavyThing.Kind.CRATE, 0.65, 0.15, 0], [HeavyThing.Kind.CRATE, -0.62, 0.0, 1]],
	"barrels": [[HeavyThing.Kind.BARREL, -0.80, 0.0, 0], [HeavyThing.Kind.BARREL, 0.05, 0.25, 0], [HeavyThing.Kind.BARREL, 0.85, -0.10, 0]],
	"cart": [[HeavyThing.Kind.CART, 0.0, 0.0, 0]],
}
const CROOKED: float = 0.12


## place: middle of the group on the land, its front towards z.
static func put_up(parent: Node3D, kind: String, place: Transform3D, number: int = 0) -> Array[HeavyThing]:
	var rng := RandomNumberGenerator.new()
	rng.seed = 91 + number
	var land: TerrainShape = TerrainShape.shared()
	var made: Array[HeavyThing] = []
	for row: Array in GROUPS[kind]:
		var one := HeavyThing.new(row[0])
		var at: Vector3 = place * Vector3(row[1], 0, row[2])
		var up: Vector3 = land.normal_at(at.x, at.z)
		var ahead: Vector3 = place.basis.z.rotated(Vector3.UP, rng.randf_range(-CROOKED, CROOKED))
		var right: Vector3 = up.cross(ahead).normalized()
		at.y = land.height_at(at.x, at.z)
		at += up * (one.size.y * (0.5 + int(row[3])) + 0.02)
		one.sleeping = true
		parent.add_child(one)
		one.global_transform = Transform3D(Basis(right, up, right.cross(up)), at)
		made.append(one)
	return made
