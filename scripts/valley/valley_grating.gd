class_name ValleyGrating
extends StaticBody3D
## Iron bars at the outer end of the outlet: one sees the sky, and gets no further.
## Point "grating" in data/valley/land.json; it stands across the passage "outlet".

@export var bar: float = 0.055            ## half as thick as an arm
@export var gap: float = 0.42
@export var into_rock: float = 0.5
@export var iron := Color(0.075, 0.058, 0.048)


func _ready() -> void:
	Ahead.finish(self)


func build_ahead() -> void:
	var land: ValleyShape = TerrainShape.shared()
	var at: Vector2 = ValleyPlan.point("grating")
	var way: CoveredWay = land.covered[0]
	var here: Vector4 = way.at(at)
	var last: PackedFloat32Array = way.sections[-1]
	var out: Vector2 = Vector2(last[0], last[1]) - Vector2(way.sections[0][0], way.sections[0][1])
	var wide: float = (here.w + into_rock) * 2.0
	var high: float = here.z - here.y + into_rock * 2.0
	position = Vector3(at.x, ValleyShape.LEVEL + (here.y + here.z) * 0.5, at.y)
	rotation.y = -out.angle() + PI * 0.5
	var places: Array[Transform3D] = []
	var count: int = int(wide / gap)
	for i: int in count + 1:
		places.append(Transform3D(Basis.from_scale(Vector3(bar, high, bar)), Vector3((i - count * 0.5) * gap, 0.0, 0.0)))
	for y: float in [-0.22, 0.24]:
		places.append(Transform3D(Basis(Vector3.BACK, PI * 0.5) * Basis.from_scale(Vector3(bar * 0.9, wide, bar * 0.9)), Vector3(0.0, y * high, bar)))
	var form := CylinderMesh.new()
	form.top_radius = 1.0
	form.bottom_radius = 1.0
	form.height = 1.0
	form.radial_segments = 8
	form.rings = 1
	var bars := MultiMeshInstance3D.new()
	bars.multimesh = MultiMesh.new()
	bars.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	bars.multimesh.mesh = form
	bars.multimesh.instance_count = places.size()
	for i: int in places.size():
		bars.multimesh.set_instance_transform(i, places[i])
	var paint := StandardMaterial3D.new()
	paint.albedo_color = iron
	paint.roughness = 0.75
	paint.metallic = 0.35
	bars.material_override = paint
	add_child(bars)
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(wide, high, bar * 4.0)
	collision.shape = box
	add_child(collision)
