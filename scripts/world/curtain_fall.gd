class_name CurtainFall
extends Node3D
## A brook falling over a lip: two curtains of white threads one behind the other, spray at the foot,
## and rings on the water where it strikes. For falls of any height.

const FALL_SHADER: Shader = preload("res://shaders/curtain_fall.gdshader")
const SPRAY: int = 150
## The falling water beats the pool: metres up and down, each physics frame.
const BEATS: float = 0.022
## Everything at the foot is made for a fall of so many metres; a higher one throws up more, up to MIGHTIEST.
const MADE_FOR: float = 7.0
const MIGHTIEST: float = 1.7
## Beyond this distance nobody sees rings, metres.
const RINGS_SEEN: float = 60.0
## Nor single puffs of spray beyond this one. Drawn before its first calculation, for example while
## a place opens far away from the fall, the engine complains in every picture.
const SPRAY_SEEN: float = 180.0

## Its voice, 0 = none: where the place already lets the fall be heard, see running_water_near().
var loud: float = 0.0

var _lip: Vector3
var _foot: Vector3
var _wide: float
var _shoots: float
var _out: Vector3
var _mighty: float


## lip = where the water leaves the rock, foot = the level it falls to and the way it goes;
## shoots = metres it flies out from the lip.
func _init(lip: Vector3, foot: Vector3, wide: float, shoots: float) -> void:
	_lip = lip
	# The water strikes below its lip, however far off the next point of the brook lies.
	_foot = Vector3(lip.x, foot.y, lip.z)
	_wide = wide
	_shoots = shoots
	_out = Vector3(foot.x - lip.x, 0.0, foot.z - lip.z).normalized()
	_mighty = clampf(sqrt((lip.y - foot.y) / MADE_FOR), 1.0, MIGHTIEST)
	_add_curtain()
	_add_spray()


func _ready() -> void:
	if loud <= 0.0:
		return
	var voice: AudioStreamPlayer3D = Sounds.player_3d(self, &"river", linear_to_db(loud), 14.0, Sounds.OUTSIDE, true)
	# A high fall roars lower than a brook.
	voice.pitch_scale = 0.78
	voice.max_distance = 190.0
	voice.max_db = -4.0
	voice.position = _foot + _out * _shoots
	voice.play()


func _physics_process(_delta: float) -> void:
	var eye: Camera3D = get_viewport().get_camera_3d()
	if eye == null or eye.global_position.distance_to(to_global(_foot)) > RINGS_SEEN:
		return
	var strikes: Vector3 = _foot + _out * (_shoots + randf_range(0.0, 0.5)) + Vector3(-_out.z, 0.0, _out.x) * randf_range(-0.5, 0.5) * _wide
	WaterRipples.touch(strikes, randf_range(0.25, 0.45), BEATS * (1.0 if randf() < 0.5 else -1.0))


## UV.x = -1 to 1 across, UV.y = metres down.
func _add_curtain() -> void:
	var pieces: int = clampi(roundi((_lip.y - _foot.y) * 2.0), 12, 40)
	const SIDES: int = 6
	var across := Vector3(-_out.z, 0.0, _out.x)
	var sheets := SurfaceTool.new()
	sheets.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Two curtains one behind the other: the air between them gives depth.
	for sheet: int in 2:
		for i: int in pieces + 1:
			var t: float = float(i) / pieces
			var down: float = (_lip.y - _foot.y + 0.1) * t * t
			for side: int in SIDES + 1:
				var share: float = float(side) / SIDES * 2.0 - 1.0
				var bow: float = 0.35 * (1.0 - share * share) + 0.10 * sin(share * 7.0 + sheet * 2.0)
				var at: Vector3 = _lip - _out * 0.3 + _out * (_shoots * (1.0 + 0.25 * sheet) * t + bow * t) + across * share * _wide * 0.5 * (1.0 + 0.22 * t) * (1.0 - 0.18 * sheet)
				sheets.set_normal((_out + Vector3.UP * 0.6).normalized())
				sheets.set_uv(Vector2(share, down))
				sheets.set_uv2(Vector2(t, sheet))
				sheets.add_vertex(at - Vector3.UP * (down - 0.03))
		for i: int in pieces:
			for side: int in SIDES:
				var a: int = sheet * (pieces + 1) * (SIDES + 1) + i * (SIDES + 1) + side
				for corner: int in [a, a + 1, a + SIDES + 2, a, a + SIDES + 2, a + SIDES + 1]:
					sheets.add_index(corner)
	var material := ShaderMaterial.new()
	material.shader = FALL_SHADER
	material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	var curtain := MeshInstance3D.new()
	curtain.mesh = sheets.commit()
	curtain.material_override = material
	curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(curtain)


## Soft white puffs that rise where the water strikes.
func _add_spray() -> void:
	var cloud := GPUParticles3D.new()
	cloud.amount = roundi(SPRAY * _mighty)
	cloud.lifetime = 1.5 * _mighty
	cloud.preprocess = cloud.lifetime
	cloud.visibility_aabb = AABB(Vector3(-5, -2, -5) * _mighty, Vector3(10, 7, 10) * _mighty)
	var way := ParticleProcessMaterial.new()
	way.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	way.emission_box_extents = Vector3(_wide * 0.5, 0.05, 0.35)
	way.direction = Vector3(0, 1, 0.35)
	way.spread = 48.0
	way.initial_velocity_min = 0.7 * _mighty
	way.initial_velocity_max = 2.4 * _mighty
	way.gravity = Vector3(0, -1.5, 0)
	way.scale_min = 0.35 * _mighty
	way.scale_max = 1.2 * _mighty
	var swell := Curve.new()
	swell.add_point(Vector2(0, 0.35))
	swell.add_point(Vector2(1, 1.0))
	var swelling := CurveTexture.new()
	swelling.curve = swell
	way.scale_curve = swelling
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.62), Color(1, 1, 1, 0.0)])
	fade.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	var fading := GradientTexture1D.new()
	fading.gradient = fade
	way.color_ramp = fading
	cloud.process_material = way
	cloud.visibility_range_end = SPRAY_SEEN
	var puff := QuadMesh.new()
	puff.size = Vector2(1.1, 1.1)
	var look := StandardMaterial3D.new()
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.vertex_color_use_as_albedo = true
	look.albedo_color = Color(0.86, 0.92, 0.95)
	look.roughness = 1.0
	look.proximity_fade_enabled = true
	look.proximity_fade_distance = 0.5
	var spot := Gradient.new()
	spot.colors = PackedColorArray([Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.0)])
	var dot := GradientTexture2D.new()
	dot.gradient = spot
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(0.5, 0.0)
	look.albedo_texture = dot
	puff.material = look
	cloud.draw_pass_1 = puff
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Its z points the way the water falls.
	cloud.transform = Transform3D(Basis.looking_at(-_out), _foot + _out * (_shoots + 0.1) + Vector3.UP * 0.1)
	add_child(cloud)
