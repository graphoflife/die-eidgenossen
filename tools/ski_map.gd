extends Node
## Open tools/ski_map.tscn and press F6. Draws pieces of a descent from above into .godot/ski_map/: the measured ground with
## lines every 10 metres (and finer grey ones every 2), the groomed snow, its middle and the houses of today. For laying
## the line of a course. Headless; needs no land of a place. ©swisstopo

## Course, metres down in the middle of the picture, half its side in metres.
@export var pieces: Array[Array] = [["piste_nationale", 40.0, 130.0], ["piste_nationale", 1317.0, 130.0], ["piste_nationale", 3500.0, 180.0], ["lauberhorn", 2507.0, 130.0], ["lauberhorn", 3060.0, 130.0], ["lauberhorn", 3830.0, 180.0]]
## Pixels for a metre.
@export var fine: float = 3.0


func _ready() -> void:
	WorldTime.use(2026)
	DirAccess.make_dir_recursive_absolute("res://.godot/ski_map")
	for piece: Array in pieces:
		_draw(piece[0], piece[1], piece[2])
	get_tree().quit()


func _draw(id: String, down: float, half: float) -> void:
	var zero: Vector2 = Regions.find(StringName(id + "_2026")).middle
	var course := SkiCourse.new(id, zero)
	var land := FineLand.new(DownhillShape.FINE % id)
	var middle: Vector2 = course.middle(down)
	var side: int = int(half * 2.0 * fine)
	var picture := Image.create(side, side, false, Image.FORMAT_RGB8)
	for py: int in side:
		for px: int in side:
			var at: Vector2 = middle + Vector2(px, py) / fine - Vector2.ONE * half
			var east: float = zero.x + at.x
			var north: float = zero.y - at.y
			if not land.covers(east + 2.0, north + 2.0) or not land.covers(east - 2.0, north - 2.0):
				continue
			var h: float = land.height_at(east, north)
			var dx: float = land.height_at(east + 1.0, north) - h
			var dz: float = h - land.height_at(east, north + 1.0)
			var light: float = clampf(0.75 - dx * 0.5 - dz * 0.5, 0.25, 1.0)
			var color := Color(light, light, light)
			var steep: float = Vector2(dx, dz).length() / fine
			if fposmod(h, 10.0) < steep:
				color = Color(0.45, 0.2, 0.1)
			elif fposmod(h, 2.0) < steep:
				color *= 0.8
			var where: Vector2 = course.nearest(at.x, at.y)
			if where != Vector2.INF and where.x > 0.0 and where.x < course.long:
				var out: float = absf(where.y) - course.half_at(where.x)
				if absf(where.y) < 0.4:
					color = Color(0.9, 0.1, 0.1)
				elif fposmod(where.x, 50.0) < 1.0 and out < 0.0:
					color = Color(0.8, 0.0, 0.6)
				elif out < 0.0:
					color = color.lerp(Color(0.2, 0.5, 1.0), 0.3)
			if RealHouses.distance_at(east, north) <= 0.0:
				color = Color(0.1, 0.5, 0.1)
			# Every 50 metres of the Swiss grid.
			if fposmod(east, 50.0) < 0.3 or fposmod(north, 50.0) < 0.3:
				color = color.lerp(Color(1.0, 0.8, 0.0), 0.7)
			picture.set_pixel(px, py, color)
	var file: String = "res://.godot/ski_map/%s_%d.png" % [id, roundi(down)]
	picture.save_png(file)
	print("%s: middle LV03 %.0f %.0f, left edge %.0f, top edge %.0f, ground %.0f" % [file, zero.x + middle.x, zero.y - middle.y, zero.x + middle.x - half, zero.y - middle.y + half, land.height_at(zero.x + middle.x, zero.y - middle.y)])
