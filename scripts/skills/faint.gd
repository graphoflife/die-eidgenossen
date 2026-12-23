class_name Faint
extends CanvasLayer
## Black before the eyes for a moment, after a heavy blow.


static func fall(parent: Node, seconds: float) -> void:
	var veil := Faint.new()
	var dark := ColorRect.new()
	dark.color = Color(0.02, 0.01, 0.01, 1.0)
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.add_child(dark)
	parent.get_tree().root.add_child(veil)
	var wake: Tween = veil.create_tween()
	wake.tween_interval(seconds * 0.25)
	wake.tween_property(dark, "color:a", 0.0, seconds * 0.75).set_ease(Tween.EASE_IN)
	wake.tween_callback(veil.queue_free)
