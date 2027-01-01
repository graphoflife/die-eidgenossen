class_name Cloak
extends MeshInstance3D
## The player's short cloak: worn over the left shoulder, open on the right.
## A small net of points falls, swings and blows about in world space and lies
## on the body of this very picture (BodyCapsules). The shader draws smooth
## cloth with folds through the net and keeps every corner outside the body.

const COLUMNS: int = 9
const ROWS: int = 7
## The upper rows lie on the shoulders and only follow them.
const FIXED_ROWS: int = 2
const STEP: float = 1.0 / 60.0
## Corners of the drawn mesh.
const ACROSS: int = 48
const DOWN: int = 26
## Over the ground, metres.
const LIFT: float = 0.015

@export var gravity: float = 9.0
## Share of its speed the cloth keeps each step.
@export_range(0.8, 1.0) var glide: float = 0.950
## How strongly the air drags the cloth along.
@export var air: float = 3.2
## Pull back to the shape the tailor gave it, near the shoulders and at the hem.
@export var stiff_top: float = 0.14
@export var stiff_hem: float = 0.018
## Fastest movement of the cloth against the body, m/s.
@export var fastest: float = 5.0
## Somebody who lies, rolls or swims has the cloth gathered on the back: from
## the right to the left edge, degrees from straight behind, and how strongly.
@export var lying_edges := Vector2(50.0, -58.0)
@export var stiff_lying: float = 0.50
## There the cloth keeps this much more room, metres; rolling and swimming limbs cut corners.
@export var loose_lying: float = 0.044
## Seconds until that room is gone after getting up.
@export var room_after: float = 0.6
## Share of it that a swimmer has from the start: the arms reach out before the body lies.
@export var room_swimming: float = 0.5
## Seconds until it is there.
@export var room_before: float = 0.15
## Thickness of the wool between body and cloth, metres.
@export var gap: float = 0.017

var bones: Skeleton3D
## Wind here, m/s in world directions.
var wind := Vector3.ZERO
## Lowest height for the cloth in the figure's space: the ground when the body rolls or kneels on it.
var floor_height: float = -100.0
## In the water, also while the body still stands.
var swims: bool = false
var body: BodyCapsules

var _rest := PackedVector3Array()
var _rest_lying := PackedVector3Array()
var _now := PackedVector3Array()
var _before := PackedVector3Array()
## Length to the point above, and to the point on the left.
var _drop := PackedFloat32Array()
var _side := PackedFloat32Array()
## Rods of the body each point can touch.
var _rods: Array[PackedInt32Array] = []
## How much of the room of a lying body there is now, 0-1.
var _room: float = 0.0
## A stretched cloth pulls itself together by at most this much, metres.
var _together: float = 0.09
var _left_over: float = 0.0
var _time: float = 0.0
var _material := ShaderMaterial.new()
var _sent := PackedVector3Array()
var _last_chest := Transform3D.IDENTITY
var _last_origin := Vector3.ZERO
## Rods each corner of the drawn cloth can touch, see drawn_points().
var _drawn_rods: Array[PackedInt32Array] = []


func _init(p_bones: Skeleton3D, look: FigureLook) -> void:
	bones = p_bones
	body = BodyCapsules.new(look.armed)
	mesh = _make_net()
	_material.shader = preload("res://shaders/cloak.gdshader")
	_material.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	_material.set_shader_parameter(&"outer_color", Vector3(look.cloak_color.r, look.cloak_color.g, look.cloak_color.b))
	_material.set_shader_parameter(&"lining_color", Vector3(look.lining_color.r, look.lining_color.g, look.lining_color.b))
	_material.set_shader_parameter(&"thick", body.thick)
	_material.set_shader_parameter(&"elbow", BodyCapsules.ELBOW)
	material_override = _material
	custom_aabb = AABB(Vector3(-1.2, -0.3, -1.2), Vector3(2.4, 2.4, 2.4))
	_cut()


func _ready() -> void:
	top_level = true
	reset()


