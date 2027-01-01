class_name Passing
extends RefCounted
## Is the player rushing past, as in the jet? Then plants and animals near by are not seen one by one: they need
## not catch up with the camera in the same picture. Catching up made pictures long, and in a long picture the
## camera gets even farther ahead.

## Metres per second. The fastest car stays below.
const FROM: float = 70.0

static var _asked_in: int = -1
static var _is_on: bool = false


static func is_on(tree: SceneTree) -> bool:
	if _asked_in != Engine.get_process_frames():
		_asked_in = Engine.get_process_frames()
		var player := tree.get_first_node_in_group(&"player") as CharacterBody3D
		_is_on = player != null and player.velocity.length_squared() > FROM * FROM
	return _is_on
