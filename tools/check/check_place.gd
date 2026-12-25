extends Node
## Walks and measures a whole place without a person. Open one of the scenes
## tools/check_*.tscn and press F6; they can run at the same time, also headless.
## Prints how many places of each kind it found; the places themselves go to
## .godot/check/. What the parts do: docs/BUILDING_KIT.md.

@export var place: StringName = &"lucerne_1478"
@export_enum("lines", "bumps_west", "bumps_east", "corners", "robots", "traps") var part: String = "lines"
@export_group("Long things")
@export var sample: float = 0.25
@export var step_seen: float = 0.06    ## a jump in height that one notices
@export var offset_seen: float = 0.10  ## a jump of the face that one notices
@export_group("Bumps")
@export var grid: float = 2.0
@export var look: float = 2.6
@export var apart: float = 0.55        ## so far shape and collision may differ
@export var town_reach: float = 6.0
@export_group("Robots")
@export var starts: int = 700

const HEIGHTS: Array[float] = [0.12, 0.2, 0.28, 0.36, 0.44, 0.52, 0.6, 0.7, 0.8, 0.95, 1.1, 1.3, 1.6]

var _shape: TerrainShape
var _space: PhysicsDirectSpaceState3D
var _found := Findings.new()
var _world: Node3D


func _ready() -> void:
	Season.use(&"spring")
	Weather.auto_change = false
	await get_tree().process_frame
	get_tree().current_scene = null
	var began: int = Time.get_ticks_msec()
	get_tree().change_scene_to_file(Journey.scene_of(place))
	await get_tree().scene_changed
	print("place ready after %d ms" % (Time.get_ticks_msec() - began))
	began = Time.get_ticks_msec()
	_shape = TerrainShape.shared()
	_world = get_tree().current_scene.get_node("World")
	for i: int in 4:
		await get_tree().physics_frame
	if part in ["lines", "corners", "bumps_west", "bumps_east"]:
		var area := Rect2(-640, -640, 1280, 1280)
		if part == "bumps_west":
			area = Rect2(-520, -380, 340, 900)
		elif part == "bumps_east":
			area = Rect2(-180, -380, 340, 900)
		var copy := VisibleCopy.new(_world, area)
		print("%d meshes made touchable after %d ms" % [copy.meshes, Time.get_ticks_msec() - began])
		await get_tree().physics_frame
		await get_tree().physics_frame
		_space = _world.get_world_3d().direct_space_state
		match part:
			"lines": CheckLines.new(self).run()
			"corners": CheckCorners.new(self).run()
			_: CheckBumps.new(self).run(area)
	else:
		_space = _world.get_world_3d().direct_space_state
		var walk := CheckWalks.new(self)
		if part == "robots":
			walk.streets()
		else:
			walk.traps()
	_found.report("%s_%s" % [place, part])
	print("check %s %s: %d places, %d ms" % [place, part, _found.count(), Time.get_ticks_msec() - began])
	get_tree().quit(0)


func shape() -> TerrainShape:
	return _shape


func world() -> Node3D:
	return _world


func found() -> Findings:
	return _found


## Straight line from one point to another; empty if nothing is in the way.
func ray(from: Vector3, to: Vector3, seen: bool) -> Dictionary:
	var ask := PhysicsRayQueryParameters3D.create(from, to, VisibleCopy.LAYER if seen else 1)
	ask.hit_from_inside = false
	return _space.intersect_ray(ask)


func is_solid_near(at: Vector3, reach: float) -> bool:
	var ball := SphereShape3D.new()
	ball.radius = reach
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = ball
	ask.transform.origin = at
	ask.collision_mask = 1
	return not _space.intersect_shape(ask, 1).is_empty()


func is_inside(at: Vector3) -> bool:
	var ask := PhysicsPointQueryParameters3D.new()
	ask.position = at
	ask.collision_mask = 1
	return not _space.intersect_point(ask, 1).is_empty()


## Water, or the bed below it.
func is_wet(at: Vector2) -> bool:
	return _shape.height_at(at.x, at.y) < _shape.water_level_at(at.x, at.y) + 0.05
