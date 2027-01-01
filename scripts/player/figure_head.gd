class_name FigureHead
extends RefCounted
## Finds the face of a person and lays hair on the skull. Faces and hair come
## from assets/people; the same hair on the same head is made only once.

## Hair that reaches lower than this, metres, is long; than that, bobbed.
const LONG_HAIR: float = 0.09
const BOBBED: float = 0.045
## From this value of FigureLook.beard on it is grown, not a shadow.
const GROWN: float = 0.2
## From here on it is full, from there on long.
const FULL_BEARD: float = 0.65
const LONG_BEARD: float = 0.95
const OLD: float = 0.6
## What FigureLook.eyes is when nobody changes it.
const PLAYER_EYES := Color(0.105, 0.150, 0.185)
const HATS: Array[int] = [FigureLook.Headwear.FELT_HAT, FigureLook.Headwear.STRAW_HAT, FigureLook.Headwear.CAP, FigureLook.Headwear.CHAPERON, FigureLook.Headwear.PEAKED_CAP, FigureLook.Headwear.KNIT_CAP, FigureLook.Headwear.BOWLER, FigureLook.Headwear.LADY_HAT, FigureLook.Headwear.BALL_CAP, FigureLook.Headwear.IRON_HAT, FigureLook.Headwear.FLAT_HAT, FigureLook.Headwear.RAIN_HAT]
const CLOTHS: Array[int] = [FigureLook.Headwear.COIF, FigureLook.Headwear.VEIL, FigureLook.Headwear.KERCHIEF, FigureLook.Headwear.HOOD, FigureLook.Headwear.HEADSCARF]
## No hair shows under these.
const COVERING: Array[int] = [FigureLook.Headwear.COIF, FigureLook.Headwear.HOOD, FigureLook.Headwear.VEIL, FigureLook.Headwear.SKI_HELMET, FigureLook.Headwear.ROLL_VEIL]
## Of these the ones that leave the temples free: no tone of hair on the skin there.
const OPEN_CLOTHS: Array[int] = [FigureLook.Headwear.VEIL, FigureLook.Headwear.ROLL_VEIL]
## Hair that lies over the ears: they would show through it.
const OVER_THE_EARS: Array[StringName] = [&"page", &"parted", &"shaggy", &"bob", &"shoulder", &"loose", &"long_waves", &"water_waves", &"over_ears"]
## Hair that hangs over the neck or lower.
const SWINGING: Array[StringName] = [&"parted", &"shaggy", &"shoulder", &"loose", &"long_waves", &"one_plait", &"two_plaits", &"tail", &"queue"]
## Cuts that had another name before, in stories and in what a player has kept.
const OLD_NAMES: Dictionary[StringName, StringName] = {&"short": &"swept", &"wavy": &"jaw", &"long": &"shoulder", &"tied": &"knot"}
## Sit close to the head: their shadow on the face would be nothing but grains.
const CAPS: Array[int] = [FigureLook.Headwear.CAP, FigureLook.Headwear.CHAPERON, FigureLook.Headwear.PEAKED_CAP, FigureLook.Headwear.KNIT_CAP, FigureLook.Headwear.BOWLER, FigureLook.Headwear.LADY_HAT, FigureLook.Headwear.BALL_CAP, FigureLook.Headwear.IRON_HAT, FigureLook.Headwear.FLAT_HAT, FigureLook.Headwear.RAIN_HAT]
## Under a hat the hair is flat from here upwards, metres over the eyes.
const HAT_EDGE: float = 0.048
## So far below that it begins, metres; thick curls need more, or they stand out like a brim.
const HAT_SOFT: float = 0.022
const HAT_SOFT_THICK: float = 0.110
const THICK: Array[StringName] = [&"painted_curls", &"painted_afro"]
## Room for hair between the skull and a hat or cloth, metres.
const FLAT: float = 0.004

## Hair swings from so far under the eyes on, and most of all so far below that, metres. Alpha of the colour tells the shader, 1 = still.
const HANGS: float = 0.06
const HANGING: float = 0.24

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

