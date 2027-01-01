class_name Plank
extends Carried
## A long, wide plank, carried on its edge under the arm. Near a PlankGap the button for
## using things lays it across; in the way FREE it can be laid wherever it finds
## support, as a bridge or a ramp, see PlankSpot. Whoever loses it in water or a deep place finds it
## again where it lay at first: a way must never be lost.

const LONG: float = 7.4
const WIDE: float = 0.74
const THICK: float = 0.09
## Two ways to compare, kept in PlayWays: only where a gap waits, or anywhere.
const LEVEL: StringName = &"plank"
const GAPS: StringName = &"gaps"
const FREE: StringName = &"free"
## Falling deeper than this it goes back, metres.
const LOST_BELOW: float = 5.0
## Name in Options.known_hints: somebody knows how to put it down.
const KNOWN: String = "plank"

var long: float = LONG

var _home: Transform3D
## Shows where it would lie.
var _shade: MeshInstance3D


func _init(how_long: float = LONG) -> void:
	title = "plank"
	long = how_long
	weight = 1.2 * long / LONG


func _ready() -> void:
	super()
	_home = global_transform
	var sketch := MeshSketch.new()
	draw(sketch, Vector3.UP * THICK * 0.5, Basis.IDENTITY, long)
	BuildingParts.add_mesh(self, sketch)


## Lies along -z.
static func draw(sketch: MeshSketch, middle: Vector3, turned: Basis, how_long: float = LONG) -> void:
	sketch.box(middle, Vector3(WIDE, THICK, how_long), BuildingParts.CUT_WOOD, turned)
	# Two battens hold the boards together.
	for z: float in [-0.35 * how_long, 0.35 * how_long]:
		sketch.box(middle + turned * Vector3(0, -THICK * 0.75, z), Vector3(WIDE * 0.92, THICK * 0.6, 0.14), BuildingParts.PLANK, turned)


## A word until it has been done once; at a gap the offer says enough.
func _taken() -> void:
	if not Options.known_hints.has(KNOWN):
		Prompt.hints([[&"use", "put the plank down"]], 7.0)


func _learned() -> void:
	Prompt.end_hints()
	if not Options.known_hints.has(KNOWN):
		var known: PackedStringArray = Options.known_hints.duplicate()
		known.append(KNOWN)
		Options.keep(&"known_hints", known)


func grip() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0.16, 0.0, 0.21 * long))


func place_in_hand(side: float, raised: float) -> Transform3D:
	# From behind one sees only the narrow edge, and little of it reaches back to the eye.
	return Transform3D(Basis(Vector3.RIGHT, 0.04) * Basis(Vector3.BACK, side * 1.35), Vector3(side * 0.40, 0.92 - 0.15 * raised, -0.264 * long))


## On the left it does not stand before the eye of the camera.
func best_hand() -> int:
	return 0


func carried(_delta: float) -> void:
	hands.player.get_node(^"CameraRig").call(&"show_left")


func shows_button() -> bool:
	return false


func footprint() -> float:
	return 0.15 * long


func can_ride() -> bool:
	return false


func jolt() -> bool:
	return false


func works_itself() -> bool:
	return true


func work(_delta: float) -> void:
	var hand: int = hands.things.find(self)
	var gap: PlankGap = PlankGap.nearest(hands.player.global_position)
	if gap != null and gap.fits(long):
		_hide_shade()
		Prompt.offer("Lay the plank across", &"interact", gap.near_end(hands.player.global_position) + Vector3.UP * 0.4)
		if Input.is_action_just_pressed(&"interact"):
			var from: Transform3D = global_transform
			_learned()
			hands.hand_over(hand)
			be_gone()
			gap.lay(from, long)
			return
	elif PlayWays.of(LEVEL, GAPS) == FREE:
		if _lay_free(hand):
			return
	else:
		_hide_shade()
	if Input.is_action_just_pressed(&"use") and not Reading.takes(&"use") or Input.is_action_just_pressed(&"aim"):
		_learned()
		hands.put_down(hand)


## True = it lies there now.
func _lay_free(hand: int) -> bool:
	var body: Node3D = hands.player.get_node(^"Body")
	var spot: PlankSpot = PlankSpot.find(hands.player, -body.global_basis.z, long)
	if spot == null:
		_hide_shade()
		return false
	if _shade == null:
		_shade = MeshInstance3D.new()
		_shade.mesh = BoxMesh.new()
		(_shade.mesh as BoxMesh).size = Vector3(WIDE, THICK, long)
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.albedo_color = Color(ThrowArc.COLOR, 0.45)
		_shade.material_override = paint
		_shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_shade.top_level = true
		add_child(_shade)
	_shade.visible = true
	_shade.global_transform = spot.place.translated_local(Vector3.UP * THICK * 0.5)
	Prompt.offer("Lay the plank down here", &"interact", spot.place.origin + Vector3.UP * 0.4)
	if not Input.is_action_just_pressed(&"interact"):
		return false
	var from: Transform3D = global_transform
	hands.hand_over(hand)
	LaidPlank.lay(get_parent(), from, spot.place, long)
	be_gone()
	queue_free()
	return true


func _hide_shade() -> void:
	if _shade != null:
		_shade.visible = false


func _put_down() -> void:
	_hide_shade()


func _let_go() -> void:
	_hide_shade()


func _land(_speed: float, on_water: bool) -> void:
	if on_water or global_position.y < _home.origin.y - LOST_BELOW:
		stand_at(_home)
		return
	global_basis = Basis(Vector3.UP, global_rotation.y)
	rest_here()
	SkillSounds.play(self, &"land_wood", global_position, -2.0, 0.8)
