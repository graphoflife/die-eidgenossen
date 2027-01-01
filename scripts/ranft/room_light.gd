class_name RoomLight
extends ReflectionProbe
## Daylight in a small room: a share of what the sky gives outside, plus a
## little that never goes out. RoomHouse does the same for itself.

var room := Vector3(4.0, 2.5, 4.0)
var share: float = 0.45
var glow := Color(0.020, 0.017, 0.013)


func _ready() -> void:
	size = room
	interior = true
	ambient_mode = ReflectionProbe.AMBIENT_COLOR
	intensity = 0.15
	blend_distance = 0.05
	max_distance = 12.0
	# As in RoomHouse: only the light counts, the room is not drawn six times.
	cull_mask = 0


func _process(_delta: float) -> void:
	var environment: Environment = get_world_3d().environment
	if environment != null:
		ambient_color = (environment.ambient_light_color.srgb_to_linear() * environment.ambient_light_energy * share + glow).linear_to_srgb()
