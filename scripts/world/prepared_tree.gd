class_name PreparedTree
extends RefCounted
## Everything a tree of the forest needs to become a FallingTree, calculated on
## another processor core while the player walks up to it and reads it. So the
## first blow does not stop the picture.

## So many trees are kept ready: the player may go round a few of them.
const KEPT: int = 3
## Boughs in the way of the axe are gone: lower than this, metres.
const AXE_ROOM: float = 1.7

var trunk: CutTrunk
var boughs: TreeBoughs
var crown: ArrayMesh
var stem: ArrayMesh
var foot: ArrayMesh
## Height of the cuts and of the border between foot and stem, in the mesh.
var split: float
var stem_from: float

var _at: Vector3
var _task: int = -1

static var _kept: Array[PreparedTree] = []


## Call it as often as you like while somebody stands at the tree.
static func ahead(tree: StandingTrees.One) -> void:
	_find(tree)


## The finished tree; waits if somebody was very quick.
static func take(tree: StandingTrees.One) -> PreparedTree:
	var it: PreparedTree = _find(tree)
	_kept.erase(it)
	it._wait()
	return it


## One for a tree that keeps it for itself.
static func make(tree: StandingTrees.One) -> PreparedTree:
	var fresh := PreparedTree.new()
	fresh._start(tree)
	return fresh


func is_done() -> bool:
	return _task < 0 or WorkerThreadPool.is_task_completed(_task)


func finish() -> void:
	_wait()


static func forget() -> void:
	for it: PreparedTree in _kept:
		it._wait()
	_kept.clear()


static func _find(tree: StandingTrees.One) -> PreparedTree:
	for it: PreparedTree in _kept:
		if it._at == tree.foot():
			return it
	var fresh := PreparedTree.new()
	fresh._start(tree)
	_kept.append(fresh)
	if _kept.size() > KEPT:
		var old: PreparedTree = _kept.pop_front()
		old._wait()
	return fresh


func _start(tree: StandingTrees.One) -> void:
	_at = tree.foot()
	var arrays: Array = TreeKinds.near_arrays(tree.kind)
	var size: float = tree.place.basis.y.length()
	split = FallingTree.CUT_HEIGHT / size
	stem_from = split * 2.1
	_task = WorkerThreadPool.add_task(_make.bind(arrays, size), true, "prepare tree")


func _make(arrays: Array, size: float) -> void:
	trunk = CutTrunk.new(arrays)
	boughs = TreeBoughs.new(arrays, trunk.indices)
	for bough: TreeBoughs.Bough in boughs.list:
		if bough.root < AXE_ROOM / size or bough.tip.y < 1.0:
			bough.on_tree = false
	crown = boughs.draw(boughs.on_tree())
	stem = trunk.draw(stem_from, trunk.top(), [])
	foot = trunk.draw(-0.8, stem_from, [])


func _wait() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
