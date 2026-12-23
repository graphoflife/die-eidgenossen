extends Node
## Open tools/crafts_look.tscn and press F6. Takes pictures of the crafts of
## the test world at their best moments, in a real window.

@export var output_folder: String = "res://docs/screenshots"
## Only these pictures; empty = all.
@export var only: Array[String] = []

const SHOTS: Array[String] = ["kinds", "woods", "fall", "ground", "read", "lift", "chop", "notch", "creak", "limbs", "log", "haul", "chute", "quarry", "crack", "pickaxe", "wedges", "apart", "knock", "stone", "crystals", "face", "swing_grip", "swing_throw", "back"]

var _world: Node
var _player: Player
var _rig: Node3D
var _crafts: CraftsGround
var _eye := Camera3D.new()


func _ready() -> void:
	get_window().size = Vector2i(1920, 1080)
	_open_world()
	_eye.fov = 55.0
	add_child(_eye)
	DayClock.running = false
	await _wait(1.0)
	for shot: String in SHOTS:
		if only.is_empty() or shot in only:
			await call("_" + shot)
	get_tree().quit()


func _open_world() -> void:
	_world = (load("res://scenes/dev_world.tscn") as PackedScene).instantiate()
	add_child(_world)
	_player = _world.get_node("Player")
	_rig = _player.get_node("CameraRig")
	_crafts = _world.find_children("*", "CraftsGround", true, false)[0]


# --- Felling ------------------------------------------------------------------------

func _woods() -> void:
	await _place(Vector3(6.0, 0, 157.0))
	await _seen_from("90_woodcutters", Vector3(1.0, _ground_at(1.0, 150.5) + 3.2, 150.5), Vector3(9.0, _ground_at(9.0, 170.0) + 3.0, 170.0))


## Trees with leaves and the larch: cut into, and lying there.
func _kinds() -> void:
	var at := Vector2(12.0, 118.0)
	await _place(Vector3(at.x, 0, at.y - 7.0))
	var cut: Array[FallingTree] = []
	for i: int in 5:
		var tree := StandingTrees.One.new()
		tree.kind = ["oak", "ash", "lime_tree", "grey_alder", "larch"][i]
		tree.place = Transform3D(Basis.IDENTITY, _at(at + Vector2(-14.0 + 7.0 * i, 0)))
		tree.custom = Color(1, 1, 0.5, TreeKinds.KINDS[tree.kind][1])
		var falling := FallingTree.new(tree)
		_player.get_parent().add_child(falling)
		cut.append(falling)
		for k: int in 9:
			if falling.holds() > 0.45:
				falling.hew(Vector3.FORWARD if k < 5 else Vector3.BACK, 0.05)
	await _wait(0.5)
	await _seen_from("89a_kinds_standing", _at(at) + Vector3(0, 6.0, -30.0), _at(at) + Vector3.UP * 5.0)
	await _seen_from("89b_cut_in_oak", _at(at) + Vector3(-12.6, 1.5, -2.2), cut[0].heart())
	for falling: FallingTree in cut:
		while falling.state == FallingTree.State.STANDING:
			falling.hew(Vector3.BACK, 0.05)
	await _until(func() -> bool: return cut.all(func(it: FallingTree) -> bool: return it.is_down()))
	await _seen_from("89c_kinds_lying", _at(at) + Vector3(3.0, 9.0, -26.0), _at(at) + Vector3(0, 0, -5.0))
	for falling: FallingTree in cut:
		for bundle: Dictionary in falling.bundles:
			falling.strip_bundle(bundle, falling.way.cross(Vector3.UP))
	await _wait(1.2)
	await _seen_from("89d_kinds_limbed", _at(at) + Vector3(3.0, 9.0, -26.0), _at(at) + Vector3(0, 0, -5.0))


func _tree() -> StandingTrees.One:
	var best: StandingTrees.One = null
	var stake: Vector3 = _at(CraftsGround.STAKE)
	for tree: StandingTrees.One in StandingTrees.around(stake, 26.0):
		if tree.height() < 10.0 or TreeKinds.is_leafy(tree.kind) or not StandingTrees.may_fell(tree.foot()):
			continue
		if best == null or tree.foot().distance_to(stake) < best.foot().distance_to(stake):
			best = tree
	return best


