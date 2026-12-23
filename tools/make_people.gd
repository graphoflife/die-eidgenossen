extends SceneTree
## Second step of making people: packs what tools/make_faces.py has prepared
## into assets/people. Takes about half a minute.
## godot --headless --path . --script res://tools/make_people.gd

const INPUT: String = "res://.godot/faces/people"
const OUTPUT: String = "res://assets/people/"
## The neck beside and behind is not wider than this: height and half width,
## metres. It has to go into the collar, or for women into the open neckline.
const NECK: Array[Vector2] = [Vector2(1.610, 0.130), Vector2(1.585, 0.082), Vector2(1.560, 0.064), Vector2(1.515, 0.060), Vector2(1.400, 0.058)]
const NECK_WOMAN: Array[Vector2] = [Vector2(1.605, 0.120), Vector2(1.580, 0.080), Vector2(1.555, 0.056), Vector2(1.530, 0.052), Vector2(1.495, 0.064), Vector2(1.475, 0.072), Vector2(1.450, 0.058)]
const NECK_BACK: float = 0.018
## Share of the triangles that is left for a distance.
const FAR_SHARE: float = 0.12
## The only expressions that move a beard.
const BEARD_SHAPES: Array[StringName] = [&"open", &"smile"]
const LOWER_LASHES: float = 0.35
const HAND_SHARE: float = 0.30

var _table: Dictionary
var _data: PackedByteArray
## Layers of hair.webp: locks, lashes, brows.
const LOCKS: int = 0
const LASHES: int = 1
const BROWS: int = 2


func _init() -> void:
	var started: int = Time.get_ticks_msec()
	_table = JSON.parse_string(FileAccess.get_file_as_string(INPUT + ".json"))
	_data = FileAccess.get_file_as_bytes(INPUT + ".bin")
	for name: String in _table.faces:
		_make_face(name, _table.faces[name])
	var parts := FigureParts.new()
	for name: String in _table.hair:
		var one: Dictionary = _table.hair[name]
		parts.hair[StringName(name)] = {uvs = _flipped(_flat(one.uvs)), order = _turned(_whole(one.order)), normals = _spots(one.normals), where = _whole(one.where), shares = _spots(one.shares), off = _spots(one.off), tones = _spots(one.tones)}
	for name: String in _table.hands:
		var one: Dictionary = _table.hands[name]
		var full: Dictionary = {points = _spots(one.points), normals = _spots(one.normals), uvs = _flat(one.uvs), holds = _numbers(one.holds), order = _turned(_whole(one.order))}
		parts.hands[StringName(name)] = full
		parts.hands[StringName(name + "_simple")] = _simpler_hand(full)
	_save(parts, "parts.res")
	print("%.1f s" % ((Time.get_ticks_msec() - started) / 1000.0))
	quit()


func _simpler_hand(full: Dictionary) -> Dictionary:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = full.points
	arrays[Mesh.ARRAY_NORMAL] = full.normals
	arrays[Mesh.ARRAY_TEX_UV] = full.uvs
	arrays[Mesh.ARRAY_INDEX] = full.order
	var best: PackedInt32Array = _fewer(arrays, HAND_SHARE)
	var number: Dictionary = {}
	var small: Dictionary = {points = PackedVector3Array(), normals = PackedVector3Array(), uvs = PackedVector2Array(), holds = PackedFloat32Array(), order = PackedInt32Array()}
	for i: int in best:
		if not number.has(i):
			number[i] = number.size()
			for what: String in ["points", "normals", "uvs"]:
				small[what].append(full[what][i])
			small.holds.append_array((full.holds as PackedFloat32Array).slice(i * 4, i * 4 + 4))
		small.order.append(number[i])
	print("  hand: %d of %d triangles" % [small.order.size() / 3, full.order.size() / 3])
	return small


