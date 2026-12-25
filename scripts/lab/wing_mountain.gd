class_name WingMountain
extends Node3D
## A steep test mountain for everything that flies down close to the rock: a
## platform, a cliff, a winding gully between walls, needles and an arch to fly
## through, and a wide flat end to land on. "down" is metres from the top, away
## from it towards the way of the hall.

const WIDE: float = 150.0
const LONG: float = 760.0
## Metres from the way to the foot.
const NEAR: float = 12.0
const EDGE: float = 14.0
## Metres down and height of the middle of the gully.
const LINE: Array[Vector2] = [Vector2(0, 372), Vector2(EDGE, 372), Vector2(EDGE + 1.5, 369), Vector2(30, 292), Vector2(60, 262), Vector2(300, 118), Vector2(420, 58), Vector2(520, 16), Vector2(590, 0), Vector2(LONG, 0)]
const FLAT_FROM: float = 590.0
## How steep the walls stand, metres high, and half the width of the gully.
const WALL: float = 34.0
const GULLY: float = 15.0
## Pillars beside the line: metres down, aside of the middle, high.
const NEEDLES: Array[Vector3] = [Vector3(178, -11, 30), Vector3(178, 11, 24), Vector3(262, 12, 34), Vector3(338, -12, 30)]
const ARCH: float = 405.0
const STEP: float = 3.0
## So many rows of triangles come into the scene at once, or one would see it stop.
const ROWS_AT_ONCE: int = 8

var _parts: Array[Node3D] = []

static var _noise: FastNoiseLite = _make_noise()


static func _make_noise() -> FastNoiseLite:
	var made := FastNoiseLite.new()
	made.seed = 7
	made.frequency = 0.028
	made.fractal_octaves = 3
	return made


## Where the gully lies, aside of the middle of the lane.
static func bend(down: float) -> float:
	return 24.0 * sin(down / 58.0) * smoothstep(40.0, 130.0, down) * smoothstep(560.0, 440.0, down)


static func line(down: float) -> float:
	for i: int in LINE.size() - 1:
		if down < LINE[i + 1].x:
			return lerpf(LINE[i].y, LINE[i + 1].y, maxf(inverse_lerp(LINE[i].x, LINE[i + 1].x, down), 0.0))
	return LINE[-1].y


static func height(x: float, down: float) -> float:
	var d: float = clampf(down, 0.0, LONG)
	# Rounded, but for the edge at the top.
	var high: float = line(d) if d < 32.0 else (line(d - 9.0) + line(d - 3.0) + line(d + 3.0) + line(d + 9.0)) * 0.25
	var off: float = absf(x - bend(d)) - GULLY
	var rocky: float = smoothstep(26.0, 60.0, d) * smoothstep(FLAT_FROM - 10.0, 470.0, d)
	high += WALL * smoothstep(0.0, 26.0, off) * rocky
	high += _noise.get_noise_2d(x, d) * 13.0 * rocky * smoothstep(-4.0, 16.0, off)
	high += _noise.get_noise_2d(x * 2.0 + 400.0, d * 2.0) * 1.6 * rocky
	return maxf(high, 0.0)


static func z_of(down: float) -> float:
	return down - LONG - NEAR


static func ground() -> LabGround:
	var made := LabGround.new()
	made.area = Rect2(-WIDE * 0.5, z_of(0.0), WIDE, LONG)
	made.height = func(x: float, z: float) -> float: return height(x, z + LONG + NEAR)
	return made


## May run on another core. Afterwards come() until it says true, or stand().
func build() -> void:
	var across: int = int(WIDE / STEP)
	var along: int = ceili(LONG / STEP)
	var points := PackedVector3Array()
	for i: int in along + 1:
		var down: float = minf(i * STEP, LONG)
		for k: int in across + 1:
			var x: float = k * STEP - WIDE * 0.5
			points.append(Vector3(x, height(x, down), z_of(down)))
	for first: int in range(0, along, ROWS_AT_ONCE):
		_strip(points, first, mini(first + ROWS_AT_ONCE, along), across)
	var stones := Node3D.new()
	for one: Vector3 in NEEDLES:
		_needle(stones, one.x, one.y, one.z)
	_needle(stones, ARCH, -12.0, 26.0)
	_needle(stones, ARCH, 12.0, 26.0)
	var high: float = height(bend(ARCH), ARCH)
	LabParts.box(stones, Vector3(bend(ARCH), high + 21.0, z_of(ARCH)), Vector3(30.0, 5.0, 4.0), LabParts.GREY)
	# The edge one jumps from.
	stones.add_child(LabParts.slab(Vector3(0, line(0.0) + 0.03, z_of(EDGE) - 0.4), Vector3(WIDE, 0.07, 0.5), LabParts.ACCENT))
	_parts.append(stones)


