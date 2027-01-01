extends "res://tools/streams_look.gd"
## Open tools/alps_look.tscn and press F6. Pictures of the Alps outside of Switzerland into .godot/streams_alps_*.png, seen from the air.
## The names of the views, as above: name, eye, metres over the ground there, what one looks at, year, names on.

## So that two windows can share the work: alps_look.tscn takes 0, alps_look_east.tscn 1.
@export_range(0, 1) var half: int = 0


func _ready() -> void:
	@warning_ignore("integer_division")
	views = views.slice(half * (views.size() / 2), (half + 1) * (views.size() / 2))
	super()


func _init() -> void:
	views = [
		["alps_mont_blanc", Vector2(547000, 83500), 1800.0, Vector2(555436, 75825), 2026, false],
		["alps_como", Vector2(741500, 100500), 1500.0, Vector2(741000, 80000), 2026, false],
		["alps_garda", Vector2(866500, 92000), 1300.0, Vector2(863000, 78000), 2026, false],
		["alps_dolomites", Vector2(971000, 180500), 700.0, Vector2(972326, 174595), 2026, false],
		["alps_glockner", Vector2(1006000, 233500), 1500.0, Vector2(998847, 227050), 2026, false],
		["alps_triglav", Vector2(1097000, 165000), 1500.0, Vector2(1091702, 156418), 2026, false],
		["alps_border", Vector2(806000, 246000), 3500.0, Vector2(840000, 236000), 2026, false],
		["alps_ecrins", Vector2(522000, -18000), 1800.0, Vector2(514761, -24971), 2026, false]]
