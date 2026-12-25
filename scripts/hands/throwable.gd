class_name Throwable
extends Carried
## Simple things that want to be thrown: a stone, a snowball, a barrel.

enum Kind {STONE, SNOWBALL, BARREL}

const OAK := Color(0.42, 0.25, 0.11, 0.0)
const HOOP := Color(0.20, 0.19, 0.18, 0.0)
const SNOW := Color(0.93, 0.95, 0.98, 0.0)

@export var kind: Kind = Kind.STONE


func _init(which: Kind = Kind.STONE) -> void:
	kind = which
	title = ["stone", "snowball", "barrel"][kind]
	weight = [0.4, 0.05, 2.0][kind]


func _ready() -> void:
	super()
	if kind == Kind.STONE:
		var stone: MultiMeshInstance3D = WorkRock.draw(RockShapes.mesh(RockShapes.Kind.ROUND, 1, 1), false, 0.0)
		stone.scale = Vector3.ONE * 0.11
		stone.position.y = 0.06
		add_child(stone)
		return
	if kind == Kind.SNOWBALL:
		var ball := SphereMesh.new()
		ball.radius = 0.08
		ball.height = 0.15
		ball.radial_segments = 14
		ball.rings = 8
		var paint := StandardMaterial3D.new()
		paint.albedo_color = SNOW
		paint.roughness = 1.0
		var picture := MeshInstance3D.new()
		picture.mesh = ball
		picture.material_override = paint
		picture.position.y = 0.075
		add_child(picture)
		return
	var sketch := MeshSketch.new()
	var rings: Array[Vector2] = [Vector2(0.0, 0.17), Vector2(0.13, 0.215), Vector2(0.28, 0.235), Vector2(0.43, 0.215), Vector2(0.56, 0.17)]
	for i: int in rings.size() - 1:
		sketch.stick(Vector3(0, rings[i].x, 0), Vector3(0, rings[i + 1].x, 0), rings[i].y, rings[i + 1].y, 18, OAK, true)
	for y: float in [0.03, 0.15, 0.39, 0.51]:
		var wide: float = 0.182 if y < 0.1 or y > 0.45 else 0.225
		sketch.stick(Vector3(0, y - 0.018, 0), Vector3(0, y + 0.018, 0), wide, wide, 18, HOOP)
	BuildingParts.add_mesh(self, sketch)


func grip() -> Transform3D:
	return _side_grip(1.0 if hands == null or hands.things[1] == self else -1.0) if kind == Kind.BARREL else Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 0))


func _side_grip(side: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(side * 0.21, 0.08 if hands != null and hands.is_aiming() else 0.24, 0))


## High over the head with both arms: there it hides nothing one could aim at.
func place_to_throw(side: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0, 1.88, -0.04)) if kind == Kind.BARREL else super(side)


## The other hand helps with a barrel if it is free.
func placed(_delta: float) -> void:
	if kind != Kind.BARREL:
		return
	var other: int = 1 - hands.things.find(self)
	var body: Node3D = hands.player.get_node(^"Body")
	hands.lend(other, body.global_transform.affine_inverse() * global_transform * _side_grip(TwoHands.SIDES[other]), 1.0)


func place_in_hand(side: float, raised: float) -> Transform3D:
	if kind == Kind.BARREL:
		return Transform3D(Basis.IDENTITY, Vector3(side * 0.10, 0.78 + 0.2 * raised, -0.42))
	return super(side, raised)


func footprint() -> float:
	return [0.09, 0.08, 0.26][kind]


func force() -> float:
	return [1.2, 0.35, 3.2][kind]


func spring() -> float:
	return [0.42, 0.0, 0.38][kind]


func can_ride() -> bool:
	return kind != Kind.BARREL


func is_brittle() -> bool:
	return kind == Kind.SNOWBALL


## A thrown barrel tumbles.
func _drop(delta: float) -> void:
	super(delta)
	if thrown and kind != Kind.SNOWBALL and state == State.FALLS:
		var across: Vector3 = Vector3.UP.cross(velocity).normalized()
		if across.is_normalized():
			global_basis = Basis(across, 7.0 * delta) * global_basis


func _land(speed: float, on_water: bool) -> void:
	if kind == Kind.SNOWBALL:
		WoodChips.burst(get_parent(), global_position + Vector3.UP * 0.1, Vector3.UP, WoodChips.Shape.DUST, SNOW, 12, 1.6, 0.6, 70.0, 0.5)
		SkillSounds.play(self, &"land_snow", global_position, 2.0, 1.2)
		be_gone()
		return
	global_basis = Basis(Vector3.UP, global_basis.get_euler().y)
	super(speed, on_water)
