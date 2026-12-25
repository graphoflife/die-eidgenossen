class_name LakeBed
extends Node3D
## What lies and grows on the bed of the lake in the test world: stones, weed,
## an old cargo boat, and things somebody has lost.

## Where the boat went down: the slope below the jetty.
const WRECK := Vector2(207.0, 47.0)
## [what, place, words]
const LOST: Array[Array] = [
	[&"ring", Vector2(193.5, 59.0), "A ring. Somebody has been looking for it."],
	[&"cup", Vector2(207.6, 46.0), "A silver cup with a coat of arms that has been scratched off."],
	[&"helmet", Vector2(201.5, 56.0), "A Burgundian helmet. A crayfish lives in it."],
]

@export var weed_count: int = 1500
@export var stone_count: int = 260

var things: Dictionary = {}

var _shape: TerrainShape = TerrainShape.shared()
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 26
	_grow_weed()
	_lay_stones()
	_sink_boat()
	lose_again()


## What has been taken lies there once more.
func lose_again() -> void:
	for lost: Array in LOST:
		if not things.has(lost[0]):
			_lose(lost[0], lost[1], lost[2])


func _spot() -> Vector2:
	return LakeBay.MIDDLE + Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)) * LakeBay.RADII


func _grow_weed() -> void:
	var places: Array[Transform3D] = []
	var customs: Array[Color] = []
	var patch := FastNoiseLite.new()
	patch.seed = 5
	patch.frequency = 0.045
	for i: int in weed_count * 12:
		if places.size() >= weed_count:
			break
		var at: Vector2 = _spot()
		# More of it near the jetty, where people dive.
		if i % 3 == 0:
			at = Vector2(198.0, 56.0) + Vector2(_rng.randfn(0.0, 14.0), _rng.randfn(0.0, 15.0))
		var deep: float = _shape.water_depth_at(at.x, at.y)
		if deep < 1.3 or deep > 8.5 or patch.get_noise_2d(at.x, at.y) < 0.06 or at.distance_to(WRECK) < 3.0:
			continue
		var tall: float = minf(_rng.randf_range(0.7, 2.3), deep * 0.72)
		var turn := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(1.0, tall, 1.0))
		places.append(Transform3D(turn, _shape.on_ground(at, -0.04)))
		customs.append(Color(_rng.randf(), _rng.randf(), _rng.randf()))
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/water_weed.gdshader")
	var weed: MultiMeshInstance3D = Planting.make(_weed_mesh(), places, customs, Vector3(LakeBay.MIDDLE.x, 0, LakeBay.MIDDLE.y), paint)
	add_child(weed)


## A bunch of seven long leaves, one metre tall.
func _weed_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in 7:
		var a: float = k * 2.4
		var foot := Vector3(cos(a), 0, sin(a)) * 0.05 * (k % 3 + 0.4)
		var out := Vector3(cos(a), 0, sin(a)) * (0.10 + 0.05 * (k % 3))
		var side := Vector3(-sin(a), 0, cos(a))
		var high: float = 1.0 - 0.10 * (k % 4)
		for i: int in 6:
			for corner: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 0), Vector2(1, 1), Vector2(-1, 1)]:
				var up: float = (i + corner.y) / 6.0
				var wide: float = 0.021 * sin(PI * clampf(up * 0.86 + 0.12, 0.0, 1.0)) + 0.002
				tool.set_uv(Vector2(corner.x * 0.5 + 0.5, up))
				tool.set_normal(Vector3.UP)
				# Leaves turn a little on their way up.
				tool.add_vertex(foot + out * up * up + Vector3.UP * up * high + side.rotated(Vector3.UP, up * 1.4) * corner.x * wide)
	return tool.commit()


func _lay_stones() -> void:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/boulder.gdshader")
	paint.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	paint.set_shader_parameter(&"pattern_tex", Patterns.stack())
	paint.set_shader_parameter(&"height_tex", _shape.height_texture)
	paint.set_shader_parameter(&"land_pixels", float(TerrainShape.RES))
	for number: int in 3:
		var places: Array[Transform3D] = []
		var customs: Array[Color] = []
		while places.size() * 3 < stone_count:
			var at: Vector2 = _spot() if _rng.randf() < 0.5 else Vector2(196.0, 56.0) + Vector2(_rng.randfn(0.0, 12.0), _rng.randfn(0.0, 16.0))
			if _shape.water_depth_at(at.x, at.y) < 0.8 or at.distance_to(WRECK) < 4.0:
				continue
			var size: float = 0.12 + 0.75 * pow(_rng.randf(), 3.0)
			var turn := Basis.from_euler(Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf() * TAU, _rng.randf_range(-0.3, 0.3)))
			places.append(Transform3D(turn.scaled(Vector3.ONE * size), _shape.on_ground(at, size * 0.15)))
			customs.append(Color(_rng.randf_range(0.7, 1.1), _rng.randf_range(0.1, 0.5), _rng.randf(), 0.1))
		add_child(Planting.make(RockShapes.mesh(RockShapes.Kind.ROUND if number < 2 else RockShapes.Kind.BLOCK, number, 1), places, customs, Vector3(LakeBay.MIDDLE.x, 0, LakeBay.MIDDLE.y), paint))


