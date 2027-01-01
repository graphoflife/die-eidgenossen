class_name HeavyThing
extends RigidBody3D
## Something too heavy for one hand: crate, barrel, log, beam, big stone, cart.
## A real body: it falls, rolls, floats, knocks people over and breaks walls of
## rock. Hands (HandMoving) and hoist (Hoisting) only push it. Can stand anywhere:
##
##     var crate := HeavyThing.new(HeavyThing.Kind.CRATE)

signal grabbed
signal released

enum Kind {CRATE, BARREL, LOG, BEAM, STONE, CART}

const GROUP: StringName = &"heavy_things"
const TOOL: StringName = &"heavy"
## Size in metres (round things: across, long, across), kilograms, floats, and
## how high the hands can heave it.
const KINDS: Dictionary = {
	Kind.CRATE: {"size": Vector3(1.0, 1.0, 1.0), "mass": 110.0, "floats": true, "heave": 1.35, "name": "crate"},
	Kind.BARREL: {"size": Vector3(0.78, 1.0, 0.78), "mass": 100.0, "floats": true, "heave": 1.35, "name": "barrel"},
	Kind.LOG: {"size": Vector3(0.60, 3.0, 0.60), "mass": 240.0, "floats": true, "heave": 0.0, "name": "log"},
	Kind.BEAM: {"size": Vector3(0.60, 6.6, 0.28), "mass": 260.0, "floats": true, "heave": 0.0, "name": "beam"},
	Kind.STONE: {"size": Vector3(1.3, 1.3, 1.3), "mass": 600.0, "floats": false, "heave": 0.0, "name": "stone"},
	Kind.CART: {"size": Vector3(1.2, 0.9, 1.9), "mass": 180.0, "floats": true, "heave": 0.0, "name": "cart"},
}
const LINE: Shader = preload("res://shaders/held_line.gdshader")
const HOOPS := Color(0.10, 0.10, 0.11, 1.0)
const GREY := Color(0.36, 0.35, 0.33, 1.0)
const SWELLS: Array[Vector2] = [Vector2(-0.50, 0.31), Vector2(-0.28, 0.375), Vector2(0.0, 0.39), Vector2(0.28, 0.375), Vector2(0.50, 0.31)]

## Faster than this it knocks people over, metres per second; slower they step aside.
const KNOCKS: float = 3.2
const NUDGES: float = 0.5
## Children see it from so far away and are gone.
const CHILD_SEES: float = 2.2
## With so much swing it breaks a layer of rock, kilograms times metres per second:
## the big stone at a walk downhill, a crate only from the hoist.
const BREAKS: float = 1300.0
## The cart: radius of its wheels, where they sit along it, and how it slows down by itself.
const WHEEL: float = 0.28
const AXLES: Array[float] = [0.58, -0.58]
const ROLLS_OUT: float = 0.55
const LOST_BELOW: float = -60.0
## A laid beam lies firm as soon as somebody on foot is so near, metres; it has
## to lie still for so many seconds first, slower than this.
const FIRM_NEAR: float = 1.2
const FIRM_AFTER: float = 0.2
const STILL: float = 0.12
## A log rolls, unless it lies over a gap at least so deep.
const GAP: float = 0.25

var kind: Kind
var size: Vector3
## Who moves it now, or null.
var holder: Node

var _shape_land: TerrainShape
var _look: MeshInstance3D
var _line: ShaderMaterial
var _wet: bool = false
## Velocity before the last step: after a hit it is already gone.
var _before := Vector3.ZERO
var _met: Dictionary = {}
var _clock: float = 0.0
var _by: Node3D
var _offered: bool = false
var _axles: Array[MeshInstance3D] = []
var _still: float = 0.0
var _lay_at := Vector3.INF
var _firm: bool = false
## What it lies on while it is firm.
var _lies_on: Array[Node3D] = []


func _init(what: Kind = Kind.CRATE) -> void:
	kind = what
	size = KINDS[kind].size
	mass = KINDS[kind].mass
	contact_monitor = true
	max_contacts_reported = 8
	continuous_cd = true
	angular_damp = 0.5
	linear_damp = 0.05
	var rub := PhysicsMaterial.new()
	rub.friction = rubs()
	rub.bounce = 0.0
	physics_material_override = rub
	_add_shape()
	_draw()


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group(Blast.LOOSE)
	_shape_land = TerrainShape.shared()
	body_entered.connect(_touches)


# --- What it is ---------------------------------------------------------------------

