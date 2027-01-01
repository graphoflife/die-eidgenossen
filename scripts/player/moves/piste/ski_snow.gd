class_name SkiSnow
extends RefCounted
## What lies under modern skis: how hard an edge can press before it slips, how
## the base glides, how a ski set across brakes. Places may lay their own
## snow (an icy steep, soft shade, ruts below a gate); elsewhere the weather decides.
## Friction 0.02 to 0.14 is measured (Wolfsperger and others 2021, Frontiers in
## Mechanical Engineering 7:728722); the grip values are tuned by feel, no source.

enum Kind {GROOMED, ICE, SOFT, RUTS, DEEP, WET, BARE}

## hold: side force the edge bears, as a share of the pressure on the snow.
## glide: friction of the flat base. brake: friction of skis set across.
## rough: how much the ground beats. spray: how much snow flies. late: seconds
## of too much load before the edge gives way (ice warns shortly).
const KINDS: Dictionary = {
	Kind.GROOMED: {hold = 1.62, glide = 0.036, brake = 0.78, rough = 0.10, spray = 0.75, late = 0.38},
	Kind.ICE: {hold = 1.12, glide = 0.022, brake = 0.36, rough = 0.32, spray = 0.22, late = 0.20},
	Kind.SOFT: {hold = 1.26, glide = 0.058, brake = 0.86, rough = 0.12, spray = 1.0, late = 0.50},
	Kind.RUTS: {hold = 1.36, glide = 0.042, brake = 0.74, rough = 1.0, spray = 0.85, late = 0.34},
	Kind.DEEP: {hold = 0.86, glide = 0.088, brake = 0.80, rough = 0.04, spray = 1.0, late = 0.70},
	Kind.WET: {hold = 1.15, glide = 0.075, brake = 0.84, rough = 0.10, spray = 0.8, late = 0.45},
	Kind.BARE: {hold = 0.55, glide = 0.45, brake = 0.70, rough = 0.6, spray = 0.0, late = 0.30},
}

## Metres over which one kind passes into the next are the patches' own matter.
var hold: float = 1.6
var glide: float = 0.036
var brake: float = 0.78
var rough: float = 0.1
var spray: float = 0.75
var late: float = 0.38
var kind: int = Kind.GROOMED

## Callables (x, z) -> Kind or -1 where they know nothing. First answer counts.
static var _layers: Array[Callable] = []
## Skis and sledges glide on everything, snow or not: only while one wears those of Creative.
static var everywhere: bool = false


static func lay(layer: Callable) -> void:
	_layers.push_front(layer)


static func take_away(layer: Callable) -> void:
	_layers.erase(layer)


static func kind_at(at: Vector3) -> int:
	if Weather.snow_cover_at(at.y) < 0.22:
		return Kind.GROOMED if everywhere else Kind.BARE
	for layer: Callable in _layers:
		if layer.is_valid():
			var found: int = layer.call(at.x, at.z)
			if found >= 0:
				return found
	if Weather.temperature_at(at.y) > 3.0:
		return Kind.WET
	return Kind.DEEP if Weather.fallen_snow > 0.6 else Kind.SOFT


## True where a place has laid its own snow.
static func is_laid(at: Vector3) -> bool:
	for layer: Callable in _layers:
		if layer.is_valid() and layer.call(at.x, at.z) >= 0:
			return true
	return false


## Goes over to what lies here, within a ski's length or so.
func feel(at: Vector3, share: float) -> void:
	kind = kind_at(at)
	var goal: Dictionary = KINDS[kind]
	hold = lerpf(hold, goal.hold, share)
	glide = lerpf(glide, goal.glide, share)
	brake = lerpf(brake, goal.brake, share)
	rough = lerpf(rough, goal.rough, share)
	spray = lerpf(spray, goal.spray, share)
	late = lerpf(late, goal.late, share)
