class_name SnowTracks
extends MultiMeshInstance3D
## Grooves in the snow, piece by piece; the oldest is used again. They fill up
## when new snow falls and vanish with the thaw, like footprints.

const PIECE: float = 0.55
@export var pieces: int = 1500

var _next: int = 0
var _material := ShaderMaterial.new()


## The one of this place, made when it is needed first. It stays when the skis are gone.
static func of(node: Node) -> SnowTracks:
	var place: Node = node.get_tree().get_first_node_in_group(&"snow_tracks")
	if place == null:
		place = SnowTracks.new()
		var player: Node = node.get_tree().get_first_node_in_group(&"player")
		player.get_parent().add_child(place)
	return place


func _ready() -> void:
	add_to_group(&"snow_tracks")
	add_to_group(ComesAlong.GROUP)
	_material.shader = preload("res://shaders/snow_track.gdshader")
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -2000.0, Vector3.ONE * 4000.0)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.orientation = PlaneMesh.FACE_Y
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = pieces
	for i: int in pieces:
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3.DOWN * 500.0))


func _process(_delta: float) -> void:
	_material.set_shader_parameter(&"fallen_snow", Weather.fallen_snow)


func land_changed(by: Vector3) -> void:
	if by != Vector3.ZERO:
		for i: int in pieces:
			multimesh.set_instance_transform(i, multimesh.get_instance_transform(i).translated(by))


## deep: 0-1.
func add(from: Vector3, to: Vector3, wide: float, deep: float) -> void:
	var way: Vector3 = to - from
	var middle: Vector3 = (from + to) * 0.5
	var n: Vector3 = TerrainShape.shared().normal_at(middle.x, middle.z)
	var z: Vector3 = -way.normalized()
	var x: Vector3 = n.cross(z).normalized()
	n = z.cross(x)
	multimesh.set_instance_transform(_next, Transform3D(Basis(x * wide, n, z * (way.length() + 0.06)), middle + n * 0.03))
	multimesh.set_instance_custom_data(_next, Color(Weather.fallen_snow, deep, wide, 0.0))
	_next = (_next + 1) % pieces
