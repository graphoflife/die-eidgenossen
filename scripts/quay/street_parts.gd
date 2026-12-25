class_name StreetParts
extends RefCounted
## Single things of a street of the 20th century: lamp, bench, railing, bollard,
## bicycle, car, kiosk. Each is drawn into a sketch at a place; z = its front.

const BENCH := Color(0.42, 0.085, 0.045, 0.3)
const GLASS := Color(0.62, 0.60, 0.52, 0.72)
const CHROME := Color(0.55, 0.56, 0.57, 0.3)
const RUBBER := Color(0.020, 0.020, 0.022, 0.3)
## Car paints; dark ones were usual about 1950.
const PAINTS: Array[Color] = [Color(0.020, 0.022, 0.026, 0.3), Color(0.030, 0.090, 0.055, 0.3), Color(0.200, 0.022, 0.022, 0.3), Color(0.480, 0.420, 0.290, 0.3), Color(0.095, 0.150, 0.210, 0.3)]


static func lamp(sketch: MeshSketch, foot: Vector3, high: float) -> void:
	sketch.stick(foot, foot + Vector3.UP * 0.7, 0.13, 0.09, 8, ModernParts.IRON)
	sketch.stick(foot + Vector3.UP * 0.7, foot + Vector3.UP * high, 0.06, 0.045, 8, ModernParts.IRON)
	# A round globe of glass, as eight-sided rings.
	var ball: Vector3 = foot + Vector3.UP * (high + 0.22)
	for ring: int in 4:
		var low: float = -cos(PI * ring / 4.0) * 0.24
		var top: float = -cos(PI * (ring + 1) / 4.0) * 0.24
		sketch.stick(ball + Vector3.UP * low, ball + Vector3.UP * top, sin(PI * ring / 4.0) * 0.24 + 0.01, sin(PI * (ring + 1) / 4.0) * 0.24 + 0.01, 8, GLASS)


static func bench(sketch: MeshSketch, at: Transform3D) -> void:
	for side: float in [-0.75, 0.75]:
		sketch.box(at * Vector3(side, 0.21, 0.0), Vector3(0.07, 0.42, 0.44), ModernParts.IRON, at.basis)
		sketch.box(at * Vector3(side, 0.62, -0.25), Vector3(0.07, 0.62, 0.06), ModernParts.IRON, at.basis * Basis(Vector3.RIGHT, -0.18))
	for k: int in 4:
		sketch.box(at * Vector3(0, 0.44, 0.19 - k * 0.12), Vector3(1.9, 0.035, 0.10), BENCH, at.basis)
	for k: int in 3:
		sketch.box(at * Vector3(0, 0.60 + k * 0.14, -0.245 - k * 0.025), Vector3(1.9, 0.10, 0.03), BENCH, at.basis * Basis(Vector3.RIGHT, -0.18))


## Iron railing between two points on the ground, with thin bars.
static func railing(sketch: MeshSketch, from: Vector3, to: Vector3, high: float, color: Color, bar_gap: float = 0.25) -> void:
	sketch.stick(from, from + Vector3.UP * (high + 0.06), 0.045, 0.035, 6, color)
	for up: float in [0.14, high - 0.02]:
		sketch.stick(from + Vector3.UP * up, to + Vector3.UP * up, 0.026, 0.026, 5, color)
	var bars: int = int(from.distance_to(to) / bar_gap)
	for k: int in range(1, bars):
		var at: Vector3 = from.lerp(to, float(k) / bars)
		sketch.stick(at + Vector3.UP * 0.14, at + Vector3.UP * high, 0.010, 0.010, 3, color)


static func bollard(sketch: MeshSketch, foot: Vector3) -> void:
	sketch.stick(foot, foot + Vector3.UP * 0.75, 0.14, 0.11, 8, ModernParts.GRANITE * Color(1.3, 1.3, 1.3))
	sketch.stick(foot + Vector3.UP * 0.75, foot + Vector3.UP * 0.86, 0.13, 0.03, 8, ModernParts.GRANITE * Color(1.4, 1.4, 1.4))


