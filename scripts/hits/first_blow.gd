class_name FirstBlow
extends RefCounted
## What flies at the first blow of a game: the graphics card needs up to a
## second to prepare it, so that happens while the land is loaded.

## So deep below the ground nobody sees it.
const DEEP: float = 40.0

static var _done: bool = false


static func prepare(parent: Node3D) -> void:
	if _done:
		return
	_done = true
	var at: Vector3 = parent.global_position + Vector3.DOWN * DEEP
	for shape: int in WoodChips.Shape.values():
		WoodChips.burst(parent, at, Vector3.UP, shape as WoodChips.Shape, Color(0.6, 0.5, 0.4, 0.5), 1, 1.0, 0.5)
	LeafCloud.fly(parent, at, Vector3.UP, 1.0, 1.0, StandingTrees.single("beech", at, 10.0), 1, 1.0)
	Blood.prepare(parent, at)
	# Powder: fire, ring and smoke.
	BlastShow.start(parent, at, 1.0, 0.2, true)
	BlastShow.burnt()
	SkillSounds.prepare([&"bomb_burst", &"fight_thud", &"fight_whoosh", &"breath_out", &"land_dirt"] as Array[StringName])
	# A rock with its cracks, and a piece of it.
	var rock := StruckRock.new(LyingRocks.single(at, 0.3, 0, 0.05))
	parent.add_child(rock)
	rock.add_child(WorkRock.draw(RockShapes.mesh(RockShapes.Kind.SPLINTER, 0, 1), true, 0.05))
	parent.get_tree().create_timer(0.5).timeout.connect(rock.queue_free)
