extends Node
## Open tools/streams_look.tscn and press F6. Pictures of rivers and streams into .godot/streams_*.png: from the air
## with their names, and from the bank.

## Name, Swiss coordinates of the eye, metres over the ground there, what one looks at, year, names on; the hour, else 10.
@export var views: Array[Array] = [
	["loetschen", Vector2(623500, 134500), 900.0, Vector2(630500, 141000), 2026, true],
	["verzasca", Vector2(709500, 119000), 500.0, Vector2(708000, 126500), 2026, true],
	["lucerne", Vector2(662500, 216500), 1400.0, Vector2(660500, 207500), 2026, true],
	["emmental", Vector2(622000, 205000), 2500.0, Vector2(627000, 194000), 2026, true],
	["high", Vector2(700000, 215000), 8500.0, Vector2(716000, 200000), 2026, true],
	["low", Vector2(627600, 138500), 60.0, Vector2(628600, 139300), 2026, false],
	["bank", Vector2(626980, 138110), 2.5, Vector2(627060, 138170), 2026, false],
	["bank_lonza", Vector2(627763, 139986), 60.0, Vector2(627400, 138500), 2026, false],
	["bank_gohl", Vector2(630118, 203941), 60.0, Vector2(627400, 138500), 2026, false],
	["above", Vector2(627290, 138350), 60.0, Vector2(627400, 138500), 2026, false],
	["old", Vector2(662500, 216500), 1400.0, Vector2(660500, 207500), 1478, false]]
## Only these, if there are any.
@export var only: Array[String] = []


func _ready() -> void:
	Options.for_tools = true
	HowTo.at_boards = false
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	Season.use(&"summer")
	DayClock.set_hours(10.0)
	DayClock.running = false
	Weather.auto_change = false
	Weather.jump_to(&"clear")
	for view: Array in views:
		if only.is_empty() or only.has(view[0]):
			await _take(view)
	print("streams look: done")
	Journey.farewell.quit(0)


func _take(view: Array) -> void:
	WorldTime.use(view[4])
	DayClock.set_hours(view[6] if view.size() > 6 else 10.0)
	Options.place_names = view[5]
	OpenShape.choose(view[1])
	get_tree().change_scene_to_file(Journey.scene_of(&"open"))
	await get_tree().create_timer(3.0).timeout
	var land := TerrainShape.shared() as TrueShape
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.visible = false
	var names := PlaceNames.new()
	add_child(names)
	var eye := Camera3D.new()
	eye.far = 200000.0
	eye.near = 0.2
	eye.fov = 60.0
	add_child(eye)
	var at: Vector2 = land.from_swiss(view[1])
	var to: Vector2 = land.from_swiss(view[3])
	var from := Vector3(at.x, _ground(land, at) + view[2], at.y)
	eye.look_at_from_position(from, Vector3(to.x, _ground(land, to), to.y))
	if view[0] == "above":
		_stand_beside(eye, land)
		_measure(land)
		eye.position.y += 32.0
		eye.rotation_degrees.x = -70.0
	if (view[0] as String).begins_with("bank"):
		_stand_beside(eye, land)
	eye.make_current()
	await get_tree().create_timer(6.0).timeout
	eye.make_current()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://.godot/streams_%s.png" % view[0])
	print("picture ", view[0])
	names.queue_free()
	eye.queue_free()


## Beside the stream nearest to the middle of the place, looking up along it.
func _stand_beside(eye: Camera3D, land: TrueShape) -> void:
	var best := Vector2.INF
	var up := Vector2.ZERO
	for river: Rivers in land.shores.rivers:
		for i: int in range(3, river.points.size()):
			var at: Vector2 = land.from_swiss(river.points[i])
			if at.length() < best.length():
				best = at
				up = land.from_swiss(river.points[i - 3]) - at
	var stands: Vector2 = best + up.orthogonal().normalized() * 6.0 - up.normalized() * 5.0
	var ahead: Vector2 = best + up.normalized() * 9.0
	eye.look_at_from_position(Vector3(stands.x, land.height_at(stands.x, stands.y) + 2.4, stands.y), Vector3(ahead.x, land.height_at(ahead.x, ahead.y), ahead.y))


func _ground(land: TrueShape, at: Vector2) -> float:
	return land.height_at(at.x, at.y) if maxf(absf(at.x), absf(at.y)) < TerrainShape.HALF else land.land.height_at(land.to_swiss(at.x, at.y).x, land.to_swiss(at.x, at.y).y) - TrueShape.SEA_LEVEL_OF_ZERO


## Prints how high the water stands over the drawn ground along the streams.
func _measure(land: TrueShape) -> void:
	for river: Rivers in land.shores.rivers:
		var over := PackedFloat32Array()
		var line: String = ""
		for i: int in river.points.size():
			var at: Vector2 = land.from_swiss(river.points[i])
			if maxf(absf(at.x), absf(at.y)) < TerrainShape.HALF - 20.0:
				var level: float = river.levels[i] - TrueShape.SEA_LEVEL_OF_ZERO
				over.append(level - land.height_at(at.x, at.y))
				if over.size() % 6 == 0:
					line += "%.1f(%.1f) " % [over[over.size() - 1], level - land.measured_at(at.x, at.y)]
		print(river.name, " width ", river.width, ", water over the bed (under the ground before): ", line)
