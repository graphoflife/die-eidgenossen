class_name PictureTime
extends RefCounted
## Where the time of a long picture went, on Linux: did this core work, wait for a free core, or stand blocked
## (graphics chip, lock, disk)? How long the chip drew, how many pipelines were built, and whether the whole
## computer was short of memory or disk meanwhile.

const PIPELINES: Array[Performance.Monitor] = [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE,
	Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]

var _view: RID
var _before: Array[float] = []
## Own work of this core while drawing, and in the steps of the physics, since the last take().
var _drawing: float = 0.0
var _drawing_from: float = 0.0
var _physics: float = 0.0
var _physics_from: float = -1.0


func _init(view: Viewport) -> void:
	_view = view.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_view, true)
	_before = _now()
	# Methods, not lambdas: a lambda would stay with the renderer until after the end of the game, which then aborts.
	RenderingServer.frame_pre_draw.connect(_drawing_begins)
	RenderingServer.frame_post_draw.connect(_drawing_ends)
	view.get_tree().physics_frame.connect(_step_begins)
	view.get_tree().process_frame.connect(_steps_end)


func _drawing_begins() -> void:
	_drawing_from = Ahead.own_ms()


func _drawing_ends() -> void:
	_drawing += Ahead.own_ms() - _drawing_from


## From the beginning of a step to the first process_frame: scripts of the step and the physics itself.
func _step_begins() -> void:
	if _physics_from < 0.0:
		_physics_from = Ahead.own_ms()


func _steps_end() -> void:
	if _physics_from >= 0.0:
		_physics += Ahead.own_ms() - _physics_from
	_physics_from = -1.0


## Everything since the last call, as one line for a log.
func take() -> String:
	var now: Array[float] = _now()
	var by: Array[float] = []
	for i: int in now.size():
		by.append(now[i] - _before[i])
	_before = now
	var drawing: float = _drawing
	var physics: float = _physics
	_drawing = 0.0
	_physics = 0.0
	var blocked: float = by[0] - by[1] - by[2]
	return "worked %.0f (%.0f drawing, %.0f physics; %.0f of it the system for us), waited for a core %.0f, blocked %.0f ms; chip %.0f ms; pipelines %d mesh %d surface %d draw %d special; computer short of memory %.0f, of disk %.0f ms; %d MB for pictures and nets" % [
			by[1], drawing, physics, by[10] * 10.0, by[2], maxf(blocked, 0.0), RenderingServer.viewport_get_measured_render_time_gpu(_view), by[6], by[7], by[8], by[9], by[3], by[4],
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0]


## Milliseconds: clock, own work, waiting for a core, memory pressure, disk pressure; then the pipelines so far.
func _now() -> Array[float]:
	var core: PackedStringArray = _read("/proc/self/schedstat").split(" ")
	var numbers: Array[float] = [Time.get_ticks_usec() / 1000.0, float(core[0]) / 1e6, float(core[1]) / 1e6 if core.size() > 1 else 0.0, _pressure("memory"), _pressure("io")]
	for kind: Performance.Monitor in PIPELINES:
		numbers.append(Performance.get_monitor(kind))
	var fields: String = _read("/proc/thread-self/stat")
	# Hundredths of a second, memory being cleared for us above all.
	numbers.append(float(fields.substr(fields.rfind(")") + 2).get_slice(" ", 12)))
	return numbers


func _pressure(of: String) -> float:
	var line: String = _read("/proc/pressure/" + of)
	return float(line.get_slice("total=", 1)) / 1000.0


func _read(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	return file.get_line() if file != null else "0 0"