func _add_shape() -> void:
	var shape := CollisionShape3D.new()
	match kind:
		Kind.BARREL, Kind.LOG:
			var round_form := CylinderShape3D.new()
			round_form.radius = size.x * 0.5
			round_form.height = size.y
			shape.shape = round_form
		Kind.STONE:
			# With faces it would hobble and lose its swing.
			var form := SphereShape3D.new()
			form.radius = size.x * 0.485
			shape.shape = form
		_:
			var form := BoxShape3D.new()
			form.size = size
			shape.shape = form
	add_child(shape)


func _stone_points() -> PackedVector3Array:
	var points := PackedVector3Array()
	for ring: int in 5:
		var up: float = -1.0 + ring * 0.5
		var wide: float = sqrt(maxf(1.0 - up * up, 0.10))
		for i: int in 8:
			var turn: float = TAU * (i + 0.5 * (ring % 2)) / 8.0
			points.append(Vector3(cos(turn) * wide, up * 0.94, sin(turn) * wide) * size.x * 0.5)
	return points


func _draw() -> void:
	var sketch := MeshSketch.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 + kind
	match kind:
		Kind.CRATE:
			sketch.box(Vector3.ZERO, size * 0.94, BuildingParts.PLANK)
			for side: int in 3:
				for a: float in [-1.0, 1.0]:
					for b: float in [-1.0, 1.0]:
						var long := Vector3(0.10, 0.10, 0.10)
						var at := Vector3.ZERO
						long[side] = 1.0
						at[(side + 1) % 3] = a * 0.45
						at[(side + 2) % 3] = b * 0.45
						sketch.box(at, long, BuildingParts.OLD_LOG)
		Kind.BARREL:
			for i: int in SWELLS.size() - 1:
				sketch.stick(Vector3(0, SWELLS[i].x, 0), Vector3(0, SWELLS[i + 1].x, 0), SWELLS[i].y, SWELLS[i + 1].y, 18, BuildingParts.CUT_WOOD, i == 3)
			sketch.disc(Vector3(0, -0.5, 0), Vector3.DOWN, 0.31, 18, BuildingParts.PLANK)
			for y: float in [-0.42, -0.20, 0.20, 0.42]:
				var wide: float = 0.395 - 0.30 * y * y
				sketch.stick(Vector3(0, y - 0.025, 0), Vector3(0, y + 0.025, 0), wide, wide, 18, HOOPS)
		Kind.LOG:
			sketch.cut_log(Vector3(0, -size.y * 0.5, 0), Vector3(0, size.y * 0.5, 0), size.x * 0.5, BuildingParts.OLD_LOG, BuildingParts.CUT_WOOD, 14)
		Kind.BEAM:
			sketch.hewn(Vector3.ZERO, size, BuildingParts.CUT_WOOD, Basis.IDENTITY, MeshSketch.ALL_FACES, rng)
		Kind.STONE:
			_draw_stone(sketch)
		Kind.CART:
			_draw_cart(sketch)
	_look = BuildingParts.add_mesh(self, sketch)


func _draw_stone(sketch: MeshSketch) -> void:
	var points: PackedVector3Array = _stone_points()
	for ring: int in 4:
		for i: int in 8:
			var a: Vector3 = points[ring * 8 + i]
			var b: Vector3 = points[ring * 8 + (i + 1) % 8]
			var other: int = i if ring % 2 == 0 else (i + 1) % 8
			var c: Vector3 = points[(ring + 1) * 8 + other]
			var d: Vector3 = points[(ring + 1) * 8 + (other + 7) % 8]
			var e: Vector3 = points[(ring + 1) * 8 + i]
			for face: Array in ([[a, b, c], [a, c, d]] if ring % 2 == 0 else [[a, b, c], [a, c, e]]):
				_face(sketch, face[0], face[1], face[2])
	for i: int in range(1, 7):
		_face(sketch, points[0], points[i], points[i + 1])
		_face(sketch, points[32], points[32 + i], points[33 + i])


## The outer side is always the one that is seen.
func _face(sketch: MeshSketch, a: Vector3, b: Vector3, c: Vector3) -> void:
	var out: Vector3 = (c - a).cross(b - a)
	if out.dot(a + b + c) < 0.0:
		out = -out
		var other: Vector3 = b
		b = c
		c = other
	var n: Vector3 = out.normalized()
	sketch.triangle(a, b, c, [n, n, n] as Array[Vector3], [GREY, GREY, GREY] as Array[Color])


