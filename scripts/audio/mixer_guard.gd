extends Node
## Keeps the game from crashing in Godot's sound mixer (Godot 4.7.2,
## github.com/godotengine/godot/issues/124217). Whenever a sound gets louder,
## softer or moves, the engine throws an old record away two frames later without
## asking whether the mixer still reads it. On a busy computer it sometimes does,
## above all while frames are very short because nothing is drawn.
## Waiting once per frame until a mix under way has ended makes that impossible.
## Can go once the engine has been repaired.


## Not _process: tools switch that off for all nodes, and a pause would, too.
func _ready() -> void:
	get_tree().process_frame.connect(_let_mixer_finish)


func _let_mixer_finish() -> void:
	AudioServer.lock()
	AudioServer.unlock()
