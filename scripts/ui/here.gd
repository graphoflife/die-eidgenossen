class_name Here
extends RefCounted
## Where and when one is, in the few words that stand on the screen.


## "Entlebuch, 1478"; "" on land without a name of its own and in test scenes.
static func title() -> String:
	var region: Dictionary = Regions.find(TerrainShape.place)
	if region.is_empty():
		return ""
	return "%s, %d" % [Words.of(region, "name").get_slice(",", 0), Regions.year_in(region)]


## "Spring, 16:10"
static func moment() -> String:
	return "%s, %s" % [TranslationServer.translate("season." + str(Season.current)), clock()]


## In steps of ten minutes: nobody here has a watch.
static func clock() -> String:
	var tens: int = floori(DayClock.hours * 6.0)
	return "%d:%02d" % [floori(tens / 6.0) % 24, tens % 6 * 10]
