class_name ErrorCount
extends Logger
## Counts errors of the engine and of scripts while a test runs, so that a test
## can fail on them. Without a window the engine uses a stand-in for the
## graphics card whose lists are not made for several threads (RID_Owner without
## its second argument in servers/rendering/dummy/storage/mesh_storage.h). What
## only this stand-in says is counted apart; in a real window everything counts.

const STAND_IN: Array[String] = ["rid_owner.h", "servers/rendering/"]

var _lock := Mutex.new()
var _found: Array[String] = []
var _stand_in: int = 0
var _has_window: bool = DisplayServer.get_name() != "headless"


func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
	if error_type == ERROR_TYPE_WARNING:
		return
	_lock.lock()
	if not _has_window and STAND_IN.any(func(part: String) -> bool: return file.contains(part)):
		_stand_in += 1
	else:
		_found.append("%s (%s:%d, %s)" % [rationale if rationale != "" else code, file, line, function])
	_lock.unlock()


## Everything since the last call.
func take() -> Array[String]:
	_lock.lock()
	var found: Array[String] = _found
	_found = []
	_lock.unlock()
	return found


func of_stand_in() -> int:
	return _stand_in