func _draw_cart(sketch: MeshSketch) -> void:
	sketch.box(Vector3(0, 0.02, 0), Vector3(0.96, 0.08, 1.9), BuildingParts.PLANK)
	for side: float in [-1.0, 1.0]:
		sketch.box(Vector3(side * 0.46, 0.24, 0), Vector3(0.06, 0.40, 1.9), BuildingParts.PLANK)
		sketch.box(Vector3(0, 0.24, side * 0.92), Vector3(0.92, 0.40, 0.06), BuildingParts.PLANK)
	for z: float in AXLES:
		sketch.box(Vector3(0, -0.10, z), Vector3(0.80, 0.16, 0.12), BuildingParts.OLD_LOG)
		var pair := MeshSketch.new()
		pair.stick(Vector3(-0.60, 0, 0), Vector3(0.60, 0, 0), 0.04, 0.04, 8, BuildingParts.OLD_LOG)
		for side: float in [-1.0, 1.0]:
			_draw_wheel(pair, side)
		var axle: MeshInstance3D = BuildingParts.add_mesh(self, pair)
		axle.position = Vector3(0, -0.45 + WHEEL, z)
		_axles.append(axle)


## Rim, spokes and hub, so that one sees it turn.
func _draw_wheel(sketch: MeshSketch, side: float) -> void:
	const PARTS: int = 14
	var middle := Vector3(side * 0.54, 0, 0)
	for i: int in PARTS:
		var a: Vector3 = Vector3(0, 0, WHEEL - 0.03).rotated(Vector3.RIGHT, TAU * i / PARTS)
		var b: Vector3 = Vector3(0, 0, WHEEL - 0.03).rotated(Vector3.RIGHT, TAU * (i + 1) / PARTS)
		sketch.stick(middle + a, middle + b, 0.036, 0.036, 6, BuildingParts.OLD_LOG)
	for i: int in 6:
		sketch.stick(middle, middle + Vector3(0, 0, WHEEL - 0.04).rotated(Vector3.RIGHT, TAU * i / 6.0), 0.024, 0.02, 5, BuildingParts.CUT_WOOD)
	sketch.stick(middle - Vector3(side * 0.06, 0, 0), middle + Vector3(side * 0.09, 0, 0), 0.065, 0.055, 9, HOOPS, true)


func is_round() -> bool:
	return kind in [Kind.BARREL, Kind.LOG, Kind.STONE]


## Does the long axis stand up?
func stands() -> bool:
	return absf(global_basis.y.y) > 0.7


## Friction on the ground; the cart stands on wheels.
func rubs() -> float:
	return 0.02 if kind == Kind.CART else 0.75


## Half its extent along a direction of the world.
func half_along(way: Vector3) -> float:
	var local: Vector3 = global_basis.inverse() * way
	if kind == Kind.STONE:
		return size.x * 0.5
	if is_round():
		return absf(local.y) * size.y * 0.5 + Vector2(local.x, local.z).length() * size.x * 0.5
	return absf(local.x) * size.x * 0.5 + absf(local.y) * size.y * 0.5 + absf(local.z) * size.z * 0.5


func top() -> float:
	return global_position.y + half_along(Vector3.UP)


## Metres from a point to its surface, 0 = inside.
func far_from(at: Vector3) -> float:
	return near_point(at).distance_to(at)


func near_point(at: Vector3) -> Vector3:
	var half: Vector3 = size * 0.5
	return global_transform * (global_transform.affine_inverse() * at).clamp(-half, half)


## The one that somebody at this place would reach for, null = none.
static func nearest(tree: SceneTree, at: Vector3, ahead: Vector3, reach: float) -> HeavyThing:
	var best: HeavyThing = null
	var least: float = INF
	for node: Node in tree.get_nodes_in_group(GROUP):
		var one := node as HeavyThing
		if one.holder != null:
			continue
		var to: Vector3 = one.near_point(at) - at
		var flat := Vector3(to.x, 0, to.z)
		if flat.length() > reach or absf(to.y) > 1.0:
			continue
		if flat.length() > 0.15 and flat.normalized().dot(ahead) < 0.35:
			continue
		if flat.length() < least:
			least = flat.length()
			best = one
	return best


func show_line(yes: bool, tint := Color(1.0, 0.72, 0.25, 0.9)) -> void:
	if yes and _line == null:
		_line = ShaderMaterial.new()
		_line.shader = LINE
	if yes:
		_line.set_shader_parameter(&"tint", tint)
	_look.material_overlay = _line if yes else null


## Whoever stands beside it with empty hands sees the line and can take hold.
func _process(_delta: float) -> void:
	if holder != null:
		return
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var near: bool = player != null and player.global_position.distance_squared_to(global_position) < 25.0 and HandMoving.offer(player, self)
	if near != _offered:
		_offered = near
		if holder == null:
			show_line(near)


