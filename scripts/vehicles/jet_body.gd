class_name JetBody
extends WingedBody
## What one sees of the "Alpensegler" (Alpine Swift), a small very fast aeroplane of our own design,
## named and shaped after the bird: a round belly, swept wings, a forked tail. Painted, soft
## and friendly, nothing of a warplane. One engine on its back, its warm breath grows with the gas.

const CREAM := Color(0.740, 0.690, 0.585)
const LAKE := Color(0.180, 0.430, 0.480)
const RED := Color(0.700, 0.185, 0.115)
const NIGHT := Color(0.110, 0.230, 0.300)
const DARK := Color(0.075, 0.070, 0.070)
const BRASS := Color(0.46, 0.33, 0.17)

## See Hull.
const RIBS: Array[Array] = [
	[-5.22, 1.33, 0.05, 0.05, 2.0], [-5.12, 1.33, 0.20, 0.18, 2.0], [-4.75, 1.34, 0.43, 0.37, 2.0], [-4.05, 1.34, 0.65, 0.49, 2.0], [-3.10, 1.33, 0.81, 0.52, 2.0], [-2.10, 1.31, 0.90, 0.54, 2.1],
	[-1.00, 1.36, 0.93, 0.60, 2.1], [0.20, 1.44, 0.89, 0.66, 2.1], [1.60, 1.49, 0.72, 0.62, 2.0], [3.00, 1.52, 0.52, 0.51, 2.0], [4.40, 1.54, 0.39, 0.40, 2.0], [5.35, 1.55, 0.33, 0.33, 2.0]]
const GLASS: Array[Array] = [
	[-3.45, 1.66, 0.08, 0.06, 2.0], [-3.20, 1.70, 0.34, 0.26, 2.0], [-2.60, 1.76, 0.54, 0.55, 2.1], [-1.80, 1.78, 0.59, 0.68, 2.1], [-1.00, 1.80, 0.52, 0.60, 2.1], [-0.35, 1.84, 0.36, 0.42, 2.0], [0.15, 1.88, 0.16, 0.24, 2.0]]
## The engine on the back: a round mouth that runs out into the tail.
const ENGINE: Array[Array] = [[0.30, 2.13, 0.43, 0.41, 2.0], [0.55, 2.12, 0.50, 0.48, 2.0], [1.20, 2.06, 0.53, 0.51, 2.0], [2.30, 1.92, 0.45, 0.46, 2.0], [3.50, 1.74, 0.34, 0.38, 2.0], [4.60, 1.58, 0.24, 0.30, 2.0]]
const HALF_SPAN: float = 4.9
const FLAME: float = 1.9
const TAIL_Z: float = 4.55

var _elevators := Node3D.new()
var _rudder := Node3D.new()
var _flaps: Array[Node3D] = [Node3D.new(), Node3D.new()]
var _gear := Node3D.new()
var _stick := Node3D.new()
var _flames: Array[MeshInstance3D] = []
var _fire: StandardMaterial3D
var _orders := Vector3.ZERO
var _burns: float = 0.0
var _clock: float = 0.0
var _folded: float = 0.0

## The wheels go in when it flies high enough.
var folds: bool = false
## 0 to 1: the long flame.
var after: float = 0.0


func _init() -> void:
	super()
	_hull()
	_wings()
	_tail()
	_legs()
	_engine()
	_cockpit()
	_fittings()


func show_state(lies: Transform3D, orders: Vector3, delta: float) -> void:
	super(lies, orders, delta)
	_clock += delta
	_orders = _orders.lerp(orders, 1.0 - exp(-9.0 * delta))
	_elevators.rotation.x = _orders.y * 0.26
	_rudder.rotation.y = _orders.x * 0.25
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		_flaps[i].rotation.x = -_orders.x * 0.30 * side
	_stick.rotation = Vector3(-_orders.y * 0.20, 0, -_orders.x * 0.22)
	_folded = move_toward(_folded, float(folds), delta * 1.1)
	_gear.position.y = 0.85 * smoothstep(0.0, 1.0, _folded)
	_gear.visible = _folded < 0.98
	_burns = lerpf(_burns, orders.z * 0.35 + 0.65 * after if orders.z > 0.02 else 0.0, 1.0 - exp(-5.0 * delta))
	var trembles: float = 1.0 + 0.06 * sin(_clock * 61.0) + 0.04 * sin(_clock * 97.0)
	for i: int in _flames.size():
		var long: float = FLAME * (1.0 - 0.38 * i) * (0.25 + 1.15 * _burns) * trembles
		_flames[i].visible = _burns > 0.03
		_flames[i].scale = Vector3(1.0, long, 1.0)
		_flames[i].position.z = 5.42 + long * 0.5
	_fire.emission_energy_multiplier = 0.6 + 3.4 * _burns


