class_name ValleyMeadow
extends Node3D
## The level meadow south of the inn: from here the small aeroplane rises and
## here it comes home. Not there while a quest forbids vehicles.

const SOCK_ASIDE: float = 9.0

var plane: Aeroplane
var _sock: WindSock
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
	if wanted == is_instance_valid(plane):
		return
	if wanted:
		_put_up()
	elif plane.driver == null:
		plane.queue_free()
		plane = null
		_sock.queue_free()


func _put_up() -> void:
	var from: Vector2 = ValleyPlan.point("meadow_start")
	var way: Vector2 = from.direction_to(ValleyPlan.point("meadow_end"))
	plane = Aeroplane.new()
	plane.position = TerrainShape.shared().on_ground(from)
	plane.rotation.y = atan2(-way.x, -way.y)
	add_child(plane)
	_sock = WindSock.new()
	_sock.position = TerrainShape.shared().on_ground(from + way.orthogonal() * SOCK_ASIDE + way * 12.0)
	add_child(_sock)
