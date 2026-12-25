class_name PlankGap
extends Node3D
## A gap that one Plank closes. Put one anywhere: from and to are the two edges,
## on the surface one walks on.

signal laid

const GROUP: StringName = &"plank_gaps"
const REACH: float = 2.3
const SECONDS: float = 0.55
## One can step so wide on it: a little more than one sees, for nobody should fall by a hand's breadth.
const HOLDS: float = 1.15

var from: Vector3
var to: Vector3
var is_laid: bool = false
var long: float = Plank.LONG

var _board: Node3D


func _init(one: Vector3, other: Vector3, already: bool = false) -> void:
	from = one
	to = other
	is_laid = already


func _ready() -> void:
	add_to_group(GROUP)
	if is_laid:
		_show(_rest())


static func nearest(at: Vector3) -> PlankGap:
	var best: PlankGap = null
	var least: float = REACH
	for gap: PlankGap in (Engine.get_main_loop() as SceneTree).get_nodes_in_group(GROUP):
		var far: float = gap.near_end(at).distance_to(at)
		if not gap.is_laid and far < least:
			least = far
			best = gap
	return best


## It must lie on both edges.
func fits(how_long: float) -> bool:
	return how_long > from.distance_to(to) + 0.4


func near_end(at: Vector3) -> Vector3:
	return from if from.distance_squared_to(at) < to.distance_squared_to(at) else to


func lay(where_from: Transform3D, how_long: float = Plank.LONG) -> void:
	is_laid = true
	long = how_long
	_show(where_from)
	# On its way it must not sweep away whoever lays it.
	carries(_board, false)
	var rest: Transform3D = _rest()
	# The nearer way round, so that it does not spin.
	if where_from.basis.z.dot(rest.basis.z) < 0.0:
		where_from = where_from.rotated_local(Vector3.UP, PI)
	var over: Transform3D = rest.translated(Vector3.UP * 0.9)
	var move: Tween = create_tween()
	move.tween_method(func(share: float) -> void: _board.global_transform = where_from.interpolate_with(over, share), 0.0, 1.0, SECONDS).set_trans(Tween.TRANS_SINE)
	move.tween_property(_board, ^"global_transform", rest, 0.16).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	move.tween_callback(func() -> void:
		carries(_board, true)
		SkillSounds.play(self, &"land_wood", from.lerp(to, 0.5), 3.0, 0.7)
		SkillSounds.play(self, &"chop", from, -3.0, 0.55)
		laid.emit())


## A plank one can walk on, along z; its origin is the middle of its lower side.
static func board(how_long: float) -> Node3D:
	var it := Node3D.new()
	var sketch := MeshSketch.new()
	Plank.draw(sketch, Vector3.UP * Plank.THICK * 0.5, Basis.IDENTITY, how_long)
	BuildingParts.add_mesh(it, sketch)
	var body := AnimatableBody3D.new()
	body.name = "Body"
	body.sync_to_physics = false
	BuildingParts.add_box(body, Vector3.UP * Plank.THICK * 0.5, Vector3(HOLDS, Plank.THICK, how_long))
	it.add_child(body)
	return it


static func carries(it: Node3D, now: bool) -> void:
	(it.get_node(^"Body") as AnimatableBody3D).collision_layer = 1 if now else 0


func _rest() -> Transform3D:
	return Transform3D(Basis.looking_at(to - from, Vector3.UP), from.lerp(to, 0.5) + Vector3.UP * 0.01)


func _show(at: Transform3D) -> void:
	_board = board(long)
	add_child(_board)
	_board.global_transform = at
