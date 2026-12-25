extends Node
## Open tools/play_test.tscn and press F6. Checks the files of missions and
## landscapes (Cards), starting one with Journey.play(), endless stamina and flying.

const NEEDED: Array[String] = ["id", "name", "text", "middle", "year", "season", "hour", "minutes", "status"]

var _failures: int = 0


func _ready() -> void:
	for folder: String in [Cards.MISSIONS, Cards.LANDSCAPES]:
		for card: Dictionary in Cards.all(folder):
			var missing: Array = NEEDED.filter(func(field: String) -> bool: return not card.has(field) and not (field == "middle" and card.has("package")))
			_check("card %s is complete" % card.id, missing.is_empty(), str(missing))
			_check("card %s names things that exist" % card.id, (card.get("scene", "") == "" or ResourceLoader.exists(card.scene)) \
					and (not card.has("region") or Journey.scene_of(StringName(card.region)) != ""), "")
	get_parent().remove_child.call_deferred(self)
	await get_tree().process_frame
	_play.call_deferred(Engine.get_main_loop() as SceneTree)


func _play(tree: SceneTree) -> void:
	tree.root.add_child(self)
	Journey.play({"id": "test", "name": "Test", "region": "ruetli_1291", "middle": Vector2(687807, 202626), "year": 1291, "season": "summer", "hour": 9.0})
	await Journey.started
	_check("the card opens its place", TerrainShape.place == &"ruetli_1291" and WorldTime.year == 1291 and Season.current == &"summer", "%s %d %s" % [TerrainShape.place, WorldTime.year, Season.current])
	var player := tree.get_first_node_in_group(&"player") as Player
	var body: Survival = player.get_node("Survival")
	body.stamina = 0.5
	body.effort = 1.0
	await tree.create_timer(2.0).timeout
	_check("running does not tire", body.stamina > 0.5, "%.2f" % body.stamina)
	var before: Vector3 = player.global_position
	Flying.toggle(player)
	Input.action_press(&"jump")
	await tree.create_timer(2.0).timeout
	Input.action_release(&"jump")
	_check("F2 flies", player.global_position.y > before.y + 10.0, "%.1f m up" % (player.global_position.y - before.y))
	Flying.toggle(player)
	await tree.create_timer(6.0).timeout
	_check("and one lands on one's feet", player.other_way == null and player.is_on_floor(), "at %.1f m" % player.global_position.y)
	print("play test: %d failure(s)" % _failures)
	tree.quit(_failures)


func _check(what: String, good: bool, details: String) -> void:
	print("%s  %s   %s" % ["ok  " if good else "FAIL", what, details])
	if not good:
		_failures += 1
