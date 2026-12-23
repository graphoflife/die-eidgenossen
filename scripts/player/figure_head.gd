class_name FigureHead
extends RefCounted
## Finds the face of a person and lays hair on the skull. Faces and hair come
## from assets/people; the same hair on the same head is made only once.

## Hair that reaches lower than this, metres, is long; than that, bobbed.
const LONG_HAIR: float = 0.09
const BOBBED: float = 0.045
## From this value of FigureLook.beard on it is grown, not a shadow.
const GROWN: float = 0.2
## From here on it is long.
const FULL_BEARD: float = 0.65
const OLD: float = 0.6
const HATS: Array[int] = [FigureLook.Headwear.FELT_HAT, FigureLook.Headwear.STRAW_HAT, FigureLook.Headwear.CAP, FigureLook.Headwear.CHAPERON]
const CLOTHS: Array[int] = [FigureLook.Headwear.COIF, FigureLook.Headwear.VEIL, FigureLook.Headwear.KERCHIEF, FigureLook.Headwear.HOOD]
## No hair shows under these.
const COVERING: Array[int] = [FigureLook.Headwear.COIF, FigureLook.Headwear.HOOD, FigureLook.Headwear.VEIL]
const OVER_EARS: Array[StringName] = [&"parted", &"wavy", &"jaw", &"long", &"page"]
## Under a hat the hair is flat from here upwards, metres over the eyes.
const HAT_EDGE: float = 0.048
## Room for hair between the skull and a hat or cloth, metres.
const FLAT: float = 0.004

## Long hair hangs this far off the back, metres.
const OFF_THE_BACK: float = 0.022

static var _made: Dictionary = {}
static var _lock := Mutex.new()


static func face(look: FigureLook) -> FigureFace:
	return FigureParts.face(name_of(look))


static func name_of(look: FigureLook) -> StringName:
	if look.face == &"player" and look.age > OLD:
		return &"old_woman" if look.woman else &"old_man"
	return look.face


static func style_of(look: FigureLook) -> StringName:
	if look.hair_style != &"":
		return look.hair_style
	if look.face == &"player":
		return &"wavy"
	if look.garment == FigureLook.Garment.HABIT:
		return &"ring"
	if look.woman:
		return &"tied"
	if look.hair_length >= LONG_HAIR:
		return &"parted"
	return &"page" if look.hair_length >= BOBBED else &"short"


static func hides_ears(look: FigureLook) -> bool:
	return look.headwear in COVERING or style_of(look) in OVER_EARS


## Hair as it lies on this head under this headwear, or null.
static func hair(look: FigureLook) -> ArrayMesh:
	if look.headwear in COVERING or (look.childlike > 0.5 and look.headwear in CLOTHS):
		return null
	var style: StringName = style_of(look)
	if style == &"":
		return null
	var pressed: int = 1 if look.headwear in HATS else (2 if look.headwear in CLOTHS else 0)
	var key: String = "%s %s %d" % [name_of(look), style, pressed]
	_lock.lock()
	var mesh: ArrayMesh = _made.get(key)
	_lock.unlock()
	if mesh == null:
		mesh = _lay(face(look), style, pressed)
		_lock.lock()
		_made[key] = mesh
		_lock.unlock()
	return mesh


static func _lay(on: FigureFace, style: StringName, pressed: int) -> ArrayMesh:
	var form: Dictionary = FigureParts.shared().hair[style]
	var where: PackedInt32Array = form.where
	var shares: PackedVector3Array = form.shares
	var off: PackedVector3Array = form.off
	var tones: PackedVector3Array = form.tones
	var skull: PackedVector3Array = on.skull
	var size: Vector3 = on.hair_scale
	var points := PackedVector3Array()
	var stuffs := PackedVector2Array()
	var colors := PackedColorArray()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var count: int = off.size()
	points.resize(count)
	stuffs.resize(count)
	colors.resize(count)
	for i: int in count:
		var w: Vector3 = shares[i]
		var p: Vector3 = skull[where[i * 3]] * w.x + skull[where[i * 3 + 1]] * w.y + skull[where[i * 3 + 2]] * w.z + off[i] * size
		if pressed > 0:
			p = _press(p, pressed)
		if style == &"long" and p.z > 0.0:
			p.z += OFF_THE_BACK * smoothstep(1.52, 1.44, p.y)
		points[i] = p
		stuffs[i] = Vector2(BodySketch.Stuff.HAIR, 0.0)
		colors[i] = Color(tones[i].x, tones[i].y, tones[i].z)
		FigureRig.hold(FigureRig.Part.NECKLINE, p, bones, weights)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = form.normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = form.uvs
	arrays[Mesh.ARRAY_TEX_UV2] = stuffs
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = form.order
	var maker := ImporterMesh.new()
	maker.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	maker.generate_lods(60.0, 25.0, [])
	return maker.get_mesh()


## Hair lies flat under a hat (1) or a cloth (2).
static func _press(p: Vector3, how: int) -> Vector3:
	var up: float = p.y - FigureHats.EYES
	var flat: float = smoothstep(HAT_EDGE - 0.022, HAT_EDGE, up) if how == 1 else 1.0
	if flat == 0.0:
		return p
	var size: Vector3 = FigureHats._outline(minf(up, 0.112))
	var room := Vector2(size.x + FLAT, FigureHats._depth(size, p.z) + FLAT)
	var out := Vector2(p.x, p.z)
	var share: float = Vector2(out.x / room.x, out.y / room.y).length()
	if share > 1.0:
		out /= lerpf(1.0, share, flat)
	return Vector3(out.x, minf(p.y, lerpf(p.y, FigureHats.EYES + 0.126, flat)), out.y)
