class_name NauenShape
extends RefCounted
## The visible hull of the cargo boat with its load. Built like the small
## boats of the lake (BoatShape), only bigger.


static func draw(hull: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1374
	var s := MeshSketch.new()
	BoatShape.draw(s, Vector3.ZERO, Basis.IDENTITY, Nauen.SIZE, rng)
	_stern_deck(s, rng)
	# Foot boards for the oarsmen, and a beam that holds the mast.
	for z: float in BoatCrew.BENCHES:
		s.box(Vector3(0, BoatCrew.FLOOR - 0.02, z + 0.42), Vector3(2.25, 0.04, 0.55), BuildingParts.shade(BuildingParts.PLANK, rng))
	s.box(Vector3(0, 0.70, Nauen.MAST.z), Vector3(2.75, 0.11, 0.26), BuildingParts.shade(BuildingParts.OLD_LOG, rng))
	s.box(Vector3(0, 0.0, Nauen.MAST.z), Vector3(0.42, 0.24, 0.6), BuildingParts.shade(BuildingParts.OLD_LOG, rng))
	_load(s, rng)
	BuildingParts.add_mesh(hull, s)


static func _stern_deck(s: MeshSketch, rng: RandomNumberGenerator) -> void:
	for i: int in 7:
		var z: float = 3.42 + i * 0.235
		var t: float = z / (Nauen.SIZE.z * 0.5)
		var half: float = BoatShape._side(Nauen.SIZE, t, 0.62, 1.0).x - 0.05
		s.box(Vector3(0, Nauen.DECK - 0.025, z), Vector3(half * 2.0, 0.05, 0.222), BuildingParts.shade(BuildingParts.PLANK, rng))
	for x: float in [-0.6, 0.6]:
		s.box(Vector3(x, Nauen.DECK * 0.5, 3.42), Vector3(0.09, Nauen.DECK, 0.09), BuildingParts.OLD_LOG)
	# The fork for the steering oar.
	var pin: Vector3 = Nauen.PIN
	s.box(Vector3(0, pin.y - 0.10, pin.z), Vector3(1.15, 0.10, 0.12), BuildingParts.OLD_LOG)
	for side: float in [-1.0, 1.0]:
		s.stick(pin + Vector3(side * 0.085, -0.12, 0), pin + Vector3(side * 0.11, 0.17, 0), 0.026, 0.020, 7, BuildingParts.OLD_LOG, true)
	s.box(Vector3(-0.5, 0.95, pin.z), Vector3(0.09, 0.75, 0.09), BuildingParts.OLD_LOG)
	s.box(Vector3(0.5, 0.95, pin.z), Vector3(0.09, 0.75, 0.09), BuildingParts.OLD_LOG)


## Barrels, sacks and a crate, lashed amidships.
static func _load(s: MeshSketch, rng: RandomNumberGenerator) -> void:
	var ground: float = BoatShape.KEEL * Nauen.SIZE.y + BoatShape.DRY + 0.05
	for i: int in 4:
		StreetProps.barrel(s, Transform3D(Basis(Vector3.UP, i * 1.3), Vector3(-0.42 + 0.84 * (i % 2), ground, 1.75 + 0.78 * floorf(i / 2.0))), rng, 0.86)
	StreetProps.sacks(s, Transform3D(Basis(Vector3.UP, 0.3), Vector3(0.1, ground + BoatShape._lift(Nauen.SIZE, 4.0 / 6.0), -3.9)), rng)
	StreetProps.crate(s, Transform3D(Basis(Vector3.UP, 0.12), Vector3(-0.45, ground, -0.45)), rng)
	StreetProps.crate(s, Transform3D(Basis(Vector3.UP, -0.2), Vector3(0.50, ground, -0.40)), rng)
