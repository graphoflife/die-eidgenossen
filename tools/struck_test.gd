extends Node
## Open tools/struck_test.tscn and press F6; also works with --headless. Does
## every tree fall and every rock burst, away from the one who strikes, and
## does it stay so when one comes back?

@export var place: StringName = &"entlebuch_1478"
## Most seconds from the last blow until the trunk lies still.
@export var longest_fall: float = 6.0

var _world: Node
var _player: Player
var _failures: int = 0


func _ready() -> void:
	Weather.auto_change = false
	DayClock.running = false
	Season.use(&"summer")
	await _open()
	await _kinds()
	await _weak_tools()
	_check("nobody aims at trees and rocks by themselves", HitFinder.spots(_player, _player.global_position, 30.0).all(func(it: HitSpot) -> bool: return it.living), "")
	await _rocks()
	await _come_back()
	_lost_meshes()
	print("struck test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _open() -> void:
	TerrainShape.use(place)
	_world = (load(Journey.scene_of(place)) as PackedScene).instantiate()
	add_child(_world)
	_player = _world.get_node("Player")
	await _wait(1.0)


func _forest() -> Node:
	return get_tree().get_nodes_in_group(Hit.GROUP).filter(func(it: Node) -> bool: return it.name == &"Forest")[0]


func _rock_node() -> Node:
	return get_tree().get_nodes_in_group(Hit.GROUP).filter(func(it: Node) -> bool: return it.name == &"Rocks")[0]


## Blows from the south at a tree until it falls. The struck tree and the number of blows.
func _fell(tree: StandingTrees.One, tool: StringName = &"axe", most: int = 12) -> Array:
	var hit: Hit = Hit.make(tool, 1.0, Vector3.FORWARD, tree.foot() + Vector3(0, 1, 0.3), _player)
	hit.key = tree
	var foot: Vector3 = tree.foot()
	_forest().call(&"take_hit", hit)
	var struck: StruckTree = _struck_at(foot)
	var blows: int = 1
	while struck.state == StruckTree.State.STANDS and blows < most:
		await _wait(0.35)
		Hit.strike(struck, tool, 1.0, Vector3.FORWARD, foot + Vector3(0, 1, 0.3), _player)
		blows += 1
	return [struck, blows]


func _struck_at(foot: Vector3) -> StruckTree:
	for one: StruckTree in get_tree().get_nodes_in_group(StruckTree.GROUP):
		if (one.get("_stand") as Transform3D).origin.distance_to(foot) < 0.05:
			return one
	return null


func _kinds() -> void:
	var half: float = TerrainShape.HALF * 0.9
	var done: Dictionary = {}
	for one: StandingTrees.One in StandingTrees.around(Vector3.ZERO, half, true):
		if done.has(one.kind) or one.height() < StruckTree.SAPLING and one.kind != "young":
			continue
		done[one.kind] = true
		var foot: Vector3 = one.foot()
		var result: Array = await _fell(one)
		var struck: StruckTree = result[0]
		var seconds: float = 0.0
		var goal: Array = [StruckTree.State.LIES, StruckTree.State.GONE]
		while not struck.state in goal and seconds < longest_fall:
			await _wait(0.1)
			seconds += 0.1
		var gone: bool = StandingTrees.around(foot, 0.05, true).is_empty()
		if struck.is_sapling():
			_check(one.kind, struck.state == StruckTree.State.GONE and result[1] == 1 and gone, "%.1f m high, %d blow, %.1f s" % [one.height(), result[1], seconds])
			continue
		var a: Vector3 = struck._point(struck._split)
		var b: Vector3 = struck._point(struck._top)
		var off: float = rad_to_deg(Vector2(b.x - a.x, b.z - a.z).angle_to(Vector2(0, -1)))
		var right: bool = struck.state == StruckTree.State.LIES and absf(off) < 10.0 and result[1] >= StruckTree.FEWEST and result[1] <= StruckTree.MOST and gone
		_check(one.kind, right, "%.0f m high, %.2f m thick, %d blows, down after %.1f s, %.0f degrees off" % [one.height(), StruckTree.radius_of(one) * 2.0, result[1], seconds, off])
		if done.size() == 3:
			await _cut_up(struck)


func _cut_up(struck: StruckTree) -> void:
	var at: Vector3 = struck._point(struck._split)
	for i: int in 2:
		Hit.strike(struck, &"axe", 1.0, Vector3.RIGHT, at, _player)
		await _wait(0.3)
	var pieces: Array = struck.get_parent().get_children().filter(func(it: Node) -> bool: return it is LoosePiece)
	_check("two blows cut the trunk up", struck.state == StruckTree.State.GONE and pieces.size() >= 2, "%d pieces" % pieces.size())
	await _wait(2.5)
	var low: float = INF
	for piece: LoosePiece in pieces:
		low = minf(low, piece.global_position.y - TerrainShape.shared().height_at(piece.global_position.x, piece.global_position.z))
	_check("the pieces lie on the ground", low > -0.1 and (pieces[0] as LoosePiece).linear_velocity.length() < 1.0, "%.2f m above it" % low)
	var before: int = Pockets.number(&"wood")
	(pieces[0] as LoosePiece)._pick_up()
	_check("wood can be picked up", Pockets.number(&"wood") == before + 1, "")


func _weak_tools() -> void:
	var trees: Array[StandingTrees.One] = StandingTrees.around(_player.global_position, 200.0)
	var sword: Array = await _fell(trees[0], &"sword", 30)
	_check("a sword needs longer", (sword[0] as StruckTree).state != StruckTree.State.STANDS and sword[1] > 2, "%d blows" % sword[1])
	var fist: Array = await _fell(trees[1], &"fist", 6)
	_check("a fist fells no tree", (fist[0] as StruckTree).state == StruckTree.State.STANDS, "")


func _rocks() -> void:
	var stones: Array[LyingRocks.One] = LyingRocks.around(Vector3(0, _player.global_position.y, 0), 450.0)
	_check("rocks lie about", stones.size() > 20, "%d" % stones.size())
	stones.sort_custom(func(a: LyingRocks.One, b: LyingRocks.One) -> bool: return a.radius() < b.radius())
	for one: LyingRocks.One in [stones[0], stones[-1]]:
		var hit: Hit = Hit.make(&"pickaxe", 1.0, Vector3.FORWARD, one.foot(), _player)
		hit.key = one
		var spot: Vector3 = one.foot()
		_rock_node().call(&"take_hit", hit)
		var struck := get_tree().get_nodes_in_group(StruckRock.GROUP)[-1] as StruckRock
		var blows: int = 1
		while is_instance_valid(struck) and not struck.is_queued_for_deletion() and blows < 12:
			await _wait(0.3)
			Hit.strike(struck, &"pickaxe", 1.0, Vector3.FORWARD, spot, _player)
			blows += 1
		_check("a rock %.1f m wide bursts" % (one.radius() * 2.0), blows >= StruckRock.FEWEST and blows <= StruckRock.MOST and one.gone, "%d blows" % blows)


func _come_back() -> void:
	var felled: int = LandTraces.here().felled.size()
	var burst: int = LandTraces.here().burst.size()
	_world.queue_free()
	await _wait(0.5)
	await _open()
	var there: int = 0
	for data: Dictionary in LandTraces.here().felled.values():
		there += StandingTrees.around((data.place as Transform3D).origin, 0.05, true).size()
	_check("felled trees stay felled", felled > 5 and there == 0, "%d felled, %d stand again" % [felled, there])
	var again: int = 0
	for spot: Vector3i in LandTraces.here().burst:
		again += LyingRocks.around(Vector3(spot) * 0.1, 0.0).filter(func(it: LyingRocks.One) -> bool: return LandTraces.spot(it.foot()) == spot).size()
	_check("burst rocks stay away", burst == 2 and again == 0, "%d burst, %d lie again" % [burst, again])


## Without a window the renderer can lose a mesh when two threads make one at once.
## A tree that is hit does not ask it.
func _lost_meshes() -> void:
	var bad: Array[String] = []
	for kind: String in StandingTrees.all_kinds():
		TreeKinds.near(kind).clear_surfaces()
		if CutTrunk.new(TreeKinds.near_arrays(kind)).vertices < 8:
			bad.append(kind)
	_check("every tree can be cut without the renderer", bad.is_empty(), "%s" % [bad])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _check(what: String, good: bool, details: String) -> void:
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, details])
	if not good:
		_failures += 1