## A bicycle that leans in its rack, front wheel at -z.
static func bicycle(sketch: MeshSketch, at: Transform3D, paint: Color) -> void:
	var lean := Transform3D(at.basis * Basis(Vector3.BACK, 0.10), at.origin)
	var side: Vector3 = lean.basis.x
	for z: float in [-0.52, 0.52]:
		RoundShapes.ring(sketch, lean * Vector3(0, 0.34, z), side, 0.32, 0.018, RUBBER, 14)
		for k: int in 4:
			var way := Vector3(0, sin(PI * k / 4.0), cos(PI * k / 4.0)) * 0.31
			sketch.stick(lean * (Vector3(0, 0.34, z) - way), lean * (Vector3(0, 0.34, z) + way), 0.003, 0.003, 3, CHROME)
	var hub := Vector3(0, 0.30, 0.10)
	var seat := Vector3(0, 0.80, 0.24)
	var head := Vector3(0, 0.80, -0.34)
	for pair: Array in [[hub, seat], [hub, head], [seat, head], [hub, Vector3(0, 0.34, 0.52)], [seat, Vector3(0, 0.34, 0.52)], [head, Vector3(0, 0.34, -0.52)], [head, Vector3(0, 0.98, -0.32)]]:
		sketch.stick(lean * (pair[0] as Vector3), lean * (pair[1] as Vector3), 0.016, 0.014, 5, paint)
	sketch.box(lean * Vector3(0, 0.92, 0.26), Vector3(0.14, 0.05, 0.26), Color(0.09, 0.045, 0.02, 0.3), lean.basis)
	sketch.stick(lean * Vector3(-0.27, 0.98, -0.24), lean * Vector3(0.27, 0.98, -0.24), 0.012, 0.012, 5, CHROME)


## A saloon car of the forties: round wings, a high bonnet, small windows. Its front looks to -z.
static func car(sketch: MeshSketch, at: Transform3D, paint: Color) -> void:
	RoundShapes.body(sketch, [Vector4(-2.05, 0.60, 0.02, 0.02), Vector4(-2.02, 0.62, 0.34, 0.26), Vector4(-1.75, 0.68, 0.46, 0.36), Vector4(-1.0, 0.72, 0.58, 0.38), Vector4(-0.55, 0.70, 0.76, 0.40), Vector4(0.3, 0.68, 0.80, 0.42),
		Vector4(1.1, 0.68, 0.77, 0.42), Vector4(1.65, 0.62, 0.66, 0.36), Vector4(2.02, 0.54, 0.46, 0.22), Vector4(2.10, 0.50, 0.02, 0.02)] as Array[Vector4], 3.0, paint, at)
	# Glass all round, then the roof on its posts.
	RoundShapes.body(sketch, [Vector4(-0.74, 1.02, 0.02, 0.02), Vector4(-0.72, 1.02, 0.58, 0.08), Vector4(-0.42, 1.14, 0.62, 0.28), Vector4(0.1, 1.17, 0.64, 0.31), Vector4(0.75, 1.15, 0.62, 0.29), Vector4(1.35, 1.02, 0.52, 0.14), Vector4(1.45, 0.98, 0.02, 0.02)] as Array[Vector4], 3.4, Color(0.028, 0.036, 0.042, 0.3), at)
	RoundShapes.body(sketch, [Vector4(-0.50, 1.40, 0.02, 0.01), Vector4(-0.46, 1.41, 0.54, 0.05), Vector4(0.1, 1.45, 0.62, 0.09), Vector4(0.7, 1.43, 0.60, 0.08), Vector4(1.15, 1.27, 0.52, 0.10), Vector4(1.62, 0.98, 0.44, 0.09), Vector4(1.70, 0.92, 0.02, 0.02)] as Array[Vector4], 3.0, paint, at)
	for side: float in [-1.0, 1.0]:
		for post: Array in [[Vector3(0.60, 0.98, -0.72), Vector3(0.56, 1.42, -0.44)], [Vector3(0.655, 0.98, 0.16), Vector3(0.62, 1.44, 0.16)], [Vector3(0.63, 0.98, 0.92), Vector3(0.58, 1.38, 0.80)]]:
			var flip := Vector3(side, 1, 1)
			sketch.stick(at * ((post[0] as Vector3) * flip), at * ((post[1] as Vector3) * flip), 0.035, 0.035, 5, paint)
		for wing: Array in [[-1.38, 0.62], [1.32, 0.60]]:
			var z: float = wing[0]
			RoundShapes.body(sketch, [Vector4(z - 0.62, 0.42, 0.02, 0.02), Vector4(z - 0.55, 0.46, 0.13, 0.17), Vector4(z - 0.25, 0.56, 0.19, 0.24), Vector4(z + 0.10, 0.56, 0.19, 0.22), Vector4(z + 0.48, 0.42, 0.15, 0.14), Vector4(z + 0.62, 0.34, 0.02, 0.02)] as Array[Vector4], 2.4, paint, at * Transform3D(Basis.IDENTITY, Vector3(side * 0.66, 0, 0)), 12)
			var hub: Vector3 = at * Vector3(side * 0.70, 0.31, z)
			var out: Vector3 = at.basis.x * side
			sketch.cut_log(hub - out * 0.09, hub + out * 0.10, 0.31, RUBBER, RUBBER * Color(1.5, 1.5, 1.5), 16)
			sketch.cut_log(hub, hub + out * 0.115, 0.15, CHROME, CHROME, 10)
		sketch.box(at * Vector3(side * 0.74, 0.30, 0.0), Vector3(0.22, 0.05, 1.7), RUBBER * Color(2, 2, 2), at.basis)
		var light: Vector3 = at * Vector3(side * 0.58, 0.72, -1.86)
		sketch.cut_log(light + at.basis.z * 0.16, light - at.basis.z * 0.05, 0.095, paint, CHROME, 10)
	for z: float in [-2.14, 2.16]:
		sketch.stick(at * Vector3(-0.72, 0.42, z), at * Vector3(0.72, 0.42, z), 0.045, 0.045, 6, CHROME, true)
	for k: int in 7:
		sketch.box(at * Vector3(0, 0.46 + k * 0.055, -2.035 - 0.02 * sin(k * 0.5)), Vector3(0.44, 0.022, 0.04), CHROME, at.basis)
	sketch.box(at * Vector3(0, 0.44, 2.13), Vector3(0.42, 0.11, 0.02), ModernParts.WHITE, at.basis)


