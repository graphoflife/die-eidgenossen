class_name MovesYard
extends Node3D
## Walls, blocks, stairs, beams, gaps and ramps with their sizes written on
## them, to try every movement.

## Thin walls to jump over and thick blocks to climb on, metres high.
@export var walls: Array[float] = [0.5, 0.8, 1.1]
@export var blocks: Array[float] = [0.9, 1.3, 1.7, 2.1]
@export var ramps_deg: Array[float] = [20.0, 35.0, 45.0, 55.0]
@export var gaps: Array[float] = [1.5, 2.2, 2.9]

const PLATFORM: float = 1.8

var _sketch := MeshSketch.new()
var _body := StaticBody3D.new()
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 3
	position.y = DevShape.LEVEL
	add_child(_body)
	for i: int in walls.size():
		_block(Vector3(-44.0 + i * 5.0, 0, -8.0), Vector3(3.6, walls[i], 0.32), BuildingParts.STONE, "%.1f m" % walls[i])
	for i: int in blocks.size():
		_block(Vector3(-28.0 + i * 5.0, 0, -9.0), Vector3(3.6, blocks[i], 2.6), BuildingParts.PLANK, "%.1f m" % blocks[i])
	_stairs_and_beams()
	_ramps()
	_crawl_way()
	BuildingParts.add_mesh(self, _sketch)


## A box that stands on the ground at `foot`, made of courses.
func _block(foot: Vector3, size: Vector3, color: Color, text: String = "") -> void:
	var courses: int = maxi(roundi(size.y / 0.28), 1)
	for i: int in courses:
		var high: float = size.y / courses
		_sketch.box(foot + Vector3(0, (i + 0.5) * high, 0), Vector3(size.x, high, size.z) + Vector3(1, 0, 1) * _rng.randf_range(-0.03, 0.0), BuildingParts.shade(color, _rng))
	BuildingParts.add_box(_body, foot + Vector3(0, size.y * 0.5, 0), size)
	if text != "":
		add_child(Station.write(text, foot + Vector3(0, minf(size.y * 0.5, 1.2), size.z * 0.5 + 0.02), 0.0, 0.0042))


## Up the stairs, along the beam, across the gaps.
func _stairs_and_beams() -> void:
	const STEPS: int = 10
	for i: int in STEPS:
		_block(Vector3(-44.0 + i * 0.32, 0, -20.0), Vector3(0.34, PLATFORM * (i + 1) / STEPS, 2.2), BuildingParts.STONE)
	_block(Vector3(-39.6, 0, -20.0), Vector3(2.4, PLATFORM, 2.6), BuildingParts.STONE, "stairs")
	var x: float = -38.4
	_beam(Vector3(x, PLATFORM - 0.12, -20.0), 6.0)
	x += 6.0
	for gap: float in gaps:
		_block(Vector3(x + 1.0, 0, -20.0), Vector3(2.0, PLATFORM, 2.4), BuildingParts.STONE, "gap %.1f m" % gap)
		x += 2.0 + gap
	_block(Vector3(x + 1.0, 0, -20.0), Vector3(2.0, PLATFORM, 2.4), BuildingParts.STONE)


func _beam(from: Vector3, long: float) -> void:
	_sketch.box(from + Vector3(long * 0.5, 0, 0), Vector3(long, 0.24, 0.30), BuildingParts.OLD_LOG)
	BuildingParts.add_box(_body, from + Vector3(long * 0.5, 0, 0), Vector3(long, 0.24, 0.30))


func _ramps() -> void:
	const LONG: float = 7.0
	for i: int in ramps_deg.size():
		var angle: float = deg_to_rad(ramps_deg[i])
		var turn := Basis(Vector3.RIGHT, angle)
		var middle := Vector3(-41.0 + i * 6.0, 0, -31.0) + turn * Vector3(0, -0.2, -LONG * 0.5)
		_sketch.box(middle, Vector3(3.6, 0.4, LONG), BuildingParts.shade(BuildingParts.PLANK, _rng), turn)
		BuildingParts.add_box(_body, middle, Vector3(3.6, 0.4, LONG), turn)
		var top := Vector3(0, sin(angle), -cos(angle)) * LONG
		_block(Vector3(middle.x, 0, -31.0 + top.z - 1.3), Vector3(3.6, top.y, 2.8), BuildingParts.STONE)
		add_child(Station.write("%d°" % int(ramps_deg[i]), Vector3(middle.x - 2.1, 1.2, -30.8), 0.0, 0.0050))


## Only fits someone who sneaks.
func _crawl_way() -> void:
	for side: float in [-1.0, 1.0]:
		_block(Vector3(-14.0 + side * 0.9, 0, -30.0), Vector3(0.3, 1.32, 5.0), BuildingParts.STONE)
	_sketch.box(Vector3(-14.0, 1.42, -30.0), Vector3(2.2, 0.2, 5.0), BuildingParts.PLANK)
	BuildingParts.add_box(_body, Vector3(-14.0, 1.42, -30.0), Vector3(2.2, 0.2, 5.0))
	add_child(Station.write("sneak", Vector3(-14.0, 1.45, -27.48), 0.0, 0.0042))