## A tree that is cut as far as the picture needs it; the player stands at it.
func _cut(notch: float, back: float) -> FallingTree:
	var tree: StandingTrees.One = _tree()
	var goal: Vector3 = _towards_stake(tree.foot())
	await _place(tree.foot() + goal * (1.2 if back <= 0.0 else -1.2))
	_crafts.fell()
	_crafts.woodcutter.stop()
	var falling := FallingTree.new(tree)
	_player.get_parent().add_child(falling)
	while notch > 0.0 and (falling.notch == null or falling.notch.depth < notch):
		falling.hew(goal, 0.03)
	while back > 0.0 and falling.state == FallingTree.State.STANDING and (falling.back == null or falling.back.depth < back):
		falling.hew(-goal, 0.03)
	await _wait(0.3)
	return falling


func _towards_stake(foot: Vector3) -> Vector3:
	return ((_at(CraftsGround.STAKE) - foot) * Vector3(1, 0, 1)).normalized()


func _read() -> void:
	var tree: StandingTrees.One = _tree()
	var goal: Vector3 = _towards_stake(tree.foot())
	await _place(tree.foot() + goal * 1.5)
	_crafts.fell()
	_crafts.woodcutter.stop()
	Input.action_press(&"aim")
	await _wait(1.2)
	await _beside("91_reading_the_tree", tree.foot() + goal * 2.5, goal, Vector3(5.5, 2.6, 5.0), 1.2)


func _lift() -> void:
	var tree: FallingTree = await _cut(0.14, 0.0)
	Input.action_press(&"use")
	await _wait(0.72)
	await _beside("92_axe_lifted", tree.foot(), _towards_stake(tree.foot()), Vector3(2.4, 1.5, 2.6), 1.0)


func _chop() -> void:
	var tree: FallingTree = await _cut(0.14, 0.0)
	Input.action_press(&"use")
	await _wait(0.72)
	Input.action_release(&"use")
	await _wait(0.21)
	await _beside("93_axe_strikes", tree.foot(), _towards_stake(tree.foot()), Vector3(1.9, 1.4, 2.3), 0.9)


func _notch() -> void:
	var tree: FallingTree = await _cut(0.30, 0.40)
	await _beside("94_notch_and_back_cut", tree.foot(), _towards_stake(tree.foot()), Vector3(1.9, 1.15, 0.5), 0.62)


func _creak() -> void:
	await _cut(0.28, 0.52)
	await _own_view("95_it_creaks", 0.9)


func _fall() -> void:
	var tree: FallingTree = await _cut(0.28, 1.0)
	var goal: Vector3 = tree.way
	await _place(tree.foot() - goal.rotated(Vector3.UP, 0.75) * 4.5)
	await _until(func() -> bool: return tree.angle > 0.62)
	await _beside("96_it_falls", tree.foot() + goal * 3.0, goal, Vector3(13.0, 2.0, -4.0), 4.0)


func _ground() -> void:
	var tree: FallingTree = await _cut(0.28, 1.0)
	await _until(func() -> bool: return tree.state == FallingTree.State.LANDING)
	await _wait(0.3)
	await _beside("97_it_lies", tree.foot() + tree.way * 5.0, tree.way, Vector3(8.0, 3.0, -7.0), 0.8)


func _lying() -> FallingTree:
	var tree: FallingTree = await _cut(0.28, 1.0)
	await _until(func() -> bool: return tree.is_down())
	return tree


func _limbs() -> void:
	var tree: FallingTree = await _lying()
	var side: Vector3 = tree.way.cross(Vector3.UP)
	for i: int in 4:
		tree.strip_bundle(tree.bundles[i], side * (1.0 if i % 2 == 0 else -1.0))
	await _place(tree.point_at(tree.bundles[4].from) + side * 0.85)
	_crafts.fell()
	_crafts.woodcutter.stop()
	Input.action_press(&"use")
	await _wait(0.72)
	Input.action_release(&"use")
	await _wait(0.25)
	await _beside("98_limbing", tree.point_at(tree.bundles[4].from), tree.way, Vector3(3.6, 1.9, -2.6), 0.6)


func _piece() -> LogPiece:
	var tree: FallingTree = await _lying()
	for bundle: Dictionary in tree.bundles:
		if not bundle.gone:
			tree.strip_bundle(bundle, tree.way.cross(Vector3.UP) * (1.0 if randf() < 0.5 else -1.0))
	var pieces: Array[LogPiece] = []
	tree.log_ready.connect(func(piece: LogPiece) -> void: pieces.append(piece))
	while pieces.is_empty():
		tree.hew_across(0.1)
	tree.hew_across(0.08)
	return pieces[0]


