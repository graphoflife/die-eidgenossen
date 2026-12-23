class_name LifeCrowd
extends MultiMeshInstance3D
## Draws all animals of one look and one level of detail together. The filled
## places always lie side by side; who leaves is replaced by the last one.

## How far an animal may move until the bounds are measured again, metres.
const ROOM: float = 5.0

var members: Array[Animal] = []

## The same animals once more, drawn simply and only into the shadows: the
## fine mesh there would cost several times its picture.
var _shade: MultiMeshInstance3D


## shadow_mesh: casts the shadow; null = no shadow.
func _init(mesh: Mesh, material: Material, most: int, shadow_mesh: Mesh) -> void:
	multimesh = _make(mesh, most)
	material_override = material
	visible = false
	cast_shadow = SHADOW_CASTING_SETTING_ON if shadow_mesh == mesh else SHADOW_CASTING_SETTING_OFF
	if shadow_mesh != null and shadow_mesh != mesh:
		_shade = MultiMeshInstance3D.new()
		_shade.multimesh = _make(shadow_mesh, most)
		_shade.material_override = material
		_shade.cast_shadow = SHADOW_CASTING_SETTING_SHADOWS_ONLY
		add_child(_shade)


static func _make(mesh: Mesh, most: int) -> MultiMesh:
	var result := MultiMesh.new()
	result.transform_format = MultiMesh.TRANSFORM_3D
	result.use_custom_data = true
	result.use_colors = true
	result.mesh = mesh
	result.instance_count = most
	result.visible_instance_count = 0
	return result


func _count() -> void:
	multimesh.visible_instance_count = members.size()
	if _shade != null:
		_shade.multimesh.visible_instance_count = members.size()
	visible = not members.is_empty()


func take_in(animal: Animal) -> void:
	if animal.crowd == self:
		return
	if animal.crowd != null:
		animal.crowd.let_go(animal)
	animal.crowd = self
	animal.slot = members.size()
	members.append(animal)
	_count()


func let_go(animal: Animal) -> void:
	var last: Animal = members.pop_back()
	if last != animal:
		members[animal.slot] = last
		last.slot = animal.slot
		draw(last)
	animal.crowd = null
	animal.slot = -1
	_count()


func draw(animal: Animal) -> void:
	_draw_in(multimesh, animal)
	if _shade != null:
		_draw_in(_shade.multimesh, animal)


func _draw_in(where: MultiMesh, animal: Animal) -> void:
	where.set_instance_transform(animal.slot, animal.drawn)
	where.set_instance_custom_data(animal.slot, animal.pose())
	where.set_instance_color(animal.slot, animal.second_pose())


## Now and then, or animals at the edge of the picture would vanish.
func measure() -> void:
	if members.is_empty():
		return
	var box := AABB(members[0].drawn.origin, Vector3.ZERO)
	for animal: Animal in members:
		box = box.expand(animal.drawn.origin)
	custom_aabb = box.grow(ROOM)
	if _shade != null:
		_shade.custom_aabb = custom_aabb
