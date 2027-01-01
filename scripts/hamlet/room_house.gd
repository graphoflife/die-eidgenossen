class_name RoomHouse
extends LogHouse
## A log house with one room to walk into: floor, ceiling, door, its own dim
## light, and no rain or fog inside. The front must face in steps of 90 degrees.

var room_height: float = 2.35
## Solid ground below the floor boards; thin where another room lies below.
var floor_thick: float = 1.23
## Share of the daylight outside that brightens the room everywhere.
var daylight_share: float = 0.42
## What the fire throws back from walls and ceiling, day and night.
var smoky_glow := Color(0.024, 0.020, 0.0165)
## Light of the sky that falls in through each window by day.
var window_light: float = 9.0
var window_reach: float = 7.5

var _probe := ReflectionProbe.new()
var _windows: Array[SpotLight3D] = []


func _init() -> void:
	hollow = true
	smoke = true


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	super()
	_build_shell()
	_add_door()
	_add_room_zone()
	_add_probe()
	_add_window_light()
	_furnish(Vector3(size.x - LOG_SIZE, room_height, size.y - LOG_SIZE))


func _process(_delta: float) -> void:
	var environment: Environment = get_world_3d().environment
	if environment == null:
		return
	var outside: Color = environment.ambient_light_color.srgb_to_linear() * environment.ambient_light_energy
	_probe.ambient_color = (outside * daylight_share + smoky_glow).linear_to_srgb()
	var strength: float = maxf(outside.r, maxf(outside.g, outside.b))
	for lamp: SpotLight3D in _windows:
		lamp.light_energy = window_light * strength * lamp.get_meta(&"share")
		lamp.visible = strength > 0.01
		# Between the blue of the sky and the white of clouds and sunny meadows.
		lamp.light_color = (outside / maxf(strength, 0.001)).lerp(Color.WHITE, 0.65).linear_to_srgb()


## Override: put things into the room. The floor is at base_height.
func _furnish(_room: Vector3) -> void:
	pass


## Floor boards, ceiling with beams, and what bodies stand on.
func _build_shell() -> void:
	var sketch := MeshSketch.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var boards: int = int(size.x / 0.38)
	# Darkness in the gaps between them.
	sketch.box(Vector3(0, base_height - 0.01, 0), Vector3(size.x, 0.04, size.y), BuildingParts.DARK * 0.4)
	for i: int in boards:
		var x: float = ((i + 0.5) / boards - 0.5) * size.x
		sketch.box(Vector3(x, base_height + 0.01, 0), Vector3(size.x / boards - 0.012, 0.05, size.y), BuildingParts.shade(BuildingParts.PLANK * 0.75, rng, 0.2))
		sketch.box(Vector3(x, base_height + room_height + 0.05, 0), Vector3(size.x / boards, 0.1, size.y), BuildingParts.shade(BuildingParts.DARK, rng, 0.2))
	var beams: int = int(size.y / 1.7)
	for i: int in beams:
		sketch.box(Vector3(0, base_height + room_height - 0.08, (i - (beams - 1) * 0.5) * size.y / beams), Vector3(size.x, 0.2, 0.2), BuildingParts.shade(BuildingParts.DARK, rng, 0.2))
	BuildingParts.add_mesh(self, sketch)
	var above: float = maxf(wall_height - room_height, 0.6)
	var body := StaticBody3D.new()
	BuildingParts.add_box(body, Vector3(0, base_height + 0.03 - floor_thick * 0.5, 0), Vector3(size.x, floor_thick, size.y))
	BuildingParts.add_box(body, Vector3(0, base_height + room_height + above * 0.5, 0), Vector3(size.x, above, size.y))
	add_child(body)


func _add_door() -> void:
	for opening: Dictionary in openings:
		if opening.kind != "door":
			continue
		var door := SwingDoor.new()
		door.width = opening.width
		door.height = opening.height
		door.position = Vector3(opening.at + opening.width * 0.5, base_height + 0.03, size.y * 0.5 - 0.05)
		add_child(door)


func _add_room_zone() -> void:
	var zone := RoomZone.new()
	zone.name = "Room"
	zone.size = Vector3(size.x, room_height, size.y)
	zone.position = Vector3(0, base_height + room_height * 0.5, 0)
	add_child(zone)


## A window lets in a broad, soft beam that ends in the room.
func _add_window_light() -> void:
	# One light for all windows of a wall; more would cost too much.
	for side: Wall in Wall.values():
		var middle: float = 0.0
		var glass: float = 0.0
		var high: float = 0.0
		for opening: Dictionary in openings:
			if opening.kind == "window" and opening.side == side:
				var part: float = opening.width * opening.height
				glass += part
				middle += part * float(opening.at)
				high = opening.bottom + opening.height * 0.75
		if glass <= 0.0:
			continue
		var lamp := SpotLight3D.new()
		var out: Vector3 = _outward(side)
		lamp.position = _wall_center(side) + _along(side) * middle / glass + Vector3.UP * (base_height + high) - out * 0.22
		lamp.basis = Basis.looking_at(-out + Vector3.DOWN * 0.36)
		lamp.spot_range = window_reach
		# Narrow enough not to graze the logs of its own wall.
		lamp.spot_angle = 64.0
		lamp.spot_angle_attenuation = 0.6
		lamp.spot_attenuation = 0.9
		lamp.light_specular = 0.3
		lamp.light_volumetric_fog_energy = 0.0
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 14.0
		lamp.distance_fade_length = 5.0
		lamp.set_meta(&"share", minf(glass / 0.5, 1.7))
		add_child(lamp)
		_windows.append(lamp)


## Replaces the open sky's ambient light inside the room.
func _add_probe() -> void:
	_probe.size = Vector3(size.x + 0.1, room_height + 0.12, size.y + 0.1)
	_probe.position = Vector3(0, base_height + room_height * 0.5, 0)
	_probe.interior = true
	_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	_probe.intensity = 0.15
	_probe.blend_distance = 0.05
	_probe.max_distance = 15.0
	# It is here for its light. To draw the room from six sides too, for a faint shine on the pots, stopped the
	# picture for 70 ms as soon as the house was seen, however far away.
	_probe.cull_mask = 0
	add_child(_probe)
