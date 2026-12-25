class_name LabPad
extends Node3D
## A round plate in the floor. Whoever steps on it sets something off, once for each step.

signal stepped_on

@export var radius: float = 0.62

var letter: String = ""
## Stands on an upright sign behind the plate; "" = no sign.
var words: String = "":
	set(now):
		words = now
		if _says != null:
			_says.text = now
## Shines in the colour of the lab: this one is chosen.
var is_chosen: bool = false:
	set(now):
		is_chosen = now
		_paint()

var _plate := MeshInstance3D.new()
var _label: Label3D
var _board: MeshInstance3D
var _says: Label3D
var _fade: SignFade
var _was_on: bool = true


func _init(at: Vector3, with_letter: String, on_sign: String = "") -> void:
	position = at
	letter = with_letter
	words = on_sign


func _ready() -> void:
	var rim := MeshInstance3D.new()
	rim.mesh = _round(radius + 0.07, 0.03)
	rim.material_override = LabParts.material(LabParts.WHITE)
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rim)
	_plate.mesh = _round(radius, 0.05)
	add_child(_plate)
	_label = LabParts.floor_words(self, letter, Vector3.ZERO, 0.52)
	if words != "":
		_put_up_sign()
	_paint()


## A journey or a jump to this lane must not set it off: one has to step onto it.
func look(player: Player) -> void:
	var away: Vector3 = player.global_position - global_position
	var is_on: bool = absf(away.y) < 0.4 and Vector2(away.x, away.z).length() < radius
	if is_on and not _was_on:
		stepped_on.emit()
	_was_on = is_on


func _paint() -> void:
	if _label == null:
		return
	_plate.material_override = LabParts.material(LabParts.ACCENT if is_chosen else LabParts.GREY)
	_label.modulate = Color.WHITE if is_chosen else LabParts.INK
	if _board != null:
		_board.material_override = LabParts.material(LabParts.ACCENT if is_chosen else LabParts.PLAIN)
		_says.modulate = _label.modulate


func _put_up_sign() -> void:
	const HIGH: float = 0.98
	var post: GeometryInstance3D = LabParts.slab(Vector3(0, HIGH * 0.5, -0.98), Vector3(0.07, HIGH, 0.07), LabParts.GREY)
	add_child(post)
	_board = LabParts.slab(Vector3(0, HIGH + 0.10, -0.95), Vector3(1.46, 0.50, 0.05), LabParts.PLAIN)
	_board.rotation.x = -0.30
	add_child(_board)
	_says = LabParts.sign_at(_board, words, Vector3(0, 0, 0.03), 0.15)
	_says.font_size = 72
	_says.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_says.width = 1.34 / _says.pixel_size
	_says.line_spacing = -22.0
	_fade = SignFade.new(Vector3(0, HIGH, -0.95), 0.95, [post, _board, _says])


## Signs must not hide the player.
func make_way(eye: Vector3, figure: Vector3, delta: float) -> void:
	if _fade != null:
		_fade.look(to_local(eye), to_local(figure), delta)


static func _round(wide: float, high: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = wide
	mesh.bottom_radius = wide
	mesh.height = high
	mesh.radial_segments = 40
	mesh.rings = 1
	return mesh
