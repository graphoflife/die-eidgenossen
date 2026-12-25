extends "res://scripts/lab/lab.gd"
## The collection: every asset of the game on a plinth with its name, in groups side
## by side. Open scenes/lab_collection.tscn, press F6, or go through its door in the lab.


func _init() -> void:
	TerrainShape.use(&"lab_collection")


## Before the first group, wherever it lies.
func greet(player: Node3D) -> void:
	super(player)
	var at: Vector2 = CollectionHall.arrival(0)
	player.position = Vector3(at.x, 0.0, at.y)
	player.rotation.y = 0.0
