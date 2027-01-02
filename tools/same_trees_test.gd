extends Node
## Does every tree of an open place stand where it is seen from outside? Compares what forest.gd has
## planted with what TreeSpots says from another zero, as StreamSquares and NearWoods ask it.
## Works with --headless.

## Swiss coordinates of the middles: hills, an Alpine valley, the lowlands.
@export var spots: Array[Vector2] = [Vector2(640500, 206500), Vector2(689800, 178200), Vector2(668600, 232000)]
## The zero of the other one lies so far away, metres.
@export var other_zero := Vector2(7936.0, -4351.0)
@export var least: float = 0.93

var _failures: int = 0
var _errors := ErrorCount.new()


func _ready() -> void:
	OS.add_logger(_errors)
	Options.for_tools = true
	reparent.call_deferred(get_tree().root)
	await get_tree().process_frame
	get_tree().current_scene = null
	WorldTime.use(2026)
	Season.use(&"summer")
	for spot: Vector2 in spots:
		OpenShape.choose(spot)
		get_tree().change_scene_to_file(Journey.scene_of(&"open"))
		await get_tree().create_timer(3.0).timeout
		_compare(spot)
	var said: Array = _errors.take()
	_check(said.is_empty(), "no errors %s" % str(said).left(400))
	print("same trees test: %d failure(s)" % _failures)
	Journey.farewell.quit()


func _compare(spot: Vector2) -> void:
	var shape: OpenShape = TerrainShape.shared()
	var from: StreamShape = StreamShape.around(shape.zero + other_zero, shape.land)
	var spots_there := TreeSpots.on(from)
	var seen: Dictionary[Vector2i, TreeSpots.One] = {}
	var half: float = shape.half
	var low: Vector2i = spots_there.cell_at(-other_zero.x - half, other_zero.y + half)
	var began: int = Time.get_ticks_usec()
	for row: int in roundi(half * 2.0 / TreeSpots.STEP):
		for column: int in roundi(half * 2.0 / TreeSpots.STEP):
			var one: TreeSpots.One = spots_there.tree(low + Vector2i(column, row))
			# Bushes and stunted ones are not counted on either side.
			if one != null and one.kind != "young" and one.place.basis.y.length() >= 0.4:
				seen[low + Vector2i(column, row)] = one
	var took: float = (Time.get_ticks_usec() - began) / 1000.0
	var stands: int = 0
	var same: int = 0
	var alike: int = 0
	var furthest: float = 0.0
	var steps: float = 0.0
	var mine := TreeSpots.on(shape)
	for tree: StandingTrees.One in StandingTrees.around(Vector3.ZERO, half * 1.5):
		if tree.kind == "young" or tree.place.basis.y.length() < 0.4:
			continue
		stands += 1
		var foot: Vector3 = tree.foot()
		var other: TreeSpots.One = seen.get(mine.cell_at(foot.x, foot.z))
		if other == null:
			continue
		var off := Vector2(other.place.origin.x + other_zero.x - foot.x, other.place.origin.z - other_zero.y - foot.z)
		if off.length() > 0.5:
			continue
		same += 1
		furthest = maxf(furthest, off.length())
		steps = maxf(steps, absf(other.place.origin.y - foot.y))
		alike += int(other.kind == tree.kind and absf(other.place.basis.y.length() - tree.place.basis.y.length()) < 0.05)
	print("      %s: %d seen from outside, %d stand there, %d of them on the same spot (%.2f m), %d of the same kind and size, ground at most %.1f m apart; %.0f ms for %d cells" % [
			spot, seen.size(), stands, same, furthest, alike, steps, took, (roundi(half * 2.0 / TreeSpots.STEP)) ** 2])
	began = Time.get_ticks_usec()
	var few: int = 0
	for row: int in 32:
		for column: int in 32:
			few += int(spots_there.of_block(low / TreeSpots.BLOCK + Vector2i(column, row)) != null)
	print("      a square of far woods takes %.0f ms, %d trees in four" % [(Time.get_ticks_usec() - began) / 4000.0, few])
	_check(stands > 300, "%s: there is a wood" % spot)
	_check(same >= seen.size() * least, "%s: %.1f %% of what one sees stands there" % [spot, 100.0 * same / maxf(seen.size(), 1.0)])
	_check(same >= stands * (least - 0.05), "%s: %.1f %% of what stands there was seen" % [spot, 100.0 * same / maxf(stands, 1.0)])
	_check(alike >= same * 0.97, "%s: the same trees, %.1f %%" % [spot, 100.0 * alike / maxf(same, 1.0)])
	var woods: StreamSquares = Journey.stream.land.woods
	_check(woods != null and woods.count() > 20, "%s: woods stand outside" % spot)


func _check(fine: bool, what: String) -> void:
	print(("ok    " if fine else "FAIL  ") + what)
	_failures += int(not fine)
