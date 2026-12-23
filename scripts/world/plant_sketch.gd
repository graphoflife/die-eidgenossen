class_name PlantSketch
extends RefCounted
## Collects trunks, boughs and leaf cards and turns them into a mesh for
## foliage.gdshader. Every point knows how it moves in the wind.

## Kinds of surface, UV2.x in the shader.
const NEEDLES: float = 1.0
const FAR_SPRUCE: float = 3.0
const SPRAY: float = 4.0      ## twig from the "sprays" pattern, coloured by the season
const HERB: float = 5.0       ## cut-out from the "herbs" pattern, in its own colour
const FRUIT: float = 6.0
const WOOD: float = 9.0
## Boughs swing at most so many metres (one step of the stored number = 1/255).
const MOST_SWING: float = 4.0

## Rhythm of the bough being built, 0-1.
var phase: float = 0.0

var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _uvs := PackedVector2Array()
var _kinds := PackedVector2Array()
var _moves := PackedByteArray()
var _indices := PackedInt32Array()


## Round tapering stem through several points. radii and swings: one per
## point. rough = depth of the bark, -1 = birch. lobes = root ridges.
func tube(points: PackedVector3Array, radii: PackedFloat32Array, sides: int, color: Color, rough: float = 1.0,
		swings := PackedFloat32Array(), lobes := PackedFloat32Array()) -> void:
	var first: int = _vertices.size()
	var axis: Vector3 = (points[1] - points[0]).normalized()
	var side: Vector3 = axis.cross(Vector3.RIGHT if absf(axis.x) < 0.8 else Vector3.UP).normalized()
	var along: float = 0.0
	var bark := Color(color, 0.0)
	var girth: float = TAU * radii[mini(1, radii.size() - 1)]
	for k: int in points.size():
		if k > 0:
			along += points[k].distance_to(points[k - 1])
			axis = (points[mini(k + 1, points.size() - 1)] - points[k - 1]).normalized()
			side = (side - axis * side.dot(axis)).normalized()
		var other: Vector3 = axis.cross(side)
		var swinging: float = swings[k] if not swings.is_empty() else 0.0
		for i: int in sides + 1:
			var angle: float = TAU * i / sides
			var out: Vector3 = side * cos(angle) + other * sin(angle)
			var wide: float = radii[k]
			if k < lobes.size():
				wide *= 1.0 + lobes[k] * (sin(angle * 3.0 + 0.7) * 0.6 + sin(angle * 5.0) * 0.4)
			_push(points[k] + out * wide, out, bark, Vector2(along, girth * i / sides), WOOD, rough, swinging, 0.0)
	var row: int = sides + 1
	for k: int in points.size() - 1:
		for i: int in sides:
			var a: int = first + k * row + i
			_indices.append_array(PackedInt32Array([a, a + row + 1, a + 1, a, a + row, a + row + 1]))


## Thin twig as one flat strip: too thin for anyone to see that it is not round.
func strip(from: Vector3, to: Vector3, wide_from: float, wide_to: float, color: Color, rough: float, swing_from: float, swing_to: float) -> void:
	var first: int = _vertices.size()
	var side: Vector3 = (to - from).cross(Vector3(0.3, 0.8, 0.5)).normalized()
	var out: Vector3 = (Vector3.UP + side * 0.3).normalized()
	var bark := Color(color, 0.0)
	for edge: float in [-1.0, 1.0]:
		_push(from + side * wide_from * edge, out, bark, Vector2(0.0, edge * wide_from), WOOD, rough, swing_from, 0.0)
		_push(to + side * wide_to * edge, out, bark, Vector2(from.distance_to(to), edge * wide_to), WOOD, rough, swing_to, 0.0)
	_indices.append_array(PackedInt32Array([first, first + 1, first + 3, first, first + 3, first + 2]))


