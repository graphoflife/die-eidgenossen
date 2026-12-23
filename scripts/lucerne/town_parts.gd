class_name TownParts
extends RefCounted
## Shapes and colours shared by the buildings of the town.

const TILE := Color(0.430, 0.120, 0.052, 0.5)
const OLD_TILE := Color(0.300, 0.135, 0.070, 0.5)
const WHITE := Color(0.700, 0.635, 0.500, 1.0)
const STONE := Color(0.300, 0.285, 0.250, 1.0)
const BEAM := Color(0.170, 0.066, 0.026, 0.0)
const PANE_ALPHA: float = 0.7


## Slanting roof face; a, b = eaves, c, d = ridge above b and a.
static func roof(sketch: MeshSketch, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	if (c - a).cross(b - a).y < 0.0:
		roof(sketch, b, a, d, c, color)
		return
	sketch.quad(a, b, c, d, color)
	var down: Vector3 = (c - a).cross(b - a).normalized() * -0.14
	sketch.quad(b + down, a + down, d + down, c + down, BEAM)
	sketch.quad(b, a, a + down, b + down, BEAM)
	sketch.quad(a, d, d + down, a + down, BEAM)
	sketch.quad(c, b, b + down, c + down, BEAM)


## Triangle under the end of a roof, seen from the side it faces.
static func gable(sketch: MeshSketch, a: Vector3, b: Vector3, top: Vector3, outward: Vector3, color: Color) -> void:
	var n: Array[Vector3] = [outward, outward, outward]
	var c: Array[Color] = [color, color, color]
	if (b - a).cross(top - a).dot(outward) > 0.0:
		sketch.triangle(a, top, b, n, c)
	else:
		sketch.triangle(a, b, top, n, c)


## Upright walls around a regular outline.
static func prism(sketch: MeshSketch, foot: Vector3, radius: float, height: float, sides: int, color: Color, turn: float = 0.0) -> void:
	for i: int in sides:
		var a: Vector3 = foot + Vector3(sin(turn + TAU * i / sides), 0, cos(turn + TAU * i / sides)) * radius
		var b: Vector3 = foot + Vector3(sin(turn + TAU * (i + 1) / sides), 0, cos(turn + TAU * (i + 1) / sides)) * radius
		sketch.quad(a, a + Vector3.UP * height, b + Vector3.UP * height, b, color)


## Pointed roof over a regular outline. Its foot flares out over the wall.
static func spire(sketch: MeshSketch, foot: Vector3, radius: float, height: float, sides: int, color: Color, turn: float = 0.0) -> void:
	const FLARE: float = 0.17
	const NARROW: float = 0.70
	var top: Vector3 = foot + Vector3.UP * height
	var middle: Vector3 = foot + Vector3.UP * height * FLARE
	for i: int in sides:
		var a: Vector3 = foot + Vector3(sin(turn + TAU * i / sides), 0, cos(turn + TAU * i / sides)) * radius
		var b: Vector3 = foot + Vector3(sin(turn + TAU * (i + 1) / sides), 0, cos(turn + TAU * (i + 1) / sides)) * radius
		var c: Vector3 = middle + (b - foot) * NARROW
		var d: Vector3 = middle + (a - foot) * NARROW
		sketch.quad(a, d, c, b, color)
		gable(sketch, d, c, top, (c - d).cross(top - d).normalized(), color)
		gable(sketch, a, b, foot, Vector3.DOWN, BEAM)


## Glass pane, may glow in the evening. basis.z looks outwards.
static func pane(sketch: MeshSketch, middle: Vector3, size: Vector2, basis: Basis, chance: float) -> void:
	sketch.box(middle - basis.z * 0.01, Vector3(size.x, size.y, 0.02), Color(0.05, 0.05, chance, PANE_ALPHA), basis, MeshSketch.FRONT_ONLY)
