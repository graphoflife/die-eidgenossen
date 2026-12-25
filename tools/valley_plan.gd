extends Node
## Draws the valley from above as a plan and checks that every way out can be seen from the well.
## Works with --headless. Writes docs/screenshots/valley_plan_bare.png.

## Eyes above the ground, metres.
const EYES: float = 1.65
## What one must see, and how far it stands above the ground.
const GOALS: Dictionary[String, float] = {"outlet": 1.0, "rockfall": 0.5, "lake": 0.0, "cliff_top": 4.0, "far_side": 3.0, "saddle": 2.5}

var _shape: TerrainShape


func _ready() -> void:
	var began: int = Time.get_ticks_msec()
	TerrainShape.use(&"valley")
	_shape = TerrainShape.shared()
	print("land made in %d ms" % (Time.get_ticks_msec() - began))
	for from: String in ["well", "empty_house", "inn"]:
		for goal: String in GOALS:
			print("%s -> %s: %s" % [from, goal, _look(ValleyPlan.point(from), ValleyPlan.point(goal), GOALS[goal])])
	for id: String in ValleyPlan.points():
		var at: Vector2 = ValleyPlan.point(id)
		print("%s (%d, %d) over the square %+.1f" % [id, at.x, at.y, _shape.height_at(at.x, at.y) - ValleyShape.LEVEL])
	for way: GradedWay in _shape.ways:
		var steepest := Vector3.ZERO
		for i: int in way.line.size() - 4:
			# Along the way, so that a sharp bend does not count as steep.
			var rise: float = absf(way.heights[i + 4] - way.heights[i]) / (4.0 * GradedWay.STEP)
			if rise > steepest.y:
				steepest = Vector3(way.line[i].x, rise, way.line[i].y)
		print("way of %d m, steepest %d %% at (%d, %d)" % [way.line.size() * 2, steepest.y * 100.0, steepest.x, steepest.z])
	_draw()
	get_tree().quit()


func _look(from: Vector2, to: Vector2, up: float) -> String:
	var a := Vector3(from.x, _shape.height_at(from.x, from.y) + EYES, from.y)
	var b := Vector3(to.x, maxf(_shape.height_at(to.x, to.y), _shape.water_level_at(to.x, to.y)) + up, to.y)
	for i: int in range(2, 198):
		var p: Vector3 = a.lerp(b, i / 200.0)
		var ground: float = _shape.height_at(p.x, p.z)
		if ground > p.y:
			return "HIDDEN at (%d, %d) by %.1f m" % [p.x, p.z, ground - p.y]
	return "seen, %.1f degrees up" % rad_to_deg(atan2(b.y - a.y, from.distance_to(to)))


func _draw() -> void:
	var side: int = int(TerrainShape.SIZE)
	var image := Image.create_empty(side, side, false, Image.FORMAT_RGB8)
	var sun: Vector3 = Vector3(-0.55, 0.65, -0.52).normalized()
	for pz: int in side:
		for px: int in side:
			var x: float = px + 0.5 - TerrainShape.HALF
			var z: float = pz + 0.5 - TerrainShape.HALF
			var height: float = _shape.height_at(x, z)
			var right: float = _shape.height_at(x + 1.0, z)
			var below: float = _shape.height_at(x, z + 1.0)
			var normal: Vector3 = Vector3(height - right, 1.0, height - below).normalized()
			var color: Color = Color(0.55, 0.68, 0.32).lerp(Color(0.66, 0.70, 0.42), smoothstep(ValleyShape.LEVEL, ValleyShape.LEVEL + 60.0, height))
			color = color.lerp(Color(0.40, 0.50, 0.42), smoothstep(ValleyShape.LEVEL - 40.0, ValleyShape.LEVEL - 160.0, height))
			color = color.lerp(Color(0.20, 0.38, 0.20), _shape.forest_at(x, z, height) * 0.85)
			color = color.lerp(Color(0.93, 0.95, 0.98), smoothstep(_shape.snow_line() - 4.0, _shape.snow_line() + 4.0, height))
			color = color.lerp(Color(0.60, 0.57, 0.53), smoothstep(0.76, 0.62, normal.y))
			color = color.lerp(Color(0.86, 0.78, 0.66), _shape.bare_at(x, z))
			if _shape.trodden_distance(x, z) < 1.2:
				color = Color(0.93, 0.84, 0.62)
			var depth: float = _shape.water_depth_at(x, z)
			if depth > 0.0:
				color = Color(0.36, 0.60, 0.74).lerp(Color(0.16, 0.36, 0.56), smoothstep(0.0, 6.0, depth))
			color *= 0.45 + 0.75 * maxf(normal.dot(sun), 0.0)
			# A line for every 10 metres of height.
			var step: int = floori(height / 10.0)
			if step != floori(right / 10.0) or step != floori(below / 10.0):
				color = color.darkened(0.16)
			image.set_pixel(px, pz, color)
	image.save_png("res://docs/screenshots/valley_plan_bare.png")