func _log() -> void:
	var piece: LogPiece = await _piece()
	await _place(piece.end() + piece.global_basis.y.cross(Vector3.UP) * 1.0)
	_crafts.fell()
	_crafts.woodcutter.stop()
	await _wait(0.6)
	await _beside("99_cut_to_length", piece.end(), piece.global_basis.y * Vector3(1, 0, 1), Vector3(3.0, 1.7, 2.2), 0.4)


func _haul() -> void:
	var piece: LogPiece = await _piece()
	await _place(piece.butt() - piece.global_basis.y * 0.9)
	var haul := Hauling.new()
	haul.piece = piece
	_player.take_up(haul)
	var to: Vector3 = _crafts.chute.mouth() - _player.global_position
	_rig.set("yaw", atan2(-to.x, -to.z))
	Input.action_press(&"move_forward")
	for i: int in 5:
		Input.action_press(&"use")
		await _wait(0.1)
		Input.action_release(&"use")
		await _wait(0.65)
	await _beside("100_on_the_hook", _player.global_position, to.normalized(), Vector3(3.4, 1.7, 2.4), 0.6)


func _chute() -> void:
	var piece: LogPiece = await _piece()
	await _place(_crafts.chute.mouth() + Vector3(1.6, 0, 1.0))
	_crafts.chute.launch(piece)
	await _wait(4.6)
	var at: Vector3 = piece.butt()
	await _seen_from("101_the_chute", at + Vector3(5.5, 1.2, -7.0), at + Vector3(0, 0.5, 3.0))


# --- Rock ---------------------------------------------------------------------------

func _quarry() -> void:
	var door: Vector2 = RockYard.door()
	await _place(Vector3(door.x + 1.0, 0, door.y - 1.0))
	await _seen_from("102_the_rocks", _at(door + Vector2(5.5, -7.0)) + Vector3.UP * 2.6, _at(RockYard.MIDDLE) + Vector3.UP * 1.0)


func _at_rock(rock: WorkRock, spot: WorkRock.Spot) -> void:
	await _place(rock.global_position + rock.global_basis.z * (rock.half.z + 1.0))
	_crafts.dig()
	_crafts.quarrywoman.stop()
	var camera: Camera3D = _rig.get_node("Arm/Camera")
	for i: int in 8:
		var ahead: Vector3 = -camera.global_basis.z
		var way: Vector3 = rock.to_global(spot.at) - camera.global_position
		_rig.set("yaw", float(_rig.get("yaw")) + wrapf(atan2(-way.x, -way.z) - atan2(-ahead.x, -ahead.z), -PI, PI))
		_rig.set("pitch", clampf(float(_rig.get("pitch")) + atan2(way.y, Vector2(way.x, way.z).length()) - asin(clampf(ahead.y, -1.0, 1.0)), -1.1, 0.9))
		_rig.call("snap")
		await get_tree().process_frame
	await _wait(0.4)


func _crack() -> void:
	var rock: SplitRock = _crafts.quarry.split_rock
	await _at_rock(rock, rock.spots[1])
	for spot: WorkRock.Spot in rock.spots:
		spot.known = 1.0
	Input.action_press(&"aim")
	await _wait(1.0)
	await _save("103_reading_the_rock")


func _strike(seconds: float) -> void:
	Input.action_press(&"use")
	await _wait(0.72)
	Input.action_release(&"use")
	await _wait(seconds)


func _pickaxe() -> void:
	var rock: SplitRock = _crafts.quarry.split_rock
	rock.strike(rock.spots[0], 1.6, true)
	rock.strike(rock.spots[2], 1.0, true)
	await _at_rock(rock, rock.spots[1])
	await _strike(0.22)
	await _beside("104_pickaxe", rock.global_position, rock.global_basis.z, Vector3(2.7, 1.7, 2.2), 0.5)