## One part of it into the scene; true = all of it stands.
func come() -> bool:
	if not _parts.is_empty():
		add_child(_parts.pop_front())
	return _parts.is_empty()


func stand() -> void:
	while not come():
		pass


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for one: Node3D in _parts:
			one.free()


func _strip(points: PackedVector3Array, first: int, last: int, across: int) -> void:
	var light := SurfaceTool.new()
	var rock := SurfaceTool.new()
	light.begin(Mesh.PRIMITIVE_TRIANGLES)
	rock.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	for i: int in range(first, last):
		for k: int in across:
			var a: int = i * (across + 1) + k
			for three: Array in [[a, a + across + 2, a + across + 1], [a, a + 1, a + across + 2]]:
				_three(light, rock, faces, points[three[0]], points[three[1]], points[three[2]])
	# Upright sides and back, down to the floor.
	for i: int in range(first, last):
		var left: int = i * (across + 1)
		_side(rock, faces, points[left], points[left + across + 1], Vector3.LEFT)
		_side(rock, faces, points[left + across], points[left + 2 * across + 1], Vector3.RIGHT)
	if first == 0:
		for k: int in across:
			_side(rock, faces, points[k], points[k + 1], Vector3.FORWARD)
	var made := Node3D.new()
	_show(made, light, LabParts.WHITE)
	_show(made, rock, LabParts.GREY)
	var form := ConcavePolygonShape3D.new()
	form.backface_collision = true
	form.set_faces(faces)
	var shape := CollisionShape3D.new()
	shape.shape = form
	var body := StaticBody3D.new()
	body.add_child(shape)
	made.add_child(body)
	_parts.append(made)


## Steep ones are grey, so that rock can be told from the ground at speed.
func _three(light: SurfaceTool, rock: SurfaceTool, faces: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3) -> void:
	var out: Vector3 = (c - a).cross(b - a).normalized()
	var tool: SurfaceTool = light if out.y > 0.79 else rock
	for corner: Vector3 in [a, b, c]:
		tool.set_normal(out)
		tool.add_vertex(corner)
		faces.append(corner)


func _side(rock: SurfaceTool, faces: PackedVector3Array, a: Vector3, b: Vector3, out: Vector3) -> void:
	var low_a := Vector3(a.x, 0, a.z)
	var low_b := Vector3(b.x, 0, b.z)
	if a.y < 0.05 and b.y < 0.05:
		return
	for three: Array in [[a, b, low_b], [a, low_b, low_a]]:
		if (three[2] - three[0]).cross(three[1] - three[0]).dot(out) < 0.0:
			three = [three[0], three[2], three[1]]
		for corner: Vector3 in three:
			rock.set_normal(out)
			rock.add_vertex(corner)
			faces.append(corner)


## A pillar that leans a little and gets thinner.
func _needle(to: Node3D, down: float, aside: float, high: float) -> void:
	var x: float = bend(down) + aside
	var foot: float = height(x, down) - 6.0
	for k: int in 3:
		var wide: float = 5.0 - k * 1.1
		LabParts.box(to, Vector3(x + k * 0.3 * signf(aside), foot + k * high / 3.0, z_of(down)), Vector3(wide, high / 3.0 + (6.0 if k == 0 else 0.0), wide), LabParts.GREY, Vector3(0, k * 0.4, 0))


func _show(to: Node3D, tool: SurfaceTool, tone: Color) -> void:
	var made := MeshInstance3D.new()
	made.mesh = tool.commit()
	made.material_override = LabParts.material(tone)
	# Its shadow would darken half of the lanes beside it.
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(made)
