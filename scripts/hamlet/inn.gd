class_name Inn
extends RoomHouse
## The inn. One dark room to walk into, with an open hearth and no chimney.


func _init() -> void:
	super()
	size = Vector2(10.0, 9.0)
	base_height = 0.35
	wall_height = 4.75
	roof_rise = 1.9
	eaves = 1.35
	front_gallery = true
	gable_overhang = 1.35
	sag = 0.24
	shutter = Color(0.110, 0.150, 0.052, 0.0)
	gallery_height = 2.6
	build_seed = 2
	openings = [
		{side = Wall.FRONT, at = 2.6, width = 1.15, bottom = 0.0, height = 1.95, kind = "door"},
		{side = Wall.FRONT, at = -2.6, width = 0.8, bottom = 0.95, height = 0.62, kind = "window"},
		{side = Wall.FRONT, at = -0.7, width = 0.8, bottom = 0.95, height = 0.62, kind = "window"},
		{side = Wall.BACK, at = -2.4, width = 0.8, bottom = 0.95, height = 0.62, kind = "window"},
		{side = Wall.BACK, at = 2.0, width = 0.8, bottom = 0.95, height = 0.62, kind = "window"},
		{side = Wall.LEFT, at = 1.4, width = 0.8, bottom = 0.95, height = 0.62, kind = "window"},
	]


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	super()
	_hang_sign()
	_add_evening_light()


func _furnish(room: Vector3) -> void:
	var furniture := InnFurniture.new()
	furniture.room = room
	furniture.position.y = base_height
	add_child(furniture)


## A bundle of brushwood on a pole: drink is sold here.
func _hang_sign() -> void:
	var sketch := MeshSketch.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 22
	var front: float = size.y * 0.5
	sketch.box(Vector3(1.4, base_height + 2.28, front + 0.75), Vector3(0.09, 0.09, 1.4), BuildingParts.LOG)
	for i: int in 34:
		var a: float = rng.randf() * TAU
		var tip := Vector3(1.4 + cos(a) * 0.24, base_height + 1.50 + rng.randf_range(-0.05, 0.12), front + 1.25 + sin(a) * 0.24)
		sketch.stick(Vector3(1.4, base_height + 2.20, front + 1.25), tip, 0.022, 0.010, 4, Color(0.070, 0.125, 0.025, 0.0))
	BuildingParts.add_mesh(self, sketch)


## Firelight that falls out of the front window onto the lane.
func _add_evening_light() -> void:
	var glow := WindowGlow.new()
	glow.has_pane = false
	glow.lit_from = 17.8
	glow.lit_until = 23.5
	glow.position = Vector3(-0.7, base_height + 1.26, size.y * 0.5 + 0.15)
	add_child(glow)
