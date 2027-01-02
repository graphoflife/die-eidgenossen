class_name TravellingLand
extends Node
## The simple land that travels along with whoever leaves a place: far land with its painted relief, woods, towns,
## ground to touch and solid things. Knows nothing of places that are built: WorldStream says when it begins, ends
## or makes room for one.

## Light of the night sky on land and woods below a flier; 0 = black in the shadow of the moon.
@export var night_fill: float = 1.6
## The fine square of a place melts into the big map within so many seconds, twice.
@export var melt_seconds: float = 1.2
## The towns of the old place stay at most so long until the new ones stand, seconds.
@export var towns_wait: float = 12.0
## How far mountains throw their shadows once zero has moved, half the side of their map in metres.
@export var shadows_reach: float = 60000.0
## Who dives, swims or drifts goes over so far before the end of a place, metres: the simple land has lakes 1.6 m deep and
## no rivers. From 70 m on river beds rise, see TrueShape.RIM.
@export var early_in_water: float = 45.0
@export_group("Coming down")
## Looks for a free spot so far around, metres.
@export var searches: float = 70.0
@export var from_tree: float = 5.0
@export var from_house: float = 4.0
## Upright part of the normal: not steeper than about 35 degrees.
@export var flattest: float = 0.82

## What everybody stands on and goes by. `inner` is the old place as long as it is there.
var shape: StreamShape
var far_land: FarLand
var squares: StreamSquares
## The woods around an open place, and those that travel along.
var woods: StreamSquares
var ground: StreamGround
var solids: StreamSolids
var relief: StreamRelief
## Those of the old place, and those that come along.
var towns: Node3D
var wide_towns: StreamTowns
## So often zero has moved, for tests.
var moved_zero: int = 0

## Everything hangs in the place one comes from.
var _place: Node3D


# --- Beginning and end ----------------------------------------------------------------

## The land of a place gets the simple one around it. home: the land of that place.
func begin(place: Node3D, home: TrueShape, big: SwissLand, shores: ShoreMap) -> void:
	_place = place
	shape = StreamShape.around(home.zero, big, shores)
	shape.inner = home
	TerrainShape.stands_in = TerrainShape.place
	TerrainShape.between = shape
	far_land = place.find_children("*", "FarLand", true, false)[0]
	far_land.reparent(place)
	far_land.close_hole()
	far_land.fit_everywhere()
	far_land.material().set_shader_parameter(&"smooth_wide", 1.0)
	_fill_night(night_fill)
	if big != home.land:
		far_land.change_land(big, melt_seconds)
	towns = place.get_node_or_null(^"World/FarTowns")
	if towns != null:
		towns.reparent(place)
	var late := place.get_node_or_null(^"World/LateTowns") as LateTowns
	if late != null:
		wide_towns = late.give_back()
		wide_towns.reparent(place)
		late.queue_free()
	_take_woods(home, big)
	# The next place paints its relief too. Whoever walks never needs a new one before that,
	# and in one go it makes the picture stand.
	LandRelief.softly = true
	relief = StreamRelief.new(far_land)
	place.add_child(relief)
	ground = StreamGround.new(StreamShape.around(home.zero, big, shores))
	ground.hole = home.half
	add_child(ground)
	_wall_in(false)
	solids = StreamSolids.new()
	add_child(solids)


## Came back before the place was gone: it has its own land around it again.
func end_at(home: TrueShape, feet: Vector3) -> void:
	if home is OpenShape:
		leave_woods_with(_place, home)
	else:
		_see_outer_forest(true)
		drop_woods()
	relief.queue_free()
	_wall_in(true)
	ground.go(feet)
	solids.queue_free()
	far_land.follow(Vector3.ZERO)
	far_land.material().set_shader_parameter(&"smooth_wide", 0.0)
	far_land.leave_true()
	_fill_night(0.0)
	if home.land != far_land.land():
		far_land.change_land(home.land, melt_seconds)
	var world: Node = _place.get_node(^"World")
	far_land.reparent(world.get_node(^"Terrain"))
	if towns != null:
		towns.reparent(world)
	elif is_instance_valid(wide_towns):
		var late := LateTowns.new(preload("res://scripts/land/far_towns.gd").new())
		world.add_child(late)
		late.begin(wide_towns, home)
	wide_towns = null


## The old place goes: the land closes where it was.
func close_over_place() -> void:
	far_land.fill_middle()
	far_land.leave_water()
	far_land.forget_place()
	squares.waits = false
	squares.fill_hole()
	ground.hole = 0.0
	shape.inner = null


