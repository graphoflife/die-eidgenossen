class_name WineJug
extends Jug
## A small jug for a table, with something in it or nothing. Full it is heavy,
## empty light; one sees it from above and hears it when it touches another.

const SMALL: float = 0.74
const WINE := Color(0.16, 0.018, 0.022)

## 0 = empty, 1 = full.
var full: float = 1.0:
	set(value):
		full = clampf(value, 0.0, 1.0)
		weight = 0.25 + 0.45 * full
		_show_wine()
## Somebody drinks from it: nobody takes it away.
var in_use: bool = false

var _wine: MeshInstance3D


func _init() -> void:
	super()
	full = 1.0


func _ready() -> void:
	super()
	(get_child(0) as Node3D).scale = Vector3.ONE * SMALL
	_wine = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.034
	disc.bottom_radius = 0.034
	disc.height = 0.002
	disc.radial_segments = 16
	var paint := StandardMaterial3D.new()
	paint.albedo_color = WINE
	paint.roughness = 0.6
	paint.metallic_specular = 0.2
	disc.material = paint
	_wine.mesh = disc
	_wine.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_wine)
	_show_wine()


func _show_wine() -> void:
	if _wine != null:
		_wine.visible = full > 0.05
		_wine.position.y = lerpf(0.05, 0.168, full)


func can_be_taken() -> bool:
	return super() and not in_use


func footprint() -> float:
	return 0.066


func grip() -> Transform3D:
	return Transform3D(Basis.IDENTITY, super().origin * SMALL)


func _taken() -> void:
	super()
	in_use = false


func take_hit(_hit: Hit) -> StringName:
	_break()
	return &"clay"


func _break() -> void:
	super()
	if full < 0.1:
		return
	SkillSounds.play(self, &"splash", global_position, -10.0, 1.5)
	var stain := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.30
	disc.bottom_radius = 0.30
	disc.height = 0.003
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(WINE, 0.55)
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.roughness = 0.5
	disc.material = paint
	stain.mesh = disc
	stain.add_to_group(&"shards")
	get_parent().add_child(stain)
	stain.global_position = global_position + Vector3.UP * 0.004
	stain.scale = Vector3(0.2, 1, 0.16)
	stain.create_tween().tween_property(stain, ^"scale", Vector3(1, 1, 0.8), 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