func be_held(by: Node, who: Node3D) -> void:
	loosen()
	holder = by
	_by = who
	sleeping = false
	can_sleep = false
	grabbed.emit()


func be_let_go() -> void:
	holder = null
	can_sleep = true
	released.emit()


# --- What happens to it ----------------------------------------------------------------

## A walker pushes with endless strength: stepping on, they would kick a laid beam
## away from under their own feet. So it lies firm as long as somebody walks there.
func _lie_firm(delta: float) -> void:
	if _firm:
		if not _is_walked_on() or _lies_on.any(func(it: Variant) -> bool: return not is_instance_valid(it) or not (it as Node).is_inside_tree()):
			loosen()
		return
	if holder != null or freeze or not kind in [Kind.BEAM, Kind.LOG]:
		return
	# Put somewhere else, it still knows the old floor: it has to come to rest anew.
	var moved: bool = _lay_at.distance_squared_to(global_position) > 0.0001
	_lay_at = global_position
	var calm: bool = not moved and (sleeping or linear_velocity.length() < STILL and angular_velocity.length() < STILL)
	_still = _still + delta if calm and not _wet and not stands() else 0.0
	if _still < FIRM_AFTER or not _is_walked_on():
		return
	_lies_on.clear()
	for body: Node3D in get_colliding_bodies():
		if body is RigidBody3D:
			return
		if not body is CharacterBody3D:
			_lies_on.append(body)
	if _lies_on.is_empty():
		# Put there asleep, it does not know yet what it lies on.
		sleeping = false
		return
	if kind == Kind.LOG and not _bridges():
		return
	_firm = true
	freeze_mode = FREEZE_MODE_STATIC
	freeze = true


## Somebody on foot with no heavy thing in the hands is near.
func _is_walked_on() -> bool:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null or not player.is_physics_processing() or player.skill is HandMoving:
		return false
	return far_from(player.global_position + Vector3.UP * 0.3) < FIRM_NEAR


