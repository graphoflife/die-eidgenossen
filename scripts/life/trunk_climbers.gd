class_name TrunkClimbers
extends LifeKind
## Red squirrels on a trunk: short dashes up, down and around it, then a pause
## with a flicking tail. They keep the trunk between themselves and people.

enum {CLING, CLIMB}

## The trunk is felt from outside at this many heights and directions.
const HEIGHTS: Array[float] = [0.35, 0.8, 1.25, 1.7, 2.15, 2.6, 3.05, 3.5]
const DIRECTIONS: int = 10
const FEELER: float = 0.75

@export var pace: float = 1.6
## Radius of a trunk whose shape cannot be read, metres.
@export var usual_radius: float = 0.22
@export var shyness: float = 7.0
@export var voice: StringName = &"squirrel"

## Shape of the trunk a group lives on: rows of distances from its middle.
var _trunks: Dictionary[LifeGroup, Array] = {}
var _found: Array = []


func live(delta: float) -> void:
	super(delta)
	for animal: Animal in animals:
		if randf() < delta * 0.03 and animal.state == CLING:
			say(voice, 2, animal.at, -12.0)


## Trunks are the only solid things in the forest without a node of their own.
func find_place() -> Vector3:
	var place: Vector3 = somewhere()
	if sense.shape.forest_at(place.x, place.z, place.y) < 0.25 or sense.shape.building_distance(place.x, place.z) < 6.0:
		return NOWHERE
	var from: Vector3 = place + Vector3.UP * 1.5
	for i: int in 6:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 6.0) * 5.0
		var found: Dictionary = sense.hit(from, from + way)
		if not found.is_empty() and found.collider == null and absf(found.normal.y) < 0.05:
			# The middle of the trunk: straight on from where the ray met it.
			var middle: Vector3 = found.position - found.normal * 0.32
			middle = sense.on_ground(middle.x, middle.z)
			_found = _feel_trunk(middle)
			return middle if _found.size() >= 4 else NOWHERE
	return NOWHERE


## The rows of a trunk from below upwards, as far as it is smooth and free of
## branches; empty if there is no fine tree there.
func _feel_trunk(middle: Vector3) -> Array:
	var rows: Array = []
	var forest: Node = get_node_or_null("../../Forest")
	for child: Node in (forest.get_children() if forest != null else []):
		var trees := child as MultiMeshInstance3D
		if trees == null or trees.visibility_range_end <= 0.0 or not (trees.global_transform * trees.custom_aabb).has_point(middle + Vector3.UP):
			continue
		for i: int in trees.multimesh.instance_count:
			var tree: Transform3D = trees.global_transform * trees.multimesh.get_instance_transform(i)
			if Vector2(tree.origin.x - middle.x, tree.origin.z - middle.z).length() > 0.05:
				continue
			var faces: TriangleMesh = trees.multimesh.mesh.generate_triangle_mesh()
			var back: Transform3D = tree.affine_inverse()
			for height: float in HEIGHTS:
				var row := PackedFloat32Array()
				for k: int in DIRECTIONS:
					var out := Vector3(sin(TAU * k / DIRECTIONS), 0, cos(TAU * k / DIRECTIONS))
					var start: Vector3 = back * (middle + Vector3.UP * height + out * FEELER)
					var hit: Dictionary = faces.intersect_ray(start, (back.basis * -out).normalized())
					if hit.is_empty():
						return rows
					var away: float = (tree * (hit.position as Vector3) - middle - Vector3.UP * height).dot(out)
					var last: float = row[k - 1] if k > 0 else away
					if away < 0.03 or away > 0.62 or absf(away - last) > 0.16:
						return rows
					row.append(away)
				rows.append(row)
			return rows
	# The shape of the trees is unknown (for example without a screen): a plain post.
	for i: int in 5:
		var row := PackedFloat32Array()
		row.resize(DIRECTIONS)
		row.fill(usual_radius)
		rows.append(row)
	return rows


