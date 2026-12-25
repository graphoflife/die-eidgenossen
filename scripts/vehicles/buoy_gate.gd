class_name BuoyGate
extends PisteGate
## A gate on the water: two fat buoys that bob, light up and lie down when a
## boat touches them.

const WIDE: float = 0.42
const TALL: float = 1.5


func _ready() -> void:
	_light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var tone: Color = Color(0.03, 0.20, 0.62) if blue else Color(0.95, 0.30, 0.03)
	for side: float in [-1.0, 1.0]:
		var buoy := Node3D.new()
		buoy.position.x = side * (half + WIDE)
		add_child(buoy)
		# Belly, body, band, tip: [bottom, top, radius below, radius above, colour].
		for piece: Array in [[-0.35, 0.25, WIDE * 0.8, WIDE, tone], [0.25, 0.75, WIDE, 0.27, tone], [0.75, 1.0, 0.27, 0.19, Color(0.93, 0.92, 0.88)], [1.0, TALL, 0.19, 0.05, tone]]:
			var mesh := CylinderMesh.new()
			mesh.bottom_radius = piece[2]
			mesh.top_radius = piece[3]
			mesh.height = float(piece[1]) - float(piece[0])
			mesh.radial_segments = 28
			mesh.rings = 0
			var paint := StandardMaterial3D.new()
			paint.albedo_color = piece[4]
			paint.roughness = 0.35
			var part := MeshInstance3D.new()
			part.mesh = mesh
			part.material_override = paint
			part.position.y = (float(piece[0]) + float(piece[1])) * 0.5
			buoy.add_child(part)
			_parts.append(part)
		_poles.append([buoy, side * (half + WIDE), Vector2.ZERO, Vector2.ZERO])


func _process(delta: float) -> void:
	for pole: Array in _poles:
		var tilt: Vector2 = pole[2]
		var speed: Vector2 = pole[3]
		# Slower than a pole on snow: a buoy sways.
		speed += (-tilt * 26.0 - speed * 2.2) * delta
		tilt = (tilt + speed * delta).limit_length(1.35)
		pole[2] = tilt
		pole[3] = speed
		var buoy: Node3D = pole[0]
		var at: Vector3 = buoy.global_position
		buoy.position.y = Swell.height_at(at, 3.0)
		var sways: float = 0.05 * sin(Swell.seconds() * 1.6 + float(pole[1]) + global_position.z)
		buoy.basis = Basis.from_euler(Vector3(tilt.y + sways, 0, -tilt.x + sways * 0.6))


func _touch(here: Vector3, v: Vector3) -> void:
	for pole: Array in _poles:
		if absf(here.x - float(pole[1])) < WIDE + 0.95 and (pole[2] as Vector2).length() < 0.3:
			pole[3] = Vector2(clampf(v.x * 0.4, -4.0, 4.0), clampf(v.z * 0.4, -7.0, 7.0))
			SkillSounds.play(self, &"piste_pole", (pole[0] as Node3D).global_position + Vector3.UP, 0.0)
