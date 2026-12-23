extends SceneTree
## godot --headless --script tools/fish_balance.gd
## Lets good, middling and bad anglers fight every kind of fish many times.

const ROUNDS: int = 200


func _init() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	print("kind         weight   good        learning    always pulls  never pulls")
	for kind: FishKind in FishKind.all():
		for kilos: float in [lerpf(kind.least, kind.most, 0.3), kind.legend]:
			var line: String = "%-11s %5.1f kg" % [kind.english, kilos]
			for player: int in 4:
				var landed: int = 0
				var seconds: float = 0.0
				for i: int in ROUNDS:
					var fight := FishFight.new(kind, kilos, 6.0, 0.9, rng)
					var end: FishFight.End = _play(fight, player)
					landed += 1 if end == FishFight.End.LANDED else 0
					seconds += fight.seconds / ROUNDS
				line += "  %3d %% %3.0f s" % [landed * 100 / ROUNDS, seconds]
			print(line)
	quit()


func _play(fight: FishFight, player: int) -> FishFight.End:
	const STEP: float = 1.0 / 60.0
	var delay: int = [10, 26, 0, 0][player]
	var seen: Array[int] = []
	while fight.seconds < 180.0:
		seen.append(fight.mode)
		var mode: int = seen[maxi(seen.size() - 1 - delay, 0)]
		var pull: bool = false
		var lean: float = 0.0
		match player:
			0:
				pull = fight.tension < 0.68 and mode in [FishFight.Mode.REST, FishFight.Mode.DIVE, FishFight.Mode.SHAKE] or mode == FishFight.Mode.WARN and fight.coming() == FishFight.Mode.DIVE
				lean = -fight.side if mode == FishFight.Mode.RUN else 0.0
			1:
				pull = fight.tension < 0.78 and mode != FishFight.Mode.RUN
			2:
				pull = true
		var end: FishFight.End = fight.step(STEP, pull, lean)
		if end != FishFight.End.NONE:
			return end
	return FishFight.End.NONE
