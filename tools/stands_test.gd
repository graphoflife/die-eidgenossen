extends Node
## Does the figure stand on its feet after it has been put higher or lower? Nobody takes a step meanwhile.

@export var place: Vector2 = Vector2(666200, 211700)
@export var year: int = 1478
@export var shifts: Array[float] = [0.4, 1.0, 2.6]

var _failures: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Options.for_tools = true
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	WorldTime.use(year)
	Season.use(&"spring")
	OpenShape.choose(place)
	get_tree().change_scene_to_file(Journey.scene_of(&"open"))
	await get_tree().create_timer(3.0).timeout
	_stands("after the start")
	var who := get_tree().get_first_node_in_group(&"player") as Player
	for by: float in shifts:
		# A plate to stand on comes under the feet, together with the player.
		var plate := StaticBody3D.new()
		var form := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(4.0, 0.2, 4.0)
		form.shape = box
		plate.add_child(form)
		var ground: float = TerrainShape.shared().height_at(who.global_position.x, who.global_position.z)
		who.get_parent().add_child(plate)
		plate.global_position = Vector3(who.global_position.x, ground + by - 0.1, who.global_position.z)
		await get_tree().physics_frame
		who.global_position.y = ground + by + 0.01
		await get_tree().create_timer(1.0).timeout
		_stands("%.1f m higher" % by)
		# And down again at once.
		plate.free()
		who.global_position.y = ground + 0.01
		await get_tree().create_timer(1.0).timeout
		_stands("%.1f m lower again" % by)
	print("stands test: %d failure(s)" % _failures)
	Journey.farewell.quit(1 if _failures > 0 else 0)


func _stands(what: String) -> void:
	var who := get_tree().get_first_node_in_group(&"player") as Player
	var bones := who.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var lowest: float = INF
	var highest: float = -INF
	for i: int in bones.get_bone_count():
		var over: float = (bones.global_transform * bones.get_bone_global_pose(i)).origin.y - who.global_position.y
		lowest = minf(lowest, over)
		highest = maxf(highest, over)
	var good: bool = lowest > -0.25 and lowest < 0.25 and highest > 1.3
	_failures += int(not good)
	print("%s  stands %s  (bones from %.2f to %.2f m over the soles)" % ["ok  " if good else "FAIL", what, lowest, highest])
