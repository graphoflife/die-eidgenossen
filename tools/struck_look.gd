extends "res://tools/capture.gd"
## Open tools/struck_look.tscn and press F6: pictures of a tree that is felled
## and of a rock that bursts, blow by blow, as frames in .godot/struck/.

## Empty = the rock.
@export var kind: String = "beech"
## Tree and rock nearest to this spot, metres.
@export var near_to := Vector2(60, 110)
@export var folder: String = "res://.godot/struck"
## Seconds after the last blow.
@export var moments: Array[float] = [0.7, 1.2, 1.6, 1.9, 2.1, 2.4, 3.0, 4.2]

var _number: int = 0


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	await get_tree().create_timer(1.0).timeout
	if kind != "":
		await _tree_falls()
	else:
		await _rock_bursts()
	print("STRUCK LOOK done, %d pictures" % _number)


func _view(from: Vector3, to: Vector3, fov: float) -> void:
	var shape: TerrainShape = TerrainShape.shared()
	await _set_up({name = "struck", hour = 11.0, weather = "clear", from = [from.x, from.z, from.y - shape.height_at(from.x, from.z)], to = [to.x, to.z, to.y - shape.height_at(to.x, to.z)], fov = fov})


func _shoot(what: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s_%02d.png" % [folder, what, _number])
	_number += 1


func _eye(tall: float) -> Vector3:
	return Vector3(-tall * 0.05, 2.6, tall * 1.02)


func _crowd(id: String) -> Node:
	return get_tree().get_nodes_in_group(Hit.GROUP).filter(func(it: Node) -> bool: return it.name == id)[0]


func _tree_falls() -> void:
	var best: StandingTrees.One = null
	var at := Vector3(near_to.x, 0, near_to.y)
	for one: StandingTrees.One in StandingTrees.around(at, 200.0):
		if one.kind != kind or one.height() < 9.0:
			continue
		if StandingTrees.around(one.foot() + _eye(one.height()), 7.0).size() > 0 or StandingTrees.around(one.foot() + _eye(one.height()) * 0.5, 5.0).size() > 0:
			continue
		if best == null or one.foot().distance_to(at) < best.foot().distance_to(at):
			best = one
	if best == null:
		print("no such tree")
		return
	print("tree at ", best.foot(), " high ", best.height())
	var foot: Vector3 = best.foot()
	var tall: float = best.height()
	var side := Vector3(1, 0, 0)
	await _view(foot + _eye(tall), foot + side * tall * 0.36 + Vector3.UP * tall * 0.34, 56.0)
	await GpuTurn.take(self)
	await _shoot("tree")
	var hit: Hit = Hit.make(&"axe", 1.0, side, foot + Vector3(-0.35, 0.7, 0))
	hit.key = best
	_crowd("Forest").call(&"take_hit", hit)
	var struck := get_tree().get_nodes_in_group(StruckTree.GROUP)[-1] as StruckTree
	await _pass(0.12)
	await _shoot("tree")
	while struck.state == StruckTree.State.STANDS:
		await _pass(0.5)
		Hit.strike(struck, &"axe", 1.0, side, foot + Vector3(-0.35, 0.7, 0))
		if struck.health == 1.0:
			await _pass(0.12)
			await _shoot("tree")
	var since: float = 0.0
	for moment: float in moments:
		await _pass(moment - since)
		since = moment
		await _shoot("tree")
	for i: int in 2:
		await _pass(0.6)
		Hit.strike(struck, &"axe", 1.0, Vector3.FORWARD, struck._point(struck._split))
	await _pass(0.35)
	await _shoot("tree")
	await _pass(1.8)
	await _shoot("tree")
	GpuTurn.give_back()


func _rock_bursts() -> void:
	var at := Vector3(near_to.x, TerrainShape.shared().height_at(near_to.x, near_to.y), near_to.y)
	var best: LyingRocks.One = null
	for one: LyingRocks.One in LyingRocks.around(at, 300.0):
		if one.radius() > 0.7 and (best == null or one.foot().distance_to(at) < best.foot().distance_to(at)):
			best = one
	var foot: Vector3 = best.foot()
	print("rock at ", foot, " radius ", best.radius())
	await _view(foot + Vector3(1.6, 1.5, 4.2), foot, 45.0)
	await GpuTurn.take(self)
	await _shoot("rock")
	var hit: Hit = Hit.make(&"pickaxe", 1.0, Vector3(-0.3, 0, -1), foot + Vector3(0.2, 0.2, best.radius() * 0.8))
	hit.key = best
	_crowd("Rocks").call(&"take_hit", hit)
	var struck := get_tree().get_nodes_in_group(StruckRock.GROUP)[-1] as StruckRock
	await _pass(0.5)
	await _shoot("rock")
	while is_instance_valid(struck):
		await _pass(0.3)
		if is_instance_valid(struck):
			var last: bool = struck.health <= 1.0
			Hit.strike(struck, &"pickaxe", 1.0, Vector3(-0.3, 0, -1), foot + Vector3(0.2, 0.2, best.radius() * 0.8))
			await _pass(0.12 if last else 0.4)
			await _shoot("rock")
	await _pass(0.3)
	await _shoot("rock")
	await _pass(1.8)
	await _shoot("rock")
	GpuTurn.give_back()


func _pass(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
