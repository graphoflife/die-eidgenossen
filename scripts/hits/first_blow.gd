class_name FirstBlow
extends RefCounted
## What flies at the first blow of a game: the graphics card needs up to a
## second to prepare it, so that happens while the land is loaded, one thing per picture.

## So deep below the ground nobody sees it.
const DEEP: float = 40.0

static var _done: bool = false


static func prepare(parent: Node3D) -> void:
	if _done:
		return
	_done = true
	var at: Vector3 = parent.global_position + Vector3.DOWN * DEEP
	var steps: Array[Callable] = []
	for shape: int in WoodChips.Shape.values():
		steps.append(WoodChips.burst.bind(parent, at, Vector3.UP, shape as WoodChips.Shape, Color(0.6, 0.5, 0.4, 0.5), 1, 1.0, 0.5))
	steps.append(func() -> void: LeafCloud.fly(parent, at, Vector3.UP, 1.0, 1.0, StandingTrees.single("beech", at, 10.0), 1, 1.0))
	steps.append(Blood.prepare.bind(parent, at))
	steps.append(VanishPuff.burst.bind(parent, at, 0.3))
	steps.append(func() -> void:
		# Powder: fire, ring and smoke.
		BlastShow.start(parent, at, 1.0, 0.2, true)
		BlastShow.burnt())
	steps.append(Sounds.prepare.bind([&"bomb_burst", &"arms/cut", &"arms/blunt", &"arms/swish", &"arms/swish_broad", &"arms/swish_club", &"arms/falls", &"feet/breath_out", &"arms/deep", SwingAir.GATHERS] as Array[StringName]))
	steps.append(_rock.bind(parent, at))
	var tree: SceneTree = parent.get_tree()
	for step: Callable in steps:
		await tree.process_frame
		if not is_instance_valid(parent) or not parent.is_inside_tree():
			return
		step.call()


## A rock with its cracks, and a piece of it.
static func _rock(parent: Node3D, at: Vector3) -> void:
	var rock := StruckRock.new(LyingRocks.single(at, 0.3, 0, 0.05))
	parent.add_child(rock)
	rock.add_child(WorkRock.draw(RockShapes.mesh(RockShapes.Kind.SPLINTER, 0, 1), true, 0.05))
	parent.get_tree().create_timer(0.5).timeout.connect(rock.queue_free)
