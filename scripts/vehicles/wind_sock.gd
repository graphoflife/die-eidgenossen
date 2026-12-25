class_name WindSock
extends Node3D
## A striped sock on a pole that shows where one may land, and where the wind goes.

const POLE: float = 4.6
const LONG: float = 1.7

var _sock := Node3D.new()
var _clock: float = 0.0


func _init() -> void:
	var pole := CylinderMesh.new()
	pole.top_radius = 0.03
	pole.bottom_radius = 0.05
	pole.height = POLE
	CarBody._add(self, pole, Vector3.UP * POLE * 0.5, CarBody._stuff(Color(0.85, 0.84, 0.80), 0.6, 0.0))
	_sock.position.y = POLE - 0.12
	add_child(_sock)
	for i: int in 5:
		var part := CylinderMesh.new()
		part.bottom_radius = lerpf(0.27, 0.12, i / 5.0)
		part.top_radius = lerpf(0.27, 0.12, (i + 1) / 5.0)
		part.height = LONG / 5.0
		part.cap_top = false
		part.cap_bottom = false
		var stuff: StandardMaterial3D = CarBody._stuff(Color(0.95, 0.28, 0.03) if i % 2 == 0 else Color(0.93, 0.91, 0.85), 0.9, 0.0)
		stuff.cull_mode = BaseMaterial3D.CULL_DISABLED
		CarBody._add(_sock, part, Vector3(0, 0, -(i + 0.5) * LONG / 5.0), stuff).rotation.x = -PI * 0.5


func _process(delta: float) -> void:
	_clock += delta
	var wind: Vector2 = Weather.wind
	var blows: float = clampf(wind.length() / 8.0, 0.0, 1.0)
	# Without wind it hangs, in a strong one it stands straight out.
	_sock.rotation = Vector3(-lerpf(1.25, 0.05, blows) + 0.05 * sin(_clock * 2.3), atan2(-wind.x, -wind.y) + 0.12 * sin(_clock * 0.9), 0)