func _fewer(arrays: Array, share: float) -> PackedInt32Array:
	var maker := ImporterMesh.new()
	maker.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	maker.generate_lods(60.0, 25.0, [])
	var whole: int = (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
	var best: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i: int in maker.get_surface_lod_count(0):
		best = maker.get_surface_lod_indices(0, i)
		if best.size() < whole * share:
			break
	return best


func _save(what: Resource, name: String) -> void:
	print(name, " ", error_string(ResourceSaver.save(what, OUTPUT + name, ResourceSaver.FLAG_COMPRESS)))


func _numbers(at: Array) -> PackedFloat32Array:
	return _data.slice(int(at[0]), int(at[0]) + int(at[1]) * 4).to_float32_array()


func _whole(at: Array) -> PackedInt32Array:
	return _data.slice(int(at[0]), int(at[0]) + int(at[1]) * 4).to_int32_array()


func _flat(at: Array) -> PackedVector2Array:
	return _data.slice(int(at[0]), int(at[0]) + int(at[1]) * 4).to_vector2_array()


func _spots(at: Array) -> PackedVector3Array:
	return _data.slice(int(at[0]), int(at[0]) + int(at[1]) * 4).to_vector3_array()


## Pictures of MakeHuman count upwards, Godot downwards.
func _flipped(uvs: PackedVector2Array) -> PackedVector2Array:
	for i: int in uvs.size():
		uvs[i].y = 1.0 - uvs[i].y
	return uvs


## Godot wants the corners the other way round.
func _turned(order: PackedInt32Array) -> PackedInt32Array:
	for i: int in range(0, order.size(), 3):
		var b: int = order[i + 1]
		order[i + 1] = order[i + 2]
		order[i + 2] = b
	return order


class Surface:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var stuffs := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var order := PackedInt32Array()
	## For every expression: points and normals.
	var shapes: Array[Array] = []

	func _init(names: Array[StringName] = FigureParts.SHAPES) -> void:
		for shape: StringName in names:
			shapes.append([PackedVector3Array(), PackedVector3Array()])

	## Everything of a part in one go. bone: -1 = neck and head.
	func add(p: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, uv: PackedVector2Array, stuff: PackedVector2Array, o: PackedInt32Array, moved: Array[Array], part: PackedInt32Array) -> void:
		var base: int = points.size()
		points.append_array(p)
		normals.append_array(n)
		colors.append_array(c)
		uvs.append_array(uv)
		stuffs.append_array(stuff)
		for i: int in o:
			order.append(base + i)
		for i: int in p.size():
			FigureRig.hold(part[mini(i, part.size() - 1)], p[i], bones, weights)
		for k: int in shapes.size():
			shapes[k][0].append_array(moved[k][0] if not moved.is_empty() else p)
			shapes[k][1].append_array(moved[k][1] if not moved.is_empty() else n)

	func arrays() -> Array:
		var a: Array = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = points
		a[Mesh.ARRAY_NORMAL] = normals
		a[Mesh.ARRAY_COLOR] = colors
		a[Mesh.ARRAY_TEX_UV] = uvs
		a[Mesh.ARRAY_TEX_UV2] = stuffs
		a[Mesh.ARRAY_BONES] = bones
		a[Mesh.ARRAY_WEIGHTS] = weights
		a[Mesh.ARRAY_INDEX] = order
		return a

	func others() -> Array[Array]:
		var result: Array[Array] = []
		for shape: Array in shapes:
			var a: Array = []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = shape[0]
			a[Mesh.ARRAY_NORMAL] = shape[1]
			result.append(a)
		return result


func _make_face(name: String, one: Dictionary) -> void:
	var woman: bool = name.begins_with("woman") or name.begins_with("old_woman") or name.begins_with("girl")
	var limits: Array[Vector2] = NECK_WOMAN if woman else NECK
	var skin := Surface.new()
	var n: int = int(_table.skin.uvs[1]) / 2
	var moved: Array[Array] = []
	for shape: StringName in FigureParts.SHAPES:
		moved.append(_tucked(_spots(one.shapes[shape].points), _spots(one.shapes[shape].normals), limits))
	var still: Array = _tucked(_spots(one.points), _spots(one.normals), limits)
	var tones: PackedFloat32Array = _numbers(one.colors)
	var colors := PackedColorArray()
	var stuffs := PackedVector2Array()
	var ears: PackedFloat32Array = _numbers(_table.skin.ears)
	var mouth: PackedInt32Array = _whole(_table.skin.mouth)
	for i: int in n:
		colors.append(Color(tones[i * 4], tones[i * 4 + 1], tones[i * 4 + 2], tones[i * 4 + 3]))
		# Below zero: inside of the mouth.
		stuffs.append(Vector2(BodySketch.Stuff.SKIN + 0.4 * ears[i], float(one.skin) if mouth[i] == 0 else -1.0))
	var held := PackedInt32Array([FigureRig.Part.NECKLINE])
	skin.add(still[0], still[1], colors, _flat(_table.skin.uvs), stuffs, _turned(_whole(_table.skin.order)), moved, held)
	_add_teeth(skin, one)
	_add_eyes(skin, one)
	var trims := Surface.new()
	_add_trim(trims, one, "lashes", _table.lashes, Vector2(BodySketch.Stuff.HAIR, LASHES), func(uv: Vector2) -> Vector2: return Vector2(uv.x, 1.0 - uv.y) * 0.5)
	var brow: int = int(one.brows)
	_add_trim(trims, one, "arch", _table.brows[brow], Vector2(BodySketch.Stuff.HAIR, BROWS), func(uv: Vector2) -> Vector2: return (Vector2(uv.x, 1.0 - uv.y) + Vector2(brow % 4, brow / 4)) * 0.25)
	var face := FigureFace.new()
	face.near = ArrayMesh.new()
	for shape: StringName in FigureParts.SHAPES:
		face.near.add_blend_shape(shape)
	face.near.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for part: Surface in [skin, trims]:
		face.near.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part.arrays(), part.others())
	face.far = _plain(skin)
	if name.contains("man") and not woman:
		face.beard = _make_beard(skin, _table.beards.short)
		face.long_beard = _make_beard(skin, _table.beards.long)
	face.skull = _spots(one.skull)
	face.hair_scale = Vector3(one.hair_scale[0], one.hair_scale[1], one.hair_scale[2])
	print("  %s: %d + %d points, far %d triangles" % [name, skin.points.size(), trims.points.size(), face.far.surface_get_array_index_len(0) / 3])
	_save(face, "face_%s.res" % name)


