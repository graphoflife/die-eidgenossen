extends Node
## Open tools/wall_test.tscn and press F6. Breaks through a wall of rock in
## the lab with the pickaxe in the hand, layer by layer, and walks through.

var _failures: int = 0
var _player: Player
var _lane: LabLane


func _ready() -> void:
	Options.for_tools = true
	HowTo.at_boards = false
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	get_tree().change_scene_to_file(Journey.SCENES[&"lab"])
	while get_tree().get_first_node_in_group(&"lab") == null:
		await get_tree().process_frame
	await _wait(1.0)
	var hall: LabHall = get_tree().get_first_node_in_group(&"lab")
	hall.go_to(&"rock")
	await _wait(1.0)
	_player = get_tree().get_first_node_in_group(&"player")
	_lane = hall.lane(&"rock")
	await _through()
	await _half_done()
	print("wall test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _through() -> void:
	var wall: RockWall = _lane.get(&"_wall")
	var told: Array[int] = []
	var opened: Array[int] = [0]
	wall.stage_broken.connect(func(number: int) -> void: told.append(number))
	wall.opened.connect(func() -> void: opened[0] += 1)
	_put(Vector3(0, 0, -16.0), 0.0)
	await _wait(0.4)
	Input.action_press(&"move_forward")
	await _wait(1.5)
	_check("the wall is closed", _player.global_position.z > -18.6 and wall.share() == 0.0 and _holes(wall) == 0, "stopped at %.1f, %d holes" % [_player.global_position.z, _holes(wall)])
	_player.gear.choose(&"pickaxe")
	_player.gear.draw()
	await _wait(0.5)
	var last: float = 0.0
	var grows: bool = true
	var blows: int = 0
	var early: int = 0
	var each: Array[int] = []
	var holes: Array[int] = []
	while not wall.is_open() and blows < 30:
		Input.action_press(&"use")
		await _wait(0.06)
		Input.action_release(&"use")
		await _wait(1.0)
		blows += 1
		grows = grows and wall.share() >= last
		last = wall.share()
		if wall.stages_done < 2:
			early += _holes(wall)
		if told.size() > each.size():
			each.append(blows)
			holes.append(_holes(wall))
			# One rests as long as one likes.
			await _wait(1.5)
			grows = grows and is_equal_approx(wall.share(), last)
	_check("three layers come down one after the other", told == [1, 2, 3] and opened[0] == 1 and grows and wall.share() == 1.0, "after blow %s" % [each])
	_check("only the last one lets the light in", holes.size() == 3 and holes[0] == 0 and holes[1] == 0 and early == 0 and holes[2] > 0, "holes %s, %d before the last layer" % [holes, early])
	_player.gear.sheathe()
	var frames: int = 0
	while _player.global_position.z > -26.0 and frames < 360:
		await get_tree().process_frame
		frames += 1
	Input.action_release(&"move_forward")
	_check("and one walks through over the rubble", _player.global_position.z <= -26.0 and _player.global_position.y < 0.2, "%.1f after %.1f s" % [_player.global_position.z, frames / 60.0])


## Lines of sight right through the wall, by the shapes of the boulders alone.
func _holes(wall: RockWall) -> int:
	var without: Array[RID] = [_player.get_rid()]
	for one: Variant in wall.get(&"_slabs"):
		if is_instance_valid(one):
			without.append((one as StaticBody3D).get_rid())
	var free: int = 0
	for x: int in 15:
		for y: int in 15:
			var at := Vector3(lerpf(-1.4, 1.4, x / 14.0), lerpf(0.1, 2.9, y / 14.0), 1.5)
			var query := PhysicsRayQueryParameters3D.create(wall.to_global(at), wall.to_global(at - Vector3(0, 0, 9.0)))
			query.exclude = without
			free += 1 if _player.get_world_3d().direct_space_state.intersect_ray(query).is_empty() else 0
	return free


## As a saved game would put it up.
func _half_done() -> void:
	var wall: RockWall = RockWall.make(_lane.to_global(Vector3(0, 0, -30)), Vector3.RIGHT, 3.0, 3.0, 8.0, 4.0, 2)
	_lane.hall.add_child(wall)
	await _wait(0.2)
	_check("it comes back as far as it was, without rubble", wall.find_children("*", "WallRock", true, false).size() == 9 and absf(wall.share() - 2.0 / 3.0) < 0.01 and wall.find_children("*", "LoosePiece", true, false).is_empty(), "%.2f" % wall.share())


func _put(at: Vector3, turn: float) -> void:
	_player.put_at(_lane.to_global(at + Vector3.UP * 0.05), turn)


func _wait(seconds: float) -> void:
	for i: int in int(seconds * 60.0):
		await get_tree().process_frame


func _check(what: String, fine: bool, detail: String) -> void:
	_failures += 0 if fine else 1
	print("%s  %s   %s" % ["ok  " if fine else "FAIL", what, detail])
