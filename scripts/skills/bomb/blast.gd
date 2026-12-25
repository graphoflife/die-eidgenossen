class_name Blast
extends RefCounted
## Powder bursts: whoever and whatever is near gets a Hit with the tool "powder",
## loose things fly, rock and trees come down. Not only for bombs: a barrel, a
## mine or a cannonball calls the same line.
##
##     Blast.at(parent, place, by)

const TOOL: StringName = &"powder"
const SPARK := Color(1.0, 0.66, 0.24)
## Trees fall only this near, and not a whole wood at once.
const TREES_WITHIN: float = 3.4
const MOST_TREES: int = 4
## One after the other: it looks like a wave, and no picture has to wait for all.
const NEXT_TREE: float = 0.08
const FALLS_AFTER: float = 0.10
## Metres to the next layer of a wall of rock, and seconds until it follows.
const NEXT_LAYER: float = 0.14
const LOOSE: StringName = &"loose"
## Things that are pushed: metres per second in the middle.
const PUSH: float = 11.0


static func at(parent: Node, place: Vector3, by: Node3D = null, reach: float = 5.0, strong: float = 1.0) -> void:
	var root := parent as Node3D
	if root == null or not root.is_inside_tree():
		return
	BlastShow.start(root, place, reach, strong)
	Surroundings.make_bang(place, 70.0)
	var work := BlastWork.new()
	root.add_child(work)
	_strike(root, place, by, reach, strong, work)
	work.run()
	# What has just broken off flies as well.
	root.get_tree().create_timer(0.05).timeout.connect(_push_loose.bind(root, place, reach, strong))


## Looks at once who is in reach; the blows themselves are spread by BlastWork.
static func _strike(root: Node3D, place: Vector3, by: Node3D, reach: float, strong: float, work: BlastWork) -> void:
	var from: Vector3 = place + Vector3.UP * 0.25
	var seen: Dictionary = {}
	var trees: int = 0
	# Trees that come out of the wood only now have their own time to fall.
	var struck: Array[Node] = root.get_tree().get_nodes_in_group(StruckTree.GROUP)
	var all: Array[HitSpot] = HitFinder.spots(root, place, reach)
	all.sort_custom(func(a: HitSpot, b: HitSpot) -> bool: return a.foot.distance_squared_to(place) < b.foot.distance_squared_to(place))
	for spot: HitSpot in all:
		var meets: Vector3 = spot.closest(from)
		var far: float = meets.distance_to(from)
		seen[Hit.answers(spot.thing)] = true
		if not spot.living and spot.height > 3.0:
			trees += 1
			if trees > MOST_TREES or far > TREES_WITHIN:
				continue
		if far < reach and not HitFinder.wall_between(root, from, meets, spot.thing, []):
			if not spot.living and spot.height > 3.0:
				work.add(_shake.bind(spot, FALLS_AFTER + NEXT_TREE * trees, meets, place, by, reach, strong))
			else:
				work.add(_hit.bind(spot.thing, spot.key, meets, far, place, by, reach, strong))
	var ball := SphereShape3D.new()
	ball.radius = reach
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform.origin = place
	for one: Dictionary in root.get_world_3d().direct_space_state.intersect_shape(query, 64):
		var body := one.collider as Node3D
		if body == null:
			continue
		if body is RigidBody3D:
			_push(body as RigidBody3D, place, reach, strong)
			continue
		var answers: Object = Hit.answers(body)
		if answers == null or seen.has(answers):
			continue
		seen[answers] = true
		# The body of a tree has its middle anywhere.
		var goal: Vector3 = (answers as StruckTree).stands_at() if answers is StruckTree else body.global_position + Vector3.UP * (0.9 if body is CharacterBody3D else 0.0)
		goal.y = maxf(goal.y, from.y)
		var ray := PhysicsRayQueryParameters3D.create(from, goal)
		var met: Dictionary = root.get_world_3d().direct_space_state.intersect_ray(ray)
		var meets: Vector3 = met.position if not met.is_empty() and met.collider == body else goal
		if not met.is_empty() and met.collider != body and Hit.answers(met.collider) != answers and (body is CharacterBody3D or not answers is RockWall and not answers is WallRock):
			continue
		var wall: RockWall = answers as RockWall if answers is RockWall else ((answers as WallRock).wall if answers is WallRock else null)
		if wall != null:
			if not seen.has(wall) or answers == wall:
				seen[wall] = true
				work.add(_dig.bind(wall, place, by, reach, strong))
			continue
		if answers is StruckTree and (answers not in struck or meets.distance_to(from) > TREES_WITHIN):
			continue
		work.add(_hit.bind(body, null, meets, minf(meets.distance_to(from), reach), place, by, reach, strong))


