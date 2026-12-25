class_name MapSign
extends Control
## One sign on the small map: drawn once, afterwards only moved and turned. Drawing
## them anew each frame cost more than the whole land below.

var kind: StringName


func _init(what: StringName) -> void:
	kind = what
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	match kind:
		&"player":
			PlacePaint.draw_player(self, Vector2.ZERO, 0.0)
		&"north":
			draw_circle(Vector2.ZERO, 11.0, Ink.DARK, true, -1.0, true)
			var font: Font = Ink.font()
			draw_string(font, Vector2(-font.get_string_size("N", HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x * 0.5, 5.5), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Ink.PAPER)
		_:
			PlacePaint.draw_sign(self, kind, Vector2.ZERO)
