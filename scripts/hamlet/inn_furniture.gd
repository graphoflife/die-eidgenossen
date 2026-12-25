class_name InnFurniture
extends Node3D
## Hearth, tables, benches and small things in the inn's room. Origin: middle
## of the floor. +z is the door side.

## Light of the hearth.
var fire_energy: float = 2.5
var room := Vector3(9.75, 2.35, 8.75)

var _rng := RandomNumberGenerator.new()
var _sketch := MeshSketch.new()
var _body := StaticBody3D.new()


func _ready() -> void:
	_rng.seed = 14
	add_child(_body)
	_build_hearth(Vector3(room.x * 0.5 - 1.25, 0, -room.z * 0.5 + 1.35))
	_build_table(Vector3(-2.6, 0, 1.7), 0.04, true)
	_build_table(Vector3(-2.5, 0, -2.0), -0.05, true)
	_build_table(Vector3(0.7, 0, -0.1), 1.52, false)
	_build_shelf()
	_build_corner()
	BuildingParts.add_mesh(self, _sketch)


## Raised stone hearth with a wooden smoke hood and a kettle on a chain.
func _build_hearth(at: Vector3) -> void:
	StoneWork.hearth(_sketch, at, Vector3(2.1, 0.43, 1.8), _rng)
	# Sooty stones protect the log walls.
	StoneWork.sooty_wall(_sketch, Transform3D(Basis.IDENTITY, Vector3(at.x - 1.15, 0.0, -room.z * 0.5 + 0.10)), 2.3, 2.0, _rng)
	StoneWork.sooty_wall(_sketch, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(room.x * 0.5 - 0.10, 0.0, at.z - 1.15)), 2.3, 2.0, _rng)
	var hood: float = room.y - 0.42
	for side: float in [-1.0, 1.0]:
		_sketch.box(at + Vector3(side * 1.05, hood, 0), Vector3(0.08, 0.55, 2.1), BuildingParts.DARK)
		_sketch.box(at + Vector3(0, hood, side * 1.02), Vector3(2.1, 0.55, 0.08), BuildingParts.DARK)
	_sketch.box(at + Vector3(0, room.y - 0.12, 0), Vector3(0.07, 0.07, 2.1), BuildingParts.DARK)
	_sketch.stick(at + Vector3(0, 1.42, 0), at + Vector3(0, room.y - 0.1, 0), 0.012, 0.012, 4, Color(0.02, 0.02, 0.02, 0))
	var iron := Color(0.028, 0.027, 0.027, 0.0)
	_sketch.stick(at + Vector3(0, 1.1, 0), at + Vector3(0, 1.22, 0), 0.13, 0.22, 9, iron)
	_sketch.stick(at + Vector3(0, 1.22, 0), at + Vector3(0, 1.42, 0), 0.22, 0.19, 9, iron)
	BuildingParts.add_box(_body, at + Vector3(0, 0.7, 0), Vector3(2.15, 1.4, 1.85))
	var fire := HearthFire.new()
	fire.light_energy = fire_energy
	fire.light_range = maxf(room.x, 7.0)
	fire.sway = 1.0 + (fire_energy - 2.5)
	fire.position = at + Vector3(0, 0.43, 0)
	add_child(fire)


func _build_table(at: Vector3, turn: float, with_light: bool) -> void:
	var basis_turned := Basis(Vector3.UP, turn)
	var long: float = 2.1
	for i: int in 3:
		_sketch.box(at + basis_turned * Vector3(0, 0.74, (i - 1) * 0.26), Vector3(long, 0.06, 0.25), BuildingParts.shade(BuildingParts.PLANK, _rng), basis_turned)
	for end: float in [-1.0, 1.0]:
		_sketch.box(at + basis_turned * Vector3(end * 0.8, 0.36, 0), Vector3(0.09, 0.72, 0.55), BuildingParts.shade(BuildingParts.PLANK, _rng), basis_turned)
		_sketch.box(at + basis_turned * Vector3(0, 0.43, end * 0.72), Vector3(long, 0.06, 0.28), BuildingParts.shade(BuildingParts.PLANK, _rng), basis_turned)
		for leg: float in [-0.8, 0.8]:
			_sketch.box(at + basis_turned * Vector3(leg, 0.2, end * 0.72), Vector3(0.07, 0.42, 0.22), BuildingParts.shade(BuildingParts.LOG, _rng), basis_turned)
	BuildingParts.add_box(_body, at + Vector3(0, 0.4, 0), Vector3(long, 0.8, 1.75), basis_turned)
	# Turned wooden cups, a jug, a bowl, half a loaf.
	for i: int in 3:
		var spot: Vector3 = at + basis_turned * Vector3(_rng.randf_range(-0.85, 0.85), 0.77, _rng.randf_range(-0.26, 0.26))
		_sketch.stick(spot, spot + Vector3.UP * 0.1, 0.034, 0.045, 7, BuildingParts.shade(BuildingParts.CUT_WOOD * 0.7, _rng))
	var jug: Vector3 = at + basis_turned * Vector3(0.45, 0.77, 0.05)
	var clay := Color(0.17, 0.075, 0.04, 0.0)
	Turned.jug(_sketch, jug, Color(clay * 0.55, 0.35), at.x)
	var loaf: Vector3 = at + basis_turned * Vector3(-0.5, 0.8, 0.1)
	Turned.draw(_sketch, Transform3D(Basis.IDENTITY, loaf), Turned.LOAF, Color(0.120, 0.062, 0.024, 0.35))
	if with_light:
		_add_tallow_light(at + basis_turned * Vector3(0.1, 0.77, -0.02))


