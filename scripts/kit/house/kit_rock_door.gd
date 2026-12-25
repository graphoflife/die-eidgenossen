class_name KitRockDoor
extends Node3D
## A wall of field stones that closes a passage in the rock, with a strong door in a
## stone frame. Origin: middle of the opening on its floor, +z = out of the rock.

const THICK: float = 0.55
## Over the opening only a little, for the rock above is thin.
const OVER: float = 0.12
const INTO_ROCK: float = 0.45         ## the wall goes on so far into the rock at each side
const STONE := Color(0.285, 0.265, 0.225, 1.0)
const INNER := Color(0.13, 0.12, 0.105, 1.0)
const FRAME := Color(0.34, 0.33, 0.30, 1.0)

## Clear opening of the passage, metres.
var opening := Vector2(3.0, 3.0)
var door := Vector2(1.3, 2.1)
## A locked door does not swing and nobody walks through it.
var locked: bool = false:
	set(value):
		locked = value
		_leaf.shut = value
		_bar.set_deferred(&"disabled", not value)

var _leaf := SwingDoor.new()
var _bar := CollisionShape3D.new()


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	var brush := HouseBrush.new()
	brush.base = MeshSketch.new()
	brush.near = brush.base
	brush.fine = brush.base
	brush.rng = RandomNumberGenerator.new()
	brush.rng.seed = 23
	brush.slab_faces = MeshSketch.ALL_FACES
	var half: float = opening.x * 0.5 + INTO_ROCK
	var high: float = opening.y + OVER
	var hole: WallHole = WallHole.make(0.0, 0.0, door.x, door.y, 0.0)
	brush.wall(-half, half, -0.5, high, THICK * 0.5, [hole] as Array[WallHole], THICK, STONE, STONE)
	brush.stone_frame(hole, THICK * 0.5, FRAME, 0.30)
	var inside: HouseBrush = brush.seen_from(Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))
	inside.wall(-half, half, -0.5, high, THICK * 0.5, [hole] as Array[WallHole], 0.0, INNER, INNER)
	brush.block(Vector3(0, -0.06, 0), Vector3(door.x + 0.5, 0.16, THICK + 0.3), brush.shade(FRAME, 0.1))
	_stones_at_the_edge(brush)
	BuildingParts.add_mesh(self, brush.base)
	_build_body(half, high)
	# The leaf swings into the rock.
	var hinge := Node3D.new()
	hinge.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(-door.x * 0.5 - 0.02, 0.02, -0.08))
	_leaf.width = door.x + 0.04
	_leaf.height = door.y - 0.02
	_leaf.strong = true
	_leaf.shut = locked
	hinge.add_child(_leaf)
	add_child(hinge)


## Where the wall meets the rock nobody sees a straight edge.
func _stones_at_the_edge(brush: HouseBrush) -> void:
	for i: int in 15:
		var angle: float = lerpf(-0.05, PI + 0.05, i / 14.0)
		var at := Vector3(cos(angle) * (opening.x * 0.5 + 0.12), maxf(sin(angle), 0.0) * (opening.y + 0.05) + 0.1, THICK * 0.5)
		var size := Vector3(brush.rng.randf_range(0.45, 0.8), brush.rng.randf_range(0.35, 0.6), brush.rng.randf_range(0.35, 0.55))
		StoneWork.boulder(brush.base, Transform3D(Basis(Vector3.BACK, brush.rng.randf_range(-0.4, 0.4)), at), size, brush.rng, StoneWork.tone(STONE, brush.rng, 0.2))


func _build_body(half: float, high: float) -> void:
	var body := StaticBody3D.new()
	var beside: float = half - door.x * 0.5
	for side: float in [-1.0, 1.0]:
		BuildingParts.add_box(body, Vector3(side * (door.x * 0.5 + beside * 0.5), high * 0.5, 0), Vector3(beside, high, THICK))
	BuildingParts.add_box(body, Vector3(0, (door.y + high) * 0.5, 0), Vector3(door.x, high - door.y, THICK))
	var box := BoxShape3D.new()
	box.size = Vector3(door.x, door.y, 0.12)
	_bar.shape = box
	_bar.position = Vector3(0, door.y * 0.5, -0.08)
	_bar.disabled = not locked
	body.add_child(_bar)
	add_child(body)
