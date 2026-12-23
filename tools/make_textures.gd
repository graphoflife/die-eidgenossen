extends SceneTree
## Paints the tileable surface patterns in assets/textures/. No downloads.
## Red = height, green = brightness, blue and alpha = slope (for the light).
## In "needles" and "leaves" a height of 0 means: nothing there, see through.
## godot --headless --path . --script res://tools/make_textures.gd

const OUTPUT: String = "res://assets/textures/"
const SIZE: int = 1024
## Only these patterns; empty = all.
const ONLY: Array[String] = []
const NAMES: Array[String] = ["grass", "soil", "slabs", "rock", "wood", "plaster",
	"paving", "gravel", "masonry", "tiles", "bark", "needles", "leaves"]
## How strongly each pattern catches the light.
const RELIEF: Array[float] = [4.0, 6.0, 9.0, 9.0, 6.0, 4.0, 11.0, 9.0, 10.0, 9.0, 8.0, 2.0, 2.0]
## How dark hollows get compared to their surroundings.
const HOLLOWS: Array[float] = [0.9, 1.1, 1.0, 1.5, 0.9, 0.6, 1.0, 1.2, 1.0, 1.1, 1.3, 0.0, 0.0]
const HOLLOW_REACH: int = 14


## One pattern while it is being painted.
class Canvas:
	var height := PackedFloat32Array()
	var tone := PackedFloat32Array()
	var rng := RandomNumberGenerator.new()

	func _init(painting_seed: int) -> void:
		rng.seed = painting_seed
		height.resize(SIZE * SIZE)
		tone.resize(SIZE * SIZE)

	func at(x: int, y: int) -> int:
		return posmod(y, SIZE) * SIZE + posmod(x, SIZE)

	func spot() -> Vector2:
		return Vector2(rng.randf(), rng.randf()) * SIZE


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	var painters: Array[Callable] = [_grass, _soil, _slabs, _rock, _wood, _plaster, _paving, _gravel, _masonry, _tiles, _bark, _needles, _leaves]
	var task: int = WorkerThreadPool.add_group_task(func(i: int) -> void:
		if not ONLY.is_empty() and not ONLY.has(NAMES[i]):
			return
		var canvas := Canvas.new(100 + i)
		painters[i].call(canvas)
		_darken_hollows(canvas, HOLLOWS[i])
		_save(canvas, i), painters.size())
	WorkerThreadPool.wait_for_group_task_completion(task)
	quit()


## Compares every spot with the average height around it.
func _darken_hollows(canvas: Canvas, strength: float) -> void:
	if strength <= 0.0:
		return
	var smooth: PackedFloat32Array = _blur(_blur(canvas.height, 1), SIZE)
	for i: int in smooth.size():
		canvas.tone[i] *= clampf(1.0 + (canvas.height[i] - smooth[i]) * strength * 1.6, 0.25, 1.5)


func _blur(source: PackedFloat32Array, step: int) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	result.resize(source.size())
	var other: int = SIZE if step == 1 else 1
	for line: int in SIZE:
		var start: int = line * other
		var sum: float = 0.0
		for k: int in range(-HOLLOW_REACH, HOLLOW_REACH + 1):
			sum += source[start + posmod(k, SIZE) * step]
		for k: int in SIZE:
			result[start + k * step] = sum / (HOLLOW_REACH * 2 + 1)
			sum += source[start + posmod(k + HOLLOW_REACH + 1, SIZE) * step] - source[start + posmod(k - HOLLOW_REACH, SIZE) * step]
	return result


