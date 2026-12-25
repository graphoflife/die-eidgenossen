class_name DarkMoment
extends CanvasLayer
## The whole picture goes dark and comes back. Removes itself after open().

@export var seconds: float = 1.4
## How long it stays dark after everything has changed.
@export var stays: float = 1.2

var _dark := ColorRect.new()


func _ready() -> void:
	layer = 80
	_dark.color = Color(0.02, 0.02, 0.03)
	_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dark.modulate.a = 0.0
	add_child(_dark)


func close() -> void:
	await _fade(1.0)


func open() -> void:
	await get_tree().create_timer(stays).timeout
	await _fade(0.0)
	queue_free()


func _fade(to: float) -> void:
	var tween: Tween = create_tween()
	tween.tween_property(_dark, ^"modulate:a", to, seconds)
	await tween.finished
