extends Node
## The player's own camera in the rooms of the valley town: it must keep its
## distance under the low ceilings and stay inside. Open room_camera_test.tscn, press F6.

const TILTS: Array[float] = [5.0, -12.0, -25.0]   ## degrees, negative = looks down
const TURNS: int = 8
const NEAREST: float = 0.8            ## closer than this the figure is hidden
const HIDDEN: float = 0.25            ## share of the views in which that may happen
const SETTLE: int = 50                ## frames until the camera has come to rest

var _failures: int = 0


func _ready() -> void:
	add_child((load("res://scenes/valley.tscn") as PackedScene).instantiate())
	for i: int in 20:
		await get_tree().physics_frame
	var player := find_children("*", "Player", true, false)[0] as Player
	var rig := player.get_node("CameraRig") as Node3D
	var arm := rig.get_node("Arm") as SpringArm3D
	for building: Dictionary in TownPlaces.new("res://data/valley/town_places.json").buildings:
		if not building.has("room"):
			continue
		var at: Array = building.room.inside
		var top: float = float(at[1]) + float(building.room.size[1])
		var hidden: int = 0
		var out: int = 0
		var shortest: float = INF
		for tilt: float in TILTS:
			for turn: int in TURNS:
				player.global_position = Vector3(at[0], at[1] + 0.05, at[2])
				for i: int in SETTLE:
					rig.set(&"yaw", TAU * turn / TURNS)
					rig.set(&"pitch", deg_to_rad(tilt))
					await get_tree().physics_frame
				var eye: Vector3 = get_viewport().get_camera_3d().global_position
				shortest = minf(shortest, arm.get_hit_length())
				hidden += 1 if arm.get_hit_length() < NEAREST else 0
				out += 1 if eye.y > top - 0.05 else 0
		var views: int = TILTS.size() * TURNS
		_check("the camera stays under the ceiling of %s" % building.name, out == 0, "%d of %d views above it" % [out, views])
		_check("and mostly behind the player", hidden <= views * HIDDEN, "too close in %d of %d views, shortest %.2f m" % [hidden, views, shortest])
	print("room camera test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _check(what: String, good: bool, detail: String) -> void:
	print("%s  %s (%s)" % ["ok    " if good else "FAILED", what, detail])
	if not good:
		_failures += 1
