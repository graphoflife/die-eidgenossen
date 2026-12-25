class_name Interactable
extends Node3D
## A spot where the player can do something with the interact key.

signal used

var text: String = ""
var radius: float = 2.2
var enabled: bool = true

var _ready_at: int = 0


func _process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if not enabled or Talking.has_button() or player == null or player.global_position.distance_to(global_position) > radius:
		return
	Prompt.offer(text, &"interact", global_position)
	if Input.is_action_just_pressed(&"interact") and cooled_down():
		start_cooling()
		used.emit()


## One key press must not get you in and straight out again.
func start_cooling() -> void:
	_ready_at = Time.get_ticks_msec() + 400


func cooled_down() -> bool:
	return Time.get_ticks_msec() >= _ready_at