## Over the end of the place that still stands?
func is_outside(who: Player) -> bool:
	var at: Vector3 = who.global_position
	return maxf(absf(at.x), absf(at.z)) > shape.inner.half - (early_in_water if Going.lies_deep(who) else 0.0)


## Is this one of the things that come along?
func owns(part: Node) -> bool:
	return part == far_land or part == towns or part == wide_towns or part == squares or part == relief


## The next place has its own of everything; what hangs in the old one goes with it.
func forget() -> void:
	far_land = null
	squares = null
	relief = null
	towns = null
	wide_towns = null


# --- Every frame ----------------------------------------------------------------------

func follow(at: Vector3, velocity: Vector3, delta: float, mark: Callable) -> void:
	far_land.follow(at)
	mark.call("far land")
	squares.follow(at, velocity, delta)
	if squares.waits and squares.is_complete():
		squares.waits = false
		_see_outer_forest(false)
	mark.call("squares")
	relief.follow(at, velocity)
	mark.call("relief")
	ground.follow(at, velocity)


func follow_solids(at: Vector3) -> void:
	if solids.is_due(at, at.y - shape.height_at(at.x, at.z)):
		solids.follow(at, shape, squares, houses_near(Vector2(at.x, at.z), solids.houses_within, true))


func follow_towns(at: Vector3, velocity: Vector3, delta: float) -> void:
	if is_instance_valid(wide_towns):
		wide_towns.follow(at, velocity, delta)


## Never through the ground: if a square of it is late, its height carries whoever walks.
func carry(who: Player, at: Vector3) -> void:
	if not OwnCraft.all(who).any(func(one: OwnCraft) -> bool: return one.is_coming()):
		for one: Node3D in ComesAlong.rides(who):
			if one is CharacterBody3D and not one.get(&"flying"):
				ground.make_sure(one.global_position)
	if who.other_way != null or ground.is_there(at):
		return
	ground.late += 1
	ground.make_sure(at)
	var floor_here: float = shape.height_at(at.x, at.z)
	if at.y < floor_here:
		who.global_position.y = floor_here
		who.velocity.y = maxf(who.velocity.y, 0.0)


## Everything that flies along gets the numbers of another zero, Swiss coordinates.
func move_zero(zero: Vector2, shores: ShoreMap, who: Player) -> void:
	var by := Vector3(shape.zero.x - zero.x, 0.0, zero.y - shape.zero.y)
	moved_zero += 1
	shape = StreamShape.around(zero, shape.land, shores)
	if TerrainShape.between != null:
		TerrainShape.between = shape
	far_land.move_zero(zero, true)
	relief.shift(Vector2(by.x, by.z))
	_place.get_node(^"Sky").call(&"move_zero", shape, by, shadows_reach)
	squares.position += by
	ground.position += by
	solids.clear()
	if is_instance_valid(wide_towns):
		wide_towns.position += by
	if is_instance_valid(towns):
		towns.position += by
	who.global_position += by
	Smooth.jump(who)
	for one: OwnCraft in OwnCraft.all(who):
		one.shift(by)
	if who.other_way != null:
		who.other_way.shape = shape
	CameraRig.of(who).shift(by)


# --- Room for a place that is seen from afar ------------------------------------------

func open_for(half: float) -> void:
	far_land.material().set_shader_parameter(&"half_place", half)
	squares.keep_out(Rect2(_middle() - Vector2.ONE * half, Vector2.ONE * half * 2.0))
	if is_instance_valid(wide_towns):
		wide_towns.leave_out(half)


func close_again() -> void:
	far_land.material().set_shader_parameter(&"half_place", 0.0)
	squares.fill_hole()
	if is_instance_valid(wide_towns):
		wide_towns.leave_out(0.0)


## Zero, in the numbers of the squares.
func _middle() -> Vector2:
	return Vector2(-squares.position.x, -squares.position.z)


# --- Woods ----------------------------------------------------------------------------

## The woods around an open place come along as they are. Around a modelled one stand others: the new
## ones are seen once they are there.
func _take_woods(home: TrueShape, big: SwissLand) -> void:
	squares = woods if is_instance_valid(woods) and woods.home == _place else null
	if squares == null:
		squares = StreamSquares.new(StreamShape.around(home.zero, big, shape.shores))
		squares.keep_out(Rect2(-Vector2.ONE * home.half, Vector2.ONE * home.half * 2.0))
		squares.waits = true
		keep_woods(squares, _place)
	squares.led = true


