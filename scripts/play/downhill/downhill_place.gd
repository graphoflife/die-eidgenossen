extends "res://scripts/travel/place.gd"
## The land of a downhill course today. Each course has a small script of its
## own below this one, because the land is chosen before a scene can set anything.


func prepare(player: Node3D) -> void:
	TodayLook.dress(player)