func _add_tallow_light(at: Vector3) -> void:
	_sketch.stick(at, at + Vector3.UP * 0.035, 0.07, 0.085, 8, Color(0.15, 0.07, 0.04, 0.0))
	_sketch.stick(at + Vector3.UP * 0.03, at + Vector3.UP * 0.09, 0.018, 0.014, 5, Color(0.5, 0.45, 0.33, 0.0))
	var flame := MeshInstance3D.new()
	var drop := SphereMesh.new()
	drop.radius = 0.011
	drop.height = 0.05
	drop.radial_segments = 6
	drop.rings = 3
	flame.mesh = drop
	flame.position = at + Vector3.UP * 0.12
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.78, 0.42)
	flame.material_override = glow
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flame)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.84, 0.64)
	light.light_energy = 0.55
	light.omni_range = 3.2
	light.position = at + Vector3.UP * 0.22
	light.distance_fade_enabled = true
	light.distance_fade_begin = 30.0
	light.distance_fade_length = 10.0
	add_child(light)


## Boards with bowls and jugs on the wall opposite the hearth.
func _build_shelf() -> void:
	var x: float = -room.x * 0.5 + 0.18
	for y: float in [1.25, 1.65]:
		_sketch.box(Vector3(x, y, -1.6), Vector3(0.3, 0.04, 2.0), BuildingParts.shade(BuildingParts.PLANK, _rng))
		for i: int in 7:
			var at := Vector3(x, y + 0.02, -2.45 + i * 0.28)
			var color: Color = Color(0.17, 0.075, 0.04, 0.0) if _rng.randf() < 0.4 else BuildingParts.CUT_WOOD * 0.6
			_sketch.stick(at, at + Vector3.UP * _rng.randf_range(0.06, 0.2), 0.05, _rng.randf_range(0.06, 0.1), 7, BuildingParts.shade(color, _rng))


## Barrels, firewood and a chest between door and hearth.
func _build_corner() -> void:
	for spot: Vector3 in [Vector3(room.x * 0.5 - 0.5, 0, 0.7), Vector3(room.x * 0.5 - 0.48, 0, 1.45)]:
		_sketch.stick(spot, spot + Vector3.UP * 0.42, 0.27, 0.34, 11, BuildingParts.shade(BuildingParts.PLANK, _rng))
		_sketch.cut_log(spot + Vector3.UP * 0.8, spot + Vector3.UP * 0.83, 0.25, BuildingParts.DARK, BuildingParts.PLANK)
		_sketch.stick(spot + Vector3.UP * 0.42, spot + Vector3.UP * 0.84, 0.34, 0.27, 11, BuildingParts.shade(BuildingParts.PLANK, _rng))
		for y: float in [0.16, 0.68]:
			_sketch.stick(spot + Vector3.UP * y, spot + Vector3.UP * (y + 0.05), 0.325, 0.325, 11, BuildingParts.DARK)
		BuildingParts.add_box(_body, spot + Vector3.UP * 0.42, Vector3(0.62, 0.86, 0.62))
	for row: int in 4:
		for i: int in 5:
			var at := Vector3(2.15 - i * 0.17, 0.08 + row * 0.15, -room.z * 0.5 + 0.12)
			_sketch.cut_log(at, at + Vector3(0, 0, 0.5), 0.075, BuildingParts.shade(BuildingParts.OLD_LOG, _rng), BuildingParts.shade(BuildingParts.CUT_WOOD, _rng))
	BuildingParts.add_box(_body, Vector3(1.8, 0.35, -room.z * 0.5 + 0.35), Vector3(0.95, 0.7, 0.6))