## Both hands on the stick.
func on_wheel(side: float) -> Vector3:
	return _stick.transform * Vector3(side * 0.05, 0.30 + side * 0.04, 0.0)


func tip(side: float) -> Vector3:
	return _shell.global_transform * Vector3(side * HALF_SPAN, _wing_high(1.0), _wing_front(1.0) + 0.1)


# --- Parts ---------------------------------------------------------------------------

## The painted skin, see the shader. gap: metres from rib to rib.
static func _paint(is_hull: bool, gap: float, spars: Vector4 = Vector4(0.09, 0.30, 0.58, 0.78)) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = preload("res://shaders/painted_plane.gdshader")
	made.set_shader_parameter(&"noise_tex", NoiseTextures.soft())
	made.set_shader_parameter(&"is_hull", is_hull)
	made.set_shader_parameter(&"gap", gap)
	made.set_shader_parameter(&"spars", spars)
	return made


## The mesh with what the shader needs to lay seams along the curves. asks: point -> [UV, UV2.x].
static func _measured(mesh: ArrayMesh, asks: Callable) -> ArrayMesh:
	var parts: Array = mesh.surface_get_arrays(0)
	var first := PackedVector2Array()
	var second := PackedVector2Array()
	for p: Vector3 in parts[Mesh.ARRAY_VERTEX] as PackedVector3Array:
		var got: Array = asks.call(p)
		first.append(got[0])
		second.append(Vector2(got[1], 0.0))
	parts[Mesh.ARRAY_TEX_UV] = first
	parts[Mesh.ARRAY_TEX_UV2] = second
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	return made


## On a hull: the direction from its axis; and the way round it.
static func _on_hull(ribs: Array[Array], p: Vector3) -> Array:
	var i: int = 1
	while i < ribs.size() - 1 and float(ribs[i][0]) < p.z:
		i += 1
	var share: float = clampf(inverse_lerp(float(ribs[i - 1][0]), float(ribs[i][0]), p.z), 0.0, 1.0)
	var middle: float = lerpf(ribs[i - 1][1], ribs[i][1], share)
	var wide: float = lerpf(ribs[i - 1][2], ribs[i][2], share)
	var high: float = lerpf(ribs[i - 1][3], ribs[i][3], share)
	return [Vector2(p.x / wide, (p.y - middle) / high), PI * (wide + high)]


## Half the thickness of a wing at a share of its depth, as shares of the depth: the usual profile, round
## in front, thickest at a third, thin behind (four-digit NACA series).
static func _profile(s: float, thick: float) -> float:
	return 5.0 * thick * (0.2969 * sqrt(s) - 0.1260 * s - 0.3516 * s * s + 0.2843 * s * s * s - 0.1036 * s * s * s * s)


## The middle line of the profile, a little arched.
static func _arch(s: float, much: float) -> float:
	return much * (0.8 * s - s * s) / 0.16 if s < 0.4 else much * (0.2 + 0.8 * s - s * s) / 0.36


