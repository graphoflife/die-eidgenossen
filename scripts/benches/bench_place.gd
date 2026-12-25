extends "res://scripts/travel/place.gd"
## A place with one of the famous benches. The script of each place only says
## which one, before anything else of the scene exists.


## Who comes without a card arrives beside the bench and looks where it looks.
func prepare(player: Node3D) -> void:
	TodayLook.dress(player)
	var shape: BenchShape = TerrainShape.shared()
	var beside: Vector2 = shape.card.bench - shape.card.out * 2.4 + shape.card.out.orthogonal() * 1.2
	player.position = shape.on_ground(beside, 0.1)
	player.rotation.y = -deg_to_rad(shape.card.fields.turn)
	var way_in: Array = shape.card.fields.get("arrival", [beside.x, beside.y, shape.card.fields.turn])
	arrival = Vector3(way_in[0], way_in[1], -float(way_in[2]))
