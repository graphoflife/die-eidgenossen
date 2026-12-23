class_name TackleView
extends Node3D
## Rod, line and float as one sees them. Fishing says where the hands hold the
## rod, what the line does and how the float lies.

const ROD := Color(0.30, 0.19, 0.09)
const LINE := Color(0.80, 0.78, 0.70)

@export var rod_length: float = 3.1
## Width of the line on the picture, pixels; so it stays visible far away.
@export var line_pixels: float = 1.5
## The float is drawn so many times its true size, or nobody could read it.
@export var float_size: float = 1.5

var bend: float = 0.0
## Where the line pulls the tip to.
var pull := Vector3.DOWN
var sag: float = 0.0

var _rod := Cord.new(ROD)
var _line := Cord.new(LINE)
var _float := MeshInstance3D.new()
var _shown_bend: float = 0.0
var _tip := Vector3.ZERO


func _ready() -> void:
	add_child(_rod)
	add_child(_line)
	# Cork, red above so that one sees it, with a goose quill through it.
	var sketch := MeshSketch.new()
	sketch.stick(Vector3(0, -0.055, 0), Vector3(0, -0.005, 0), 0.010, 0.030, 9, Color(0.36, 0.24, 0.13, 0.0))
	sketch.stick(Vector3(0, -0.005, 0), Vector3(0, 0.050, 0), 0.030, 0.012, 9, Color(0.78, 0.10, 0.03, 0.0))
	sketch.stick(Vector3(0, 0.045, 0), Vector3(0, 0.150, 0), 0.0055, 0.0035, 6, Color(0.93, 0.90, 0.80, 0.0))
	_float.mesh = sketch.commit()
	_float.material_override = BuildingParts.material()
	_float.top_level = true
	add_child(_float)


func tip() -> Vector3:
	return _tip


func float_at() -> Vector3:
	return _float.global_position


## lies: 0 upright, 1 flat on the water.
func put_float(at: Vector3, lies: float = 0.0, shown: bool = true) -> void:
	_float.global_transform = Transform3D(Basis(Vector3(0.8, 0, 0.6), lies * 1.35).scaled(Vector3.ONE * float_size), at)
	_float.visible = shown


## rod: the grip in the world, y along the rod.
func draw(rod: Transform3D, line_end: Vector3, delta: float) -> void:
	_shown_bend = lerpf(_shown_bend, bend, 1.0 - exp(-14.0 * delta))
	var points := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i: int in 13:
		var t: float = i / 12.0
		points.append(rod * Vector3(0, -0.35 + (rod_length + 0.35) * t, 0) + pull * _shown_bend * t * t * t * 1.25)
		radii.append(lerpf(0.0135, 0.0030, t))
	_rod.draw(points, radii)
	_tip = points[12]
	var eye: Camera3D = get_viewport().get_camera_3d()
	var hang: PackedVector3Array = Cord.hanging(_tip, line_end, sag, 14)
	var thick := PackedFloat32Array()
	var per_metre: float = tan(deg_to_rad(eye.fov) * 0.5) * 2.0 / get_viewport().get_visible_rect().size.y if eye != null else 0.001
	for at: Vector3 in hang:
		thick.append(maxf(0.0011, line_pixels * 0.5 * per_metre * (eye.global_position.distance_to(at) if eye != null else 5.0)))
	_line.draw(hang, thick)
