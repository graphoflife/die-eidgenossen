class_name ChapelBridge
extends Node3D
## The chapel bridge through the times. Its oldest piles were cut in 1356, a
## letter names it in 1367. Until the 19th century it was about 279 metres long
## and part of the town wall towards the lake; 205 metres stand today. In August
## 1993 most of it burnt. Sources: docs/LUCERNE_1478.md.

enum Stage { AUTO = -1, NONE, BUILDING, WHOLE, BURNT, SHORT, BURNING }

const FIRST_YEAR: int = 1356
const DONE_YEAR: int = 1367
const SHORT_YEAR: int = 1838
const FIRE_YEAR: int = 1993

## In the year of the fire: is it the night itself, or a day after it? Chosen in
## the F1 panel, see bridge_times.gd.
static var in_flames: bool = false

## AUTO follows the year of the world. Tests and stories may choose.
@export var stage: Stage = Stage.AUTO
@export var width: float = 3.2
@export var open_lake := Vector2(150, 90)

@export_group("Stages")
## While it is built, from the chapel: share with roof, with boards, with legs.
@export var roofed_done: float = 0.22
@export var deck_done: float = 0.5
@export var legs_done: float = 0.66
## Burnt between these shares of the way.
@export var fire := Vector2(0.14, 0.88)
## Stone ends of the short bridge: breadth, depth, and height over the water.
@export var pier := Vector2(13.0, 9.0)
@export var pier_top: float = 0.93

## Course from St Peter's chapel past the water tower to the south shore.
var line: PackedVector2Array = Plan1478.bridge("kapellbruecke")


static func stage_of(year: int) -> Stage:
	if year < FIRST_YEAR:
		return Stage.NONE
	if year < DONE_YEAR:
		return Stage.BUILDING
	if year == FIRE_YEAR:
		return Stage.BURNING if in_flames else Stage.BURNT
	if year >= SHORT_YEAR:
		return Stage.SHORT
	return Stage.WHOLE


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	var now: Stage = stage_of(WorldTime.year) if stage == Stage.AUTO else stage
	match now:
		Stage.WHOLE:
			_build(line, true)
		Stage.SHORT:
			# The ends on both shores are gone.
			_build(line.slice(1, 4), false)
			_piers()
		Stage.BUILDING:
			_build(line, false, _half_built)
			var works := preload("res://scripts/lucerne1478/bridge_works.gd").new()
			works.line = line
			works.share = legs_done
			works.width = width
			add_child(works)
		Stage.BURNT:
			# Both heads of the bridge and the tower were saved.
			_build(line.slice(1, 4), false, _burnt)
			_piers()
		Stage.BURNING:
			_build(line.slice(1, 4), false, _burning)
			_piers()
			var flames := preload("res://scripts/lucerne1478/bridge_fire.gd").new()
			flames.line = line.slice(1, 4)
			flames.share = fire
			add_child(flames)


func _half_built(share: float) -> TrestleBridge.Work:
	if share < roofed_done:
		return TrestleBridge.Work.DONE
	if share < deck_done:
		return TrestleBridge.Work.DECK
	return TrestleBridge.Work.LEGS if share < legs_done else TrestleBridge.Work.NONE


func _burnt(share: float) -> TrestleBridge.Work:
	return TrestleBridge.Work.BURNT if share > fire.x and share < fire.y else TrestleBridge.Work.DONE


func _burning(share: float) -> TrestleBridge.Work:
	return TrestleBridge.Work.BURNING if share > fire.x and share < fire.y else TrestleBridge.Work.DONE


## By the time of the short bridge the shore had moved out to its ends.
func _piers() -> void:
	var sketch := MeshSketch.new()
	var body := StaticBody3D.new()
	var water: float = TerrainShape.shared().water_line()
	for end: Array in [[line[1], line[1] - line[2]], [line[3], line[3] - line[2]]]:
		var out: Vector2 = (end[1] as Vector2).normalized()
		var middle: Vector2 = (end[0] as Vector2) + out * pier.y * 0.5
		var size := Vector3(pier.x, 5.0, pier.y)
		var turn := Basis(Vector3.UP, atan2(out.x, out.y))
		var at := Vector3(middle.x, water + pier_top - size.y * 0.5, middle.y)
		sketch.box(at, size, TownParts.STONE, turn)
		sketch.box(at + Vector3.UP * (size.y * 0.5 - 0.08), size * Vector3(1.0, 0.0, 1.0) + Vector3(0.3, 0.2, 0.3), TownParts.STONE * 1.2, turn)
		BuildingParts.add_box(body, at, size, turn)
	BuildingParts.add_mesh(self, sketch)
	add_child(body)


func _build(course: PackedVector2Array, walled: bool, work := Callable()) -> void:
	var bridge := TrestleBridge.new()
	bridge.line = course
	bridge.width = width
	bridge.work = work
	# A small gatehouse stands at each end, in the wall along the lake.
	bridge.gate_houses = walled
	bridge.gate_eaves = 5.5
	bridge.gate_rise = 2.7
	bridge.gate_roof = TrestleBridge.SHINGLES[1]
	if walled:
		bridge.lake = open_lake
		bridge.around = Plan1478.site("wasserturm")
	add_child(bridge)
