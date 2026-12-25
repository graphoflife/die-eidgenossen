extends "res://scripts/travel/place.gd"


func _init() -> void:
	TerrainShape.use(&"stoos_ridge_2025")


func prepare(player: Node3D) -> void:
	TodayLook.dress(player)
