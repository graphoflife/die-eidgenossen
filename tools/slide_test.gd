extends Node
## Open tools/slide_test.tscn and press F6. Slides down even slopes: it gets faster on a steep one, carries on for a
## moment where the ground becomes level, and ends softly. Works with --headless.

@export var slopes_deg: Array[float] = [25.0, 33.0, 40.0]
@export var begins_with: float = 4.0

var _player: Player
var _failures: int = 0


func _ready() -> void:
	var main: Node = (load("res://scenes/lab.tscn") as PackedScene).instantiate()
	main.name = "Main"
	add_child(main)
	_player = main.get_node(^"Player")
	await get_tree().create_timer(1.0).timeout
	for slope: float in slopes_deg:
		await _down(slope)
	print("slide test: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _down(slope: float) -> void:
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20.0, 1.0, 60.0)
	shape.shape = box
	ground.add_child(shape)
	ground.position = Vector3(0.0, 120.0, 0.0)
	ground.rotation.x = -deg_to_rad(slope)
	add_child(ground)
	await get_tree().physics_frame
	var n: Vector3 = ground.global_basis.y
	var down: Vector3 = (Vector3.DOWN - n * Vector3.DOWN.dot(n)).normalized()
	_player.global_position = ground.position + n * 0.52 - down * 24.0
	_player.moves.ahead = Vector3(down.x, 0.0, down.z).normalized()
	_player.velocity = down * begins_with
	await get_tree().physics_frame
	_player.velocity = down * begins_with
	_player.moves.slide()
	var told: Array[String] = []
	var speeds: Array[float] = []
	for step: int in 90:
		await get_tree().physics_frame
		if step % 15 == 14:
			var at: float = _player.get_real_velocity().length() if _player.moves.kind == Moves.Kind.SLIDE else 0.0
			speeds.append(at)
			told.append("%.1f" % at)
	var expected: float = minf(begins_with + (_player.gravity * sin(deg_to_rad(slope)) - _player.slide_friction * cos(deg_to_rad(slope))) * 1.5, _player.slide_speed)
	var good: bool = speeds[-1] > expected * 0.85 and speeds[-1] < expected * 1.15 + 0.5
	_failures += int(not good)
	print("%s  %.0f degrees: %s m/s, one every quarter of a second, %.1f expected at the end" % ["ok  " if good else "FAIL", slope, ", ".join(told), expected])
	_player.moves.stop()
	ground.queue_free()
	await get_tree().create_timer(0.2).timeout