func _bridges() -> bool:
	var from: Vector3 = global_position + Vector3.DOWN * half_along(Vector3.UP)
	var ray := PhysicsRayQueryParameters3D.create(global_position, from + Vector3.DOWN * GAP, collision_mask, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


## Free to move again, for whoever wants to push, throw or blast it.
func loosen() -> void:
	_still = 0.0
	if not _firm:
		return
	_firm = false
	_lies_on.clear()
	freeze = false
	sleeping = false


func _physics_process(delta: float) -> void:
	_lie_firm(delta)
	if sleeping or freeze:
		return
	_clock += delta
	_before = linear_velocity
	if global_position.y < LOST_BELOW:
		queue_free()
		return
	_float()
	if kind == Kind.CART:
		_roll(delta)
	var pace: float = linear_velocity.length()
	if pace > NUDGES:
		_meet_people(pace)


## Wheels: easy along, never sideways. What lies on it comes along.
func _roll(delta: float) -> void:
	var along: Vector3 = global_basis.z
	var pace: float = linear_velocity.dot(along)
	var on_wheels: bool = global_basis.y.y > 0.7
	physics_material_override.friction = 0.0 if holder != null else rubs() if on_wheels else 0.75
	if not on_wheels or _wet or get_contact_count() == 0:
		return
	for axle: MeshInstance3D in _axles:
		axle.rotate_x(pace * delta / WHEEL)
	if holder == null:
		var aside: Vector3 = global_basis.x
		linear_velocity -= aside * linear_velocity.dot(aside) * (1.0 - exp(-12.0 * delta))
		linear_velocity -= along * (pace - move_toward(pace, 0.0, ROLLS_OUT * delta))
	for body: Node3D in get_colliding_bodies():
		var on_it := body as HeavyThing
		if on_it == null or on_it.holder != null or on_it.global_position.y < global_position.y + 0.4:
			continue
		var off: Vector3 = on_it.global_position - global_position
		var goal: Vector3 = linear_velocity + angular_velocity.cross(off)
		var slips: Vector3 = (goal - on_it.linear_velocity) * Vector3(1, 0, 1)
		on_it.sleeping = false
		on_it.linear_velocity += slips * (1.0 - exp(-20.0 * delta))
		on_it.angular_velocity.y = angular_velocity.y


## Archimedes at six places, so that a beam lies flat and a crate rocks.
func _float() -> void:
	var level: float = _shape_land.water_level_at(global_position.x, global_position.z)
	var low: float = global_position.y - half_along(Vector3.UP)
	var is_wet: bool = low < level and _shape_land.height_at(global_position.x, global_position.z) < level - 0.05
	if is_wet and not _wet and linear_velocity.y < -1.5:
		SkillSounds.play(self, &"splash", Vector3(global_position.x, level, global_position.z), 2.0, 0.7)
		WoodChips.burst(get_parent(), Vector3(global_position.x, level, global_position.z), Vector3.UP, WoodChips.Shape.DUST, Color(0.86, 0.90, 0.93, 0.7), 16, 3.4, 0.8, 50.0, 1.1)
	_wet = is_wet
	linear_damp = 1.6 if _wet else 0.05
	angular_damp = 2.4 if _wet else ((0.05 if linear_velocity.length() > 0.6 else 4.0) if kind == Kind.STONE else 0.5)
	if not _wet:
		return
	var lift: float = mass * 9.8 * (1.75 if KINDS[kind].floats else 0.45) / 6.0
	for axis: int in 3:
		for side: float in [-1.0, 1.0]:
			var out: Vector3 = global_basis[axis] * size[axis] * 0.42 * side
			var deep: float = clampf((level - global_position.y - out.y) / 0.5 + 0.5, 0.0, 1.0)
			apply_force(Vector3.UP * lift * deep, out)


## Slowly they step aside, fast it throws them down. Children are always gone in time.
func _meet_people(pace: float) -> void:
	var reach: float = size.length() * 0.5 + CHILD_SEES
	for spot: HitSpot in HitFinder.spots(self, global_position, reach):
		if not spot.living or spot.thing == _by or spot.thing is Player:
			continue
		var at: Vector3 = spot.foot + Vector3.UP * minf(spot.height * 0.5, 0.9)
		var gap: float = far_from(at) - spot.radius
		var way: Vector3 = at - global_position
		way.y = 0.0
		if way.dot(linear_velocity) < 0.0:
			continue
		var key: Array = [spot.thing, spot.key]
		if _met.has(key) and _clock - float(_met[key]) < 0.8:
			continue
		var one := spot.thing as Figure
		var child: bool = one != null and one.look.childlike > 0.3
		if one != null and (child and gap < CHILD_SEES or pace < KNOCKS and gap < 0.45):
			_met[key] = _clock
			var aside: Vector3 = Vector3(linear_velocity.z, 0, -linear_velocity.x).normalized()
			aside *= 1.0 if aside.dot(way) >= 0.0 else -1.0
			one.wake()
			one.blow.hop((aside + way.normalized() * 0.4).normalized() * (5.0 if child else 3.2))
			one.blow.will.look_after(global_position)
		elif not child and pace >= KNOCKS and gap < 0.12:
			_met[key] = _clock
			var hit: Hit = Hit.make(TOOL, force(pace), linear_velocity, at, _by if is_instance_valid(_by) else null)
			hit.key = spot.key
			hit.fells = true
			hit.push = clampf(pace / 5.0, 0.8, 2.2)
			hit.on(spot.thing)


## Strength of a blow with it, see Hit.
func force(pace: float) -> float:
	return clampf(sqrt(mass / 100.0) * pace / 5.0, 0.4, 5.0)


func _touches(other: Node) -> void:
	var pace: float = _before.length()
	if pace < 1.2:
		return
	if other is HeavyThing and (other as HeavyThing)._firm:
		(other as HeavyThing).loosen()
		(other as HeavyThing).apply_impulse(_before * minf(mass, (other as HeavyThing).mass) * 0.5)
	SkillSounds.play(self, &"tools/stone_lands" if kind == Kind.STONE else &"tools/log_lands", global_position, linear_to_db(clampf(pace / 5.0, 0.2, 1.6)), 0.8 if mass > 200.0 else 1.0)
	var breaks: bool = pace * mass > BREAKS
	if pace < KNOCKS and not breaks or other is HeavyThing or other is Player:
		return
	var answers: Object = Hit.answers(other)
	if answers == null or answers is LabBox:
		return
	var hit: Hit = Hit.make(TOOL, force(pace), _before, near_point(global_position + _before), _by if is_instance_valid(_by) else null)
	hit.out = -_before.normalized()
	if answers is RockWall or answers is WallRock:
		if not breaks:
			return
		# One good knock, one layer.
		var wall: RockWall = answers as RockWall if answers is RockWall else (answers as WallRock).wall
		hit.strength = wall.blows * RockWall.USUAL_BLOW * 1.05
	hit.on(other)


## Blows only shove it.
func take_hit(hit: Hit) -> StringName:
	loosen()
	sleeping = false
	if hit.tool != Blast.TOOL:
		apply_impulse(hit.way * minf(60.0 * hit.strength, 200.0), (hit.at - global_position).limit_length(0.4))
	return &"stone" if kind == Kind.STONE else &"wood"