## Net of the mesh: x and y say where on the cloth a corner lies.
func _make_net() -> ArrayMesh:
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for y: int in DOWN + 1:
		for x: int in ACROSS + 1:
			points.append(Vector3.ZERO)
			uvs.append(Vector2(float(x) / ACROSS, float(y) / DOWN))
			if x < ACROSS and y < DOWN:
				var a: int = y * (ACROSS + 1) + x
				var b: int = a + ACROSS + 1
				indices.append_array([a, b, a + 1, a + 1, b, b + 1])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var net := ArrayMesh.new()
	net.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return net


## The cut of the cloth, on the standing figure, relative to the chest joint.
func _cut() -> void:
	for row: int in ROWS:
		for column: int in COLUMNS:
			var u: float = float(column) / (COLUMNS - 1)
			# From behind the right shoulder over the back and around the left arm.
			var angle: float = deg_to_rad(lerpf(66.0, -128.0, u))
			var out := Vector3(sin(angle), 0, cos(angle))
			var p: Vector3
			if row == 0:
				p = Vector3(out.x * 0.094, 1.500 - 0.012 * maxf(-out.z, 0.0), out.z * 0.090 + 0.016)
			elif row == 1:
				p = Vector3(out.x * 0.236, 1.462 - 0.034 * absf(out.z), out.z * 0.158 + 0.014)
			else:
				var down: float = (row - 1.0) / (ROWS - 2.0)
				# The hem runs slantwise: short on the right, long on the left.
				var hem: float = lerpf(1.120, 0.790, smoothstep(0.0, 0.72, u))
				var wide: float = lerpf(0.262, 0.350, sqrt(down))
				p = Vector3(out.x * wide, lerpf(1.44, hem, down), out.z * wide * 0.66 + 0.018)
			var gathered: float = deg_to_rad(lerpf(lying_edges.x, lying_edges.y, u))
			var off: float = Vector2(p.x, p.z).length()
			_rest_lying.append((Vector3(sin(gathered) * off, p.y, cos(gathered) * off * 0.8 + 0.018) if row > 0 else p) - FigureRig.JOINTS[FigureRig.CHEST])
			_rest.append(p - FigureRig.JOINTS[FigureRig.CHEST])
	_drop.resize(_rest.size())
	_side.resize(_rest.size())
	for i: int in _rest.size():
		_drop[i] = _rest[i].distance_to(_rest[i - COLUMNS]) if i >= COLUMNS else 0.0
		_side[i] = _rest[i].distance_to(_rest[i - 1]) if i % COLUMNS > 0 else 0.0
		_rods.append(body.rods_for(float(i % COLUMNS) / (COLUMNS - 1), floorf(float(i) / COLUMNS) / (ROWS - 1)))
	_sent.resize(_rest.size())


## Hang straight down again, after a jump to another place.
func reset() -> void:
	var chest: Transform3D = Smooth.seen(bones) * bones.get_bone_global_pose(FigureRig.CHEST)
	_now = Transform3D(Smooth.seen(bones).basis, chest.origin) * _rest
	_last_chest = chest
	_last_origin = Smooth.place(bones)
	_before = _now.duplicate()
	body.follow(bones)
	_send()


## Call after the bones of this picture are in place.
func advance(delta: float) -> void:
	var whole: Transform3D = Smooth.seen(bones)
	var chest: Transform3D = whole * bones.get_bone_global_pose(FigureRig.CHEST)
	if chest.origin.distance_squared_to(_last_chest.origin) > 1.0 or delta > 0.5:
		reset()
		return
	body.follow(bones)
	var wanted: float = maxf(room_swimming if swims else 0.0, minf(body.tilted * 2.0, 1.0))
	_room = minf(wanted, _room + delta / room_before) if wanted > _room else maxf(wanted, _room - delta / room_after)
	_left_over = minf(_left_over + delta, STEP * 4.0)
	var steps: int = int(_left_over / STEP)
	_left_over -= steps * STEP
	# Between two pictures the shoulders move evenly, not in one jerk.
	for k: int in steps:
		_time += STEP
		var t: float = float(k + 1) / steps
		_fall(_last_chest.interpolate_with(chest, t), Transform3D(whole.basis, _last_origin.lerp(whole.origin, t)), (chest.origin - _last_chest.origin) / maxf(delta, 0.001))
	_last_chest = chest
	_last_origin = whole.origin
	for i: int in COLUMNS * FIXED_ROWS:
		_now[i] = chest * _rest[i].lerp(_rest_lying[i], body.tilted)
	_send()