## The woods hang here, below no place: a thousand trees and more take long to hang up again.
func keep_woods(of: StreamSquares, home: Node) -> void:
	if is_instance_valid(woods) and woods != of:
		woods.queue_free()
	woods = of
	woods.home = home
	add_child(woods)


## They go little by little; whoever leaves again meanwhile gets new ones, never those that are going.
func drop_woods() -> void:
	GentleEnd.let_go(squares)
	if woods == squares:
		woods = null


## The woods stay with the open place that stands now.
func leave_woods_with(place: Node3D, land: TrueShape) -> void:
	squares.keep_out(Rect2(_middle() - Vector2.ONE * land.half, Vector2.ONE * land.half * 2.0))
	squares.led = false
	squares.waits = false
	squares.home = place
	create_tween().tween_method(squares.fill_night, night_fill * 0.6, 0.0, 2.0)


func _see_outer_forest(on: bool) -> void:
	for slope: Node in get_tree().get_nodes_in_group(&"outer_forest"):
		if _place.is_ancestor_of(slope):
			(slope as Node3D).visible = on


# --- Towns, walls, night --------------------------------------------------------------

## Towns that come along, also where the old place stood. The old ones stay until
## the new ones stand around.
func renew_towns() -> void:
	if is_instance_valid(wide_towns):
		wide_towns.leave_out(0.0)
		return
	wide_towns = StreamTowns.new(squares.shape)
	wide_towns.position = squares.position
	wide_towns.visible = false
	_place.add_child(wide_towns)
	var fresh: StreamTowns = wide_towns
	var began: int = Time.get_ticks_msec()
	while is_instance_valid(fresh) and not fresh.is_complete() and Time.get_ticks_msec() - began < towns_wait * 1000.0:
		await get_tree().process_frame
	if not is_instance_valid(fresh):
		return
	fresh.visible = true
	if is_instance_valid(towns):
		towns.queue_free()
	towns = null


func houses_near(here: Vector2, far: float, ruled: bool = false) -> Array[Transform3D]:
	var houses: Array[Transform3D] = []
	if is_instance_valid(wide_towns):
		houses = wide_towns.houses_near(here, far, ruled)
	if is_instance_valid(towns) and towns.is_inside_tree() and not (is_instance_valid(wide_towns) and wide_towns.visible):
		houses.append_array(StreamTowns.houses_of(towns, towns.position, here, far))
	return houses


## The nearest free spot to come down on: dry, not too steep, away from simple trees and houses.
func free_spot(at: Vector3) -> Vector3:
	var here := Vector2(at.x, at.z)
	if squares == null or shape.is_wet(at.x, at.z):
		return at
	var trees: PackedVector2Array = squares.trees_near(here, searches + from_tree)
	var houses: Array[Transform3D] = houses_near(here, searches + from_house)
	var away: float = 0.0
	while away <= searches:
		var steps: int = maxi(ceili(TAU * away / 2.5), 1)
		for i: int in steps:
			var spot: Vector2 = here + Vector2.from_angle(i * TAU / steps) * away
			if _is_free(spot, trees, houses):
				return Vector3(spot.x, shape.height_at(spot.x, spot.y), spot.y)
		away += 2.0
	return at


func _is_free(spot: Vector2, trees: PackedVector2Array, houses: Array[Transform3D]) -> bool:
	for tree: Vector2 in trees:
		if tree.distance_to(spot) < from_tree:
			return false
	for house: Transform3D in houses:
		if StreamTowns.from_wall(house, spot) < from_house:
			return false
	return not shape.is_wet(spot.x, spot.y) and shape.normal_at(spot.x, spot.y).y > flattest


## A place without neighbours of its own ends at walls that nobody sees: not for who has left it.
func _wall_in(on: bool) -> void:
	var walls := _place.get_node_or_null(^"World/Terrain/Walls") as Node
	if walls != null:
		walls.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


## Fades the light of the night sky in or out.
func _fill_night(to: float) -> void:
	var land: ShaderMaterial = far_land.material()
	var from: Variant = land.get_shader_parameter(&"night_fill")
	var fade: Tween = far_land.create_tween()
	fade.tween_method(func(share: float) -> void:
		land.set_shader_parameter(&"night_fill", share)
		if is_instance_valid(squares):
			squares.fill_night(share * 0.6), from if from is float else 0.0, to, 2.0)
