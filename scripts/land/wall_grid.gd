class_name WallGrid
extends RefCounted
## Metres to the nearest wall, on a grid over the whole place: 0 inside a
## building, `far` if none is near.


## blocks: [middle, size, turn in radians, ...] of each building; `side` points
## of `cell` metres; walls further than `reach_out` count as far.
static func measure(blocks: Array[Array], side: int, cell: float, far: float, reach_out: float) -> PackedFloat32Array:
	var found := PackedFloat32Array()
	found.resize(side * side)
	found.fill(far)
	for block: Array in blocks:
		var middle: Vector2 = block[0]
		var half: Vector2 = (block[1] as Vector2) * 0.5
		var across := Vector2(cos(block[2]), -sin(block[2]))
		var out := Vector2(sin(block[2]), cos(block[2]))
		var reach: float = half.length() + reach_out
		for row: int in range(maxi(int((middle.y - reach) / cell + side * 0.5), 0), mini(int((middle.y + reach) / cell + side * 0.5) + 1, side)):
			for column: int in range(maxi(int((middle.x - reach) / cell + side * 0.5), 0), mini(int((middle.x + reach) / cell + side * 0.5) + 1, side)):
				var away := Vector2((column + 0.5 - side * 0.5) * cell, (row + 0.5 - side * 0.5) * cell) - middle
				var dx: float = maxf(absf(away.dot(across)) - half.x, 0.0)
				var dz: float = maxf(absf(away.dot(out)) - half.y, 0.0)
				var distance: float = sqrt(dx * dx + dz * dz)
				var i: int = row * side + column
				if distance < reach_out and distance < found[i]:
					found[i] = distance
	return found
