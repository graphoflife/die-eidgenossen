extends Node
## Open tools/life_cost.tscn and press F6, alone and in a real window. Shows and
## hides the animals and their traces in turns and prints what each costs.

@export var place: StringName = &"entlebuch_1478"
## x, z, degrees, hour
@export var spots: Array[Vector4] = [Vector4(-203, 68, 20, 11), Vector4(-312, 88, 40, 11)]
@export var season: StringName = &"summer"
@export var rounds: int = 6
@export var seconds: float = 1.2
@export var warm_up: float = 14.0


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Weather.auto_change = false
	DayClock.running = false
	Quality.use(&"high")
	var main: Node = (load(Journey.scene_of(place)) as PackedScene).instantiate()
	add_child(main)
	Season.use(season)
	Weather.jump_to(&"clear")
	var life: Node3D = main.get_node("World/SmallLife")
	var traces: Node3D = life.get_node_or_null("Traces")
	var player: CharacterBody3D = main.get_node("Player")
	var viewport: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	await GpuTurn.take(self, true)
	for spot: Vector4 in spots:
		DayClock.set_hours(spot.w)
		player.global_position = Vector3(spot.x, TerrainShape.shared().height_at(spot.x, spot.y) + 0.1, spot.y)
		player.get_node("CameraRig").set("yaw", deg_to_rad(spot.z))
		await get_tree().create_timer(warm_up).timeout
		# all, without traces, without anything alive
		var graphics := PackedFloat32Array([0, 0, 0])
		var frame := PackedFloat32Array([0, 0, 0])
		for i: int in rounds * 3:
			var way: int = i % 3
			life.visible = way != 2
			life.process_mode = Node.PROCESS_MODE_DISABLED if way == 2 else Node.PROCESS_MODE_INHERIT
			if traces != null:
				traces.visible = way != 1
			await get_tree().create_timer(0.3).timeout
			var start: int = Time.get_ticks_usec()
			var count: int = 0
			var sum: float = 0.0
			while Time.get_ticks_usec() - start < seconds * 1000000.0:
				await get_tree().process_frame
				sum += RenderingServer.viewport_get_measured_render_time_gpu(viewport)
				count += 1
			graphics[way] += sum / count / rounds
			frame[way] += (Time.get_ticks_usec() - start) / 1000.0 / count / rounds
		print("cost at %s: traces %+.2f ms graphics, %+.2f ms frame; animals and traces %+.2f ms graphics, %+.2f ms frame; whole frame %.1f ms" % [
				spot, graphics[0] - graphics[1], frame[0] - frame[1], graphics[0] - graphics[2], frame[0] - frame[2], frame[0]])
	get_tree().quit()