func _send() -> void:
	var whole: Transform3D = Smooth.seen(bones)
	global_transform = Transform3D(Basis.IDENTITY, whole.origin)
	for i: int in _now.size():
		_sent[i] = _now[i] - whole.origin
	_material.set_shader_parameter(&"net", _sent)
	var turned := Transform3D(whole.basis, Vector3.ZERO)
	_material.set_shader_parameter(&"rod_from", turned * body.from)
	_material.set_shader_parameter(&"rod_to", turned * body.to)
	_material.set_shader_parameter(&"hips", whole.basis * body.hips)
	_material.set_shader_parameter(&"chest", whole.basis * body.chest)
	_material.set_shader_parameter(&"along", (whole.basis * body.along).normalized())
	_material.set_shader_parameter(&"tilted", body.tilted)
	_material.set_shader_parameter(&"loose", loose_lying * _room)
	_material.set_shader_parameter(&"floor_height", floor_height)


func _fall(chest: Transform3D, whole: Transform3D, carried: Vector3) -> void:
	for i: int in COLUMNS * FIXED_ROWS:
		_before[i] = _now[i]
		_now[i] = chest * _rest[i].lerp(_rest_lying[i], body.tilted)
	# Cloth hangs from the shoulders but does not nod with the chest.
	var upright := Transform3D(whole.basis, chest.origin)
	if body.tilted > 0.0:  # the cloak goes with a body that lies or rolls
		upright.basis = Basis(whole.basis.get_rotation_quaternion().slerp(chest.basis.get_rotation_quaternion(), body.tilted)).scaled(whole.basis.get_scale())
	var inside: Transform3D = whole.affine_inverse()
	var weight := Vector3(0, -gravity * STEP * STEP, 0)
	var drag: float = air * STEP * STEP
	var glided: float = STEP * glide
	var out_of: float = gap + 0.004 + loose_lying * _room
	for row: int in range(FIXED_ROWS, ROWS):
		var stiff: float = lerpf(stiff_top, stiff_hem, (row - 2.0) / (ROWS - 3.0)) + stiff_lying * body.tilted
		for column: int in COLUMNS:
			var i: int = row * COLUMNS + column
			var p: Vector3 = _now[i]
			var speed: Vector3 = carried + ((p - _before[i]) / STEP - carried).limit_length(fastest)
			_before[i] = p
			# Gusts run across the cloth as waves.
			var gust: float = 1.0 + 0.45 * sin(_time * 6.1 - row * 1.1 + column * 0.8) + 0.30 * sin(_time * 10.3 + column * 1.5)
			p += speed * glided + weight + (wind * gust - speed) * drag
			p = p.lerp(upright * _rest[i].lerp(_rest_lying[i], body.tilted), stiff)
			p = _keep_length(p, i, column)
			p = body.push_out(inside * p, _rods[i], out_of)
			p.y = maxf(p.y, floor_height + LIFT)
			_now[i] = whole * p


## Not longer than cut, to the points above and beside.
func _keep_length(p: Vector3, i: int, column: int) -> Vector3:
	var up: Vector3 = p - _now[i - COLUMNS]
	p = _now[i - COLUMNS] + up * (_drop[i] / maxf(up.length(), 0.001))
	if column > 0:
		var beside: Vector3 = p - _now[i - 1]
		var wide: float = beside.length()
		p -= beside * (clampf(wide - _side[i], -0.03, _together) / maxf(wide, 0.001) * 0.5)
	return p


