# Look for a line to the centre of a pocket. The same cue, cushions and
# contact rules decide the outcome for both players, including scratches.
extends RefCounted

const Table := preload("res://lib/pool/table.gd")
const LEVELS := ["Rookie", "Regular", "Shark"]
const ERROR := [0.033, 0.014, 0.004]
var skill := 1
var aim := Vector2.RIGHT
var speed := 0.0
var pocket := -1
var rng := RandomNumberGenerator.new()
var _quality := -INF


func _clear(t: Table, a: Vector2, b: Vector2, skip: int) -> bool:
	var segment := b - a
	var length := segment.length_squared()
	if length < 0.00001:
		return false
	for i in range(1, 16):
		if i == skip or not t.live[i]:
			continue
		var delta := t.pos[i] - a
		var near := segment * clampf(delta.dot(segment) / length, 0.0, 1.0)
		if delta.distance_squared_to(near) < Table.D * Table.D * 1.03:
			return false
	return true


func plan(game) -> void:
	var t: Table = game.table
	_quality = -INF
	pocket = 0
	var start := t.pos[0]
	var chosen := start
	var fallback := -INF
	var kick := Vector2.RIGHT
	for i in range(1, 16):
		if not t.live[i] or not game.can_hit(i):
			continue
		var ball := t.pos[i]
		# If the shot is covered, try a one-rail escape before conceding a foul.
		var direct := _clear(t, start, ball, i)
		var merit := (2.5 if direct else 0.0) - start.distance_to(ball)
		if merit > fallback:
			fallback = merit
			kick = start.direction_to(ball)
		if not direct and fallback < 0:
			for axis: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				var rail := (Table.X if axis.x else Table.Z) - Table.R
				var mirror := ball + 2 * axis * (rail - ball.dot(axis))
				var path := mirror - start
				var bounce := start + path * ((rail - start.dot(axis)) / maxf(0.001, path.dot(axis)))
				if _clear(t, start, bounce, -1) and _clear(t, bounce, ball, i):
					kick = path.normalized()
					fallback = 0.0
					break
		for hole in 6:
			var goal: Vector2 = Table.POCKETS[hole]
			var out := ball.direction_to(goal)
			var ghost := ball - out * Table.D
			if absf(ghost.x) > Table.X - Table.R or absf(ghost.y) > Table.Z - Table.R:
				continue
			if not _clear(t, ball, goal, i):
				continue
			var from := start
			if game.in_hand:
				for back in [0.29, 0.16, 0.07]:
					var proposed: Vector2 = ghost - out * float(back)
					if t.free_at(0, proposed) and _clear(t, proposed, ghost, i):
						from = proposed
						break
			# On a cut the white drags the object ball a little across the
			# line. Aim slightly thinner to allow for the same throw as _contacts.
			var cut := out.angle_to(from.direction_to(ghost))
			ghost = ball - out.rotated(-clampf(cut / 7.0, -0.035, 0.035)) * Table.D
			var way := from.direction_to(ghost)
			var cosine := way.dot(out)
			if cosine < 0.38 or (ball - from).dot(way) < Table.D or not _clear(t, from, ghost, i):
				continue
			var travel := from.distance_to(ghost)
			var distance := ball.distance_to(goal)
			var rating := cosine * 1.3 - travel * 0.5 - distance * 0.75
			if hole % 3 == 1 and absf(out.y) < 0.58:
				rating -= 1.0
			if rating > _quality:
				_quality = rating
				chosen = from
				aim = way
				pocket = hole
				speed = clampf((1.0 + 0.52 * distance) / cosine + 0.36 * travel, 1.15, 4.5)
	if _quality == -INF:
		aim = kick
		speed = 2.35
	else:
		t.place(0, chosen)
	var error: float = ERROR[skill]
	aim = aim.rotated(rng.randfn(0.0, error))
	speed *= rng.randf_range(0.92, 1.08)
	if game.target() == 8:
		game.called = pocket
