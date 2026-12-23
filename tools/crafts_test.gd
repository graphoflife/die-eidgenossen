extends Node
## Open one of the crafts_test scenes and press F6. The player tries the crafts
## of the test world by itself: good work must succeed, bad work must not, and
## nobody is ever stuck. One part for each scene, at the same time if you like.

@export_enum("felling", "logs", "kinds", "stay", "rock", "swing") var part: String = "felling"

const TIME_SCALE: float = 2.5

var _player: Player
var _rig: Node3D
var _crafts: CraftsGround
var _failures: int = 0
var _world: Node


func _ready() -> void:
	_open_world()
	Engine.time_scale = TIME_SCALE
	Engine.physics_ticks_per_second = int(60 * TIME_SCALE)
	Engine.max_physics_steps_per_frame = 30
	await _wait(1.0)
	await call("_" + part)
	print("crafts test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _open_world() -> void:
	_world = (load("res://scenes/dev_world.tscn") as PackedScene).instantiate()
	add_child(_world)
	_player = _world.get_node("Player")
	_rig = _player.get_node("CameraRig")
	_crafts = _world.find_children("*", "CraftsGround", true, false)[0]


func _leave_and_come_back() -> void:
	_world.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_open_world()
	await _until(func() -> bool: return _trees_here().all(func(it: FallingTree) -> bool: return it.state in [FallingTree.State.STANDING, FallingTree.State.LYING]), 10.0)
	await _wait(0.5)


# --- Felling ------------------------------------------------------------------------

func _felling() -> void:
	var trees: Array[StandingTrees.One] = _good_trees()
	_check("trees stand around the clearing", trees.size() >= 5, "%d" % trees.size())
	await _test_not_allowed()
	if trees.size() < 3:
		return
	await _test_well_cut(trees[0])
	await _test_no_notch(trees[1])
	await _test_under_the_tree(trees[2])
	await _test_hung()


## Trees from which the stake can be hit, the best distance first.
func _good_trees() -> Array[StandingTrees.One]:
	var stake: Vector3 = _stake()
	var found: Array[StandingTrees.One] = []
	for tree: StandingTrees.One in StandingTrees.around(stake, 14.0):
		var far: float = _flat(tree.foot(), stake)
		if far > 6.0 and far < tree.height() * 0.9 and tree.height() > 9.0 and FallingTree.lean_of(tree.place).length() < 0.6:
			found.append(tree)
	found.sort_custom(func(a: StandingTrees.One, b: StandingTrees.One) -> bool: return FallingTree.lean_of(a.place).length() < FallingTree.lean_of(b.place).length())
	return found


func _test_not_allowed() -> void:
	var wild: StandingTrees.One = null
	for tree: StandingTrees.One in StandingTrees.around(Vector3(-200, 0, -200), 60.0):
		wild = tree
	if wild == null:
		return
	await _place(wild.foot() + Vector3(0, 0, 1.2))
	_crafts.fell()
	await _blow(true)
	_check("a tree without permission stays", get_tree().get_nodes_in_group(FallingTree.GROUP).is_empty(), "")
	_player.put_away()


func _test_well_cut(tree: StandingTrees.One) -> void:
	var foot: Vector3 = tree.foot()
	var goal: Vector3 = (_stake() - foot) * Vector3(1, 0, 1)
	goal = goal.normalized()
	var before: int = StandingTrees.around(foot, 0.5).size()
	await _place(foot + goal * 1.2)
	_crafts.fell()
	var skill := _player.skill as Felling
	var result: Array[float] = []
	skill.felled.connect(func(_tree: FallingTree, miss: float) -> void: result.append(miss))
	var blows: int = 0
	while (skill.tree == null or skill.tree.notch == null or skill.tree.notch.depth < 0.27) and blows < 30:
		await _blow(true)
		blows += 1
	_check("a notch needs a handful of good blows", blows > 3 and blows < 12, "%d" % blows)
	_check("the tree has left the forest", before == 1 and StandingTrees.around(foot, 0.5).is_empty(), "")
	await _place(foot - goal * 1.2)
	while skill.tree.state == FallingTree.State.STANDING and blows < 60:
		await _blow(true)
		blows += 1
	var turned: float = rad_to_deg(skill.tree.way.angle_to(goal))
	await _run_away(goal)
	await _until(func() -> bool: return not result.is_empty(), 14.0)
	_check("a well cut tree falls where it should", turned < 14.0 and result.size() == 1 and result[0] < 2.2, "%.0f degrees off, %.1f m beside the stake, %d blows" % [turned, result[0] if not result.is_empty() else -1.0, blows])
	_check("nobody was hit", _survived() and not skill.get("_caught") and not skill.get("_brushed"), "stamina %.2f" % (_player.get_node("Survival") as Survival).stamina)
	await _test_walk_free("beside the tree")


## Only from one side: it splits early and goes where it wants.
func _test_no_notch(tree: StandingTrees.One) -> void:
	var foot: Vector3 = tree.foot()
	var goal: Vector3 = ((_stake() - foot) * Vector3(1, 0, 1)).normalized()
	# A scratch in front, then everything from behind and from the side.
	await _place(foot + goal * 1.2)
	_crafts.fell()
	var skill := _player.skill as Felling
	await _blow(true)
	var blows: int = 1
	var side: Vector3 = goal.cross(Vector3.UP)
	while skill.tree.state == FallingTree.State.STANDING and blows < 60:
		if blows == 1:
			await _place(foot + side * 1.2)
		if blows == 5:
			await _place(foot - goal * 1.2)
		await _blow(blows % 3 > 0)
		blows += 1
	var turned: float = rad_to_deg(skill.tree.way.angle_to(goal))
	await _run_away(skill.tree.way)
	await _until(func() -> bool: return skill.tree.is_down(), 16.0)
	_check("a badly cut tree does not", turned > 14.0 and skill.tree.is_down(), "%.0f degrees off after %d blows" % [turned, blows])


## Stays right under it: a scare, never the end.
func _test_under_the_tree(tree: StandingTrees.One) -> void:
	var foot: Vector3 = tree.foot()
	var goal: Vector3 = ((_stake() - foot) * Vector3(1, 0, 1)).normalized()
	await _place(foot + goal * 1.2)
	_crafts.fell()
	var skill := _player.skill as Felling
	var hits: Array[bool] = []
	skill.hit_by_tree.connect(func() -> void: hits.append(true))
	for i: int in 6:
		await _blow(true)
	await _place(foot - goal * 1.2)
	while skill.tree.state == FallingTree.State.STANDING:
		await _blow(true)
	await _place(foot + skill.tree.way * 6.0)
	await _until(func() -> bool: return skill.tree.is_down(), 16.0)
	_check("who stands under the tree is hit", hits.size() == 1, "%d hits, caught %d times by a neighbour, stood %.1f m along and %.1f m aside" % [hits.size(), skill.tree.catches, (_player.global_position - foot).dot(skill.tree.way), absf((_player.global_position - foot).cross(skill.tree.way).y)])
	await _test_walk_free("after the hit")


func _test_hung() -> void:
	# Aim one tree at another. Its own lean can make it miss, then the next pair.
	var missed: int = 0
	for tree: StandingTrees.One in StandingTrees.around(_stake(), 24.0):
		for other: StandingTrees.One in StandingTrees.around(tree.foot(), 8.0):
			var to: Vector3 = (other.foot() - tree.foot()) * Vector3(1, 0, 1)
			if to.length() < 4.0 or tree.height() < 9.0 or other.height() < 9.0:
				continue
			var falling := FallingTree.new(tree)
			_player.get_parent().add_child(falling)
			await _place(tree.foot() - to.normalized() * 6.0)
			for i: int in 40:
				if falling.state != FallingTree.State.STANDING:
					break
				falling.hew(to.normalized() * (1.0 if i < 6 else -1.0), 0.05)
				await get_tree().physics_frame
			await _until(func() -> bool: return falling.is_down(), 30.0)
			if falling.catches == 0 and falling.is_down() and missed < 5:
				missed += 1
				break
			_check("a tree that gets caught comes down in the end", falling.catches > 0 and falling.is_down(), "caught %d times, %d missed before" % [falling.catches, missed])
			return


func _run_away(way: Vector3) -> void:
	var out: Vector3 = way.rotated(Vector3.UP, deg_to_rad(138.0))
	_rig.set("yaw", atan2(-out.x, -out.z))
	Input.action_press(&"move_forward")
	Input.action_press(&"run")
	await _wait(2.0)
	_release()


func _test_walk_free(where: String) -> void:
	await _wait(1.5)
	var from: Vector3 = _player.global_position
	var farthest: float = 0.0
	for k: int in 4:
		_rig.set("yaw", k * PI * 0.5)
		Input.action_press(&"move_forward")
		await _wait(1.2)
		farthest = maxf(farthest, _flat(_player.global_position, from))
	_release()
	var above: float = _player.global_position.y - TerrainShape.shared().height_at(_player.global_position.x, _player.global_position.z)
	_check("free to walk " + where, farthest > 1.2 and above > -0.3 and not _player.rooted, "%.1f m, %.2f m above the ground" % [farthest, above])


# --- All kinds of trees --------------------------------------------------------------

## The axe takes a tree of the forest apart by its mesh. That must work for
## every kind anybody adds.
func _kinds() -> void:
	var at: Vector3 = TerrainShape.shared().on_ground(Vector2(_stake().x, _stake().z))
	for kind: String in TreeKinds.KINDS:
		if kind in StandingTrees.NOT_FOR_THE_AXE:
			continue
		var tree := StandingTrees.One.new()
		tree.kind = kind
		tree.place = Transform3D(Basis.IDENTITY, at)
		tree.custom = Color(1, 1, 0.5, TreeKinds.KINDS[kind][1])
		var ready_made: PreparedTree = PreparedTree.take(tree)
		var thick: float = ready_made.trunk.radius_at(ready_made.split)
		var tall: float = ready_made.trunk.top()
		var falling := FallingTree.new(tree)
		_player.get_parent().add_child(falling)
		for i: int in 60:
			if falling.state == FallingTree.State.STANDING:
				falling.hew(Vector3.RIGHT * (1.0 if i < 6 else -1.0), 0.08)
		await _until(func() -> bool: return falling.is_down(), 25.0)
		# Every bough that was on the standing tree is on the lying one.
		var left: int = ready_made.boughs.on_tree().size()
		var hanging: int = 0
		for bundle: Dictionary in falling.bundles:
			hanging += ready_made.boughs.between(bundle.from, bundle.to).size()
		var logs: Array[LogPiece] = []
		falling.log_ready.connect(func(piece: LogPiece) -> void: logs.append(piece))
		for bundle: Dictionary in falling.bundles:
			falling.strip_bundle(bundle, falling.way.cross(Vector3.UP))
		for i: int in 40:
			if falling.is_down() and logs.is_empty() and not is_nan(falling.next_mark()):
				falling.hew_across(0.2)
		await _wait(0.8)
		var good: bool = thick > 0.08 and thick < 0.75 and tall > 0.3 * tree.height() and tall < 1.2 * tree.height()
		_check(kind, good and falling.is_down() and hanging == left, "%.2f m thick, trunk %.1f of %.1f m, %d of %d boughs in %d bundles, %d log" % [
				thick * 2.0, tall, tree.height(), hanging, ready_made.boughs.list.size(), falling.bundles.size(), logs.size()])
		falling.queue_free()
		await get_tree().process_frame


# --- Work that stays ------------------------------------------------------------------

func _trees_here() -> Array[FallingTree]:
	var found: Array[FallingTree] = []
	for one: Node in get_tree().get_nodes_in_group(FallingTree.GROUP):
		if not one.is_queued_for_deletion():
			found.append(one as FallingTree)
	return found


func _tree_at(foot: Vector3) -> FallingTree:
	for one: FallingTree in _trees_here():
		if one.foot().distance_to(foot) < 0.05:
			return one
	return null


## Only cut into; just falling; lying, half limbed, one log off.
func _stay() -> void:
	var trees: Array[StandingTrees.One] = _good_trees()
	_check("trees for the test", trees.size() >= 3, "%d" % trees.size())
	if trees.size() < 3:
		return
	var feet: Array[Vector3] = []
	for i: int in 3:
		feet.append(trees[i].foot())
		var falling := FallingTree.new(trees[i])
		_player.get_parent().add_child(falling)
		for k: int in 60:
			if falling.state == FallingTree.State.STANDING and (i > 0 or k < 5):
				falling.hew(Vector3.RIGHT * (1.0 if k < 6 else -1.0), 0.05)
		if i == 2:
			await _until(func() -> bool: return falling.is_down(), 25.0)
	var lying: FallingTree = _tree_at(feet[2])
	for k: int in 5:
		lying.strip_bundle(lying.bundles[k], lying.way.cross(Vector3.UP))
	for k: int in 40:
		if get_tree().get_nodes_in_group(LogPiece.GROUP).is_empty():
			lying.hew_across(0.2)
	lying.hew_across(0.08)
	_split_and_open()
	await _wait(5.0)
	var piece: LogPiece = get_tree().get_nodes_in_group(LogPiece.GROUP)[0]
	piece.lay(piece.butt() + Vector3(1.5, 0.3, 0), piece.end() + Vector3(1.5, 0.3, 0))
	var wanted: Array = [_tree_at(feet[0]).holds(), lying.tip(), lying.next_mark(), piece.global_transform]
	for visit: int in 2:
		await _leave_and_come_back()
		var times: String = ["once", "twice"][visit]
		var cut: FallingTree = _tree_at(feet[0])
		_check("%s: a tree cut into still stands" % times, cut != null and cut.state == FallingTree.State.STANDING and is_equal_approx(cut.holds(), wanted[0]), "")
		var fell: FallingTree = _tree_at(feet[1])
		_check("%s: a tree that was falling lies there" % times, fell != null and fell.is_down() and fell.bundles.size() > 3, "")
		lying = _tree_at(feet[2])
		var gone: int = lying.bundles.filter(func(it: Dictionary) -> bool: return it.gone).size() if lying != null else -1
		_check("%s: the limbed trunk lies as before" % times, gone == 5 and lying.tip().distance_to(wanted[1]) < 0.05 and is_equal_approx(lying.next_mark(), wanted[2]), "%d bundles off" % gone)
		var logs: Array[Node] = get_tree().get_nodes_in_group(LogPiece.GROUP)
		_check("%s: the log lies where it was" % times, logs.size() == 1 and (logs[0] as LogPiece).global_position.distance_to((wanted[3] as Transform3D).origin) < 0.02, "%d" % logs.size())
		var twins: int = 0
		for foot: Vector3 in feet:
			twins += StandingTrees.around(foot, 0.3).size()
		_check("%s: the forest did not plant them again" % times, twins == 0, "%d" % twins)
		var rock: SplitRock = _crafts.quarry.split_rock
		var cleft: CrystalCleft = _crafts.quarry.cleft
		_check("%s: the rock is still split" % times, rock.state == SplitRock.State.OPEN, "")
		_check("%s: the crystals are as they were left" % times, cleft.state == CrystalCleft.State.OPEN and cleft.whole == 1 and cleft.offer() != "" and cleft.spots.filter(func(it: WorkRock.Spot) -> bool: return it.open).size() == 1, "%d taken" % cleft.whole)
	await _walk_through_rock()
	WorldTime.year += 300
	await _leave_and_come_back()
	_check("another time knows nothing of it", _trees_here().is_empty() and _crafts.quarry.split_rock.state == SplitRock.State.CRACK, "")
	WorldTime.year -= 300


## The rock split; of the crystals one taken, one loose, one broken, one left.
func _split_and_open() -> void:
	var rock: SplitRock = _crafts.quarry.split_rock
	for hit: int in 40:
		if rock.state == SplitRock.State.HOLES:
			rock.use_hands()
		if rock.state in [SplitRock.State.CRACK, SplitRock.State.WEDGES]:
			rock.strike(rock.spots[hit % 3], 1.0, true)
	var cleft: CrystalCleft = _crafts.quarry.cleft
	while cleft.state == CrystalCleft.State.CLOSED:
		cleft.strike(cleft.hollow, 1.0, true)
	for i: int in 2:
		for hit: int in 5:
			if cleft.spots[i].open:
				cleft.strike(cleft.spots[i], 0.3, true)
	cleft.use_hands()
	cleft.strike(cleft.spots[2], 1.0, true)


func _walk_through_rock() -> void:
	var door: Vector2 = RockYard.door()
	await _place(Vector3(door.x, 0, door.y))
	_rig.set("yaw", PI)
	Input.action_press(&"move_forward")
	await _wait(5.0)
	_release()
	_check("the way through the split rock is open", _player.global_position.z > RockYard.MIDDLE.y - 3.0, "%.1f" % (_player.global_position.z - RockYard.MIDDLE.y))


# --- Logs ---------------------------------------------------------------------------

func _logs() -> void:
	var tree: StandingTrees.One = null
	for one: StandingTrees.One in _good_trees():
		if tree == null or one.foot().distance_to(_crafts.chute.mouth()) < tree.foot().distance_to(_crafts.chute.mouth()):
			tree = one
	_check("a tree stands near the chute", tree != null, "")
	if tree == null:
		return
	var foot: Vector3 = tree.foot()
	var goal: Vector3 = ((_stake() - foot) * Vector3(1, 0, 1)).normalized()
	_crafts.fell()
	var falling := FallingTree.new(tree)
	_player.get_parent().add_child(falling)
	for i: int in 60:
		if falling.state == FallingTree.State.STANDING:
			falling.hew(goal * (1.0 if i < 6 else -1.0), 0.05)
	await _until(func() -> bool: return falling.is_down(), 20.0)
	# Along the trunk, bough after bough.
	var blows: int = 0
	var side: Vector3 = falling.way.cross(Vector3.UP)
	while not falling.is_bare() and blows < 40:
		var next: Dictionary = falling.bundles.filter(func(it: Dictionary) -> bool: return not it.gone)[0]
		await _place(falling.point_at((next.from + next.to) * 0.5) + side * 0.85)
		await _blow(true)
		blows += 1
	_check("the trunk can be limbed", falling.is_bare(), "%d blows" % blows)
	var logs: Array[LogPiece] = []
	falling.log_ready.connect(func(piece: LogPiece) -> void: logs.append(piece))
	while logs.is_empty() and blows < 80:
		await _place(falling.point_at(falling.next_mark()) + side * 0.85)
		await _blow(true)
		blows += 1
	_check("a log is cut off", logs.size() == 1 and absf(logs[0].length - 4.0) < 0.3, "%d blows, %.1f m" % [blows, logs[0].length if not logs.is_empty() else 0.0])
	if logs.is_empty():
		return
	var piece: LogPiece = logs[0]
	await _place(piece.butt() - piece.global_basis.y * 0.9)
	await _wait(0.4)
	await _tap(&"interact")
	await _wait(0.6)
	var haul := _player.skill as Hauling
	_check("the hook takes the log", haul != null and haul.hooked, "")
	if haul == null:
		return
	var arrived: Array[LogPiece] = []
	_crafts.chute.arrived.connect(func(it: LogPiece) -> void: arrived.append(it))
	var seconds: float = 0.0
	Input.action_press(&"move_forward")
	while _player.skill == haul and seconds < 80.0:
		var to: Vector3 = _crafts.chute.mouth() - _player.global_position
		_rig.set("yaw", atan2(-to.x, -to.z))
		if to.length() < 1.6:
			await _tap(&"interact")
		await _tap(&"use")
		await _wait(0.7)
		seconds += 0.8
	_release()
	_check("the log reaches the chute", _player.skill is Felling, "after %.0f s, %.1f m away" % [seconds, _crafts.chute.mouth().distance_to(_player.global_position)])
	var fastest: Array[float] = [0.0]
	await _until(func() -> bool:
		fastest[0] = maxf(fastest[0], _crafts.chute.speed)
		return not arrived.is_empty(), 60.0)
	_check("it shoots down and lies on the pile", arrived.size() == 1 and _flat(piece.global_position, _shape_at(CraftsShape.LANDING)) < 6.0 and fastest[0] > 4.0, "up to %.1f m/s" % fastest[0])
	# Whoever stands in the chute is thrown out of it.
	var second := piece
	_crafts.chute.launch(second)
	await _place(_shape_at(CraftsShape.CHUTE[3]))
	await _until(func() -> bool: return _crafts.chute.is_free(), 40.0)
	var beside: float = CraftsShape.chute_distance(Vector2(_player.global_position.x, _player.global_position.z))
	_check("nobody stays in the chute", beside > 0.9, "%.1f m beside it" % beside)
	await _test_walk_free("beside the chute")


# --- Rock ---------------------------------------------------------------------------

func _rock() -> void:
	var rock: SplitRock = _crafts.quarry.split_rock
	var cleft: CrystalCleft = _crafts.quarry.cleft
	_check("the way in is closed", not await _walks_through(), "")
	await _place(_front(rock, 1.0))
	_crafts.dig()
	# A wrong crack: nothing opens, and a loose stone comes down.
	await _look_at(rock, rock.spots[3])
	await _wait(0.3)
	await _blow(true)
	await _wait(2.0)
	_check("a crack that is only skin does not open", rock.spots[3].depth == 0.0 and rock.get("_loose").size() == 1, "")
	var blows: int = 0
	for i: int in 3:
		while rock.spots[i].depth < 1.0 and blows < 30:
			await _place(_front(rock, 1.0))
			await _look_at(rock, rock.spots[i])
			await _wait(0.3)
			await _blow(true)
			blows += 1
	_check("the true crack takes three holes", rock.state == SplitRock.State.HOLES, "%d blows" % blows)
	await _tap(&"interact")
	_check("the wedges are set", rock.state == SplitRock.State.WEDGES, "")
	# One alone jumps out again, sooner or later by the force of the blows.
	var jumped: bool = false
	var alone: int = 0
	while not jumped and alone < 6:
		await _look_at(rock, rock.spots[0])
		await _wait(0.3)
		var deep: float = rock.spots[0].depth
		await _blow(true)
		jumped = rock.spots[0].depth < deep
		alone += 1
	_check("a wedge driven alone jumps out", jumped and rock.state == SplitRock.State.WEDGES, "after %d blows" % alone)
	blows = 0
	while rock.state == SplitRock.State.WEDGES and blows < 40:
		var least: int = 0
		for i: int in 3:
			if rock.spots[i].depth < rock.spots[least].depth:
				least = i
		await _place(_front(rock, 1.0))
		await _look_at(rock, rock.spots[least])
		await _wait(0.3)
		await _blow(true)
		blows += 1
	await _until(func() -> bool: return rock.state == SplitRock.State.OPEN, 6.0)
	_check("driven evenly they split the rock", rock.state == SplitRock.State.OPEN, "%d blows" % blows)
	_check("the way in is open", await _walks_through(), "")
	# The band of quartz: knock, open, and take the crystals with a light hand.
	var deaf: int = 0
	for spot: WorkRock.Spot in cleft.spots:
		deaf += 1 if cleft.knock(spot) < 0.5 else 0
	_check("only one place sounds hollow", deaf == cleft.spots.size() - 1, "")
	blows = 0
	while cleft.state == CrystalCleft.State.CLOSED and blows < 12:
		await _place(_front(cleft, 1.0) + cleft.global_basis.x * cleft.hollow.at.x)
		await _look_at(cleft, cleft.hollow)
		await _wait(0.3)
		await _blow(true)
		blows += 1
	_check("the hollow opens", cleft.state == CrystalCleft.State.OPEN, "%d blows" % blows)
	await _look_at(cleft, cleft.spots[0])
	await _wait(0.3)
	await _blow(true)
	_check("a hard blow breaks a crystal", not cleft.spots[0].open and cleft.whole == 0, "")
	blows = 0
	while cleft.state == CrystalCleft.State.OPEN and blows < 40:
		for spot: WorkRock.Spot in cleft.spots:
			if spot.open:
				await _look_at(cleft, spot)
				break
		await _wait(0.3)
		await _blow(false)
		if cleft.offer() != "":
			await _tap(&"interact")
		blows += 1
	_check("a light hand takes the others whole", cleft.whole == 3, "%d with %d taps" % [cleft.whole, blows])
	await _place(_front(cleft, 2.0))
	await _test_walk_free("in the hollow")


func _front(rock: WorkRock, away: float) -> Vector3:
	return rock.global_position + rock.global_basis.z * (rock.half.z + away)


## Turns the view, not the body. The camera looks over the shoulder, so its
## own direction is corrected a few times.
func _look_at(rock: WorkRock, spot: WorkRock.Spot) -> void:
	var camera: Camera3D = _rig.get_node("Arm/Camera")
	for i: int in 8:
		var ahead: Vector3 = -camera.global_basis.z
		var way: Vector3 = rock.to_global(spot.at) - camera.global_position
		_rig.set("yaw", float(_rig.get("yaw")) + wrapf(atan2(-way.x, -way.z) - atan2(-ahead.x, -ahead.z), -PI, PI))
		_rig.set("pitch", clampf(float(_rig.get("pitch")) + atan2(way.y, Vector2(way.x, way.z).length()) - asin(clampf(ahead.y, -1.0, 1.0)), -1.1, 0.9))
		_rig.call("snap")
		await get_tree().process_frame


## From the door straight south.
func _walks_through() -> bool:
	_player.put_away()
	var door: Vector2 = RockYard.door()
	await _place(Vector3(door.x, 0, door.y))
	_rig.set("yaw", PI)
	Input.action_press(&"move_forward")
	await _wait(5.0)
	_release()
	var through: bool = _player.global_position.z > RockYard.MIDDLE.y - 2.0
	_crafts.dig()
	return through


# --- Schwingen ----------------------------------------------------------------------

func _swing() -> void:
	await _place(_shape_at(WrestlingRing.MIDDLE + Vector2(0, -2.5)))
	_crafts.swing()
	var bout := _player.skill as Wrestling
	# Pull along with the weight, throw when it is out: that must win.
	bout.other.step_seconds = 1.55
	await _until(func() -> bool: return bout.state == Wrestling.State.HOLD, 6.0)
	var seconds: float = await _wrestle(bout, true)
	_check("pulling along with the weight wins", bout.wins == 1 and bout.losses == 0, "after %.1f s" % seconds)
	await _until(func() -> bool: return bout.state == Wrestling.State.HOLD, 10.0)
	_check("both stand up again", bout.state == Wrestling.State.HOLD and _upright(), "")
	seconds = await _wrestle(bout, true)
	_check("and once more", bout.wins == 2, "after %.1f s" % seconds)
	# Hammering the key without looking must lose.
	await _until(func() -> bool: return bout.state == Wrestling.State.HOLD, 10.0)
	seconds = await _wrestle(bout, false)
	_check("hammering the key loses", bout.losses == 1, "after %.1f s, stamina %.2f" % [seconds, (_player.get_node("Survival") as Survival).stamina])
	await _until(func() -> bool: return bout.state == Wrestling.State.HOLD, 10.0)
	_check("the loser stands again", _upright(), "")
	_player.put_away()
	await _wait(0.3)
	_check("both are free afterwards", not _crafts.wrestler.busy and _upright(), "")
	await _test_walk_free("in the ring")


func _upright() -> bool:
	var body: Node3D = _player.get_node("Body")
	return body.global_basis.y.y > 0.93 and body.position.length() < 0.2 and _crafts.wrestler.global_basis.y.y > 0.93


## Plays one round and gives its length.
func _wrestle(bout: Wrestling, well: bool) -> float:
	var before: int = bout.wins + bout.losses
	var seconds: float = 0.0
	while bout.wins + bout.losses == before and seconds < 60.0:
		_release()
		var throws: bool = false
		var way := Vector3.ZERO
		if well:
			if bout.other.tug != Vector3.ZERO:
				way = -bout.other.tug.normalized()
			elif bout.other.balance.length() > 0.2:
				way = bout.other.balance.normalized()
			throws = bout.other.balance.length() > bout.ripe_from + 0.03
		else:
			way = Vector3(sin(seconds * 9.0), 0, cos(seconds * 7.0))
			throws = int(seconds * 6.0) % 2 == 0
		_push_towards(way)
		if throws:
			await _tap(&"use")
		await _wait(0.08)
		seconds += 0.08
	_release()
	return seconds


## Moving keys for a direction on the land.
func _push_towards(way: Vector3) -> void:
	var stick: Vector3 = way.rotated(Vector3.UP, -float(_rig.get("yaw")))
	if stick.x > 0.05:
		Input.action_press(&"move_right", stick.x)
	elif stick.x < -0.05:
		Input.action_press(&"move_left", -stick.x)
	if stick.z > 0.05:
		Input.action_press(&"move_back", stick.z)
	elif stick.z < -0.05:
		Input.action_press(&"move_forward", -stick.z)


# --- Helpers --------------------------------------------------------------------------

func _stake() -> Vector3:
	return _shape_at(CraftsGround.STAKE)


func _shape_at(at: Vector2) -> Vector3:
	return TerrainShape.shared().on_ground(at)


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _survived() -> bool:
	return (_player.get_node("Survival") as Survival).stamina > 0.0


## One lift and one stroke; good = let go at the top.
func _blow(good: bool) -> void:
	Input.action_press(&"use")
	await _wait(0.72 if good else 0.25)
	Input.action_release(&"use")
	await _wait(0.50)


func _place(at: Vector3) -> void:
	_release()
	_player.moves.stop()
	_player.velocity = Vector3.ZERO
	_player.global_position = TerrainShape.shared().on_ground(Vector2(at.x, at.z), 0.05)
	_rig.call("snap")
	await _wait(0.3)


func _release() -> void:
	for action: StringName in [&"move_forward", &"move_back", &"move_left", &"move_right", &"run", &"use", &"aim", &"jump", &"interact"]:
		Input.action_release(action)


func _tap(action: StringName) -> void:
	await get_tree().process_frame
	Input.action_press(action)
	await get_tree().physics_frame
	await get_tree().process_frame
	Input.action_release(action)
	await get_tree().process_frame


func _until(done: Callable, longest: float) -> void:
	var left: float = longest
	while left > 0.0 and not done.call():
		await get_tree().physics_frame
		left -= 1.0 / 60.0


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(what: String, good: bool, details: String) -> void:
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, details])
	if not good:
		_failures += 1
