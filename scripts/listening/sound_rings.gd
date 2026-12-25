class_name SoundRings
extends CanvasLayer
## For people who hear badly: every sound sends soft rings from its direction
## into the picture. They are as weak as the sound, so walking hides them and
## standing still brings them out, just as for the ear. See Listening.rings.

const INK := Color(1.0, 0.97, 0.88)
const SECONDS: float = 1.9

## Weaker than this nothing is drawn, and from this on it is strongest, dB.
@export var weakest_db: float = -34.0
@export var strongest_db: float = -4.0

## [from, strength 0-1, age, colour]
var _rings: Array[Array] = []
var _sheet := Control.new()


func _ready() -> void:
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.draw.connect(_draw)
	add_child(_sheet)


## warmth: -1 to 1, a colour of its own for each kind of sound.
func show_sound(from: Vector3, loud_db: float, warmth: float = 0.0) -> void:
	var strong: float = smoothstep(weakest_db, strongest_db, loud_db)
	if Listening.rings and strong > 0.02:
		_rings.append([from, strong, 0.0, INK.lerp(Color(1.0, 0.72, 0.42) if warmth > 0.0 else Color(0.55, 0.80, 1.0), absf(warmth))])


func _process(delta: float) -> void:
	if _rings.is_empty():
		return
	for ring: Array in _rings:
		ring[2] += delta
	_rings = _rings.filter(func(ring: Array) -> bool: return ring[2] < SECONDS)
	_sheet.queue_redraw()


## Where on the picture a sound comes from; from behind it is at the lower edge.
func spot_of(from: Vector3) -> Vector2:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var view: Vector2 = _sheet.size
	var local: Vector3 = camera.global_transform.affine_inverse() * from
	var angle: float = atan2(local.x, -local.z)
	var half: float = atan(tan(deg_to_rad(camera.fov) * 0.5) * view.aspect())
	if absf(angle) < half and not camera.is_position_behind(from):
		var spot: Vector2 = camera.unproject_position(from)
		return Vector2(spot.x, clampf(spot.y, view.y * 0.25, view.y * 0.65))
	# Beside or behind: along the edge, lower and lower.
	var behind: float = inverse_lerp(half, PI, absf(angle))
	return Vector2(view.x * 0.5 + signf(angle) * view.x * 0.5 * smoothstep(1.0, 0.55, behind), lerpf(view.y * 0.5, view.y, smoothstep(0.0, 0.6, behind)))


func _draw() -> void:
	for ring: Array in _rings:
		var share: float = ring[2] / SECONDS
		var middle: Vector2 = spot_of(ring[0])
		for k: int in 3:
			var one: float = share * 1.35 - k * 0.16
			if one <= 0.0 or one >= 1.0:
				continue
			var strong: float = (ring[1] as float) * sin(PI * one) * (0.55 - 0.12 * k)
			var wide: float = lerpf(18.0, 170.0, 1.0 - (1.0 - one) * (1.0 - one)) * lerpf(0.7, 1.2, ring[1])
			_sheet.draw_arc(middle, wide, 0.0, TAU, 64, Color(ring[3], strong * 0.35), 16.0, true)
			_sheet.draw_arc(middle, wide, 0.0, TAU, 64, Color(ring[3], strong), 4.0, true)
