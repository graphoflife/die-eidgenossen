class_name GearPictures
extends SubViewport
## Pictures of everything in Gear, taken once: all things in rows in one
## small world of their own. region(i) is the part of the picture with thing i.

const CELL: int = 512
## In rows of so many: in one long strip the places on the picture get too coarse.
const IN_ROW: int = 4
## Leaning like something that hangs on a strap, degrees.
const LEANING: float = -32.0
## A dagger fills this share of its cell, the longest thing all of it.
const SMALLEST: float = 0.62
const LONGEST: float = 2.3
## Shafts and blades are drawn thicker than they are, or nobody would see them.
const THICKER: float = 1.9
## The head of a halberd says what it is.
const THICKER_OF: Dictionary[StringName, float] = {&"halberd": 2.7}


func _init() -> void:
	size = Vector2i(IN_ROW, _rows()) * CELL
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_ONCE


func _ready() -> void:
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = _rows()
	camera.position = Vector3((IN_ROW - 1) * 0.5, -(_rows() - 1) * 0.5, 4)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0, 0, 0, 0)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.70, 0.78, 0.92)
	environment.ambient_light_energy = 1.0
	camera.environment = environment
	add_child(camera)
	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees = Vector3(-38, 34, 0)
	lamp.light_color = Color(0.94, 0.97, 1.0)
	lamp.light_energy = 1.5
	add_child(lamp)
	for i: int in Gear.ALL.size():
		var holder := Node3D.new()
		holder.position = Vector3(i % IN_ROW, -floori(i / float(IN_ROW)), 0)
		add_child(holder)
		var thing: Node3D = Gear.model(Gear.ALL[i])
		holder.add_child(thing)
		# The broad side of a blade looks along x.
		thing.rotation = Vector3(0, deg_to_rad(72.0), 0)
		var box: AABB = _box_of(holder, holder)
		if box.size.length() < 0.01:
			continue
		var slim: float = clampf(box.size.y / maxf(maxf(box.size.x, box.size.z), 0.01) / 6.0, 0.0, 1.0)
		var thick: float = lerpf(1.0, THICKER_OF.get(Gear.ALL[i], THICKER), slim)
		var tall: float = lerpf(SMALLEST, 1.0, clampf(box.size.y / LONGEST, 0.0, 1.0)) * 0.94
		holder.rotation_degrees.z = LEANING
		holder.scale = Vector3(thick, 1.0, thick) * tall / maxf(box.size.y, box.size.x * thick)
		holder.position -= holder.basis * box.get_center()


func region(which: int) -> Rect2:
	return Rect2(Vector2(which % IN_ROW, floori(which / float(IN_ROW))) * CELL, Vector2.ONE * CELL)


static func _rows() -> int:
	return ceili(Gear.ALL.size() / float(IN_ROW))


static func _box_of(node: Node, root: Node3D) -> AABB:
	var all := AABB()
	for one: Node in node.find_children("*", "MeshInstance3D", true, false):
		var mesh := one as MeshInstance3D
		var way := Transform3D.IDENTITY
		var up: Node3D = mesh
		while up != root:
			way = up.transform * way
			up = up.get_parent() as Node3D
		var box: AABB = way * mesh.get_aabb()
		all = box if not all.has_surface() else all.merge(box)
	return all