func _add_teeth(to: Surface, one: Dictionary) -> void:
	var order: PackedInt32Array = _turned(_whole(_table.teeth.order))
	var points: PackedVector3Array = _spots(one.teeth)
	var moved: Array[Array] = []
	for shape: StringName in FigureParts.SHAPES:
		var there: PackedVector3Array = _spots(one.shapes[shape].teeth)
		moved.append([there, _soft(there, order)])
	var colors := PackedColorArray()
	var stuffs := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i: int in points.size():
		colors.append(Color(0, 0, 0, 1))
		stuffs.append(Vector2(BodySketch.Stuff.SKIN, -2.0))
		uvs.append(Vector2.ZERO)
	to.add(points, _soft(points, order), colors, uvs, stuffs, order, moved, PackedInt32Array([FigureRig.HEAD]))


func _add_eyes(to: Surface, one: Dictionary) -> void:
	var points: PackedVector3Array = _spots(one.eyes.points)
	var right: PackedInt32Array = _whole(_table.eyes.right)
	var colors := PackedColorArray()
	var stuffs := PackedVector2Array()
	var held := PackedInt32Array()
	for i: int in points.size():
		colors.append(Color(0, 0, 0, 1))
		stuffs.append(Vector2(BodySketch.Stuff.EYE, right[i]))
		held.append(FigureRig.EYE_R if right[i] == 1 else FigureRig.EYE_L)
	to.add(points, _spots(one.eyes.normals), colors, _flat(_table.eyes.uvs), stuffs, _turned(_whole(_table.eyes.order)), [], held)


func _add_trim(to: Surface, one: Dictionary, what: String, form: Dictionary, stuff: Vector2, place: Callable) -> void:
	var order: PackedInt32Array = _turned(_whole(form.order))
	var points: PackedVector3Array = _spots(one[what])
	var moved: Array[Array] = []
	for shape: StringName in FigureParts.SHAPES:
		var there: PackedVector3Array = _spots(one.shapes[shape][what])
		moved.append([there, _soft(there, order)])
	var colors := PackedColorArray()
	var stuffs := PackedVector2Array()
	var uvs := PackedVector2Array()
	for uv: Vector2 in _flat(form.uvs):
		stuffs.append(stuff)
		uvs.append(place.call(uv))
		# Lower lashes are thin and fair.
		colors.append(Color(0.5, 0.0, 1.0, LOWER_LASHES if what == "lashes" and points[colors.size()].y < FigureHats.EYES - 0.0015 else 1.0))
	to.add(points, _soft(points, order), colors, uvs, stuffs, order, moved, PackedInt32Array([FigureRig.HEAD]))