## A flat cargo boat that went down with slabs of stone on board.
func _sink_boat() -> void:
	var boat := StaticBody3D.new()
	boat.position = _shape.on_ground(WRECK, 0.12)
	var up: Vector3 = _shape.normal_at(WRECK.x, WRECK.y)
	boat.basis = Basis(Quaternion(Vector3.UP, up)) * Basis.from_euler(Vector3(0.03, 0.55, 0.20))
	add_child(boat)
	var sketch := MeshSketch.new()
	var size := Vector3(2.5, 0.85, 9.5)
	BoatShape.draw(sketch, Vector3(0, 0.12, 0), Basis.IDENTITY, size, _rng)
	for i: int in 9:
		var at := Vector3(_rng.randf_range(-0.55, 0.55), 0.12 + 0.10 * (i % 3), _rng.randf_range(-2.2, 1.8))
		sketch.box(at, Vector3(0.75, 0.12, 0.55), Color(0.24, 0.26, 0.23, 1.0) * _rng.randf_range(0.8, 1.1), Basis.from_euler(Vector3(_rng.randf_range(-0.12, 0.12), _rng.randf() * TAU, _rng.randf_range(-0.15, 0.15))))
	sketch.stick(Vector3(0.3, 0.2, -1.8), Vector3(2.9, 0.35, 2.6), 0.085, 0.05, 8, BuildingParts.OLD_LOG, true)
	BuildingParts.add_mesh(boat, sketch)
	for side: float in [-1.0, 1.0]:
		BuildingParts.add_box(boat, Vector3(side * 1.05, 0.35, 0), Vector3(0.12, 0.8, 7.0))
	BuildingParts.add_box(boat, Vector3(0, 0.0, 0), Vector3(1.8, 0.3, 7.6))


func _lose(what: StringName, at: Vector2, words: String) -> void:
	var spot := Interactable.new()
	spot.text = "Take it"
	spot.radius = 1.8
	spot.position = _shape.on_ground(at, 0.05)
	if what == &"cup":
		spot.position.y += 0.42
	var sketch := MeshSketch.new()
	var metal := MeshInstance3D.new()
	match what:
		&"ring":
			var ring := TorusMesh.new()
			ring.inner_radius = 0.018
			ring.outer_radius = 0.026
			metal.mesh = ring
			metal.rotation = Vector3(0.9, 0.3, 0)
			metal.position.y = 0.02
			metal.material_override = Tools.metal(Color(0.95, 0.62, 0.18), 0.22)
		&"cup":
			sketch.stick(Vector3(0, 0, 0), Vector3(0, 0.02, 0), 0.05, 0.035, 14, Color.WHITE, true)
			sketch.stick(Vector3(0, 0.02, 0), Vector3(0, 0.09, 0), 0.012, 0.015, 10, Color.WHITE)
			sketch.stick(Vector3(0, 0.09, 0), Vector3(0, 0.19, 0), 0.028, 0.055, 14, Color.WHITE)
			metal.mesh = sketch.commit()
			metal.rotation = Vector3(1.2, 0.5, 0)
			metal.material_override = Tools.metal(Color(0.80, 0.80, 0.76), 0.25)
		&"helmet":
			var bowl := SphereMesh.new()
			bowl.radius = 0.125
			bowl.height = 0.15
			bowl.is_hemisphere = true
			metal.mesh = bowl
			metal.scale = Vector3(1.0, 1.0, 1.25)
			metal.rotation = Vector3(0.35, 0.8, 0.2)
			metal.material_override = Tools.metal(Color(0.34, 0.29, 0.24), 0.5)
	spot.add_child(metal)
	add_child(spot)
	things[what] = spot
	# A glint now and then shows where to look.
	var glint := OmniLight3D.new()
	glint.light_color = Color(1.0, 0.86, 0.5)
	glint.omni_range = 0.9
	glint.light_energy = 0.5
	glint.position.y = 0.3
	spot.add_child(glint)
	var blink: Tween = glint.create_tween().set_loops()
	blink.tween_property(glint, "light_energy", 1.8, 0.35)
	blink.tween_property(glint, "light_energy", 0.15, 0.6)
	blink.tween_interval(1.7)
	spot.used.connect(func() -> void: _take(what, spot, words))


func _take(what: StringName, spot: Interactable, words: String) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player.other_way != null and player.other_way.has_method(&"take"):
		player.other_way.call(&"take", what)
	SkillSounds.play(self, &"anvil_1", spot.global_position, -26.0, 1.9, 0.5)
	MudCloud.rise(self, spot.global_position)
	Prompt.tell(words, 5.0)
	things.erase(what)
	spot.queue_free()
