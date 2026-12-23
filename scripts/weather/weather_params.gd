class_name WeatherParams
extends RefCounted
## One set of weather values. Used for each state and for the blended result.

const FIELDS: Array[StringName] = [
	&"cloud_cover", &"precipitation", &"wind_speed", &"haze_density",
	&"fog_density", &"fog_top", &"temperature", &"lightning",
	&"fleece", &"layered", &"halo", &"foehn", &"towers", &"mammatus", &"scraps", &"low_deck", &"hat",
]

var cloud_cover: float = 0.0     ## 0-1
var precipitation: float = 0.0   ## 0-1
var wind_speed: float = 0.0      ## m/s
var haze_density: float = 0.0    ## general haze, per metre
var fog_density: float = 0.0     ## valley fog, per metre
var fog_top: float = 40.0        ## height of the valley fog's upper edge, metres
var temperature: float = 8.0     ## °C in the valley, before the daily curve
var lightning: float = 0.0       ## 0-1, how often it flashes
# Kinds of cloud, 0-1:
var fleece: float = 0.0          ## fleecy rows, four kilometres up
var layered: float = 0.0         ## broken grey layers with light in the gaps
var halo: float = 0.0            ## even veil of ice with a ring around the sun
var foehn: float = 0.0           ## south wind: lenses, dark blue sky, a wall on the main chain
var towers: float = 0.0          ## thunder clouds far away over the Alps
var mammatus: float = 0.0        ## pouches under the shield of a storm that has passed
var scraps: float = 0.0          ## torn pieces that chase below rain clouds
var low_deck: float = 0.0        ## high fog: a closed deck below the summits
var hat: float = 0.0             ## a cap on the mountain that has one, see mountain_hat.gd


static func create(values: Dictionary) -> WeatherParams:
	var params := WeatherParams.new()
	for key: StringName in values:
		params.set(key, values[key])
	return params


func set_weighted_sum(states: Dictionary, weights: Dictionary) -> void:
	var total: float = 0.0
	for id: StringName in weights:
		total += weights[id]
	if total <= 0.0:
		return
	for field: StringName in FIELDS:
		var sum: float = 0.0
		for id: StringName in weights:
			sum += float(states[id].get(field)) * weights[id]
		set(field, sum / total)
