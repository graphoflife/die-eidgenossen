class_name HeliPlace
extends Node3D
## The grass east of the lake, far from the houses, where the helicopter stands:
## a ring of light stones and a wind sock. Gone while a quest forbids vehicles.

const RADIUS: float = 7.0
const STONES: int = 22
const SOCK_AT := Vector2(8.6, 5.0)
const STONE := Color(0.80, 0.78, 0.72)

var craft: Helicopter
var _things: Node3D
var _next: float = 0.0


func _process(delta: float) -> void:
	_next -= delta
	if _next > 0.0:
		return
	_next = 0.5
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null or OwnCar.of(player) == null:
		return
	var wanted: bool = OwnCar.of(player).allowed
	if wanted == is_instance_valid(craft):
		return
	if wanted:
		_put_up()
	elif craft.driver == null:
		craft.queue_free()
		craft = null
		_things.queue_free()


func _put_up() -> void:
	var middle: Vector2 = ValleyPlan.point("heli_place")
	var land: TerrainShape = TerrainShape.shared()
	craft = Helicopter.new()
	craft.position = land.on_ground(middle)
	# Its nose looks over the lake to the town.
	craft.rotation.y = atan2(middle.x, middle.y)
	add_child(craft)
	_things = Node3D.new()
	add_child(_things)
	var sock := WindSock.new()
	sock.position = land.on_ground(middle + SOCK_AT)
	_things.add_child(sock)
	_things.add_child(_ring(middle, land))


## Flat stones sunk into the grass: nothing one stumbles or lands on.
func _ring(middle: Vector2, land: TerrainShape) -> MultiMeshInstance3D:
	var dice := RandomNumberGenerator.new()
	dice.seed = 162108
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = CarBody._soft_box(Vector3(0.74, 0.30, 0.50), 0.12)
	many.instance_count = STONES
	for i: int in STONES:
		var a: float = TAU * i / STONES + dice.randf_range(-0.05, 0.05)
		var at: Vector2 = middle + Vector2(cos(a), sin(a)) * (RADIUS + dice.randf_range(-0.10, 0.10))
		var turned := Basis(Vector3.UP, -a + PI * 0.5 + dice.randf_range(-0.25, 0.25)).scaled(Vector3.ONE * dice.randf_range(0.8, 1.15))
		many.set_instance_transform(i, Transform3D(turned, land.on_ground(at) + Vector3.DOWN * 0.02))
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = many
	shown.material_override = CarBody._stuff(STONE, 0.95, 0.0)
	return shown