func _wedges() -> void:
	var rock: SplitRock = _crafts.quarry.split_rock
	for i: int in 3:
		rock.strike(rock.spots[i], 3.0, true)
	rock.use_hands()
	rock.strike(rock.spots[0], 1.0, true)
	await _at_rock(rock, rock.spots[1])
	Input.action_press(&"use")
	await _wait(0.72)
	await _beside("105_wedges", rock.global_position, rock.global_basis.z, Vector3(2.2, 1.75, 2.4), 0.7)


func _apart() -> void:
	var rock: SplitRock = _crafts.quarry.split_rock
	while rock.state == SplitRock.State.WEDGES:
		for i: int in 3:
			rock.strike(rock.spots[i], 1.0, true)
	await _place(rock.global_position + rock.global_basis.z * 4.0)
	await _wait(1.5)
	await _beside("106_it_splits", rock.global_position, rock.global_basis.z, Vector3(-1.6, 2.0, 5.0), 0.3)
	await _wait(1.5)
	await _beside("107_the_way_is_open", rock.global_position, rock.global_basis.z, Vector3(0.4, 1.8, 5.0), 0.3)


func _knock() -> void:
	var cleft: CrystalCleft = _crafts.quarry.cleft
	await _at_rock(cleft, cleft.hollow)
	Input.action_press(&"aim")
	await _wait(0.8)
	await _beside("108_knocking", cleft.global_position, cleft.global_basis.z, Vector3(1.9, 1.7, 2.6), 0.4)


## Cracks and quartz from close.
func _stone() -> void:
	var rock: SplitRock = _crafts.quarry.split_rock
	rock.strike(rock.spots[1], 1.6, true)
	await _place(rock.global_position + rock.global_basis.z * 5.0)
	var at: Vector3 = rock.to_global(rock.spots[1].at)
	await _seen_from("111_the_cracks", at + rock.global_basis * Vector3(0.5, 0.25, 1.5), at)
	var cleft: CrystalCleft = _crafts.quarry.cleft
	await _place(cleft.global_position + cleft.global_basis.z * 4.0 + cleft.global_basis.x * 2.0)
	at = cleft.to_global(cleft.spots[0].at)
	await _seen_from("112_the_vein", at + cleft.global_basis * Vector3(0.5, 0.2, 1.3), at)


func _crystals() -> void:
	var cleft: CrystalCleft = _crafts.quarry.cleft
	while cleft.state == CrystalCleft.State.CLOSED:
		cleft.strike(cleft.hollow, 1.0, true)
	await _wait(0.5)
	await _at_rock(cleft, cleft.spots[1])
	await _wait(0.6)
	await _save("109_the_cleft")
	_player.put_away()
	await _place(cleft.global_position + cleft.global_basis.z * 4.0 + cleft.global_basis.x)
	var at: Vector3 = cleft.to_global(cleft.hollow.at)
	await _seen_from("110_crystals", at + cleft.global_basis.z * 0.9 + Vector3(0.25, 0.25, 0), at)
	await _seen_from("110b_into_the_cleft", at + cleft.global_basis.z * 0.30 + Vector3(-0.15, 0.10, 0), at - cleft.global_basis.z * 0.3 + Vector3(0.05, -0.08, 0))


func _face() -> void:
	for who: CraftTeacher in [_crafts.woodcutter, _crafts.quarrywoman]:
		await _place(who.global_position - who.global_basis.z * 3.0)
		await _wait(1.6)
		var ahead: Vector3 = -who.figure.global_basis.z
		await _seen_from("111_" + ("woodcutter" if who == _crafts.woodcutter else "quarrywoman"), who.global_position + ahead * 1.5 + Vector3(0.3, 1.65, 0), who.global_position + Vector3.UP * 1.45)


# --- Schwingen ----------------------------------------------------------------------

func _bout() -> Wrestling:
	var middle: Vector3 = _at(WrestlingRing.MIDDLE)
	await _place(middle + Vector3(0, 0, -2.5))
	_crafts.swing()
	_crafts.wrestler.stop()
	_rig.set("yaw", PI)
	_rig.set("pitch", -0.2)
	_rig.call("snap")
	_rig.set("pitch", -0.22)
	var bout := _player.skill as Wrestling
	await _until(func() -> bool: return bout.state == Wrestling.State.HOLD)
	return bout


