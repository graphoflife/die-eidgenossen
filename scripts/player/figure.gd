class_name Figure
extends Node3D
## A person of about 1478, built in code. `look` says what they look like,
## FigureMotion moves them. Used by the player, the townspeople and later by
## story characters: set `look`, add to the tree, then set `motion` values.
## `motion.feet.touched` tells of every foot that touches the ground.

@export var look: FigureLook
## Off for crowds: their owner calls animate() when it is needed.
@export var animate_itself: bool = true
## Share of the wind that reaches the figure, 0 in a closed room.
@export var exposed: float = 1.0
@export var motion_seed: int = 1

## Share of the full number of corners, for the main character and for everybody else.
const DETAIL_FINE: float = 0.90
const DETAIL: float = 0.56
## A woman's head sits lower over her narrower neck, metres.
const NECK_DROP_WOMAN: float = 0.050
const NECK_DROP_MAN: float = 0.024
## Children have short necks.
const NECK_DROP_CHILD: float = 0.036
## How much a skirt follows the legs under a doublet, as in FigureMotion.
const USUAL_SKIRT := Vector2(0.35, 0.35)
const DRESS_SLACK: float = 0.08

## Struck by somebody. The body answers by itself, see FigureBlow.
signal struck(hit: Hit)

var motion: FigureMotion
## Stagger, fall, anger: null until the first blow.
var blow: FigureBlow

var _bones: Skeleton3D
var _chest: BoneAttachment3D
var _body: MeshInstance3D
var _head: MeshInstance3D
var _hair: MeshInstance3D
## Null for short hair.
var _swing: HairSwing
var _beard: MeshInstance3D
var _far_head: MeshInstance3D
var _cloak: Cloak
## Its hood and brooch.
var _cloak_top: MeshInstance3D
## Clothes only for the cold months, and only without them.
var _winter: MeshInstance3D
var _shared_skin: Skin
var _facing: float = 0.0
var _snowed: float = 0.0
## Drawn beforehand in a thread, see draw().
var _drawn: ArrayMesh
var _hair_drawn: ArrayMesh

static var _material: ShaderMaterial
static var _skin: ShaderMaterial
static var _hairs: ShaderMaterial
static var _trims: ShaderMaterial
## Figures may be built on several cores at once.
static var _lock := Mutex.new()


func _ready() -> void:
	Ahead.finish(self)
	_facing = global_rotation.y
	set_process(animate_itself)
	add_to_group(Hit.GROUP)


## People can be hit without a body of their own, see Hit.
func hit_spots(at: Vector3, reach: float) -> Array[HitSpot]:
	# The body itself: whoever walks or flees leaves the place of the figure behind.
	if _bones.global_position.distance_squared_to(at) > (reach + 2.5) * (reach + 2.5) or not is_visible_in_tree() or get_parent() is Player:
		return []
	return [HitSpot.make(self, _bones.global_position, 0.27, 1.72 * look.height)]


## An owner with a method figure_hit(hit) decides instead.
func take_hit(hit: Hit) -> StringName:
	var made_of: StringName = &""
	if get_parent().has_method(&"figure_hit"):
		made_of = get_parent().call(&"figure_hit", hit)
	else:
		made_of = be_struck(hit)
	struck.emit(hit)
	return made_of


func be_struck(hit: Hit) -> StringName:
	wake()
	return blow.take(hit)


## Whoever has a will of his own can run away or fight.
func wake() -> FigureWill:
	if blow == null:
		blow = FigureBlow.new(self, _bones)
	return blow.will


## Something can hang here that moves with the body: an arrow, a stain.
func chest() -> Node3D:
	if _chest == null:
		_chest = BoneAttachment3D.new()
		_bones.add_child(_chest)
		_chest.bone_idx = FigureRig.CHEST
	return _chest


## At once, not as slowly as snow melts.
func brush_off_snow() -> void:
	_snowed = 0.0


## Falls and lies there until blow.get_well().
func knock_down(way: Vector3) -> void:
	wake()
	blow.fall(way)


func build_ahead() -> void:
	if look == null:
		look = OwnPerson.look() if get_parent() is Player else FigureLook.new()
	_build()
	motion = FigureMotion.new(_bones, motion_seed)
	_tell_motion()
	motion.settle()
	motion.advance(0.0)
	FigureJoints.follow(_bones)
	Ahead.listen(Season.changed, _dress_for)
	_dress_for(Season.current)


