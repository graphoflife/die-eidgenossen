class_name StrawMan
extends Node3D
## Practice figure for the sword; rocks when it is hit.

var _lean := Vector2.ZERO
var _speed := Vector2.ZERO
var hits: int = 0


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	var sketch := MeshSketch.new()
	var straw := Color(0.52, 0.40, 0.17, 0.1)
	sketch.stick(Vector3(0, -0.4, 0), Vector3(0, 1.1, 0), 0.06, 0.05, 7, BuildingParts.OLD_LOG)
	sketch.stick(Vector3(0, 0.78, 0), Vector3(0, 1.10, 0), 0.17, 0.21, 10, straw)
	sketch.stick(Vector3(0, 1.10, 0), Vector3(0, 1.42, 0), 0.21, 0.17, 10, straw)
	sketch.stick(Vector3(0, 1.50, 0), Vector3(0, 1.76, 0), 0.10, 0.09, 9, straw)
	sketch.stick(Vector3(-0.62, 1.34, 0), Vector3(0.62, 1.34, 0), 0.055, 0.055, 7, straw)
	for up: float in [0.95, 1.25]:
		sketch.stick(Vector3(0, up, 0), Vector3(0, up + 0.035, 0), 0.225, 0.225, 10, BuildingParts.DARK)
	BuildingParts.add_mesh(self, sketch)
	var body := StaticBody3D.new()
	add_child(body)
	BuildingParts.add_box(body, Vector3(0, 0.9, 0), Vector3(0.36, 1.8, 0.36))


func take_hit(hit_by: Hit) -> StringName:
	hits += 1
	var way: Vector3 = global_basis.inverse() * hit_by.way
	_speed += Vector2(way.z, -way.x) * 3.2 * hit_by.strength
	return &"straw"


func hit(side: SwordPlay.Cut) -> void:
	hits += 1
	_speed += [Vector2(-2.4, 0), Vector2(-0.8, 2.2), Vector2(-0.8, -2.2), Vector2(-3.0, 0)][side]


func _process(delta: float) -> void:
	_speed += (-_lean * 90.0 - _speed * 5.0) * delta
	_lean += _speed * delta
	rotation.x = _lean.x
	rotation.z = _lean.y
