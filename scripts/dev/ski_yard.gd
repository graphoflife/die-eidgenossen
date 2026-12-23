class_name SkiYard
extends Node3D
## The station for skis in the test world, with a teacher's words, a way up for
## the lazy, and willow poles that mark a run.

const FOOT := Vector2(64.0, -104.0)

var ground: PracticeGround


func _init(practice: PracticeGround) -> void:
	ground = practice


func _ready() -> void:
	ground.add_station(&"skis", FOOT, 200.0, "Skis", "Tie on the skis", func() -> void: _start(false))
	ground.add_station(&"ski_top", SnowSlope.TOP + Vector2(-5.0, 3.0), 0.0, "Down!", "Tie on the skis", func() -> void: _start(false))
	ground.add_station(&"ski_lift", FOOT + Vector2(5.0, 0.0), 200.0, "Up the hill", "To the top (only here)", func() -> void: _start(true))
	var sketch := MeshSketch.new()
	var shape: TerrainShape = TerrainShape.shared()
	for i: int in 9:
		var at := SnowSlope.TOP + Vector2(9.0 * (1.0 if i % 2 == 0 else -1.0) - 6.0, 46.0 + i * 21.0)
		var foot: Vector3 = shape.on_ground(at)
		sketch.stick(foot - Vector3(0, 0.4, 0), foot + Vector3(0.05, 1.7, 0.03), 0.017, 0.010, 6, BuildingParts.OLD_LOG)
		for k: int in 5:
			var a: float = k * 1.3
			sketch.stick(foot + Vector3(0.05, 1.55, 0.03), foot + Vector3(0.05 + cos(a) * 0.20, 1.86 + 0.05 * (k % 2), sin(a) * 0.20), 0.007, 0.003, 4, BuildingParts.OLD_LOG)
	BuildingParts.add_mesh(self, sketch)


func _start(from_top: bool) -> void:
	var player: Player = ground.player()
	if Weather.snow_cover_at(player.global_position.y) < 0.4:
		Season.use(&"winter")
	if from_top:
		player.global_position = TerrainShape.shared().on_ground(SnowSlope.TOP + Vector2(0, 6), 0.05)
		(player.get_node("Body") as Node3D).rotation.y = PI
		player.get_node("CameraRig").set("yaw", PI)
		player.get_node("CameraRig").call("snap")
	var skis := Skiing.new()
	player.go_by(skis)
	Lesson.start(skis, "ski")
