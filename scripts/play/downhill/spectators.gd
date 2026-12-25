class_name Spectators
extends Node3D
## People with bells behind the nets of a SkiCourse. They wait, ring and cheer when
## the skier comes, cry out at a fall. A few drawings, many copies: cheap at any speed.
## Only grown-ups, only in snow, only where a net keeps the skier away from them.

## The skier is noticed from so far, and loudest at so near, metres.
@export var notices := Vector2(150.0, 45.0)
## Further away than this nobody is drawn.
@export var seen_to: float = 330.0
@export var shadows_to: float = 60.0
## Seconds between two strokes of bells of one group: when quiet, when loud.
@export var bells_quiet: float = 3.5
@export var bells_loud: float = 0.16
@export var bells_db: float = -5.0
@export var cries_db: float = 2.0
## Below this share of snow nobody comes.
@export var needed_snow: float = 0.4

const KINDS: int = 4
const COATS: Array[Color] = [Color(0.62, 0.05, 0.04), Color(0.04, 0.16, 0.50), Color(0.70, 0.42, 0.03), Color(0.03, 0.30, 0.22),
		Color(0.40, 0.08, 0.32), Color(0.10, 0.11, 0.14), Color(0.72, 0.66, 0.55), Color(0.05, 0.36, 0.52), Color(0.55, 0.18, 0.05)]
const HATS: Array[Color] = [Color(0.72, 0.10, 0.06), Color(0.08, 0.20, 0.50), Color(0.80, 0.76, 0.66), Color(0.12, 0.32, 0.18)]
const SKIN: Array[Color] = [Color(0.72, 0.46, 0.33), Color(0.60, 0.36, 0.25), Color(0.36, 0.20, 0.13), Color(0.76, 0.50, 0.38)]

class Crowd:
	var middle: Vector3
	var drawn: Array[MultiMeshInstance3D] = []
	var cheer: float = 0.0
	var next_bell: float = 0.0
	var clapped: bool = false
	var spots := PackedVector4Array()

var crowds: Array[Crowd] = []

static var _paint: ShaderMaterial


## places: for each crowd x, height, z and the direction they look (yaw).
static func make(places: Array[PackedVector4Array]) -> Spectators:
	var all := Spectators.new()
	var meshes: Array[ArrayMesh] = []
	for kind: int in KINDS:
		meshes.append(_draw(kind))
	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://shaders/spectators.gdshader")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1930
	for spots: PackedVector4Array in places:
		if spots.is_empty():
			continue
		var crowd := Crowd.new()
		crowd.spots = spots
		for spot: Vector4 in spots:
			crowd.middle += Vector3(spot.x, spot.y, spot.z) / spots.size()
		for kind: int in KINDS:
			var mine: Array[Vector4] = []
			for i: int in range(kind, spots.size(), KINDS):
				mine.append(spots[i])
			if not mine.is_empty():
				crowd.drawn.append(all._copies(meshes[kind], mine, crowd.middle, rng))
		all.crowds.append(crowd)
	return all


func _copies(mesh: ArrayMesh, spots: Array[Vector4], middle: Vector3, rng: RandomNumberGenerator) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = mesh
	many.instance_count = spots.size()
	for i: int in spots.size():
		var size: float = rng.randf_range(0.92, 1.06)
		var stands := Basis(Vector3.UP, spots[i].w + rng.randf_range(-0.25, 0.25)).scaled(Vector3(size * rng.randf_range(0.95, 1.10), size, size))
		many.set_instance_transform(i, Transform3D(stands, Vector3(spots[i].x, spots[i].y, spots[i].z) - middle))
		var coat: Color = COATS[rng.randi() % COATS.size()]
		many.set_instance_custom_data(i, Color(coat.r, coat.g, coat.b, rng.randf()))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = _paint
	node.position = middle
	node.visibility_range_end = seen_to
	# Raised arms and hops reach out of the drawing.
	node.extra_cull_margin = 1.0
	add_child(node)
	return node


