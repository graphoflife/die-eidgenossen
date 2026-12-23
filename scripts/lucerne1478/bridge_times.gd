class_name BridgeTimes
extends RefCounted
## Shows the chapel bridge in other years, for the F1 panel. The moment of each
## visit: year, season, hour, weather, in flames, words on the way.

const VISITS: Dictionary = {
	"Before the bridge, 1355": [1355, &"spring", 9.5, &"clear", false, "1355\nOpen water between the chapel and the tower"],
	"Being built, about 1360": [1360, &"spring", 10.0, &"clear", false, "About 1360\nPile after pile"],
	"As in the story, 1478": [1478, &"spring", 10.0, &"clear", false, "1478"],
	"The fire, 18 August 1993": [1993, &"summer", 1.2, &"clear", true, "18 August 1993, after midnight\nIt already burns"],
	"The days after": [1993, &"summer", 7.4, &"valley_fog", false, "August 1993\nThe tower stands. So do both ends"],
}
## 18 August, counted from 1 January.
const FIRE_DAY: int = 230
## On the quay beside the chapel, with the view along the bridge.
const SPOT := Vector2(92, -46)
const LOOK: float = 160.0
## On the stone end of the short bridge.
const SPOT_1993 := Vector2(80, -17)


static func labels() -> Dictionary:
	var found: Dictionary = {}
	for text: String in VISITS:
		found[text] = show.bind(text)
	return found


static func show(text: String) -> void:
	if Journey.is_busy():
		return
	var visit: Array = VISITS[text]
	var spot: Vector2 = SPOT_1993 if visit[0] == ChapelBridge.FIRE_YEAR else SPOT
	ChapelBridge.in_flames = visit[4]
	Journey.visit(Plan1478.ZERO + Vector2(spot.x, -spot.y), visit[5], visit[0])
	Journey.arrive_turn = deg_to_rad(LOOK)
	# Behind the dark picture.
	await Journey.get_tree().create_timer(Journey.fade_seconds + 0.05).timeout
	Season.use(visit[1])
	if visit[0] == ChapelBridge.FIRE_YEAR:
		Season.day = FIRE_DAY
	DayClock.set_hours(visit[2])
	Weather.jump_to(visit[3])