## A tree of the wood first shakes: meanwhile its parts are made on another core.
static func _shake(spot: HitSpot, seconds: float, meets: Vector3, place: Vector3, by: Variant, reach: float, strong: float) -> void:
	if not is_instance_valid(spot.thing):
		return
	var hit: Hit = Hit.make(TOOL, 0.05, meets - place, meets, _who(by))
	hit.key = spot.key
	hit.on(spot.thing)
	(spot.thing as Node).get_tree().create_timer(seconds).timeout.connect(_fell.bind(spot.foot, meets, place, by, reach, strong))


static func _fell(foot: Vector3, meets: Vector3, place: Vector3, by: Variant, reach: float, strong: float) -> void:
	for one: Node in (Engine.get_main_loop() as SceneTree).get_nodes_in_group(StruckTree.GROUP):
		var tree := one as StruckTree
		if tree != null and tree.still_stands() and tree.stands_at().distance_to(foot) < 0.3:
			_hit(tree, null, meets, 0.0, place, by, reach, strong)
			return


static func _hit(thing: Variant, key: Variant, meets: Vector3, far: float, place: Vector3, by: Variant, reach: float, strong: float) -> void:
	if not is_instance_valid(thing):
		return
	var near: float = clampf(1.0 - far / reach, 0.0, 1.0)
	var way: Vector3 = (meets - place) * Vector3(1, 0, 1)
	way = way.normalized() if way.length() > 0.05 else Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	var player := Hit.answers(thing) as Player
	# The own bomb hurts, but it is mainly a flight.
	var hit: Hit = Hit.make(TOOL, (lerpf(0.4, 1.8, near) if player != null else lerpf(1.6, 8.0, near)) * strong, way, meets, _who(by))
	hit.key = key
	hit.fells = true
	hit.push = lerpf(1.4, 2.4, near) * strong
	hit.lifts = lerpf(1.8, 4.6, near) * strong
	var made_of: StringName = hit.on(thing)
	if player != null and made_of != Hit.MISSED and not player.life.is_down():
		player.stagger(0.7, way * lerpf(2.0, 6.0, near) + Vector3.UP * lerpf(1.5, 4.5, near))


## Whoever threw it may be gone by now.
static func _who(by: Variant) -> Node3D:
	return by as Node3D if is_instance_valid(by) else null


## Layer after layer, as far as the powder reaches.
static func _dig(rock: Variant, place: Vector3, by: Variant, reach: float, strong: float) -> void:
	if not is_instance_valid(rock):
		return
	var wall := rock as RockWall
	if wall.is_open() or wall.locked:
		return
	var front: Vector3 = wall.front() + Vector3.UP * minf(1.0, wall.high * 0.5)
	if front.distance_to(place) > reach * 0.8:
		return
	var done: int = wall.stages_done
	var hit: Hit = Hit.make(TOOL, wall.blows * RockWall.USUAL_BLOW * 1.05 * strong, -wall.global_basis.z, front, _who(by))
	hit.on(wall)
	if wall.stages_done > done:
		wall.get_tree().create_timer(NEXT_LAYER).timeout.connect(_dig.bind(wall, place, by, reach, strong))


static func _push_loose(root: Node3D, place: Vector3, reach: float, strong: float) -> void:
	if not is_instance_valid(root):
		return
	for one: Node in root.get_tree().get_nodes_in_group(LOOSE):
		if one is RigidBody3D:
			_push(one as RigidBody3D, place, reach, strong)


static func _push(body: RigidBody3D, place: Vector3, reach: float, strong: float) -> void:
	var to: Vector3 = body.global_position - place
	var near: float = 1.0 - to.length() / (reach * 1.15)
	if near > 0.0 and body is HeavyThing:
		(body as HeavyThing).loosen()
	if near <= 0.0 or body.freeze:
		return
	body.sleeping = false
	# Heavy things, a cart or a car, only get a shove.
	var speed: float = PUSH * strong * near * minf(1.0, 120.0 / maxf(body.mass, 1.0))
	var way: Vector3 = (to.normalized() + Vector3.UP * 0.7).normalized()
	body.apply_impulse(way * speed * body.mass, Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.12)


static func glow(color: Color) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = color
	paint.disable_receive_shadows = true
	return paint
