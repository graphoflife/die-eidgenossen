extends "res://scripts/travel/place.gd"
## The Lauberhorn in 2026.


func _init() -> void:
	TerrainShape.use(&"lauberhorn_2026")


func prepare(player: Node3D) -> void:
	TodayLook.dress(player)
