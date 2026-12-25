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
## What FigureLook.eyes is when nobody changes it.
const PLAYER_EYES := Color(0.105, 0.150, 0.185)
const HATS: Array[int] = [FigureLook.Headwear.FELT_HAT, FigureLook.Headwear.STRAW_HAT, FigureLook.Headwear.CAP, FigureLook.Headwear.CHAPERON, FigureLook.Headwear.PEAKED_CAP, FigureLook.Headwear.KNIT_CAP, FigureLook.Headwear.BOWLER, FigureLook.Headwear.LADY_HAT]
const CLOTHS: Array[int] = [FigureLook.Headwear.COIF, FigureLook.Headwear.VEIL, FigureLook.Headwear.KERCHIEF, FigureLook.Headwear.HOOD, FigureLook.Headwear.HEADSCARF]
## No hair shows under these.
const COVERING: Array[int] = [FigureLook.Headwear.COIF, FigureLook.Headwear.HOOD, FigureLook.Headwear.VEIL]
## Under a hat the hair is flat from here upwards, metres over the eyes.
const HAT_EDGE: float = 0.048
## Room for hair between the skull and a hat or cloth, metres.
const FLAT: float = 0.004

## Long hair hangs this far off the back, metres.
const OFF_THE_BACK: float = 0.022

## Eyes as they are common in Switzerland: blue, grey-blue, grey, green, hazel, light and dark brown.
const EYES: Array[Color] = [Color(0.115, 0.155, 0.190), Color(0.085, 0.118, 0.158), Color(0.170, 0.185, 0.190), Color(0.075, 0.105, 0.062), Color(0.105, 0.120, 0.070),
	Color(0.165, 0.105, 0.036), Color(0.140, 0.072, 0.024), Color(0.090, 0.040, 0.016), Color(0.070, 0.033, 0.016)]

## Most people lie near the middle of each OWN shape, nobody beyond 1. Women get
## less jaw and nose, children less of everything.
const OWN_WOMAN: Dictionary = {&"own_jaw": 0.6, &"own_nose": 0.6, &"own_nostrils": 0.6}
const OWN_CHILD: float = 0.5

## Their large iris is calmer than a real one, and never black.
const PAINTED_EYES := Color(0.62, 0.66, 0.70)
const EYES_LEAST := Color(0.034, 0.026, 0.020)

static var _made: Dictionary = {}
static var _lock := Mutex.new()


static func face(look: FigureLook) -> FigureFace:
	return FigureParts.face(name_of(look))


## People for whom nobody chose a colour of the eyes get their own by their face.
static func eyes(look: FigureLook) -> Color:
	if look.face == &"player" or look.eyes != PLAYER_EYES:
		return look.eyes
	var tint: Color = EYES[absi(hash("%s %.3f" % [look.face, look.hair.r])) % EYES.size()]
	return tint * PAINTED_EYES + EYES_LEAST


## The small differences of this person from others with the same face: the same
## look always gives the same person, whatever he wears. Weights of FigureParts.OWN.
static func own(look: FigureLook) -> Dictionary:
	var result: Dictionary = {}
	if look.face == &"player" or look.own_face == 0.0:
		return result
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s %s %s %.3f" % [look.face, look.hair.to_html(), look.skin.to_html(), look.height])
	for what: StringName in FigureParts.OWN:
		var much: float = rng.randf_range(-0.5, 0.5) + rng.randf_range(-0.5, 0.5)
		much *= OWN_WOMAN.get(what, 1.0) if look.woman else 1.0
		result[what] = much * look.own_face * lerpf(1.0, OWN_CHILD, look.childlike)
	return result


static func name_of(look: FigureLook) -> StringName:
	return StringName(_face_of(look) + "_painted")


static func _face_of(look: FigureLook) -> StringName:
	if look.face == &"player" and look.age > OLD:
		return &"old_woman" if look.woman else &"old_man"
	return look.face


static func style_of(look: FigureLook) -> StringName:
	var style: StringName = _style_of(look)
	return StringName("painted_" + style) if style != &"" else style


static func _style_of(look: FigureLook) -> StringName:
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
	return look.headwear in COVERING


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
		if style == &"painted_long" and p.z > 0.0:
			p.z += OFF_THE_BACK * smoothstep(1.52, 1.44, p.y)
		points[i] = p
		stuffs[i] = Vector2(BodySketch.Stuff.HAIR, form.get("layer", 0.0))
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
