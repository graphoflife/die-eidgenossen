extends Node
## Open tools/make_outfit_pictures.tscn and press F6 (needs a real window). Takes the small
## pictures of all outfits for the page "Clothes" into assets/outfits/. Run again after
## changing an outfit, then import.

## Drawn twice as large as on the page.
@export var cell := Vector2i(204, 268)
## Only these outfits; empty = all.
@export var only: Array[StringName] = []
## Pictures to wait until skirt and hair hang still.
@export var settle: int = 40

var _stage := FigureStage.new()


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OwnPerson.PICTURES.get_base_dir()))
	# The usual woman and man, not whoever plays here.
	Options.remembers = false
	Options.person = {}
	Options.outfits = {}
	_stage.whole = Vector2(4.35, 0.93)
	_stage.stretch = false
	add_child(_stage)
	var view := _stage.get_child(0) as SubViewport
	view.size = cell
	for part: Node in view.get_children():  # no platform
		if part is MeshInstance3D:
			(part as MeshInstance3D).visible = false
	for woman: bool in [false, true]:
		OwnPerson.choose_gender(woman)
		for one: Dictionary in OwnPerson.outfits(&"today"):
			if only.is_empty() or StringName(one.id) in only:
				_stage.show_look(OwnPerson.look_in({&"outfit": StringName(one.id)}))
				while _stage.is_drawing():
					await get_tree().process_frame
				for i: int in settle:
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				view.get_texture().get_image().save_png(OwnPerson.PICTURES % ["woman" if woman else "man", one.id])
				print("made ", one.id)
	get_tree().quit()