## Newspapers, sweets and postcards under a wide roof. Its window looks to +z.
static func kiosk(sketch: MeshSketch, at: Transform3D) -> void:
	var green := Color(0.040, 0.120, 0.075, 0.3)
	var cream := Color(0.70, 0.62, 0.42, 0.3)
	sketch.box(at * Vector3(0, 0.15, 0), Vector3(3.6, 0.3, 2.8), ModernParts.STONE, at.basis)
	sketch.box(at * Vector3(0, 0.72, 0), Vector3(3.3, 0.9, 2.5), green, at.basis)
	sketch.box(at * Vector3(0, 1.85, -0.1), Vector3(3.0, 1.4, 2.1), Color(0.10, 0.075, 0.05, 0.3), at.basis)
	sketch.box(at * Vector3(0, 1.17, 0.15), Vector3(3.5, 0.06, 3.0), cream, at.basis)
	for x: float in [-1.6, 0.0, 1.6]:
		for z: float in [-1.2, 1.2]:
			sketch.box(at * Vector3(x, 1.9, z), Vector3(0.12, 1.5, 0.12), green, at.basis)
	sketch.box(at * Vector3(0, 2.75, 0), Vector3(3.6, 0.36, 2.8), green, at.basis)
	sketch.box(at * Vector3(0, 2.98, 0), Vector3(4.6, 0.12, 3.9), cream, at.basis)
	ModernParts.hipped(sketch, at.basis, 0.0, Vector2(2.2, 1.85), Vector2(0.6, 0.3), 0.7, ModernParts.COPPER, at * Vector3(0, 3.04, 0))
	var papers: Array[Color] = [Color(0.72, 0.68, 0.58, 0.3), Color(0.55, 0.10, 0.06, 0.3), Color(0.12, 0.24, 0.40, 0.3), Color(0.66, 0.46, 0.08, 0.3), Color(0.16, 0.34, 0.20, 0.3)]
	for i: int in 22:
		var side: int = i % 2
		var row: int = int(i / 8.0)
		sketch.box(at * Vector3(-1.25 + (i % 8) * 0.36, 1.45 + row * 0.40, 0.98 + side * 0.02), Vector3(0.27, 0.34, 0.03), papers[(i * 3 + row) % 5], at.basis)
	for i: int in 6:
		sketch.box(at * Vector3(-1.3 + i * 0.5, 1.24, 1.35), Vector3(0.36, 0.07, 0.26), papers[i % 5], at.basis)


## Round pillar for posters; no text can be read on them.
static func poster_pillar(sketch: MeshSketch, foot: Vector3) -> void:
	var up := Vector3.UP
	sketch.stick(foot, foot + up * 0.35, 0.68, 0.64, 16, ModernParts.STONE)
	sketch.stick(foot + up * 0.35, foot + up * 3.0, 0.60, 0.60, 16, Color(0.58, 0.55, 0.46, 0.3))
	sketch.stick(foot + up * 3.0, foot + up * 3.15, 0.74, 0.74, 16, ModernParts.COPPER, true)
	sketch.stick(foot + up * 3.15, foot + up * 3.75, 0.70, 0.05, 16, ModernParts.COPPER)
	var colors: Array[Color] = [Color(0.62, 0.12, 0.05, 0.3), Color(0.10, 0.28, 0.44, 0.3), Color(0.72, 0.52, 0.10, 0.3), Color(0.14, 0.34, 0.20, 0.3), Color(0.70, 0.64, 0.50, 0.3)]
	for i: int in 9:
		var turn := Basis(up, TAU * i / 9.0)
		var y: float = 1.05 + 1.1 * (i % 2)
		sketch.box(foot + turn * Vector3(0, y, 0.585), Vector3(0.40, 0.95, 0.05), colors[i % 5], turn)
		sketch.box(foot + turn * Vector3(0, y + 0.14, 0.60), Vector3(0.26, 0.40, 0.05), colors[(i + 2) % 5] * Color(1.2, 1.2, 1.2), turn)
