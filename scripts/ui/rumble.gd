class_name Rumble
extends RefCounted
## Lets the controller tremble, gently. Everybody calls this and nothing else:
## Rumble.bite(). Does nothing with keyboard and mouse or when it is switched off.

## Strongest of all, 0-1: it is meant to be felt, not heard.
const MOST: float = 0.6


## Feet on the ground after a fall of so many metres per second.
static func landing(speed: float) -> void:
	play(0.0, remap(clampf(speed, 4.0, 12.0), 4.0, 12.0, 0.08, 0.5), 0.12)


## Blade on blade, axe in wood: how hard, 0-1.
static func hit(hard: float = 0.5) -> void:
	play(0.3 * hard, 0.55 * hard, 0.10)


static func bite() -> void:
	play(0.35, 0.0, 0.09)


## A string that is let go.
static func string() -> void:
	play(0.25, 0.10, 0.06)


## A long low note against the lips.
static func horn(seconds: float) -> void:
	play(0.12, 0.10, seconds)


## fine: the small quick motor, heavy: the big slow one, both 0-1.
static func play(fine: float, heavy: float, seconds: float) -> void:
	if not Options.vibration or Device.kind != Device.Kind.PAD:
		return
	Input.start_joy_vibration(Device.number, minf(fine, MOST), minf(heavy, MOST), seconds)


static func stop() -> void:
	Input.stop_joy_vibration(Device.number)