func _swing_grip() -> void:
	var bout: Wrestling = await _bout()
	await _wait(0.8)
	await _save("112_grip")
	var middle: Vector3 = _at(WrestlingRing.MIDDLE)
	await _seen_from("113_grip_from_the_side", middle + Vector3(2.9, 1.4, -0.4), middle + Vector3.UP * 0.85)
	await _seen_from("114_the_ring", middle + Vector3(8.0, 3.6, -7.0), middle)
	bout.wins = 0


func _swing_throw() -> void:
	for won: bool in [true, false]:
		var bout: Wrestling = await _bout()
		var way := Vector3(0.75, 0, 0.55)
		bout.call("_start_throw", won, way)
		var middle: Vector3 = _at(WrestlingRing.MIDDLE)
		var eye: Vector3 = middle + Vector3(-3.4, 1.5, -1.6) if won else middle + Vector3(3.6, 1.5, -1.4)
		var who: String = "won" if won else "lost"
		for moment: Array in [[0.30, "a_flies"], [0.75, "b_lies"], [1.35, "c_rises"], [1.75, "d_dust"]]:
			await _wait(moment[0])
			await _seen_from("115_%s_%s" % [who, moment[1]], eye, middle + Vector3.UP * 0.6)


# --- Helpers --------------------------------------------------------------------------

func _at(at: Vector2) -> Vector3:
	return TerrainShape.shared().on_ground(at)


func _ground_at(x: float, z: float) -> float:
	return TerrainShape.shared().height_at(x, z)


func _place(at: Vector3) -> void:
	for action: StringName in [&"use", &"aim", &"interact", &"move_forward"]:
		Input.action_release(action)
	_player.put_away()
	_player.moves.stop()
	_player.velocity = Vector3.ZERO
	_player.global_position = _at(Vector2(at.x, at.z)) + Vector3.UP * 0.05
	await _wait(0.2)


## offset: aside, up, ahead of a point, seen along a direction.
func _beside(id: String, at: Vector3, along: Vector3, offset: Vector3, look_up: float) -> void:
	along = along.normalized()
	var eye: Vector3 = at + along.cross(Vector3.UP) * offset.x + along * offset.z
	eye.y = _ground_at(eye.x, eye.z) + offset.y
	await _seen_from(id, eye, at + Vector3.UP * look_up)


func _seen_from(id: String, eye: Vector3, target: Vector3) -> void:
	_eye.global_position = eye
	_eye.look_at(target)
	_eye.make_current()
	await get_tree().process_frame
	await _save(id)
	(_rig.get_node("Arm/Camera") as Camera3D).make_current()


func _own_view(id: String, seconds: float) -> void:
	var to: Vector3 = _towards_stake(_player.global_position)
	_rig.set("yaw", atan2(-to.x, -to.z))
	_rig.set("pitch", 0.12)
	_rig.call("snap")
	await _wait(seconds)
	await _save(id)


func _save(id: String) -> void:
	await RenderingServer.frame_post_draw
	var path: String = output_folder.path_join(id + ".png")
	print(path, "  ", "OK" if get_viewport().get_texture().get_image().save_png(path) == OK else "FAILED")


func _until(done: Callable) -> void:
	var frames: int = 1500
	while frames > 0 and not done.call():
		await get_tree().process_frame
		frames -= 1


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


## Left and come back: the same trunk, log and rock before and after.
func _back() -> void:
	var piece: LogPiece = await _piece()
	var rock: SplitRock = _crafts.quarry.split_rock
	for hit: int in 40:
		if rock.state == SplitRock.State.HOLES:
			rock.use_hands()
		if rock.state in [SplitRock.State.CRACK, SplitRock.State.WEDGES]:
			rock.strike(rock.spots[hit % 3], 1.0, true)
	var log_at: Vector3 = piece.end()
	var along: Vector3 = piece.global_basis.y * Vector3(1, 0, 1)
	var door: Vector2 = RockYard.door()
	await _wait(5.0)
	for times: String in ["a_before", "b_after"]:
		await _place(log_at + along.cross(Vector3.UP) * 2.5)
		await _beside("112%s_log" % times, log_at, along, Vector3(4.5, 2.6, 3.4), 0.4)
		await _place(Vector3(door.x - 3.0, 0, door.y))
		await _seen_from("113%s_rock" % times, _at(door) + Vector3(0.6, 2.0, -1.0), rock.global_position)
		if times == "a_before":
			_world.queue_free()
			await _wait(0.2)
			_open_world()
			rock = _crafts.quarry.split_rock
			await _wait(2.0)
