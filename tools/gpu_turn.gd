class_name GpuTurn
extends RefCounted
## Lets several test runs share one graphics chip. A run loads first and only
## then asks for its turn, so nobody waits while others are still loading:
##     await GpuTurn.take(self, true)    # measuring speed: nobody else draws
##     await GpuTurn.take(self)          # pictures: up to three at once
##     GpuTurn.give_back()               # as soon as possible; also happens at the end
## Without the environment variable GPU_TURNS (a folder with hold_turn.sh) all of
## this does nothing.

static var _token: String = ""


static func take(node: Node, alone: bool = false) -> void:
	var folder: String = OS.get_environment("GPU_TURNS")
	if folder == "" or _token != "":
		return
	_token = "%s/turn_%d" % [folder, OS.get_process_id()]
	OS.create_process("bash", [folder + "/hold_turn.sh", "alone" if alone else "shared", _token, str(OS.get_process_id())])
	RenderingServer.render_loop_enabled = false
	while not FileAccess.file_exists(_token):
		await node.get_tree().create_timer(0.1).timeout
	RenderingServer.render_loop_enabled = true


static func give_back() -> void:
	if _token != "":
		DirAccess.remove_absolute(_token)
		_token = ""
