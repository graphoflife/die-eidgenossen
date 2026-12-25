class_name LabBasin
extends Node3D
## A tank of glass on the floor of the lab: deep at the near end, where one looks
## in from the way, and flat at the far end, where one walks in and out. Stairs
## and a walk half a metre above the water run along the right side.

const WIDE: float = 16.0
const LONG: float = 50.0
const LEVEL: float = 6.0
const RIM: float = 6.5
const WALK: float = 2.6
## Metres from the near end: height of the bottom, straight lines between.
const BOTTOM: Array[Vector2] = [Vector2(0, 0), Vector2(22, 0), Vector2(42, 5.0), Vector2(LONG, RIM), Vector2(LONG + 3.0, RIM)]
const GLASS: float = 0.16
const STAIRS_LONG: float = 11.0
const STEPS: int = 32


## Ground for LabShape. at: middle of the near edge, in the lane.
static func ground(at: Vector2) -> LabGround:
	var made := LabGround.new()
	made.area = Rect2(at.x - WIDE * 0.5, at.y - LONG - 3.0, WIDE + WALK, LONG + 3.0)
	made.wet_area = Rect2(at.x - WIDE * 0.5, at.y - LONG, WIDE, LONG)
	made.water = LEVEL
	made.height = func(x: float, z: float) -> float:
		var from_near: float = at.y - z
		if x - at.x < WIDE * 0.5 or from_near > LONG:
			return bottom(from_near)
		return RIM * clampf((from_near - 1.0) / STAIRS_LONG, 0.0, 1.0)
	return made


static func bottom(from_near: float) -> float:
	for i: int in BOTTOM.size() - 1:
		if from_near <= BOTTOM[i + 1].x:
			return lerpf(BOTTOM[i].y, BOTTOM[i + 1].y, clampf(inverse_lerp(BOTTOM[i].x, BOTTOM[i + 1].x, from_near), 0.0, 1.0))
	return BOTTOM[-1].y


## Where one stands beside the water, in the basin.
static func edge() -> Vector3:
	return Vector3(WIDE * 0.5 + WALK * 0.5, RIM + 0.05, -STAIRS_LONG - 3.0)


## May run on another core.
func build() -> void:
	for i: int in range(1, BOTTOM.size() - 1):
		var a: Vector2 = BOTTOM[i]
		var b: Vector2 = BOTTOM[i + 1]
		var right: float = WIDE * 0.5 + (WALK if i == BOTTOM.size() - 2 else 0.0)
		LabParts.wedge(self, -WIDE * 0.5, right, -a.x, a.y, -b.x, b.y)
	_glass(Vector3(0, 0, 0), WIDE + GLASS, 0.0)
	_glass(Vector3(-WIDE * 0.5, 0, -LONG * 0.5 - 1.5), LONG + 3.0, PI * 0.5)
	# The right side: a white wall that carries the walk.
	var from: float = STAIRS_LONG + 1.0
	LabParts.box(self, Vector3((WIDE + WALK) * 0.5, 0, -(from + LONG) * 0.5), Vector3(WALK, RIM, LONG - from))
	LabParts.box(self, Vector3(WIDE * 0.5 + 0.1, 0, -from * 0.5), Vector3(0.2, RIM, from))
	_stairs(from)
	add_child(_water())


## Steps to be seen, a slope to walk on.
func _stairs(from: float) -> void:
	var middle: float = WIDE * 0.5 + WALK * 0.5 + 0.1
	for i: int in STEPS:
		var high: float = RIM * (i + 1.0) / STEPS
		var deep: float = STAIRS_LONG / STEPS
		add_child(LabParts.slab(Vector3(middle, high * 0.5, -1.0 - (i + 0.5) * deep), Vector3(WALK - 0.2, high, deep), LabParts.PLAIN if i % 2 == 0 else LabParts.WHITE))
	LabParts.wedge(self, middle - WALK * 0.5 + 0.1, middle + WALK * 0.5 - 0.1, -1.0, 0.0, -from, RIM, false)


## foot: middle of the lower edge. Tinted where water stands behind it, clear above.
func _glass(foot: Vector3, long: float, turn: float) -> void:
	var body := StaticBody3D.new()
	body.position = foot
	body.rotation.y = turn
	var form := BoxShape3D.new()
	form.size = Vector3(long, RIM + 0.1, GLASS)
	var shape := CollisionShape3D.new()
	shape.shape = form
	shape.position.y = form.size.y * 0.5
	body.add_child(shape)
	for part: Array in [[0.0, LEVEL, Color(0.16, 0.50, 0.58, 0.34)], [LEVEL, form.size.y, Color(0.72, 0.86, 0.90, 0.22)]]:
		var pane := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(long, part[1] - part[0], GLASS)
		pane.mesh = mesh
		pane.position.y = (part[0] + part[1]) * 0.5
		var clear := StandardMaterial3D.new()
		clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		clear.albedo_color = part[2]
		clear.roughness = 0.1
		clear.metallic_specular = 0.6
		pane.material_override = clear
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(pane)
	# A line of metal at the upper edge, and posts every ten metres.
	body.add_child(LabParts.slab(Vector3(0, form.size.y, 0), Vector3(long, 0.07, GLASS + 0.06), LabParts.GREY))
	var posts: int = maxi(roundi(long / 10.0), 1)
	for i: int in posts + 1:
		body.add_child(LabParts.slab(Vector3((float(i) / posts - 0.5) * (long - 0.1), form.size.y * 0.5, 0), Vector3(0.12, form.size.y, GLASS + 0.08), LabParts.GREY))
	add_child(body)


func _water() -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var across: int = int(WIDE)
	var along: int = int(LONG)
	for iz: int in along + 1:
		for ix: int in across + 1:
			var at := Vector3(ix - WIDE * 0.5, LEVEL, -float(iz))
			tool.set_normal(Vector3.UP)
			tool.set_uv(Vector2(at.x, at.z))
			tool.set_uv2(Vector2(LEVEL - bottom(iz), 0.0))
			tool.set_color(Color(0.5, 0.5, 1.0, 0.0))
			tool.add_vertex(at)
	for iz: int in along:
		for ix: int in across:
			var i: int = iz * (across + 1) + ix
			for corner: int in [i, i + across + 1, i + across + 2, i, i + across + 2, i + 1]:
				tool.add_index(corner)
	var made := MeshInstance3D.new()
	made.mesh = tool.commit()
	made.material_override = WaterMaterial.new()
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return made


func _ready() -> void:
	var ripples := WaterRipples.new()
	ripples.material = (get_child(get_child_count() - 1) as MeshInstance3D).material_override
	add_child(ripples)
