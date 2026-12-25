class_name Hermit
extends QuietPerson
## Niklaus von Fluee, very rarely: on a clear afternoon he sits in the sun
## beside the chapel (Woelflin). He says nothing and nobody can speak to him.
## The figure is a stand-in, no portrait. He comes and goes unseen: only while
## nobody looks this way, or from far off.

const LEAVES_WITHIN: float = 26.0
const UNNOTICED_FROM: float = 95.0
## Shares of the sky and rain that let him stay outside.
const MOST_CLOUD: float = 0.45

var _seen := VisibleOnScreenNotifier3D.new()


func _init() -> void:
	trade = &""
	from_hour = 13.4
	until_hour = 17.0
	look = FigureLook.new()
	look.fine = false
	look.armed = false
	look.feather = false
	look.tall_boots = false
	look.slashed_sleeves = false
	look.has_cloak = false
	look.garment = FigureLook.Garment.HABIT
	look.headwear = FigureLook.Headwear.NONE
	look.main_color = Color(0.118, 0.098, 0.078)
	look.second_color = Color(0.150, 0.125, 0.095)
	look.height = 1.03
	look.stoutness = 0.84
	look.stoop = 0.25
	look.face = &"old_man"
	look.age = 0.95
	look.skin = Color(0.400, 0.262, 0.182)
	# Barefoot: shoes and hose in the colour of his skin.
	look.leather = look.skin
	look.hose_left = look.skin
	look.hose_right = look.skin
	look.hair = Color(0.072, 0.058, 0.048)
	look.hair_length = 0.10
	look.hair_style = &"parted"
	look.beard = 0.5


func _ready() -> void:
	super()
	_seen.aabb = AABB(Vector3(-1, 0, -1), Vector3(2, 2, 2))
	add_child(_seen)
	visible = _may_be_here()


func _process(delta: float) -> void:
	super(delta)
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var far: float = camera.global_position.distance_to(global_position)
	if far < UNNOTICED_FROM and _seen.is_on_screen():
		return
	visible = _may_be_here() and far > LEAVES_WITHIN


func _may_be_here() -> bool:
	return Weather.current.cloud_cover < MOST_CLOUD and Season.current != &"winter"