func _save(canvas: Canvas, index: int) -> void:
	var bytes := PackedByteArray()
	bytes.resize(SIZE * SIZE * 4)
	var h: PackedFloat32Array = canvas.height
	for y: int in SIZE:
		for x: int in SIZE:
			var i: int = y * SIZE + x
			var dx: float = (h[canvas.at(x - 1, y)] - h[canvas.at(x + 1, y)]) * RELIEF[index]
			var dy: float = (h[canvas.at(x, y - 1)] - h[canvas.at(x, y + 1)]) * RELIEF[index]
			bytes[i * 4] = int(clampf(h[i], 0.0, 1.0) * 255.0)
			bytes[i * 4 + 1] = int(clampf(canvas.tone[i], 0.0, 1.0) * 255.0)
			bytes[i * 4 + 2] = int(clampf(dx * 0.5 + 0.5, 0.0, 1.0) * 255.0)
			bytes[i * 4 + 3] = int(clampf(dy * 0.5 + 0.5, 0.0, 1.0) * 255.0)
	var error: Error = Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, bytes).save_png(OUTPUT + NAMES[index] + ".png")
	print(NAMES[index], " ", error_string(error))


## Soft noise that repeats at the border. size = pixels per cloud.
func _clouds(size: float, octaves: int, noise_seed: int) -> PackedFloat32Array:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = noise_seed
	noise.frequency = 1.0 / size
	noise.fractal_octaves = octaves
	var bytes: PackedByteArray = noise.get_seamless_image(SIZE, SIZE).get_data()
	var result := PackedFloat32Array()
	result.resize(SIZE * SIZE)
	for i: int in result.size():
		result[i] = bytes[i] / 255.0
	return result


## Blades in tufts over dark ground, with small clover leaves between.
func _grass(canvas: Canvas) -> void:
	var lean: PackedFloat32Array = _clouds(170.0, 2, 1)
	var lush: PackedFloat32Array = _clouds(120.0, 3, 2)
	canvas.tone.fill(0.10)
	const BLADES: int = 15000
	for n: int in BLADES:
		var p: Vector2 = canvas.spot()
		var start: int = canvas.at(int(p.x), int(p.y))
		var layer: float = float(n) / BLADES
		var angle: float = lean[start] * TAU * 1.5 + canvas.rng.randfn(0.0, 0.8)
		var long: int = canvas.rng.randi_range(24, 64)
		var shade: float = lerpf(0.22, 0.74, layer) * canvas.rng.randf_range(0.75, 1.2) * (0.6 + 0.8 * lush[start])
		var bend: float = canvas.rng.randf_range(-0.02, 0.02)
		for step: int in long:
			var t: float = float(step) / long
			angle += bend
			p += Vector2.from_angle(angle)
			var wide: float = 3.6 * sin(PI * minf(t * 0.75 + 0.25, 1.0))
			for side: int in range(-int(wide), int(wide) + 1):
				var i: int = canvas.at(int(p.x - sin(angle) * side), int(p.y + cos(angle) * side))
				canvas.height[i] = 0.15 + 0.35 * layer + 0.4 * t - absf(side) * 0.03
				canvas.tone[i] = shade * (0.55 + 0.6 * t) * (1.12 if side == 0 else 1.0)
	for n: int in 190:
		var middle: Vector2 = canvas.spot()
		var turn: float = canvas.rng.randf() * TAU
		var shade: float = canvas.rng.randf_range(0.34, 0.56)
		for leaf: int in 3:
			_disc(canvas, middle + Vector2.from_angle(turn + leaf * TAU / 3.0) * 7.0, 6.5, shade, 0.75)


func _disc(canvas: Canvas, middle: Vector2, radius: float, shade: float, high: float) -> void:
	for dy: int in range(-int(radius), int(radius) + 1):
		for dx: int in range(-int(radius), int(radius) + 1):
			var away: float = Vector2(dx, dy).length() / radius
			if away < 1.0:
				var i: int = canvas.at(int(middle.x) + dx, int(middle.y) + dy)
				canvas.height[i] = high + 0.1 * (1.0 - away)
				canvas.tone[i] = shade * (0.8 + 0.25 * away)