## Locks that hang on the skin and move with it.
func _make_beard(skin: Surface, one: Dictionary) -> ArrayMesh:
	var part := Surface.new(BEARD_SHAPES)
	var where: PackedInt32Array = _whole(one.where)
	var shares: PackedVector3Array = _spots(one.shares)
	var off: PackedVector3Array = _spots(one.off)
	var tones: PackedVector3Array = _spots(one.tones)
	var laid := func(on: PackedVector3Array) -> PackedVector3Array:
		var result := PackedVector3Array()
		for i: int in off.size():
			result.append(on[where[i * 3]] * shares[i].x + on[where[i * 3 + 1]] * shares[i].y + on[where[i * 3 + 2]] * shares[i].z + off[i])
		return result
	var normals: PackedVector3Array = _spots(one.normals)
	var colors := PackedColorArray()
	var stuffs := PackedVector2Array()
	for i: int in off.size():
		colors.append(Color(tones[i].x, tones[i].y, tones[i].z))
		stuffs.append(Vector2(BodySketch.Stuff.HAIR, LOCKS))
	var moved: Array[Array] = []
	for name: StringName in BEARD_SHAPES:
		moved.append([laid.call(skin.shapes[FigureParts.SHAPES.find(name)][0]), normals])
	part.add(laid.call(skin.points), normals, colors, _flipped(_flat(one.uvs)), stuffs, _turned(_whole(one.order)), moved, PackedInt32Array([FigureRig.Part.NECKLINE]))
	var mesh := ArrayMesh.new()
	for shape: StringName in BEARD_SHAPES:
		mesh.add_blend_shape(shape)
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part.arrays(), part.others())
	return mesh


func _soft(points: PackedVector3Array, order: PackedInt32Array) -> PackedVector3Array:
	var normals := PackedVector3Array()
	normals.resize(points.size())
	for i: int in range(0, order.size(), 3):
		var n: Vector3 = (points[order[i + 2]] - points[order[i]]).cross(points[order[i + 1]] - points[order[i]])
		for k: int in 3:
			normals[order[i + k]] += n
	for i: int in normals.size():
		normals[i] = normals[i].normalized()
	return normals


## The same head with fewer triangles and without expressions.
func _plain(skin: Surface) -> ArrayMesh:
	var best: PackedInt32Array = _fewer(skin.arrays(), FAR_SHARE)
	# Only the points that are still used.
	var arrays: Array = skin.arrays()
	var number: Dictionary = {}
	var used := PackedInt32Array()
	var order := PackedInt32Array()
	for i: int in best:
		if not number.has(i):
			number[i] = used.size()
			used.append(i)
		order.append(number[i])
	for k: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		var from: Variant = arrays[k]
		var to: Variant = from.duplicate()
		to.resize(used.size())
		for i: int in used.size():
			to[i] = from[used[i]]
		arrays[k] = to
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for i: int in used:
		bones.append_array(skin.bones.slice(i * 4, i * 4 + 4))
		weights.append_array(skin.weights.slice(i * 4, i * 4 + 4))
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## The root of the neck stays inside the collar, whatever the face is like.
## Returns points and normals; where a point moves, its normal turns outwards.
func _tucked(points: PackedVector3Array, normals: PackedVector3Array, limits: Array[Vector2]) -> Array:
	var placed: PackedVector3Array = points.duplicate()
	var turned: PackedVector3Array = normals.duplicate()
	for i: int in placed.size():
		var p: Vector3 = placed[i]
		if p.y >= limits[0].x:
			continue
		var k: int = 0
		while k < limits.size() - 2 and limits[k + 1].x > p.y:
			k += 1
		var most: float = lerpf(limits[k].y, limits[k + 1].y, clampf(inverse_lerp(limits[k].x, limits[k + 1].x, p.y), 0.0, 1.0))
		var out := Vector2(p.x, p.z - NECK_BACK)
		if out.length() <= most:
			continue
		# Chin and throat stay as they are.
		var much: float = maxf(maxf(smoothstep(-0.040, -0.005, p.z), smoothstep(0.044, 0.060, absf(p.x))), smoothstep(1.53, 1.49, p.y))
		var far: float = smoothstep(0.0, 0.006, (out.length() - most) * much)
		var side := Vector3(out.x, 0.0, out.y).normalized()
		turned[i] = normals[i].lerp(side, far).normalized()
		out = out.lerp(out.normalized() * most, much)
		placed[i] = Vector3(out.x, p.y, out.y + NECK_BACK)
	return [placed, turned]
