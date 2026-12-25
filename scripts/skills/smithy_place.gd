class_name SmithyPlace
extends Node3D
## Forge, bellows, anvil and tub, with the places where smith and iron belong.
## Local: the smith looks towards -z.

var fire: Transform3D
var anvil: Transform3D
var tub: Transform3D
var lever: Transform3D
var at_fire: Transform3D
var at_anvil: Transform3D
var at_tub: Transform3D

## Brick and grey stone, no moss: a forge is warm and dry.
const BRICK := Color(0.300, 0.120, 0.075, 1.0)
const GREY := Color(0.235, 0.225, 0.215, 1.0)
const COAL := Color(0.022, 0.020, 0.020)

var _flame: HearthFire
var _glow := StandardMaterial3D.new()


func _ready() -> void:
	_build()
	fire = global_transform * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5 + 0.25), Vector3(-0.05, 0.99, -1.28))
	anvil = global_transform * Transform3D(Basis(Vector3.UP, -PI * 0.5) * Basis(Vector3.RIGHT, -PI * 0.5) , Vector3(1.55, 0.815, -0.18))
	tub = global_transform * Transform3D(Basis(Vector3.RIGHT, PI), Vector3(2.75, 0.92, 0.0))
	lever = global_transform * Transform3D(Basis.IDENTITY, Vector3(0.52, 1.30, -0.92))
	at_fire = global_transform * Transform3D(Basis.IDENTITY, Vector3(0.10, 0, -0.42))
	at_anvil = global_transform * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(0.88, 0, -0.12))
	at_tub = global_transform * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(2.08, 0, 0.0))


## 0-1: the bellows make the flames grow.
func blow(how_much: float) -> void:
	_flame.light_energy = 1.4 + 3.6 * how_much
	_flame.scale = Vector3.ONE * (0.62 + 0.35 * how_much)
	_glow.emission_energy_multiplier = 1.5 + 1.5 * how_much


func _build() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 14
	var sketch := MeshSketch.new()
	var body := StaticBody3D.new()
	add_child(body)
	# Forge of rough stones with a pit for the coals.
	for row: int in 4:
		for k: int in 5:
			var size := Vector3(0.37, 0.21, 0.98) * rng.randf_range(0.96, 1.03)
			sketch.box(Vector3(-0.78 + k * 0.38 + (0.08 if row % 2 else 0.0), 0.11 + row * 0.205, -1.35), size, BuildingParts.shade(BRICK, rng, 0.25))
	for side: Array in [[Vector3(0, 0.90, -1.80), Vector3(1.9, 0.18, 0.18)], [Vector3(-0.60, 0.90, -1.35), Vector3(0.62, 0.16, 0.85)], [Vector3(0.62, 0.90, -1.35), Vector3(0.62, 0.16, 0.85)]]:
		sketch.box(side[0], side[1], BuildingParts.shade(GREY, rng, 0.12))
	var coals := MeshSketch.new()
	var hot := MeshSketch.new()
	for k: int in 90:
		var at := Vector3(rng.randf_range(-0.28, 0.28), rng.randf_range(0.83, 0.90), rng.randf_range(-1.68, -0.98))
		# The hot ones lie in the middle, dark ones between and around them.
		var glows: bool = Vector2(at.x, at.z + 1.33).length() < rng.randf_range(0.08, 0.38)
		(hot if glows else coals).box(at - Vector3.UP * (0.015 if glows else 0.0), Vector3.ONE * rng.randf_range(0.045, 0.085), COAL, Basis(Vector3(rng.randf(), 1, rng.randf()).normalized(), rng.randf() * TAU))
	BuildingParts.add_box(body, Vector3(0, 0.46, -1.35), Vector3(1.95, 0.95, 1.05))
	# Bellows with a pole.
	sketch.stick(Vector3(1.25, 0.95, -1.75), Vector3(0.75, 0.95, -1.75), 0.30, 0.05, 8, Color(0.20, 0.10, 0.045, 0.0))
	sketch.stick(Vector3(1.05, 0, -2.0), Vector3(1.05, 1.85, -2.0), 0.05, 0.045, 7, BuildingParts.OLD_LOG)
	sketch.stick(Vector3(1.30, 1.72, -2.15), Vector3(0.52, 1.30, -0.86), 0.026, 0.020, 7, BuildingParts.CUT_WOOD)
	# Anvil on its block.
	sketch.cut_log(Vector3(1.55, 0, -0.15), Vector3(1.55, 0.56, -0.15), 0.25, BuildingParts.OLD_LOG, BuildingParts.CUT_WOOD, 12)
	BuildingParts.add_box(body, Vector3(1.55, 0.40, -0.15), Vector3(0.42, 0.80, 0.50))
	# Tub.
	StreetProps.barrel(sketch, Transform3D(Basis.IDENTITY.scaled(Vector3(1.0, 0.72, 1.0)), Vector3(2.75, 0, 0.0)), rng)
	BuildingParts.add_box(body, Vector3(2.75, 0.35, 0.0), Vector3(0.62, 0.70, 0.62))
	var dry: ShaderMaterial = BuildingParts.material().duplicate()
	dry.set_shader_parameter(&"moss", 0.0)
	BuildingParts.add_mesh(self, sketch).material_override = dry
	var dark := StandardMaterial3D.new()
	dark.albedo_color = COAL
	dark.roughness = 0.75
	_glow.albedo_color = Color(0.10, 0.02, 0.01)
	_glow.emission_enabled = true
	_glow.emission = Color(1.0, 0.20, 0.02)
	_glow.emission_energy_multiplier = 1.5
	for one: Array in [[coals, dark], [hot, _glow]]:
		var heap := MeshInstance3D.new()
		heap.mesh = (one[0] as MeshSketch).commit()
		heap.material_override = one[1]
		add_child(heap)
	var iron := MeshSketch.new()
	iron.box(Vector3(1.55, 0.605, -0.15), Vector3(0.20, 0.09, 0.26), Tools.IRON)
	iron.box(Vector3(1.55, 0.69, -0.15), Vector3(0.11, 0.09, 0.17), Tools.IRON)
	iron.box(Vector3(1.55, 0.765, -0.15), Vector3(0.135, 0.075, 0.42), Tools.IRON)
	iron.stick(Vector3(1.55, 0.765, 0.05), Vector3(1.55, 0.785, 0.34), 0.055, 0.012, 8, Tools.IRON)
	var part := MeshInstance3D.new()
	part.mesh = iron.commit()
	part.material_override = Tools.metal(Tools.IRON, 0.42)
	add_child(part)
	# Water up to the rim of the tub.
	var water := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.235
	disc.bottom_radius = 0.235
	disc.height = 0.01
	water.mesh = disc
	water.position = Vector3(2.75, 0.898, 0.0)
	var wet := StandardMaterial3D.new()
	wet.albedo_color = Color(0.03, 0.07, 0.08)
	wet.roughness = 0.08
	water.material_override = wet
	add_child(water)
	_flame = HearthFire.new()
	_flame.position = Vector3(0, 0.86, -1.36)
	_flame.scale = Vector3.ONE * 0.62
	_flame.on_logs = false
	_flame.light_color = Color(1.0, 0.58, 0.28)
	_flame.light_energy = 1.4
	add_child(_flame)