## A piece of wing, tail or fin. at: share of the way out -> [front edge, depth, thickness as share of the depth].
## outs: where the sections stand. from, to: which part of the depth, for flaps and what is in front of them.
static func _foil(at: Callable, outs: Array[float], from: float, to: float, tone: Callable, upright: bool, arched: float, into: Transform3D, slim: float = 1.0) -> ArrayMesh:
	const STEPS: int = 16
	var across: Vector3 = Vector3.RIGHT if upright else Vector3.UP
	var rows: Array[PackedVector3Array] = []
	var shares := PackedFloat32Array()
	for k: int in STEPS * 2 + 1:
		var way: float = absf(k - STEPS) / STEPS
		shares.append(lerpf(from, to, way * way if from <= 0.0 else way))
	var deep := PackedFloat32Array()
	for out: float in outs:
		var section: Array = at.call(out)
		var row := PackedVector3Array()
		for k: int in shares.size():
			var side: float = 1.0 if k <= STEPS else -1.0
			var s: float = shares[k]
			# In front of a flap the round nose of the flap starts at nothing.
			var open: float = 1.0 if from <= 0.0 else smoothstep(0.0, 0.25, absf(k - STEPS) / STEPS)
			var h: float = _arch(s, arched) + side * _profile(s, section[2]) * slim * open
			row.append(into * ((section[0] as Vector3) + Vector3(0, 0, s * float(section[1])) + across * h * float(section[1])))
		rows.append(row)
		deep.append(section[1])
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var put := func(i: int, k: int, normal: Vector3) -> void:
		tool.set_color(tone.call(outs[i]))
		tool.set_normal(normal)
		tool.set_uv(Vector2((at.call(outs[i])[0] as Vector3)[1 if upright else 0], shares[k]))
		tool.set_uv2(Vector2(deep[i], 0))
		tool.add_vertex(rows[i][k])
	var last: int = rows.size() - 1
	var normal_at := func(i: int, k: int) -> Vector3:
		var long: Vector3 = rows[mini(i + 1, last)][k] - rows[maxi(i - 1, 0)][k]
		var round_: Vector3 = rows[i][mini(k + 1, STEPS * 2)] - rows[i][maxi(k - 1, 0)]
		var got: Vector3 = long.cross(round_).normalized()
		# Outwards: up on the first half, down on the second, forwards at the nose.
		var outwards: Vector3 = into.basis * (across * (1.0 if k < STEPS else (-1.0 if k > STEPS else 0.0)) + Vector3(0, 0, -0.6 if absi(k - STEPS) < 3 else 0.0))
		return got if got.dot(outwards) >= 0.0 else -got
	var face := func(a: Array, b: Array, c: Array) -> void:
		var way: Vector3 = (rows[b[0]][b[1]] - rows[a[0]][a[1]]).cross(rows[c[0]][c[1]] - rows[a[0]][a[1]])
		var corners: Array = [a, b, c] if way.dot(a[2] + b[2] + c[2]) < 0.0 else [a, c, b]
		for corner: Array in corners:
			put.call(corner[0], corner[1], corner[2])
	for i: int in last:
		for k: int in STEPS * 2:
			var a: Array = [i, k, normal_at.call(i, k)]
			var b: Array = [i + 1, k, normal_at.call(i + 1, k)]
			var c: Array = [i + 1, k + 1, normal_at.call(i + 1, k + 1)]
			var d: Array = [i, k + 1, normal_at.call(i, k + 1)]
			face.call(a, b, c)
			face.call(a, c, d)
	# Lids at both ends and behind.
	for i: int in [0, last]:
		var out_of: Vector3 = (rows[i][STEPS] - rows[last - i][STEPS]).normalized()
		for k: int in STEPS:
			face.call([i, k, out_of], [i, k + 1, out_of], [i, STEPS * 2 - k - 1, out_of])
			face.call([i, k, out_of], [i, STEPS * 2 - k - 1, out_of], [i, STEPS * 2 - k, out_of])
	var behind: Vector3 = into.basis * Vector3.BACK
	for i: int in last:
		face.call([i, 0, behind], [i + 1, 0, behind], [i + 1, STEPS * 2, behind])
		face.call([i, 0, behind], [i + 1, STEPS * 2, behind], [i, STEPS * 2, behind])
	return tool.commit()


## Its shadow comes from a thinner one inside, as thin things speckle themselves with their own shadow.
static func _foil_part(to_: Node3D, at: Callable, outs: Array[float], from: float, to: float, tone: Callable, upright: bool, arched: float, gap: float, into := Transform3D.IDENTITY) -> void:
	var paint: ShaderMaterial = _paint(false, gap)
	CarBody._add(to_, _foil(at, outs, from, to, tone, upright, arched, into), Vector3.ZERO, paint).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	CarBody._add(to_, _foil(at, outs, from, to, tone, upright, arched, into, 0.35), Vector3.ZERO, paint).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


