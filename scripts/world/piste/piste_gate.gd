class_name PisteGate
extends Node3D
## A gate of a fast race: two pairs of bendy poles with a cloth between them.
## The way leads between the pairs. Who touches a pole knocks it aside; it
## stands up again. Plain red or blue, no names.

signal passed(clean: bool)

const HIGH: float = 2.35
const CLOTH: float = 1.15
## Height of the cloth over the snow, from and to.
const CLOTH_AT := Vector2(1.10, 2.20)
const COLORS: Array[Color] = [Color(0.86, 0.020, 0.020), Color(0.010, 0.105, 0.78)]
## Light over the cloths when the gate is taken, and when it is missed.
const TAKEN := Color(1.0, 0.86, 0.25, 0.95)
const MISSED := Color(0.05, 0.05, 0.07, 0.85)
const SHINES: float = 0.7
## A body this near touches the pole, metres.
const TOUCH: float = 0.48
## Further away than this nobody is watched, metres.
const NEAR: float = 45.0

var half: float = 4.0
var blue: bool = false

## Pole tops: [node, foot in own space, tilt, speed].
var _poles: Array[Array] = []
var _before: float = INF
var _at := Vector3.ZERO
var _light := StandardMaterial3D.new()
var _parts: Array[MeshInstance3D] = []
static var _paint: StandardMaterial3D


## at: middle on the ground; turn: gate stands across this way (yaw of the run).
func _init(p_half: float, p_blue: bool) -> void:
	half = p_half
	blue = p_blue


func _enter_tree() -> void:
	_at = global_position


func _ready() -> void:
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.roughness = 0.6
		_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_light.cull_mode = BaseMaterial3D.CULL_DISABLED
	for side: float in [-1.0, 1.0]:
		var pair := Node3D.new()
		var x: float = side * (half + CLOTH * 0.5)
		pair.position = _foot(x)
		add_child(pair)
		var s := MeshSketch.new()
		var c: Color = COLORS[1 if blue else 0]
		c.a = 0.0
		for k: float in [-0.5, 0.5]:
			s.stick(Vector3(k * CLOTH, -0.3, 0), Vector3(k * CLOTH, HIGH, 0), 0.024, 0.020, 7, c * 1.1, true)
			s.stick(Vector3(k * CLOTH, 0.0, 0), Vector3(k * CLOTH, 0.12, 0), 0.042, 0.032, 7, Color(0.03, 0.03, 0.03, 0))
		s.quad(Vector3(-CLOTH * 0.5, CLOTH_AT.x, 0.012), Vector3(CLOTH * 0.5, CLOTH_AT.x, 0.012), Vector3(CLOTH * 0.5, CLOTH_AT.y, 0.012), Vector3(-CLOTH * 0.5, CLOTH_AT.y, 0.012), c)
		var part := MeshInstance3D.new()
		part.mesh = s.commit()
		part.material_override = _paint
		part.visibility_range_end = 420.0
		pair.add_child(part)
		_parts.append(part)
		_poles.append([pair, x, Vector2.ZERO, Vector2.ZERO])


func _foot(x: float) -> Vector3:
	var there: Vector3 = global_transform * Vector3(x, 0, 0)
	there.y = TerrainShape.shared().height_at(there.x, there.z)
	return global_transform.affine_inverse() * there


func _process(delta: float) -> void:
	for pole: Array in _poles:
		var tilt: Vector2 = pole[2]
		if tilt == Vector2.ZERO and pole[3] == Vector2.ZERO:
			continue
		var speed: Vector2 = pole[3]
		speed += (-tilt * 260.0 - speed * 7.0) * delta
		tilt = (tilt + speed * delta).limit_length(1.35)
		if tilt.length() < 0.004 and speed.length() < 0.03:
			tilt = Vector2.ZERO
			speed = Vector2.ZERO
		pole[2] = tilt
		pole[3] = speed
		(pole[0] as Node3D).basis = Basis.from_euler(Vector3(tilt.y, 0, -tilt.x))


## Every frame with the skier's place and speed; true once, when they cross its line.
func watch(at: Vector3, v: Vector3) -> bool:
	if _at.distance_squared_to(at) > NEAR * NEAR:
		_before = INF
		return false
	var here: Vector3 = global_transform.affine_inverse() * at
	if absf(here.z) > 12.0 or absf(here.y) > 8.0:
		_before = INF
		return false
	var crossed: bool = _before != INF and _before > 0.0 and here.z <= 0.0
	if crossed or absf(here.z) < TOUCH:
		_touch(here, global_basis.inverse() * v)
	_before = here.z
	if crossed:
		passed.emit(absf(here.x) < half + 0.15)
	return crossed


## Taken or missed: seen and heard at once, where the skier is.
func answer(clean: bool, at: Vector3) -> void:
	SkillSounds.play(self, &"gate_good" if clean else &"gate_missed", at, 2.0 if clean else 4.0)
	var color: Color = TAKEN if clean else MISSED
	for part: MeshInstance3D in _parts:
		part.material_overlay = _light
	_light.albedo_color = color
	var fades: Tween = create_tween()
	fades.tween_property(_light, "albedo_color:a", 0.0, SHINES).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	fades.tween_callback(func() -> void:
		for part: MeshInstance3D in _parts:
			part.material_overlay = null)


func _touch(here: Vector3, v: Vector3) -> void:
	for pole: Array in _poles:
		var middle: float = pole[1]
		if absf(here.x - middle) < CLOTH * 0.5 + TOUCH and (pole[2] as Vector2).length() < 0.3:
			pole[3] = Vector2(clampf(v.x * 0.5, -5.0, 5.0), clampf(v.z * 1.2, -24.0, 24.0))
			SkillSounds.play(self, &"piste_pole", (pole[0] as Node3D).global_position + Vector3.UP, 2.0)
