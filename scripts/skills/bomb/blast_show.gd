class_name BlastShow
extends Node3D
## What one sees and hears when powder bursts: a flash, a ball of fire, a ring
## over the ground, clods, smoke that drifts away, and a dark spot that stays a while.

const FIRE := Color(1.0, 0.50, 0.12, 0.9)
const SMOKE := Color(0.42, 0.39, 0.37, 0.85)
const DUST := Color(0.66, 0.58, 0.46, 0.6)
const EARTH := Color(0.34, 0.25, 0.16)
const SECONDS: float = 0.50
## Smoke comes when the fire is nearly out, or one sees only a grey cloud.
const SMOKE_AFTER: float = 0.20
const SPOT_STAYS: float = 45.0
const MOST_SPOTS: int = 12

static var _spots: Array[Decal] = []
static var _burnt: Texture2D

var _time: float = 0.0
var _reach: float = 5.0
var _strong: float = 1.0
var _light := OmniLight3D.new()
var _ball := MeshInstance3D.new()
var _ring := MeshInstance3D.new()
var _fire := ShaderMaterial.new()
var _smoked: bool = false
var _shock: StandardMaterial3D


static func start(parent: Node3D, place: Vector3, reach: float, strong: float, silent: bool = false) -> void:
	var it := BlastShow.new()
	it._reach = reach
	it._strong = strong
	it.top_level = true
	parent.add_child(it)
	it.global_position = place
	it._bits()
	if silent:
		return
	it._burn_ground()
	SkillSounds.play(it, &"bomb_burst", place, 13.0 + linear_to_db(strong), 1.0)
	var player := parent.get_tree().get_first_node_in_group(&"player") as Player
	if player != null:
		var near: float = clampf(1.4 - player.global_position.distance_to(place) / 22.0, 0.0, 1.0)
		player.get_node(^"CameraRig").call(&"quake", near * strong)
		if near > 0.1:
			Rumble.play(0.6 * near, near, 0.35)


func _ready() -> void:
	_light.light_color = Color(1.0, 0.72, 0.40)
	_light.omni_range = _reach * 3.0
	_light.light_energy = 0.0
	add_child(_light)
	_fire.shader = preload("res://shaders/blast.gdshader")
	_fire.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	_shock = see_through(Color(1.0, 0.90, 0.75, 0.5))
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 40
	ball.rings = 20
	_ball.mesh = ball
	_ball.material_override = _fire
	var ring := TorusMesh.new()
	ring.inner_radius = 0.90
	ring.outer_radius = 1.0
	ring.rings = 48
	ring.ring_segments = 6
	_ring.mesh = ring
	_ring.material_override = _shock
	for one: MeshInstance3D in [_ball, _ring]:
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(one)
	_step(0.0)


static func see_through(color: Color) -> StandardMaterial3D:
	var paint: StandardMaterial3D = Blast.glow(color)
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	return paint


func _process(delta: float) -> void:
	_step(delta)
	if _time > SECONDS:
		queue_free()


func _step(delta: float) -> void:
	_time += delta
	var t: float = clampf(_time / SECONDS, 0.0, 1.0)
	_light.light_energy = 14.0 * _strong * pow(1.0 - t, 2.0)
	var grown: float = 1.0 - pow(1.0 - minf(t * 2.0, 1.0), 3.0)
	_ball.scale = Vector3.ONE * lerpf(0.5, _reach * 0.36, grown)
	_ball.position.y = 0.5 * grown + 0.9 * t * t
	_fire.set_shader_parameter(&"age", t)
	if not _smoked and _time > SMOKE_AFTER:
		_smoked = true
		_smoke()
	var wide: float = lerpf(0.5, _reach, 1.0 - pow(1.0 - t, 2.0))
	_ring.scale = Vector3(wide, 0.6, wide)
	_shock.albedo_color.a = 0.55 * (1.0 - t)


func _bits() -> void:
	var to: Node = get_parent()
	var up := Vector3.UP
	WoodChips.burst(to, global_position, up, WoodChips.Shape.DUST, FIRE, 14, 8.0 * _strong, 0.5, 90.0, 2.4)
	WoodChips.burst(to, global_position, up, WoodChips.Shape.DUST, DUST, 18, 9.0 * _strong, 1.3, 90.0, 2.0)
	WoodChips.burst(to, global_position, up, WoodChips.Shape.GRIT, EARTH, 34, 11.0 * _strong, 1.6, 65.0, 2.6)
	WoodChips.burst(to, global_position, up, WoodChips.Shape.GRIT, Bomb.CLAY, 16, 13.0 * _strong, 1.4, 80.0, 2.2)
	WoodChips.burst(to, global_position, up, WoodChips.Shape.GRIT, Blast.SPARK, 20, 12.0 * _strong, 0.7, 90.0, 0.9)


func _smoke() -> void:
	WoodChips.burst(get_parent(), global_position + Vector3.UP * 1.1, Vector3.UP, WoodChips.Shape.DUST, SMOKE, 18, 3.6 * _strong, 2.6, 80.0, 3.6)


func _burn_ground() -> void:
	_spots = _spots.filter(func(one: Variant) -> bool: return is_instance_valid(one))
	if _spots.size() >= MOST_SPOTS:
		(_spots.pop_front() as Decal).queue_free()
	var spot := Decal.new()
	spot.texture_albedo = burnt()
	spot.modulate = Color(0.10, 0.085, 0.07)
	spot.size = Vector3(_reach * 0.8, 1.4, _reach * 0.8)
	spot.top_level = true
	get_parent().add_child(spot)
	spot.global_position = global_position
	spot.rotation.y = randf() * TAU
	_spots.append(spot)
	var fade: Tween = spot.create_tween()
	fade.tween_interval(SPOT_STAYS)
	fade.tween_property(spot, ^"albedo_mix", 0.0, 6.0)
	fade.tween_callback(spot.queue_free)


## Dark in the middle, in tongues towards the edge.
static func burnt() -> Texture2D:
	if _burnt != null:
		return _burnt
	const WIDE: int = 128
	var noise := FastNoiseLite.new()
	noise.seed = 3
	noise.frequency = 0.9
	var spot := Image.create_empty(WIDE, WIDE, false, Image.FORMAT_RGBA8)
	for y: int in WIDE:
		for x: int in WIDE:
			var to: Vector2 = (Vector2(x, y) / (WIDE - 1.0) - Vector2(0.5, 0.5)) * 2.0
			var way: Vector2 = to.normalized()
			var edge: float = 0.62 + 0.36 * noise.get_noise_2d(way.x * 4.0, way.y * 4.0)
			spot.set_pixel(x, y, Color(1, 1, 1, 0.85 * (1.0 - smoothstep(edge * 0.35, edge, to.length()))))
	_burnt = ImageTexture.create_from_image(spot)
	return _burnt
