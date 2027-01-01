class_name FigureTurns
extends RefCounted
## In every how many pictures somebody of a crowd is moved. Whoever is near is always moved;
## the others take turns, and in a tight crowd they do so sooner.

## Always moved up to here, metres.
const ALWAYS: float = 6.0
## So many people within the smooth reach are moved in every picture; with more it is a crowd.
const FEW: int = 10
## Behind the camera, further away than this, metres, people only throw shadows.
const BEHIND_FROM: float = 4.0
const BEHIND: int = 12


## far: metres to the camera; ahead: the same along its view; near: people within `smooth`.
static func each(far: float, ahead: float, near: int, smooth: float) -> int:
	if far > BEHIND_FROM and ahead < far * 0.2:
		return BEHIND
	var crowd: bool = near > FEW
	if far < smooth:
		return 2 if crowd and far > ALWAYS else 1
	if far < smooth * 2.0:
		return 4 if crowd else 2
	return 4 if far < smooth * 4.0 else 8