## Another look for a living figure: the bones, the movement and whatever hangs on them
## stay. like: a figure that already shows this look lends its meshes.
func wear(new_look: FigureLook, like: Figure = null) -> void:
	for part: Node in [_body, _head, _hair, _beard, _far_head, _cloak, _cloak_top, _winter]:
		if part != null:
			part.free()
	_hair = null
	_swing = null
	_beard = null
	_far_head = null
	_cloak = null
	_cloak_top = null
	_winter = null
	look = new_look
	_drawn = like._drawn if like != null else null
	_hair_drawn = like._hair_drawn if like != null else null
	_put_on()
	# The first child is the body for whoever dresses over it, see SkiOutfit.
	_bones.move_child(_body, 0)
	_tell_motion()
	_dress_for(Season.current)
	motion.advance(0.0)
	FigureJoints.follow(_bones)


func _tell_motion() -> void:
	motion.stoop = look.stoop
	motion.neck_drop = (NECK_DROP_WOMAN if look.woman else NECK_DROP_MAN) + NECK_DROP_CHILD * look.childlike
	motion.long_skirt = look.has_long_skirt()
	if look.garment != FigureLook.Garment.DOUBLET:
		motion.skirt_share = Vector2(0.5, 0.75)
	else:
		motion.skirt_share = USUAL_SKIRT
	motion.skirt_slack = DRESS_SLACK if look.has_knee_skirt() else 0.0
	for hem: int in range(FigureRig.HEM_L, FigureRig.HEM_BR + 1):  # nothing left of the skirt worn before
		_bones.set_bone_pose_rotation(hem, Quaternion.IDENTITY)
		_bones.set_bone_pose_position(hem, FigureRig.offset(hem))
	motion.carries = look.carries
	motion.has_sword = look.armed
	motion.has_cape = look.cape
	motion.arm_in = FigureBuild.ARM_IN_WOMAN if look.woman else 0.0
	motion.stance.choose(look.armed, look.has_long_skirt(), look.carries == FigureLook.Carries.NOTHING or look.carries == FigureLook.Carries.BACK_BASKET)
	motion.has_hat = look.headwear == FigureLook.Headwear.FELT_HAT or look.headwear == FigureLook.Headwear.STRAW_HAT
	if _cloak == null:
		motion.has_cloak = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and motion != null:
		motion.let_go()


func _process(delta: float) -> void:
	animate(delta)


func animate(delta: float) -> void:
	var facing: float = global_rotation.y
	motion.turning = lerpf(motion.turning, angle_difference(_facing, facing) / maxf(delta, 0.001), 1.0 - exp(-10.0 * delta))
	_facing = facing
	var wind := Vector3(Weather.wind.x, 0, Weather.wind.y) * exposed
	var local: Vector3 = wind.rotated(Vector3.UP, -facing)
	motion.wind = Vector2(local.x, local.z)
	if blow != null:
		blow.before(delta)
	motion.advance(delta)
	if blow != null:
		blow.after()
	FigureJoints.follow(_bones)
	_snowed = lerpf(_snowed, smoothstep(0.1, 0.6, Weather.snowfall_at(global_position.y) * exposed) * 0.85, 1.0 - exp(-0.25 * delta))
	_body.set_instance_shader_parameter(&"snowed", _snowed)
	if _head.visible and not motion.simple:
		_show_face()
		if _swing != null:
			_swing.advance(_bones, _hair, delta)
		_shade_face()
	if _cloak != null and _cloak.visible:
		_cloak.wind = wind
		_cloak.swims = motion.act == &"swim"
		_cloak.floor_height = 0.0 if motion.act in FigureActs.ON_GROUND else -100.0
		_cloak.set_instance_shader_parameter(&"snowed", _snowed)
		_cloak.advance(delta)


## Smiling eyes stay open: so much of the shade of closed lids falls on them.
const SMILE_SHADE: float = 0.10
## A mouth that is open less than x stays closed, from y on it opens fully: a tiny gap would show specks of teeth.
const LIPS_MEET := Vector2(0.09, 0.20)
## Tone of hair on the skin under a beard; over 1 = grown, see head.gdshader.
const UNDER_BEARD: float = 2.0


func _show_face() -> void:
	for part: MeshInstance3D in [_head, _beard]:
		if part != null:
			part.set(&"blend_shapes/blink", motion.blink)
			part.set(&"blend_shapes/open", motion.mouth_open * smoothstep(LIPS_MEET.x, LIPS_MEET.y, motion.mouth_open))
			part.set(&"blend_shapes/smile", motion.smile)
			part.set(&"blend_shapes/frown", motion.frown)
			part.set(&"blend_shapes/raise", motion.raised)
			part.set(&"blend_shapes/sad", motion.sad)
			part.set(&"blend_shapes/joy", motion.joy)
			part.set(&"blend_shapes/doubt", motion.doubt)
	var eyes: Vector2 = motion.eye_turn()
	_head.set_instance_shader_parameter(&"gaze", Vector4(eyes.x, eyes.y, maxf(motion.blink, motion.joy * SMILE_SHADE), smoothstep(6.0, -6.0, DayClock.sun_height())))


