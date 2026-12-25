class_name TalkMoment
extends RefCounted
## Everything a line can ask for: who speaks, where, when, in which weather, and
## what the player has just done. See docs/TALK.md for all words.

## Parts of places: "bridge", "market", "inn" ... In metres of the place.
const SPOTS: JSON = preload("res://data/talk/spots.json")

## So long something is still worth a word, seconds.
const HIT_FOR: float = 90.0
const BUMP_FOR: float = 12.0
const AGAIN_FOR: float = 100.0
const SAW_HIT_FOR: float = 60.0


## What the quest that runs has found out, "package/fact"; see QuestRun.
static var known: Array[String] = []


static func of(player: Player, one: Talker) -> Dictionary:
	var at: Vector3 = one.figure.global_position
	return {
		place = String(TerrainShape.place), year = WorldTime.year, hour = DayClock.april_hour(), season = String(Season.current),
		weather = weather(at.y), spot = spots(TerrainShape.place, Vector2(at.x, at.z)),
		trade = String(one.trade), age = String(one.age), woman = one.woman, deed = deeds(player, one), fact = known,
		free = player.skill == null and player.other_way == null,
	}


static func weather(height: float) -> Array[String]:
	var now: WeatherParams = Weather.current
	var found: Array[String] = []
	var day: bool = DayClock.sun_height() > 2.0
	if now.lightning > 0.15:
		found.append("thunder")
	if Weather.snowfall_at(height) > 0.12:
		found.append("snow")
	elif Weather.rainfall_at(height) > 0.12:
		found.append("rain")
	elif day and now.cloud_cover < 0.45 and now.fog_density < 0.004:
		found.append("sun")
	elif now.cloud_cover > 0.7:
		found.append("grey")
	if now.fog_density > 0.006 and height < now.fog_top + 5.0:
		found.append("fog")
	if Weather.wind.length() > 9.0:
		found.append("wind")
	var warm: float = Weather.temperature_at(height)
	if warm < 3.0:
		found.append("cold")
	elif warm > 23.0:
		found.append("hot")
	if Weather.snow_cover_at(height) > 0.4:
		found.append("snow_lies")
	return found


static func spots(place: StringName, at: Vector2) -> Array[String]:
	var found: Array[String] = []
	for spot: Array in SPOTS.data.get(String(place), []):
		if at.distance_to(Vector2(spot[1], spot[2])) < float(spot[3]) and not found.has(spot[0]):
			found.append(spot[0])
	return found


static func deeds(player: Player, one: Talker) -> Array[String]:
	var found: Array[String] = []
	if one.lived.has(&"death"):
		found.append("death_now" if one.since(&"death") < Deeds.SHOCK else "death_later")
	if one.since(&"hit") < HIT_FOR:
		found.append("hit")
	if one.since(&"saw_hit") < SAW_HIT_FOR:
		found.append("saw_hit")
	if one.since(&"bumped") < BUMP_FOR:
		found.append("bumped")
	var fencing := player.skill as Fencing
	if fencing != null:
		found.append("halberd" if fencing.kind == FightWeapon.Kind.HALBERD else "weapon")
	if player.other_way is Riding:
		found.append("rides")
	var body: Survival = player.get_node(^"Survival")
	if body.dampness > 0.45:
		found.append("wet")
	if body.warmth < 0.4:
		found.append("frozen")
	if Deeds.now - one.left_at < AGAIN_FOR:
		found.append("again")
	return found