## The corners of the drawn cloth like the shader places them, in the space of
## the skeleton. Only for tests.
func drawn_points() -> PackedVector3Array:
	var result := PackedVector3Array()
	var inside: Transform3D = Smooth.seen(bones).affine_inverse()
	if _drawn_rods.is_empty():
		for i: int in (DOWN + 1) * (ACROSS + 1):
			_drawn_rods.append(body.rods_for(float(i % (ACROSS + 1)) / ACROSS, floorf(float(i) / (ACROSS + 1)) / DOWN))
	for y: int in DOWN + 1:
		for x: int in ACROSS + 1:
			var uv := Vector2(float(x) / ACROSS, float(y) / DOWN)
			const GAP: float = 0.012
			var p: Vector3 = _cloth_at(uv)
			var right: Vector3 = _cloth_at(uv + Vector2(GAP, 0)) - _cloth_at(uv - Vector2(GAP, 0))
			var low: Vector3 = _cloth_at(uv + Vector2(0, GAP)) - _cloth_at(uv - Vector2(0, GAP))
			p += right.cross(low).normalized() * _folds(uv) * 0.019
			p = inside * p
			var rods: PackedInt32Array = _drawn_rods[y * (ACROSS + 1) + x]
			for turn: int in 6:
				p = body.push_out(p, rods, gap + loose_lying * _room)
				p.y = maxf(p.y, floor_height + LIFT)
			result.append(p)
	return result


func _cloth_at(uv: Vector2) -> Vector3:
	var at: Vector2 = uv * Vector2(COLUMNS - 1, ROWS - 1)
	var x: int = clampi(floori(at.x), 0, COLUMNS - 2)
	var y: int = clampi(floori(at.y), 0, ROWS - 2)
	var lines: Array[Vector3] = []
	for j: int in 4:
		var row: int = clampi(y + j - 1, 0, ROWS - 1) * COLUMNS
		lines.append(_now[row + x].cubic_interpolate(_now[row + x + 1], _now[row + maxi(x - 1, 0)], _now[row + mini(x + 2, COLUMNS - 1)], at.x - x))
	return lines[1].cubic_interpolate(lines[2], lines[0], lines[3], at.y - y)


func _folds(uv: Vector2) -> float:
	var deep: float = smoothstep(0.16, 1.0, uv.y)
	return (sin(uv.x * 34.0 + sin(uv.y * 3.0) * 0.8) * 0.65 + sin(uv.x * 19.0 + 1.7) * 0.35) * deep


## Hood lying on the back, its rolled edge around the neck, and a brooch.
static func draw_top(look: FigureLook) -> BodySketch:
	var sketch := BodySketch.new()
	sketch.part = FigureRig.CHEST
	var wool: Color = look.cloak_color * 0.80
	var points: Array[Vector3] = []
	var radii: Array[float] = []
	for i: int in 17:
		var a: float = TAU * i / 16.0 + 2.2
		points.append(Vector3(sin(a) * 0.092, 1.497 + cos(a) * 0.022 - 0.010 * maxf(-cos(a), 0.0), cos(a) * 0.090 + 0.014))
		radii.append(0.025 + 0.007 * maxf(cos(a), 0.0))
	# The cape of a hood lies over the neck; then only the brooch shows.
	var hooded: bool = look.headwear == FigureLook.Headwear.HOOD
	if not hooded:
		sketch.rope(points, radii, 14, BodySketch.Stuff.CLOTH, wool, 0.9, 3)
	sketch.loft([
		BodySketch.ring(1.205, 0.014, 0.010, 0.014, wool * 0.95, 0.0, -0.010, 0.196),
		BodySketch.ring(1.250, 0.052, 0.022, 0.026, wool, 0.0, -0.008, 0.196),
		BodySketch.ring(1.320, 0.098, 0.036, 0.038, wool, 0.0, -0.004, 0.184),
		BodySketch.ring(1.395, 0.128, 0.052, 0.046, wool * 1.05, 0.0, 0.0, 0.156),
		BodySketch.ring(1.455, 0.128, 0.056, 0.048, wool * 1.1, 0.0, 0.0, 0.118),
		BodySketch.ring(1.498, 0.108, 0.046, 0.040, wool * 1.1, 0.0, 0.0, 0.090),
		BodySketch.ring(1.500, 0.092, 0.030, 0.026, wool * 0.7, 0.0, 0.0, 0.086),
		BodySketch.ring(1.450, 0.078, 0.020, 0.016, look.lining_color * 0.35, 0.0, 0.0, 0.104)], 36, BodySketch.Stuff.CLOTH, false, 2)
	var out := Vector3(0.0, -0.022, -0.026) if hooded else Vector3.ZERO
	sketch.ball(Vector3(0.062, 1.474, -0.086) + out, Vector3(0.027, 0.027, 0.010), 16, BodySketch.Stuff.METAL, FigureGear.BRASS * 1.2)
	return sketch