## How a beard differs from the hair of the head: coloured hair and grey hair.
const BEARD_TONE := Color(0.58, 0.54, 0.50)
const GREY_BEARD := Color(0.82, 0.82, 0.82)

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


## A beard is darker than the hair of the head, or fair and light brown ones have the colour of the skin.
## Grey and white ones, with little colour in them, stay lighter.
static func beard_tone(look: FigureLook) -> Color:
	var least: float = minf(minf(look.hair.r, look.hair.g), look.hair.b)
	var most: float = maxf(maxf(look.hair.r, look.hair.g), maxf(look.hair.b, 0.001))
	return look.hair * BEARD_TONE.lerp(GREY_BEARD, smoothstep(0.66, 0.86, least / most))


static func style_of(look: FigureLook) -> StringName:
	return StringName("painted_" + cut_of(look))


## The cut this person wears, by the name of tools/people/hair_styles.py.
static func cut_of(look: FigureLook) -> StringName:
	var cut: StringName = _cut_of(look)
	return OLD_NAMES.get(cut, cut)


## moustache, goatee, short, full, long, or empty for none.
static func beard_of(look: FigureLook) -> StringName:
	if look.woman or look.childlike > 0.5:
		return &""
	if look.beard_style != &"":
		return look.beard_style
	if look.beard > GROWN:
		return &"long" if look.beard >= LONG_BEARD else (&"full" if look.beard > FULL_BEARD else &"short")
	return &"moustache" if look.moustache else &""


static func _cut_of(look: FigureLook) -> StringName:
	if look.hair_style != &"":
		return look.hair_style
	if look.face == &"player":
		return &"jaw"
	if look.garment == FigureLook.Garment.HABIT:
		return &"ring"
	if look.woman:
		return &"knot"
	if look.hair_length >= LONG_HAIR:
		return &"parted"
	return &"page" if look.hair_length >= BOBBED else &"swept"


static func hides_ears(look: FigureLook) -> bool:
	if look.headwear in OPEN_CLOTHS:
		return false
	return cut_of(look) in OVER_THE_EARS or look.headwear in COVERING


## Long enough to swing.
static func swings(look: FigureLook) -> bool:
	return cut_of(look) in SWINGING


## Hair as it lies on this head under this headwear, or null.
static func hair(look: FigureLook) -> ArrayMesh:
	if look.headwear in COVERING or (look.childlike > 0.5 and look.headwear in CLOTHS):
		return null
	var style: StringName = style_of(look)
	var pressed: int = 1 if look.headwear in HATS else (2 if look.headwear in CLOTHS else 0)
	if pressed == 1 and style == &"painted_rim":
		style = &"painted_buzz"  # nobody sees that he is bald, and its thin rim would flicker on the skin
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
			p = _press(p, pressed, HAT_SOFT_THICK if style in THICK else HAT_SOFT)
		p.z += OFF_THE_BACK * smoothstep(1.52, 1.44, p.y) * smoothstep(0.0, 0.05, p.z)
		points[i] = p
		stuffs[i] = Vector2(BodySketch.Stuff.HAIR, form.get("layer", 0.0))
		colors[i] = Color(tones[i].x, tones[i].y, tones[i].z, 1.0 - clampf((FigureHats.EYES - HANGS - p.y) / HANGING, 0.0, 1.0))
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
static func _press(p: Vector3, how: int, soft: float) -> Vector3:
	var up: float = p.y - FigureHats.EYES
	var flat: float = smoothstep(HAT_EDGE - soft, HAT_EDGE - 0.25 * (soft - HAT_SOFT), up) if how == 1 else 1.0
	if flat == 0.0:
		return p
	var size: Vector3 = FigureHats._outline(minf(up, 0.112))
	var room := Vector2(size.x + FLAT, FigureHats._depth(size, p.z) + FLAT)
	var out := Vector2(p.x, p.z)
	var share: float = Vector2(out.x / room.x, out.y / room.y).length()
	if share > 1.0:
		out /= lerpf(1.0, share, flat)
	return Vector3(out.x, minf(p.y, lerpf(p.y, FigureHats.EYES + 0.126, flat)), out.y)