## Distance of the bark from the middle.
func _bark(rows: Array, angle: float, height: float) -> float:
	var up: float = clampf((height - HEIGHTS[0]) / (HEIGHTS[1] - HEIGHTS[0]), 0.0, rows.size() - 1.001)
	var around: float = fposmod(angle / TAU, 1.0) * DIRECTIONS
	var k: int = int(around) % DIRECTIONS
	var below: float = lerpf(rows[int(up)][k], rows[int(up)][(k + 1) % DIRECTIONS], fmod(around, 1.0))
	var above: float = lerpf(rows[int(up) + 1][k], rows[int(up) + 1][(k + 1) % DIRECTIONS], fmod(around, 1.0))
	return lerpf(below, above, fmod(up, 1.0))


func forgotten(animal: Animal) -> void:
	if animal.group.members.size() <= 1:
		_trunks.erase(animal.group)


## left = angle around the trunk, goal.x its next one; from.y height, goal.y the next.
func settle(animal: Animal, _number: int) -> void:
	_trunks[animal.group] = _found
	animal.from = Vector3(randf() * TAU, randf_range(0.6, _top(animal)), 0.0)
	animal.goal = animal.from
	animal.left = randf_range(0.5, 2.0)
	_place(animal)


func _top(animal: Animal) -> float:
	return HEIGHTS[_trunks[animal.group].size() - 1] - 0.15


func _place(animal: Animal) -> void:
	var out := Vector3(sin(animal.from.x), 0, cos(animal.from.x))
	animal.at = animal.home + out * _bark(_trunks[animal.group], animal.from.x, animal.from.y) + Vector3.UP * animal.from.y
	# Feet on the bark, nose along its way; velocity.x is the angle from straight up.
	var along: Vector3 = Vector3.UP.rotated(out, animal.velocity.x)
	var turned: Vector3 = Basis.looking_at(along, out).get_euler()
	animal.pitch = turned.x
	animal.yaw = turned.y
	animal.roll = turned.z


func act(animal: Animal, delta: float) -> void:
	var there: Vector3 = sense.person - animal.home
	var highest: float = _top(animal)
	var trunk_radius: float = maxf(_bark(_trunks[animal.group], animal.from.x, animal.from.y), 0.1)
	if animal.state == CLING:
		animal.going = move_toward(animal.going, 0.0, delta * 8.0)
		animal.left -= delta
		animal.nod = animal.ease_to(animal.nod, -0.35, 8.0, delta)
		if randf() < delta * 1.4:
			animal.look = randf_range(-0.9, 0.9)
		var threatened: bool = sense.danger(animal.home, shyness)
		if animal.leaving and sense.hidden(animal.at):
			animal.gone = true
		var seen: bool = absf(angle_difference(animal.from.x, atan2(there.x, there.z))) < 1.7
		if animal.left <= 0.0 or (threatened and seen):
			animal.state = CLIMB
			animal.goal.y = clampf(animal.from.y + randf_range(-1.0, 1.1), 0.5, highest)
			animal.goal.x = animal.from.x + randf_range(-0.8, 0.8)
			if threatened:
				# To the far side, and a little higher.
				animal.goal.x = animal.from.x + angle_difference(animal.from.x, atan2(-there.x, -there.z) + randf_range(-0.5, 0.5))
				animal.goal.y = minf(animal.from.y + randf_range(0.6, 1.6), highest)
			animal.left = randf_range(0.6, 3.5)
	else:
		animal.going = move_toward(animal.going, 2.0, delta * 12.0)
		animal.nod = animal.ease_to(animal.nod, -0.1, 8.0, delta)
		animal.look = 0.0
		var way := Vector2(angle_difference(animal.from.x, animal.goal.x) * trunk_radius, animal.goal.y - animal.from.y)
		# Around the trunk to the left is a positive turn seen from outside.
		var heading: float = atan2(-way.x, way.y)
		animal.velocity.x = lerp_angle(animal.velocity.x, heading, 1.0 - exp(-14.0 * delta))
		var metres: float = minf(pace * delta * maxf(cos(angle_difference(animal.velocity.x, heading)), 0.0), way.length())
		var part: Vector2 = way.normalized() * metres
		animal.from.x += part.x / trunk_radius
		animal.from.y += part.y
		animal.stride(metres, measure(animal, &"stride_run", 0.28))
		if way.length() < 0.02:
			animal.state = CLING
	_place(animal)
	animal.turn = animal.ease_to(animal.turn, animal.look, 14.0, delta)