## Packed earth: crumbs, trodden hollows, a few stones pressed into it.
func _soil(canvas: Canvas) -> void:
	var broad: PackedFloat32Array = _clouds(190.0, 4, 3)
	var crumbs: PackedFloat32Array = _clouds(16.0, 3, 4)
	var stains: PackedFloat32Array = _clouds(260.0, 3, 5)
	for i: int in broad.size():
		var lump: float = pow(crumbs[i], 1.6)
		canvas.height[i] = broad[i] * 0.42 + lump * 0.24
		canvas.tone[i] = 0.24 + 0.26 * stains[i] + 0.24 * lump
	for n: int in 2600:
		_stone(canvas, canvas.spot(), 1.5 + 4.5 * pow(canvas.rng.randf(), 2.0), canvas.rng.randf_range(0.35, 0.65), 0.35)
	for n: int in 70:
		_stone(canvas, canvas.spot(), 7.0 + 13.0 * pow(canvas.rng.randf(), 2.0), canvas.rng.randf_range(0.42, 0.70), 0.55)


## Uneven rounded stone. deep = how much of it lies in the ground.
func _stone(canvas: Canvas, middle: Vector2, radius: float, shade: float, deep: float) -> void:
	var turn: float = canvas.rng.randf() * TAU
	var flat: float = canvas.rng.randf_range(0.65, 0.95)
	var waves := Vector3(canvas.rng.randf_range(0.04, 0.12), canvas.rng.randf_range(0.02, 0.08), canvas.rng.randf() * TAU)
	var ground: float = canvas.height[canvas.at(int(middle.x), int(middle.y))]
	var tilt := Vector2.from_angle(canvas.rng.randf() * TAU) * 0.12
	var reach: int = int(radius * 1.35) + 1
	for dy: int in range(-reach, reach + 1):
		for dx: int in range(-reach, reach + 1):
			var p: Vector2 = Vector2(dx, dy).rotated(turn)
			p.y /= flat
			var angle: float = p.angle()
			var away: float = p.length() / (radius * (1.0 + waves.x * sin(angle * 3.0 + waves.z) + waves.y * sin(angle * 5.0 - waves.z)))
			var i: int = canvas.at(int(middle.x) + dx, int(middle.y) + dy)
			if away < 1.0:
				var dome: float = pow(1.0 - away * away * away, 0.5)
				canvas.height[i] = ground + (dome * (1.0 - deep) + tilt.dot(p) / radius * dome) * minf(radius * 0.035, 0.45)
				canvas.tone[i] = shade * (0.72 + 0.33 * dome) * canvas.rng.randf_range(0.94, 1.06)
			elif away < 1.3:
				canvas.tone[i] *= lerpf(0.72, 1.0, (away - 1.0) / 0.3)


## Nearest scattered points that repeat at the border:
## x = distance to the edge of the cell (0 at the edge), y = cell number.
func _cell(px: float, py: float, count: int, points: PackedVector2Array) -> Vector2:
	var wide: float = float(SIZE) / count
	var p := Vector2(px / wide, py / wide)
	var cx: int = floori(p.x)
	var cy: int = floori(p.y)
	var first: float = 9.0
	var second: float = 9.0
	var id: int = 0
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var number: int = posmod(cy + dy, count) * count + posmod(cx + dx, count)
			var d: float = p.distance_to(Vector2(cx + dx, cy + dy) + points[number])
			if d < first:
				second = first
				first = d
				id = number
			elif d < second:
				second = d
	return Vector2(second - first, id)