## Flat piece with a cut-out pattern from root to tip. cell = part of the
## pattern. swing = how far its bough moves here. colors: root and tip,
## alpha = how much the piece flutters there. middle_bend lifts the middle.
func card(root: Vector3, tip: Vector3, side: Vector3, normals: PackedVector3Array, colors: PackedColorArray, kind: float, cell: Rect2,
		swinging: float, luck: float, middle_bend := Vector3.ZERO) -> void:
	var first: int = _vertices.size()
	var from: Vector2 = cell.position
	var to: Vector2 = cell.end
	var steps: int = 1 if middle_bend == Vector3.ZERO else 2
	for k: int in steps + 1:
		var t: float = float(k) / steps
		var at: Vector3 = root.lerp(tip, t) + (middle_bend if k == 1 and steps == 2 else Vector3.ZERO)
		var color: Color = colors[0].lerp(colors[1], t)
		var v: float = lerpf(from.y, to.y, t)
		var n: int = 0 if k == 0 else 2
		_push(at - side, normals[n], color, Vector2(from.x, v), kind, luck, swinging, luck)
		_push(at + side, normals[n + 1], color, Vector2(to.x, v), kind, luck, swinging, luck)
	for k: int in steps:
		var a: int = first + k * 2
		_indices.append_array(PackedInt32Array([a, a + 2, a + 3, a, a + 3, a + 1]))


## Half of a needle bough: from its spine down to one side. edge = -1 or 1.
## normals and colors: spine at the root, spine at the tip, outer edge.
func flap(root: Vector3, tip: Vector3, bent: Vector3, edge: float, normals: PackedVector3Array, colors: PackedColorArray, swinging: float, luck: float,
		v_from: float = 0.02, v_to: float = 0.98) -> void:
	var first: int = _vertices.size()
	# The bough fills only the middle two thirds of its pattern.
	var u: float = 0.5 + edge * 0.34
	_push(root, normals[0], colors[0], Vector2(0.5, v_from), NEEDLES, luck, swinging * 0.1, luck)
	_push(tip, normals[1], colors[1], Vector2(0.5, v_to), NEEDLES, luck, swinging, luck)
	_push(tip + bent, normals[2], colors[1], Vector2(u, v_to), NEEDLES, luck, swinging, luck)
	_push(root + bent, normals[2], colors[0].lerp(colors[1], 0.4), Vector2(u, v_from), NEEDLES, luck, swinging * 0.3, luck)
	_indices.append_array(PackedInt32Array([first, first + 1, first + 2, first, first + 2, first + 3]))


## One plain or patterned triangle.
func triangle(points: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, uvs := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]),
		kind: float = 0.0, luck: float = 0.5, swinging: float = 0.0) -> void:
	var first: int = _vertices.size()
	for i: int in 3:
		_push(points[i], normals[i], colors[i], uvs[i], kind, luck, swinging, luck)
	_indices.append_array(PackedInt32Array([first, first + 1, first + 2]))


## Small round fruit: a ball of eight faces.
func fruit(at: Vector3, radius: float, swinging: float, luck: float) -> void:
	var first: int = _vertices.size()
	for out: Vector3 in [Vector3.UP, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT, Vector3.FORWARD, Vector3.DOWN]:
		_push(at + out * radius, out, Color(1, 1, 1, 0.3), Vector2.ZERO, FRUIT, luck, swinging, luck)
	for i: int in 4:
		var a: int = first + 1 + i
		var b: int = first + 1 + (i + 1) % 4
		_indices.append_array(PackedInt32Array([first, a, b, first + 5, b, a]))


func _push(at: Vector3, normal: Vector3, color: Color, uv: Vector2, kind: float, extra: float, swinging: float, luck: float) -> void:
	_vertices.append(at)
	_normals.append(normal)
	_colors.append(color)
	_uvs.append(uv)
	_kinds.append(Vector2(kind, extra))
	_moves.append(int(phase * 255.0))
	_moves.append(int(clampf(swinging / MOST_SWING, 0.0, 1.0) * 255.0))
	_moves.append(int(luck * 255.0))
	_moves.append(255)


func commit() -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_TEX_UV2] = _kinds
	arrays[Mesh.ARRAY_CUSTOM0] = _moves
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return mesh
