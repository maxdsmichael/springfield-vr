extends RefCounted
## Strews things the way nature does: anywhere, only not on top of each other.


# Somewhere within `reach` of the middle, flat on the ground. `count` things will lie there in the end, and the
# first throw that finds its share of room will do, or else the best of a few. The best every time would push
# them all out to the rim. The same turn at every step would lay them in the curls of a sunflower, and the same
# stride in rows. `taken` remembers the places for the next throw.
static func place(rng: RandomNumberGenerator, reach: float, count: int, taken: Array[Vector3]) -> Vector3:
	var best := Vector3.ZERO
	var most := -1.0
	for throw in 8:
		var at := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * reach * sqrt(rng.randf())
		var room := INF
		for other in taken:
			room = minf(room, at.distance_squared_to(other))
		if room > most:
			most = room
			best = at
		if room * count > reach * reach:
			break
	taken.append(best)
	return best