func _scatter(canvas: Canvas, count: int, spread: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i: int in count * count:
		points.append(Vector2(0.5, 0.5) + Vector2(canvas.rng.randf_range(-spread, spread), canvas.rng.randf_range(-spread, spread)))
	return points


## Stones laid close together. Values: count, spread, gap, roundness.
func _lay_stones(canvas: Canvas, count: int, spread: float, gap: float, edge: float, flatness: float, warp_size: float) -> void:
	var points: PackedVector2Array = _scatter(canvas, count, spread)
	var stones := PackedVector3Array()  # tilt x, tilt y, shade
	for i: int in points.size():
		stones.append(Vector3(canvas.rng.randf_range(-1, 1), canvas.rng.randf_range(-1, 1), canvas.rng.randf()))
	var fine: PackedFloat32Array = _clouds(30.0, 5, 7)
	var bend_x: PackedFloat32Array = _clouds(warp_size, 3, 8)
	var bend_y: PackedFloat32Array = _clouds(warp_size, 3, 18)
	for y: int in SIZE:
		for x: int in SIZE:
			var i: int = y * SIZE + x
			var found: Vector2 = _cell(x + (bend_x[i] - 0.5) * 24.0, y + (bend_y[i] - 0.5) * 24.0, count, points)
			var stone: Vector3 = stones[int(found.y)]
			var dome: float = pow(smoothstep(gap, gap + edge, found.x), flatness)
			var worn: float = fine[i] - 0.5
			var ground: float = 0.10 + 0.16 * fine[i]
			canvas.height[i] = lerpf(ground, 0.50 + 0.18 * stone.z + 0.05 * stone.x * sin(x * 0.02) + worn * 0.22, dome)
			canvas.tone[i] = lerpf(0.16 + 0.12 * fine[i], 0.40 + 0.34 * stone.z + worn * 0.40, smoothstep(0.0, 0.35, dome))


func _slabs(canvas: Canvas) -> void:
	_lay_stones(canvas, 7, 0.40, 0.05, 0.20, 0.45, 150.0)


## Rounded river stones, set by hand.
func _paving(canvas: Canvas) -> void:
	_lay_stones(canvas, 15, 0.27, 0.07, 0.50, 0.60, 160.0)


## Pebbles of every size, one on top of the other.
func _gravel(canvas: Canvas) -> void:
	var sand: PackedFloat32Array = _clouds(12.0, 3, 21)
	for i: int in sand.size():
		canvas.height[i] = 0.12 + 0.1 * sand[i]
		canvas.tone[i] = 0.24 + 0.22 * sand[i]
	const PEBBLES: int = 5200
	for n: int in PEBBLES:
		var radius: float = lerpf(4.0, 9.0, canvas.rng.randf()) if n % 5 > 0 else 9.0 + 20.0 * pow(canvas.rng.randf(), 2.0)
		_stone(canvas, canvas.spot(), radius, clampf(canvas.rng.randfn(0.52, 0.15), 0.25, 0.92), 0.1)


## Cut from solid: the highest of many tilted faces wins, as on broken rock.
func _rock(canvas: Canvas) -> void:
	var fine: PackedFloat32Array = _clouds(36.0, 5, 9)
	var bend: PackedFloat32Array = _clouds(200.0, 4, 10)
	var stains: PackedFloat32Array = _clouds(230.0, 4, 11)
	for scale: Array in [[4, 0.62, 1.0], [10, 0.30, 0.5]]:
		var count: int = scale[0]
		var wide: float = float(SIZE) / count
		var points: PackedVector2Array = _scatter(canvas, count, 0.45)
		var faces := PackedVector3Array()
		for i: int in points.size():
			faces.append(Vector3(canvas.rng.randfn(0.0, 0.75), canvas.rng.randfn(0.0, 0.55), canvas.rng.randf_range(0.0, 0.40)))
		for y: int in SIZE:
			for x: int in SIZE:
				var i: int = y * SIZE + x
				var px: float = (x + (bend[i] - 0.5) * 70.0) / wide
				# Wider than high: rock lies in layers.
				var py: float = (y + (bend[i] - 0.5) * 50.0) / wide
				var cx: int = floori(px)
				var cy: int = floori(py)
				var high: float = -9.0
				for dy: int in range(-1, 2):
					for dx: int in range(-1, 2):
						var number: int = posmod(cy + dy, count) * count + posmod(cx + dx, count)
						var ox: float = px - cx - dx - points[number].x
						var oy: float = py - cy - dy - points[number].y
						var face: Vector3 = faces[number]
						high = maxf(high, face.z + face.x * ox + face.y * oy - 0.40 * (ox * ox + oy * oy))
				canvas.height[i] += clampf(0.05 + high * 0.75, 0.0, 1.0) * float(scale[1])
	for n: int in 26:  # cracks
		var p: Vector2 = canvas.spot()
		var angle: float = canvas.rng.randfn(0.5, 0.7)
		for step: int in canvas.rng.randi_range(80, 340):
			angle += canvas.rng.randf_range(-0.16, 0.16)
			p += Vector2.from_angle(angle)
			for side: int in 3:
				canvas.height[canvas.at(int(p.x), int(p.y) + side)] -= 0.05
	for i: int in fine.size():
		canvas.height[i] += (fine[i] - 0.5) * 0.12
		canvas.tone[i] = 0.12 + 0.85 * canvas.height[i] + 0.22 * (stains[i] - 0.5) + 0.22 * (fine[i] - 0.5)


## Clouds pressed together in y become long fibres that flow around knots.
func _wood(canvas: Canvas) -> void:
	var clouds: PackedFloat32Array = _clouds(330.0, 4, 12)
	var broad: PackedFloat32Array = _clouds(260.0, 2, 13)
	var stains: PackedFloat32Array = _clouds(200.0, 3, 14)
	var knots: Array[Vector3] = []
	for i: int in 7:
		knots.append(Vector3((i + canvas.rng.randf()) * SIZE / 7.0, canvas.rng.randf() * SIZE, canvas.rng.randf_range(12.0, 26.0)))
	for y: int in SIZE:
		for x: int in SIZE:
			var i: int = y * SIZE + x
			var flow: float = y + (broad[i] - 0.5) * 16.0
			var dark: float = 0.0
			for knot: Vector3 in knots:
				var kx: float = wrapf(x - knot.x, -512.0, 512.0) * 0.5
				var ky: float = wrapf(y - knot.y, -512.0, 512.0)
				if absf(kx) > knot.z * 4.0 or absf(ky) > knot.z * 4.0:
					continue
				var r: float = sqrt(kx * kx + ky * ky) / knot.z
				flow += signf(ky) * knot.z * 0.9 * exp(-r * r * 0.4)
				dark = maxf(dark, (1.0 - smoothstep(0.45, 0.95, r)) * (0.75 + 0.25 * sin(r * 22.0)))
			var coarse: float = clouds[canvas.at(x, int(flow * 7.0))]
			var fine: float = clouds[canvas.at(x * 2 + 300, int(flow * 26.0))]
			var fibre: float = coarse * 0.55 + fine * 0.45
			canvas.height[i] = 0.25 + fibre * 0.62 - dark * 0.16
			canvas.tone[i] = (0.14 + fibre * 0.62 + 0.20 * (stains[i] - 0.5)) * (1.0 - dark * 0.62)
	for n: int in 44:  # drying cracks, thin at both ends
		var x: int = canvas.rng.randi() % SIZE
		var y: float = canvas.rng.randf() * SIZE
		var long: int = canvas.rng.randi_range(60, 420)
		for step: int in long:
			y += canvas.rng.randf_range(-0.3, 0.3)
			for side: int in ceili(3.6 * sin(PI * step / long)):
				var i: int = canvas.at(x + step, int(y) + side)
				canvas.height[i] = 0.05
				canvas.tone[i] *= 0.45


## Lime plaster: trowel strokes, damp stains, hairline cracks, flakes.
func _plaster(canvas: Canvas) -> void:
	var fine: PackedFloat32Array = _clouds(20.0, 4, 15)
	var broad: PackedFloat32Array = _clouds(300.0, 4, 16)
	for i: int in fine.size():
		canvas.height[i] = 0.42 + 0.10 * fine[i] + 0.16 * broad[i]
	for n: int in 420:
		var p: Vector2 = canvas.spot()
		var angle: float = canvas.rng.randf() * TAU
		var bend: float = canvas.rng.randf_range(-0.012, 0.012)
		var lift: float = canvas.rng.randf_range(-0.035, 0.05)
		for step: int in canvas.rng.randi_range(50, 160):
			angle += bend
			p += Vector2.from_angle(angle)
			for side: int in range(-14, 15):
				canvas.height[canvas.at(int(p.x - sin(angle) * side), int(p.y + cos(angle) * side))] += lift * (1.0 - absf(side) / 15.0) * 0.12
	for i: int in fine.size():
		canvas.tone[i] = 0.50 + 0.30 * (broad[i] - 0.5) + 0.16 * (fine[i] - 0.5) + 0.35 * (canvas.height[i] - 0.52)
	for n: int in 16:
		var p: Vector2 = canvas.spot()
		var angle: float = canvas.rng.randf() * TAU
		for step: int in canvas.rng.randi_range(60, 260):
			angle += canvas.rng.randf_range(-0.3, 0.3)
			p += Vector2.from_angle(angle)
			for side: int in 2:
				var i: int = canvas.at(int(p.x) + side, int(p.y))
				canvas.height[i] -= 0.10
				canvas.tone[i] *= 0.62


## Rough blocks in uneven courses with mortar between them.
func _masonry(canvas: Canvas) -> void:
	const COURSES: int = 11
	var tops := PackedFloat32Array([0.0])
	for i: int in COURSES:
		tops.append(tops[i] + canvas.rng.randf_range(0.75, 1.3))
	var joints: Array[PackedFloat32Array] = []
	var stones: Array[PackedVector3Array] = []
	for i: int in COURSES:
		tops[i + 1] *= 1.0
		var row := PackedFloat32Array([canvas.rng.randf_range(0.0, 60.0)])
		var kinds := PackedVector3Array()
		while row[row.size() - 1] < row[0] + SIZE - 70.0:
			row.append(row[row.size() - 1] + canvas.rng.randf_range(75.0, 205.0))
			kinds.append(Vector3(canvas.rng.randf_range(-1, 1), canvas.rng.randf_range(-1, 1), canvas.rng.randf()))
		row[row.size() - 1] = row[0] + SIZE
		joints.append(row)
		stones.append(kinds)
	var high: float = tops[COURSES]
	var fine: PackedFloat32Array = _clouds(34.0, 5, 23)
	var bend_x: PackedFloat32Array = _clouds(80.0, 3, 24)
	var bend_y: PackedFloat32Array = _clouds(110.0, 3, 25)
	for y: int in SIZE:
		for x: int in SIZE:
			var i: int = y * SIZE + x
			var v: float = fposmod(y + (bend_y[i] - 0.5) * 34.0, SIZE)
			var course: int = 0
			while course < COURSES - 1 and v > tops[course + 1] / high * SIZE:
				course += 1
			var row: PackedFloat32Array = joints[course]
			var u: float = fposmod(x + (bend_x[i] - 0.5) * 30.0 - row[0], SIZE) + row[0]
			var k: int = 0
			while k < row.size() - 2 and u > row[k + 1]:
				k += 1
			var stone: Vector3 = stones[course][k]
			var dx: float = minf(u - row[k], row[k + 1] - u)
			var dy: float = minf(v - tops[course] / high * SIZE, tops[course + 1] / high * SIZE - v)
			# Rounded corners.
			var corner: float = 20.0 - Vector2(maxf(20.0 - dx, 0.0), maxf(20.0 - dy, 0.0)).length()
			var body: float = pow(smoothstep(3.0, 17.0, corner), 0.6)
			var rough: float = fine[i] - 0.5
			canvas.height[i] = lerpf(0.22 + 0.12 * fine[i], 0.55 + 0.14 * stone.z + rough * 0.40, body)
			canvas.tone[i] = lerpf(0.40 + 0.2 * rough, 0.40 + 0.30 * stone.z + rough * 0.42, body)


## Beaver-tail tiles; y grows up the roof, so every tile covers the one below.
func _tiles(canvas: Canvas) -> void:
	const ROWS: int = 10
	const COLUMNS: int = 14
	var fine: PackedFloat32Array = _clouds(22.0, 4, 26)
	var stains: PackedFloat32Array = _clouds(240.0, 3, 27)
	var kinds := PackedVector3Array()
	for i: int in ROWS * COLUMNS:
		kinds.append(Vector3(canvas.rng.randf_range(-0.10, 0.10), canvas.rng.randf_range(-1, 1), canvas.rng.randf()))
	for y: int in SIZE:
		for x: int in SIZE:
			var i: int = y * SIZE + x
			var v: float = float(y) / SIZE * ROWS
			var u: float = float(x) / SIZE * COLUMNS
			var best: float = 0.0
			var shade: float = 0.2
			# The lower tile of two rows may show between the round ends above it.
			for lower: int in 2:
				var row: int = floori(v) - lower
				var shifted: float = u + 0.5 * posmod(row, 2)
				var column: int = floori(shifted)
				var kind: Vector3 = kinds[posmod(row, ROWS) * COLUMNS + posmod(column, COLUMNS)]
				var side: float = (shifted - column - 0.5) * 2.0
				var up: float = v - row + kind.x
				var rim: float = 0.42 * (1.0 - sqrt(maxf(1.0 - side * side, 0.0)))
				if up < rim or absf(side) > 0.965:
					continue
				best = (0.80 if lower == 0 else 0.46) - 0.30 * up + 0.05 * kind.y * side + 0.10 * smoothstep(rim + 0.12, rim, up) * -1.0
				shade = 0.34 + 0.36 * kind.z + (0.10 if lower == 0 else -0.08)
				break
			canvas.height[i] = best + 0.10 * (fine[i] - 0.5)
			canvas.tone[i] = shade * (0.72 + 0.35 * fine[i] + 0.4 * (stains[i] - 0.3))


## Upright ridges of bark, broken into plates. x runs along the trunk.
func _bark(canvas: Canvas) -> void:
	var clouds: PackedFloat32Array = _clouds(240.0, 4, 28)
	var fine: PackedFloat32Array = _clouds(26.0, 4, 29)
	var broad: PackedFloat32Array = _clouds(220.0, 3, 30)
	for y: int in SIZE:
		for x: int in SIZE:
			var i: int = y * SIZE + x
			var flow: int = int(y + (broad[i] - 0.5) * 40.0)
			var ridge: float = 1.0 - absf(clouds[canvas.at(x, flow * 4)] * 2.0 - 1.0) * 1.9
			var plate: float = 1.0 - absf(clouds[canvas.at(x * 2 + 200, flow)] * 2.0 - 1.0) * 5.0
			var groove: float = smoothstep(0.30, 0.95, maxf(ridge, plate * 0.7))
			canvas.height[i] = 0.72 - 0.55 * groove + 0.22 * (fine[i] - 0.5)
			canvas.tone[i] = 0.58 - 0.34 * groove + 0.30 * (fine[i] - 0.5) + 0.2 * (broad[i] - 0.5)


## One spruce bough from above: root at y = 0, tip at y = SIZE. Side twigs
## carry their own small twigs; the young ends are pale.
func _needles(canvas: Canvas) -> void:
	const SIDE_TWIGS: int = 21
	# start, angle, length, brightness, needle length
	var twigs: Array[Array] = []
	for i: int in SIDE_TWIGS:
		var t: float = (i + 0.5) / SIDE_TWIGS
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var long: float = 500.0 * pow(1.0 - t, 0.72) * canvas.rng.randf_range(0.52, 1.08) + 45.0
		if t < 0.15:
			long *= 0.5 + t * 3.3
		var start := Vector2(512, t * 960.0)
		var angle: float = PI * 0.5 - side * canvas.rng.randf_range(0.80, 1.15)
		var lit: float = canvas.rng.randf_range(0.70, 1.08)
		for k: int in int(long / 62.0):
			var along: float = 0.25 + 0.65 * (k + 0.5) / (long / 62.0)
			for turn: float in [-1.0, 1.0]:
				twigs.append([start + Vector2.from_angle(angle + (PI * 0.5 - angle) * 0.22 * along) * long * along, angle + turn * 0.62 + (PI * 0.5 - angle) * 0.3,
						minf(long * 0.30, 105.0) * (1.15 - along * 0.6), lit * lerpf(0.66, 1.0, along), 20.0])
		twigs.append([start, angle, long, lit, 27.0])
	twigs.append([Vector2(512, 0), PI * 0.5, 1000.0, 1.0, 28.0])
	for twig: Array in twigs:
		var p: Vector2 = twig[0]
		var angle: float = twig[1]
		var long: float = twig[2]
		var curl: float = (PI * 0.5 - angle) * 0.45 / long
		for step: int in int(long):
			var t: float = step / long
			angle += curl
			p += Vector2.from_angle(angle)
			for side: int in range(-2, 3):
				_dot(canvas, p + Vector2(-sin(angle), cos(angle)) * side, 0.45, 0.16)
			if step % 4 > 0:
				continue
			for side: float in [-1.0, 1.0]:
				var out: float = angle + side * canvas.rng.randf_range(0.50, 0.95)
				var size: float = float(twig[4]) * canvas.rng.randf_range(0.8, 1.3) * (1.0 - 0.45 * t)
				var shade: float = canvas.rng.randf_range(0.55, 0.80) * lerpf(0.55, 1.30, t * t) * float(twig[3])
				for k: int in int(size):
					var q: Vector2 = p + Vector2.from_angle(out) * k
					var along: float = k / size
					for wide: int in range(-2, 3) if along < 0.75 else range(-1, 2):
						_dot(canvas, q + Vector2(-sin(out), cos(out)) * wide, 0.5 + 0.4 * along, shade * (0.55 + 0.6 * along))


func _dot(canvas: Canvas, at: Vector2, high: float, shade: float) -> void:
	if at.x < 1.0 or at.y < 1.0 or at.x > SIZE - 2.0 or at.y > SIZE - 2.0:
		return
	var i: int = int(at.y) * SIZE + int(at.x)
	canvas.height[i] = high
	canvas.tone[i] = shade


## A spray of broad leaves that fills the square: root at y = 0. Deep leaves
## are dark, the ones on top light, so a flat card looks like a full twig.
func _leaves(canvas: Canvas) -> void:
	for n: int in 9:
		var p := Vector2(512, 0)
		var angle: float = PI * 0.5 + (n - 4) * 0.22
		for step: int in 460:
			p += Vector2.from_angle(angle + 0.12 * sin(step * 0.02 + n))
			for side: int in range(-2, 3):
				_dot(canvas, p + Vector2(side, 0), 0.4, 0.14)
	const LEAVES: int = 290
	for n: int in LEAVES:
		var layer: float = float(n) / LEAVES
		var place: Vector2 = Vector2.from_angle(canvas.rng.randf() * TAU) * sqrt(canvas.rng.randf()) * lerpf(400.0, 330.0, layer)
		var out: float = (place + Vector2(0, 150)).angle() + canvas.rng.randfn(0.0, 0.55)
		_leaf(canvas, Vector2(512, 512) + place, out, canvas.rng.randf_range(72.0, 118.0), lerpf(0.26, 0.92, layer) * canvas.rng.randf_range(0.80, 1.12))


## One leaf from its stem to its tip, one half lighter than the other.
func _leaf(canvas: Canvas, root: Vector2, angle: float, long: float, shade: float) -> void:
	var ahead := Vector2.from_angle(angle)
	var beside := Vector2(-ahead.y, ahead.x)
	for k: int in int(long * 2.0):
		var along: float = k / (long * 2.0)
		var width: float = long * 0.33 * pow(sin(PI * pow(along, 0.8)), 0.8)
		for w: int in range(-int(width * 2.0), int(width * 2.0) + 1):
			var across: float = w * 0.5
			var vein: float = absf(fposmod(k * 0.5 - absf(across) * 0.8, 15.0) - 7.5)
			var tone: float = shade * (0.78 + 0.30 * along) * (0.82 if absf(across) < 1.6 or vein < 0.8 else 1.0) * (1.10 if across > 0.0 else 0.90)
			_dot(canvas, root + ahead * k * 0.5 + beside * across, 0.8, tone)