## Places for the sections: even, and close together where the paint changes.
static func _sections(from: float, to: float, count: int, borders: Array[float] = []) -> Array[float]:
	var got: Array[float] = []
	for i: int in count + 1:
		got.append(lerpf(from, to, float(i) / count))
	for border: float in borders:
		if border > from and border < to:
			got.append(border - 0.0006)
			got.append(border + 0.0006)
	got.sort()
	return got


## A painted body; its shadow comes from a slimmer one inside, or the round sides would show the
## steps of their own shadow.
func _round_part(ribs: Array[Array], finer: int) -> void:
	CarBody._add(_shell, _measured(Hull.skin(ribs, finer), func(p: Vector3) -> Array: return _on_hull(ribs, p)), Vector3.ZERO, _paint(true, 0.36)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var slim: Array[Array] = []
	for rib: Array in ribs:
		slim.append([rib[0], rib[1], rib[2] * 0.86, rib[3] * 0.86, rib[4]])
	CarBody._add(_shell, Hull.skin(slim, 2), Vector3.ZERO, _paint(true, 0.36)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


## A band around a body, a little proud of it, from one z to another.
static func _band(ribs: Array[Array], from: float, to: float, proud: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	var rows: Array[PackedVector3Array] = []
	for step: Array in [[from, 0.0], [lerpf(from, to, 0.2), proud], [lerpf(from, to, 0.8), proud], [to, 0.0]]:
		var row: PackedVector3Array = Hull.ring(ribs, step[0])
		var middle := Vector3.ZERO
		for p: Vector3 in row:
			middle += p / row.size()
		for k: int in row.size():
			row[k] += (row[k] - middle).normalized() * float(step[1])
		rows.append(row)
	for i: int in rows.size() - 1:
		for k: int in rows[i].size() - 1:
			for corner: Vector3 in [rows[i][k], rows[i + 1][k], rows[i + 1][k + 1], rows[i][k], rows[i + 1][k + 1], rows[i][k + 1]]:
				tool.add_vertex(corner)
	tool.index()
	tool.generate_normals()
	return tool.commit()


static func _brass() -> StandardMaterial3D:
	var made: StandardMaterial3D = CarBody._stuff(BRASS, 0.38, 0.55)
	made.cull_mode = BaseMaterial3D.CULL_DISABLED
	return made


func _hull() -> void:
	_round_part(RIBS, 12)
	for side: float in [-1.0, 1.0]:
		var words := Label3D.new()
		words.text = "plane.alpensegler"
		words.font_size = 96
		words.pixel_size = 0.0021
		words.outline_size = 0
		words.modulate = NIGHT
		words.shaded = true
		words.double_sided = false
		words.position = Vector3(side * 0.865, 1.50, -3.05)
		words.rotation = Vector3(0, side * (PI * 0.5 + 0.13), 0)
		_shell.add_child(words)


## Front edge, height and depth of the wing; out: 0 = middle of the hull, 1 = at the tip.
static func _wing_front(out: float) -> float:
	return -1.45 + 2.90 * out + 0.45 * pow(out, 7.0) - 0.42 * _fairing(out)


static func _wing_high(out: float) -> float:
	return 1.24 + 0.34 * out


static func _wing_deep(out: float) -> float:
	var tip_: float = clampf((out - 0.90) / 0.10, 0.0, 1.0)
	return lerpf(2.85, 1.02, out) * lerpf(1.0, 0.42, 1.0 - sqrt(1.0 - tip_ * tip_ * 0.98)) + 0.80 * _fairing(out)


## Where the wing runs into the hull it grows, thicker and deeper.
static func _fairing(out: float) -> float:
	return exp(-maxf(out * HALF_SPAN - 0.80, 0.0) / 0.17)


static func _wing_thick(out: float) -> float:
	return lerpf(0.118, 0.085, out) + 0.075 * _fairing(out)


static func _wing_at(side: float, out: float) -> Array:
	return [Vector3(side * out * HALF_SPAN, _wing_high(out), _wing_front(out)), _wing_deep(out), _wing_thick(out)]


## A space whose axis runs from a to b, for what turns there. axis: 0 = x, 1 = y.
static func _hinge(a: Vector3, b: Vector3, axis: int) -> Transform3D:
	var along: Vector3 = (b - a).normalized()
	if axis == 0:
		var up: Vector3 = Vector3.BACK.cross(along).normalized()
		return Transform3D(Basis(along, up, along.cross(up)), a)
	var right: Vector3 = along.cross(Vector3.BACK).normalized()
	return Transform3D(Basis(right, along, right.cross(along)), a)


func _wings() -> void:
	const FLAP := Vector2(0.235, 0.56)
	const HINGE: float = 0.78
	var tone := func(out: float) -> Color:
		return RED if out > 0.84 else (NIGHT if out > 0.785 else CREAM)
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var at := func(out: float) -> Array: return _wing_at(side, out)
		_foil_part(_shell, at, _sections(0.10, FLAP.x, 14), 0.0, 1.0, tone, false, 0.018, 0.23)
		_foil_part(_shell, at, _sections(FLAP.x, FLAP.y, 10), 0.0, HINGE - 0.004, tone, false, 0.018, 0.23)
		var ends: Array[float] = _sections(FLAP.y, 0.90, 14, [0.785, 0.84])
		ends.append_array(_sections(0.905, 1.0, 14))
		_foil_part(_shell, at, ends, 0.0, 1.0, tone, false, 0.018, 0.23)
		# The flap turns on the line behind the last spar.
		var line: Array[Vector3] = []
		for out: float in [FLAP.x, FLAP.y]:
			line.append(Vector3(side * out * HALF_SPAN, _wing_high(out), _wing_front(out) + HINGE * _wing_deep(out)))
		var post := Node3D.new()
		post.transform = _hinge(line[0], line[1], 0) if side > 0.0 else _hinge(line[1], line[0], 0)
		_shell.add_child(post)
		post.add_child(_flaps[i])
		_foil_part(_flaps[i], at, _sections(FLAP.x + 0.003, FLAP.y - 0.003, 10), HINGE, 1.0, func(_out: float) -> Color: return LAKE, false, 0.018, 0.23, post.transform.affine_inverse())


## Forked a little like the tail of the bird, turning as a whole; and one swept fin with a rudder.
func _tail() -> void:
	const HINGE: float = 0.72
	_elevators.position = Vector3(0, 1.58, TAIL_Z)
	_shell.add_child(_elevators)
	for side: float in [-1.0, 1.0]:
		var flat := func(out: float) -> Array:
			var end: float = clampf((out - 0.88) / 0.12, 0.0, 1.0)
			return [Vector3(side * 1.95 * out, 0.10 * out, -0.80 + 1.35 * out + 0.12 * pow(out, 6.0)), lerpf(1.32, 0.52, out) * lerpf(1.0, 0.45, 1.0 - sqrt(1.0 - end * end * 0.98)), 0.085]
		_foil_part(_elevators, flat, _sections(0.05, 1.0, 26, [0.74]), 0.0, 1.0, func(out: float) -> Color: return RED if out > 0.74 else CREAM, false, 0.0, 0.20)
	var fin := func(out: float) -> Array:
		var end: float = clampf((out - 0.88) / 0.12, 0.0, 1.0)
		var foot: float = exp(-out / 0.10)
		return [Vector3(0, 1.62 + 1.55 * out, 2.95 + 1.45 * out + 0.10 * pow(out, 6.0) - 0.65 * foot), lerpf(1.75, 0.80, out) * lerpf(1.0, 0.5, 1.0 - sqrt(1.0 - end * end * 0.98)) + 0.65 * foot, 0.085]
	var tone := func(out: float) -> Color: return RED if out > 0.66 else (NIGHT if out > 0.59 else CREAM)
	const BLADE := Vector2(0.20, 0.86)
	_foil_part(_shell, fin, _sections(0.0, BLADE.x, 8), 0.0, 1.0, tone, true, 0.0, 0.20)
	_foil_part(_shell, fin, _sections(BLADE.x, BLADE.y, 14, [0.59, 0.66]), 0.0, HINGE - 0.005, tone, true, 0.0, 0.20)
	_foil_part(_shell, fin, _sections(BLADE.y, 1.0, 12), 0.0, 1.0, tone, true, 0.0, 0.20)
	var line: Array[Vector3] = []
	for out: float in [BLADE.x, BLADE.y]:
		var section: Array = fin.call(out)
		line.append((section[0] as Vector3) + Vector3(0, 0, HINGE * float(section[1])))
	var post := Node3D.new()
	post.transform = _hinge(line[0], line[1], 1)
	_shell.add_child(post)
	post.add_child(_rudder)
	_foil_part(_rudder, fin, _sections(BLADE.x + 0.006, BLADE.y - 0.006, 12), HINGE, 1.0, func(_out: float) -> Color: return LAKE, true, 0.0, 0.20, post.transform.affine_inverse())


## Fat little wheels.
func _legs() -> void:
	_shell.add_child(_gear)
	var rubber: StandardMaterial3D = CarBody._stuff(DARK, 0.9, 0.0)
	var hub: StandardMaterial3D = CarBody._stuff(RED, 0.5, 0.0)
	var leg: StandardMaterial3D = _brass()
	for at: Vector3 in [Vector3(0, 0.29, -3.55), Vector3(-1.05, 0.36, 1.2), Vector3(1.05, 0.36, 1.2)]:
		Hull.rod(_gear, Vector3(at.x * 0.60, 1.10, at.z), at, 0.06, leg)
		var tyre := TorusMesh.new()
		tyre.outer_radius = at.y
		tyre.inner_radius = at.y * 0.28
		CarBody._add(_gear, tyre, at, rubber).rotation.z = PI * 0.5
		CarBody._disc(_gear, at, at.y * 0.44, 0.20, hub, Vector3(0, 0, PI * 0.5))


func _engine() -> void:
	_round_part(ENGINE, 8)
	var brass: StandardMaterial3D = _brass()
	# Its mouth: a brass lip, dark behind it, and a small red nose in the middle.
	var lip := TorusMesh.new()
	lip.inner_radius = 0.35
	lip.outer_radius = 0.50
	lip.rings = 40
	CarBody._add(_shell, lip, Vector3(0, 2.13, 0.32), brass).rotation.x = PI * 0.5
	CarBody._disc(_shell, Vector3(0, 2.13, 0.28), 0.38, 0.03, CarBody._stuff(DARK, 0.9, 0.0), Vector3(PI * 0.5, 0, 0))
	var nose := SphereMesh.new()
	nose.radius = 0.15
	nose.height = 0.42
	CarBody._add(_shell, nose, Vector3(0, 2.13, 0.26), CarBody._stuff(RED, 0.5, 0.0)).rotation.x = PI * 0.5
	var ring := CylinderMesh.new()
	ring.top_radius = 0.29
	ring.bottom_radius = 0.35
	ring.height = 0.34
	ring.cap_top = false
	ring.cap_bottom = false
	CarBody._add(_shell, ring, Vector3(0, 1.55, 5.40), brass).rotation.x = PI * 0.5
	_fire = CarBody._stuff(Color(1.0, 0.62, 0.26), 1.0, 0.0, 1.0)
	CarBody._disc(_shell, Vector3(0, 1.55, 5.37), 0.27, 0.03, _fire, Vector3(PI * 0.5, 0, 0))
	for i: int in 2:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.02
		cone.bottom_radius = 0.26 - 0.09 * i
		cone.height = 1.0
		cone.cap_top = false
		cone.cap_bottom = false
		var light := StandardMaterial3D.new()
		light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		light.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		light.cull_mode = BaseMaterial3D.CULL_DISABLED
		light.albedo_color = Color(1.0, 0.60, 0.22, 0.34) if i == 0 else Color(1.0, 0.92, 0.72, 0.60)
		var flame: MeshInstance3D = CarBody._add(_shell, cone, Vector3(0, 1.55, 5.5), light)
		flame.rotation.x = PI * 0.5
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_flames.append(flame)


## What a used aeroplane has on it: probe, lamps, aerial, steps, gills of the engine, hinges, filler caps.
func _fittings() -> void:
	var iron: StandardMaterial3D = CarBody._stuff(Color(0.20, 0.19, 0.18), 0.55, 0.5)
	var pale: StandardMaterial3D = CarBody._stuff(Color(0.50, 0.49, 0.46), 0.42, 0.6)
	var brass: StandardMaterial3D = _brass()
	Hull.rod(_shell, Vector3(0, 1.33, -5.15), Vector3(0, 1.33, -5.85), 0.022, pale)
	Hull.rod(_shell, Vector3(0, 1.33, -5.15), Vector3(0, 1.33, -5.38), 0.045, brass)
	# Mast behind the glass and the wire of the aerial to the fin.
	Hull.rod(_shell, Vector3(0, 2.45, 0.62), Vector3(0, 2.98, 0.78), 0.022, iron)
	Hull.rod(_shell, Vector3(0, 2.97, 0.78), Vector3(0, 3.02, 4.42), 0.006, iron)
	for side: float in [-1.0, 1.0]:
		# Gills that let the heat out of the engine.
		for i: int in 6:
			var z: float = 1.35 + 0.17 * i
			var ring: PackedVector3Array = Hull.ring(ENGINE, z)
			var best := Vector3.ZERO
			for p: Vector3 in ring:
				if p.x * side > 0.0 and (best == Vector3.ZERO or absf(p.y - 2.16) < absf(best.y - 2.16)):
					best = p
			var gill: MeshInstance3D = CarBody._add(_shell, CarBody._soft_box(Vector3(0.05, 0.30, 0.07), 0.02), best, iron)
			gill.rotation = Vector3(0.25, side * 0.45, side * 0.12)
		# Steps to climb in, and a filler cap on the wing.
		for i: int in 2:
			var step := Vector3(side * (0.86 + 0.02 * i), 1.18 + 0.30 * i, -1.25)
			Hull.rod(_shell, step + Vector3(side * 0.10, 0, -0.13), step + Vector3(side * 0.10, 0, 0.13), 0.016, pale)
			for end: float in [-0.13, 0.13]:
				Hull.rod(_shell, step + Vector3(-side * 0.04, 0, end), step + Vector3(side * 0.10, 0, end), 0.014, pale)
		CarBody._disc(_shell, Vector3(side * 1.45, _wing_high(0.31) + 0.17, _wing_front(0.31) + 0.75), 0.10, 0.02, brass, Vector3.ZERO)
		# Guides of the flaps, under and behind the wing.
		for out: float in [0.29, 0.41, 0.53]:
			var back: float = _wing_front(out) + _wing_deep(out)
			var pod: MeshInstance3D = CarBody._add(_shell, CarBody._soft_box(Vector3(0.07, 0.11, 0.80), 0.035), Vector3(side * out * HALF_SPAN, _wing_high(out) - 0.075, back - 0.42), pale)
			pod.rotation.x = -0.06
		# A lamp at each tip: red on the left, green on the right.
		var lamp := SphereMesh.new()
		lamp.radius = 0.055
		lamp.height = 0.15
		var glow: Color = Color(0.95, 0.10, 0.06) if side < 0.0 else Color(0.10, 0.80, 0.30)
		CarBody._add(_shell, lamp, Vector3(side * HALF_SPAN * 0.985, _wing_high(0.985), _wing_front(0.985) + 0.02), CarBody._stuff(glow, 0.3, 0.0, 0.7)).rotation.x = PI * 0.5


## A large bubble of dark glass held by brass hoops: one does not see in.
func _cockpit() -> void:
	var pane: StandardMaterial3D = CarBody._stuff(Color(0.040, 0.085, 0.105), 0.10, 0.0)
	pane.metallic_specular = 0.9
	pane.rim_enabled = true
	pane.rim = 0.5
	pane.rim_tint = 0.2
	CarBody._add(_shell, Hull.skin(GLASS, 8), Vector3.ZERO, pane)
	var brass: StandardMaterial3D = _brass()
	for z: float in [-2.86, -2.0, -0.98, -0.34]:
		CarBody._add(_shell, _band(GLASS, z - 0.035, z + 0.035, 0.018), Vector3.ZERO, brass).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# For the hands of the pilot, see on_wheel().
	_stick.position = Vector3(0, 1.62, -2.12)
	_shell.add_child(_stick)