## Somebody in a padded coat, bell in the right hand. Looks along -z; arms hang at the sides, elbows bent.
static func _draw(kind: int) -> ArrayMesh:
	var s := MeshSketch.new()
	var coat := Color(1, 1, 1, 0)
	var dark := Color(0.05, 0.06, 0.09, 0)
	var hat: Color = HATS[kind]
	hat.a = 0.0
	var skin: Color = SKIN[kind]
	skin.a = 0.0
	# Alpha 1 is what belongs to an arm, see the shader.
	var sleeve := Color(1, 1, 1, 1)
	var glove := Color(dark, 1.0)
	for side: float in [-1.0, 1.0]:
		s.stick(Vector3(side * 0.11, -0.12, 0.02), Vector3(side * 0.10, 0.86, 0), 0.080, 0.100, 6, dark)
		s.box(Vector3(side * 0.11, 0.05, -0.05), Vector3(0.11, 0.12, 0.28), dark * 0.6)
		var elbow := Vector3(side * 0.35, 1.13, 0.03)
		var hand := Vector3(side * 0.34, 0.99, -0.20)
		s.stick(Vector3(side * 0.235, 1.38, 0), elbow, 0.092, 0.078, 7, sleeve, true)
		s.stick(elbow, hand, 0.078, 0.062, 7, sleeve, true)
		s.stick(hand, hand + Vector3(0, -0.03, -0.10), 0.058, 0.050, 6, glove, true)
		s.box(Vector3(side * 0.036, 1.600, -0.112), Vector3(0.018, 0.026, 0.012), dark * 0.5)
	# Coat: wide below, padded, round at the shoulders.
	var hem: float = 0.60 if kind == 1 or kind == 2 else 0.78
	s.stick(Vector3(0, hem, 0), Vector3(0, 1.08, 0), 0.250, 0.195, 10, coat)
	s.stick(Vector3(0, 1.08, 0), Vector3(0, 1.32, 0), 0.195, 0.225, 10, coat)
	s.stick(Vector3(0, 1.32, 0), Vector3(0, 1.42, 0), 0.225, 0.175, 10, coat)
	s.stick(Vector3(0, 1.42, 0), Vector3(0, 1.49, 0), 0.175, 0.080, 10, coat, true)
	if kind != 1:
		s.stick(Vector3(0, 1.42, -0.01), Vector3(0, 1.52, -0.01), 0.130, 0.105, 8, hat)
	s.stick(Vector3(0, 1.46, -0.01), Vector3(0, 1.58, -0.02), 0.068, 0.098, 8, skin)
	s.stick(Vector3(0, 1.58, -0.02), Vector3(0, 1.66, -0.02), 0.098, 0.094, 8, skin, true)
	s.stick(Vector3(0, 1.64, -0.01), Vector3(0, 1.72, 0), 0.108, 0.098, 8, hat)
	s.stick(Vector3(0, 1.72, 0), Vector3(0, 1.79, 0.01), 0.098, 0.035, 8, hat, true)
	if kind % 2 == 0:
		s.stick(Vector3(0, 1.78, 0.01), Vector3(0, 1.85, 0.01), 0.040, 0.034, 6, COATS[6] * Color(1, 1, 1, 0), true)
	# The bell hangs from the hand, brass.
	var brass := Color(0.62, 0.36, 0.06, 1)
	s.stick(Vector3(0.34, 0.95, -0.27), Vector3(0.34, 0.80, -0.27), 0.040, 0.078, 7, brass, true)
	return s.commit()


func _ready() -> void:
	SkillSounds.prepare([&"cowbell", &"applause", &"crowd_oh"])


func _process(delta: float) -> void:
	var who := get_tree().get_first_node_in_group(&"player") as Player
	if who == null:
		return
	visible = Weather.snow_cover_at(who.global_position.y) > needed_snow
	if not visible:
		return
	for crowd: Crowd in crowds:
		_live(crowd, who, delta)


func _live(crowd: Crowd, who: Player, delta: float) -> void:
	var away: float = crowd.middle.distance_to(who.global_position)
	var skis: bool = who.other_way is AlpineSkiing
	var wanted: float = smoothstep(notices.x, notices.y, away) if skis else 0.0
	if absf(wanted - crowd.cheer) > 0.002:
		crowd.cheer = move_toward(crowd.cheer, wanted, delta * 1.8)
		for part: MultiMeshInstance3D in crowd.drawn:
			part.set_instance_shader_parameter(&"cheer", crowd.cheer)
	if away > notices.x:
		crowd.clapped = false
		return
	var shadow: bool = away < shadows_to
	for part: MultiMeshInstance3D in crowd.drawn:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	crowd.next_bell -= delta
	if crowd.next_bell <= 0.0:
		crowd.next_bell = lerpf(bells_quiet, bells_loud, sqrt(crowd.cheer)) * randf_range(0.6, 1.4)
		SkillSounds.play(self, &"cowbell", _somebody(crowd), bells_db, randf_range(0.8, 1.25))
	if crowd.cheer > 0.9 and not crowd.clapped:
		crowd.clapped = true
		SkillSounds.play(self, &"applause", crowd.middle + Vector3(0, 1.6, 0), cries_db)


func _somebody(crowd: Crowd) -> Vector3:
	var spot: Vector4 = crowd.spots[randi() % crowd.spots.size()]
	return Vector3(spot.x, spot.y + 1.2, spot.z)


## The skier fell: whoever stands near cries out.
func gasp(at: Vector3) -> void:
	for crowd: Crowd in crowds:
		if visible and crowd.middle.distance_to(at) < notices.x:
			SkillSounds.play(self, &"crowd_oh", crowd.middle + Vector3(0, 1.6, 0), cries_db + 2.0)