## Tells the skin where the brim of the hat is.
func _shade_face() -> void:
	if not motion.has_hat:
		return
	var hat: Transform3D = Smooth.seen(_bones) * _bones.get_bone_global_pose(FigureRig.HAT)
	var middle: Vector3 = hat * Vector3(0, 0.0, -0.014)
	for part: MeshInstance3D in [_head, _hair, _beard]:
		if part != null:
			part.set_instance_shader_parameter(&"brim", Vector4(middle.x, middle.y, middle.z, 0.222 * look.height * FigureBuild.head(look)))
			part.set_instance_shader_parameter(&"brim_up", hat.basis.y.normalized())


## Seen from afar a plain head and simple movements are enough.
func set_near(near: bool, head_shadow: bool = true) -> void:
	if _far_head == null:
		return
	_head.visible = near
	if _beard != null:
		_beard.visible = near
	# The plain head throws the shadow for both: locks of hair are expensive there.
	_far_head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if near else (GeometryInstance3D.SHADOW_CASTING_SETTING_ON if head_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


## Dirt on skin and clothes, 0-1. Blood: see Blood.
func soil(much: float) -> void:
	for part: MeshInstance3D in [_body, _head, _far_head]:
		if part != null:
			part.set_instance_shader_parameter(&"dirt", clampf(much, 0.0, 1.0))


## Shows a feeling, see FigureFeeling.LOOKS: &"calm", &"listening", &"glad",
## &"laughing", &"angry", &"sad", &"surprised", &"afraid", &"worried", &"doubtful",
## &"pain", &"tired", &"exhausted", &"dead" (eyes shut, face stands still). strength: 0-1, annoyed and furious are the same face.
## seconds: then the face goes back to what it showed before; 0 = until the next call.
func feel(what: StringName, strength: float = 1.0, seconds: float = 0.0) -> void:
	motion.feeling.show(what, strength, seconds)


## On a bench or in a boat. Heights are metres over the figure's own origin.
func sit(seat_height: float = 0.50, floor_height: float = 0.0) -> void:
	motion.sitting = true
	motion.seat_height = seat_height / look.height
	motion.seat_floor = floor_height / look.height
	motion.slope = Vector2.ZERO
	motion.velocity = Vector3.ZERO
	motion.airborne = false
	motion.water = 0.0


func stand() -> void:
	motion.sitting = false
	motion.handles = []
	motion.settle()


## After a jump to another place.
func settle() -> void:
	_facing = Ahead.placed(self).basis.get_euler().y
	motion.turning = 0.0
	motion.settle()
	motion.advance(0.0)
	FigureJoints.follow(_bones)
	if _cloak != null:
		_cloak.reset()


## Everything that needs no scene; crowds call it in threads before _ready().
func draw() -> void:
	var sketch := BodySketch.new()
	sketch.detail = DETAIL_FINE if look.fine else DETAIL
	_tailor(sketch).build()
	FigureHats.new(look, sketch).build()
	FigureGear.new(look, sketch).build()
	_drawn = sketch.commit(not look.fine)
	_hair_drawn = FigureHead.hair(look)


func _tailor(sketch: BodySketch) -> FigureClothes:
	if look.is_today():
		return FigureClothesOutdoor.new(look, sketch) if look.is_outdoor() else FigureClothesToday.new(look, sketch)
	return FigureClothes1890.new(look, sketch) if look.is_late() else FigureClothes.new(look, sketch)


func _build() -> void:
	_make_materials()
	_bones = FigureRig.make_skeleton()
	add_child(_bones)
	_put_on()


func _put_on() -> void:
	_bones.scale = Vector3(lerpf(1.0, look.height, 0.75), look.height, lerpf(1.0, look.height, 0.75))
	FigureBuild.shape(_bones, look)
	if _drawn == null:
		draw()
	_body = _hang_up(_drawn, _material)
	_body.set_instance_shader_parameter(&"age", look.age)
	var face: FigureFace = FigureHead.face(look)
	_head = _hang_up(face.near, null)
	_head.set_surface_override_material(0, _skin)
	_head.set_surface_override_material(1, _trims)
	_color_head(_head)
	_make_own(_head)
	if _hair_drawn != null:
		_hair = _hang_up(_hair_drawn, _hairs)
		# Its shadow on the face would be a grid of dots.
		_hair.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_color_head(_hair)
		_swing = HairSwing.new() if FigureHead.swings(look) else null
	var beard: ArrayMesh = face.beards.get(FigureHead.beard_of(look))
	if beard != null:
		_beard = _hang_up(beard, _hairs)
		_beard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_color_head(_beard)
		var tone: Color = FigureHead.beard_tone(look)
		_beard.set_instance_shader_parameter(&"hair_color", Vector3(tone.r, tone.g, tone.b))
		_make_own(_beard)
	if not look.fine:
		_far_head = _hang_up(face.far, _skin)
		_color_head(_far_head)
		_head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_far_head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	if look.fine and not look.cape and look.has_cloak and not look.is_late():
		_cloak = Cloak.new(_bones, look)
		add_child(_cloak)
		_cloak_top = _hang_up(Cloak.draw_top(look).commit(false), _material)


static func _make_materials() -> void:
	_lock.lock()
	if _material == null:
		_skin = _paint(preload("res://shaders/head.gdshader"), {&"noise_tex": NoiseTextures.soft(), &"skins": preload("res://assets/people/skins.webp")})
		_hairs = _paint(preload("res://shaders/hair_soft.gdshader"), {&"noise_tex": NoiseTextures.soft(), &"strands": preload("res://assets/people/hair.webp")})
		_trims = _paint(preload("res://shaders/trim.gdshader"), {&"strands": preload("res://assets/people/hair.webp")})
		_material = _paint(preload("res://shaders/figure.gdshader"), {&"noise_tex": NoiseTextures.soft()})
	_lock.unlock()


static func _paint(shader: Shader, values: Dictionary) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = shader
	for id: StringName in values:
		made.set_shader_parameter(id, values[id])
	return made


func _hang_up(mesh: ArrayMesh, material: ShaderMaterial) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	_bones.add_child(part)
	# One for all parts, or the bones would travel to the graphics card once for each.
	if _shared_skin == null:
		_shared_skin = _bones.create_skin_from_rest_transforms()
	part.skin = _shared_skin
	part.skeleton = part.get_path_to(_bones)
	return part


## Nose, jaw, mouth and brows of this very person.
func _make_own(part: MeshInstance3D) -> void:
	var own: Dictionary = FigureHead.own(look)
	for what: StringName in own:
		part.set("blend_shapes/" + what, own[what])


func _color_head(head: MeshInstance3D) -> void:
	head.set_instance_shader_parameter(&"skin_color", Vector3(look.skin.r, look.skin.g, look.skin.b))
	head.set_instance_shader_parameter(&"hair_color", Vector3(look.hair.r, look.hair.g, look.hair.b))
	var eyes: Color = FigureHead.eyes(look)
	if look.headwear in FigureHead.CAPS:
		head.set_instance_shader_parameter(&"brim", Vector4(0.0, 0.0, 0.0, -1.0))
	head.set_instance_shader_parameter(&"eye_color", Vector3(eyes.r, eyes.g, eyes.b))
	var beard: StringName = FigureHead.beard_of(look)
	# Under a beard round the jaw the skin has a soft tone of it.
	var shaved: float = 0.0 if look.woman or look.childlike > 0.3 else (UNDER_BEARD if beard in [&"short", &"full", &"long"] else look.stubble)
	var cut: StringName = FigureHead.cut_of(look)
	head.set_instance_shader_parameter(&"traits", Vector4(look.age, shaved, -2.0 if cut == &"rim" or look.headwear in FigureHead.OPEN_CLOTHS else -1.0 if cut == &"ring" else look.freckles, look.ruddy * (-1.0 if FigureHead.hides_ears(look) else 1.0)))


## Fur around the neck in winter; the cloak stays at home in summer.
func _dress_for(season: StringName) -> void:
	if _cloak != null:
		_cloak.visible = season != &"summer"
		_cloak_top.visible = _cloak.visible
		motion.has_cloak = _cloak.visible
		if _cloak.visible and is_inside_tree():
			_cloak.reset()
	if season == &"winter" and _winter == null and not look.is_late() and look.headwear != FigureLook.Headwear.HOOD and look.headwear != FigureLook.Headwear.VEIL:
		var sketch := BodySketch.new()
		sketch.detail = 1.0 if look.fine else 0.5
		FigureClothes.new(look, sketch).build_winter_collar()
		_winter = _hang_up(sketch.commit(not look.fine), _material)
	if _winter != null:
		_winter.visible = season == &"winter"
