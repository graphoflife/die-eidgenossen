extends "res://tools/stream_look.gd"
## What the measured heights and the cover maps cost the graphics card: the same view, each part
## switched on and off in quick turns, so that a busy computer slows all of them alike: each
## is compared with "nothing" of the same turn. Counted in million cycles of the graphics chip where its clock can be
## read (Linux, Intel): the clock changes all the time, the cycles do not. 1.95 of them are 1 ms at its full clock. Needs a window.

@export var rounds: int = 14
@export var pictures: int = 9
@export var clock_file: String = "/sys/class/drm/card1/device/tile0/gt0/freq0/act_freq"
@export var full_clock: float = 1950.0

const KINDS: Array[String] = ["nothing", "cover", "+ far heights", "+ nets", "all"]


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	super()


func _look(spot: Dictionary) -> void:
	await _stand(spot)
	_stream.set_process(false)
	var land: FarLand = _stream.land.far_land
	var net: Vector3 = land._fine_net
	var scale: float = get_viewport().scaling_3d_scale
	var times: Dictionary[String, Array] = {}
	for turn: int in rounds:
		for kind: String in KINDS:
			var everything: bool = kind.ends_with("all")
			var heights: bool = everything or kind.ends_with("heights") or kind == "+ nets"
			var nets: bool = net.z > 0.0 and (everything or kind == "+ nets")
			land.material().set_shader_parameter(&"fine_slopes", 1.0 if everything else 0.0)
			land.material().set_shader_parameter(&"cover_counts", 0.0 if kind.ends_with("nothing") else 1.0)
			land.material().set_shader_parameter(&"true_counts", 1.0 if heights else 0.0)
			land.material().set_shader_parameter(&"fine_net", net if nets else Vector3.ZERO)
			land._fine.visible = nets
			for i: int in pictures:
				await get_tree().process_frame
				if i >= 5:
					times.get_or_add(kind, []).append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()) * _clock() / full_clock)
	var line: String = "COST at full clock %-11s scale %.2f, level %s" % [spot.name, scale, Quality.level]
	var plain: float = _middle(times["nothing"])
	line += "  nothing %.1f ms" % plain
	for kind: String in KINDS.slice(1):
		var shares: Array = []
		var each: int = pictures - 5
		for turn: int in rounds:
			shares.append(_middle(times[kind].slice(turn * each, (turn + 1) * each)) / _middle(times["nothing"].slice(turn * each, (turn + 1) * each)) - 1.0)
		line += "  %s %+.1f ms (%+.0f %%)" % [kind, _middle(shares) * plain, _middle(shares) * 100.0]
	print(line)
	land.material().set_shader_parameter(&"fine_slopes", 1.0)
	_stream.set_process(true)


func _clock() -> float:
	return FileAccess.get_file_as_string(clock_file).to_float() if FileAccess.file_exists(clock_file) else full_clock


func _middle(values: Array) -> float:
	var sorted: Array = values.duplicate()
	sorted.sort()
	return sorted[sorted.size() / 2]
