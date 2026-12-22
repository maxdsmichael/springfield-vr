# Run with godot --headless --xr-mode off --path godot -s res://tests/test_pool.gd
extends SceneTree

const Game := preload("res://lib/pool/game.gd")
const Bot := preload("res://lib/pool/opponent.gd")
const Table := Game.Table
var failures := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL pool ", message)


func _initialize() -> void:
	_scores()
	_rules()
	_physics()
	_solo()
	print("POOL tests complete, failures=", failures)
	quit(1 if failures else 0)


func _scores() -> void:
	for case: Array in [[10, 12, 300], [5, 21, 150], [4, 20, 80], [0, 20, 0]]:
		var b := Game.Bowling.new()
		for n in case[1]:
			check(not b.finished, "early finish")
			b.run = case[0]
			b.finish_run()
		check(b.finished and b.total() == case[2], "total %s" % case[2])
	var b := Game.Bowling.new()
	for n in [10, 7, 3, 6, 2]:
		b.run = n
		b.finish_run()
		if n == 10:
			check(b.displayed_score() == "10+", "pending bonus is visible")
	check(b.total() == 44 and b.marks(0) == "X" and b.marks(1) == "7/", "strike and spare bonuses")
	for n in [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 10, 7, 3]:
		b.run = n
		b.finish_run()
	check(b.finished and b.total() == 64 and b.marks(9) == "X7/", "tenth frame fill balls")


func _shot(game: Game, first: int, pots: Array, pocket := 2, rail := true) -> void:
	check(game.shoot(Vector2.RIGHT, 1, Vector2.ZERO), "stroke accepted")
	var t := game.table
	t.stop()
	t.first = first
	t.rail_after = rail
	for i in pots:
		t.pots.append(i)
		t.holes.append(pocket)
		t.live[i] = 0
	game.finish()


func _rules() -> void:
	var g := Game.new()
	g.start(Game.EIGHT)
	_shot(g, 1, [10, 1])
	check(g.suit == 2 and not g.ai and g.left(1) == 6 and g.left(2) == 6, "first legal pot decides")
	_shot(g, 8, [])
	check(g.ai and g.in_hand and "8 first" in g.event, "wrong first ball")
	_shot(g, 2, [0, 2])
	check(not g.ai and g.in_hand and g.table.live[0] and "Scratch" in g.event, "scratch and pot")
	_shot(g, 9, [], 0, false)
	check(g.ai and g.in_hand and "rail" in g.event, "no rail")
	_shot(g, 3, [8])
	check(g.over and "You win" in g.event, "early eight loses")
	g.start(Game.EIGHT)
	_shot(g, 1, [8])
	check(g.over and "AI wins" in g.event and "Early 8" in g.event, "eight on the break is early")
	for outcome in ["called", "wrong", "scratch", "early"]:
		g.start(Game.EIGHT)
		_shot(g, 1, [1, 2, 3, 4, 5, 6])
		if outcome == "early":
			_shot(g, 7, [7, 8])
		else:
			_shot(g, 7, [7])
			check(not g.shoot(Vector2.RIGHT, 1, Vector2.ZERO), "must call")
			g.called = 1 if outcome == "wrong" else 2
			_shot(g, 8, [8, 0] if outcome == "scratch" else [8])
		check(g.over and ("You win" in g.event) == (outcome == "called"), outcome)


func settle(t: Table) -> void:
	for i in 1800:
		if not t.moving:
			return
		t.advance(1.0 / 72)
	check(false, "never slept")


func _physics() -> void:
	var g := Game.new()
	var t := g.table
	g.start(Game.EIGHT)
	var begin := Time.get_ticks_usec()
	g.shoot(Vector2.RIGHT, 6.0, Vector2.ZERO)
	settle(t)
	print("BREAK first=", t.first, " pots=", t.pots, " elapsed us=", Time.get_ticks_usec() - begin)
	check(t.first == 1 and (t.rail_after or t.pots.size() > 0), "physical break")
	for i in 16:
		if t.live[i]:
			check(absf(t.pos[i].x) < Table.X + Table.R and absf(t.pos[i].y) < Table.Z + Table.R, "off table")
	for hole in 6:
		t.clear()
		var goal: Vector2 = Table.POCKETS[hole]
		var way := goal.normalized()
		t.place(0, goal - way * 0.7)
		t.place(1, goal - way * 0.34)
		t.strike(way, 1.35, Vector2.ZERO)
		settle(t)
		check(t.first == 1 and t.pots.has(1) and t.holes[0] == hole, "pocket %d %d %s %s %s" % [hole, t.first,t.pots,t.holes,t.pos[1]])
	for spin in [-0.44, 0.44]:
		t.clear()
		t.place(0, Vector2(-0.12, 0))
		t.place(1, Vector2.ZERO)
		t.strike(Vector2.RIGHT, 2.0, Vector2(0, spin))
		t.advance(0.18)
		check((t.pos[0].x + Table.D) * spin > 0, "follow and draw")
	t.clear()
	t.place(0, Vector2.ZERO)
	t.place(8, Vector2(0.28, 0.0))
	g.breaking = false
	g.suit = 2
	g.ai = true
	var bot := Bot.new()
	bot.skill = 2
	bot.rng.seed = 15
	bot.plan(g)
	check(g.called >= 0 and g.shoot(bot.aim, bot.speed, Vector2.ZERO), "AI calls")
	settle(t)
	g.finish()
	check(g.over and "AI wins" in g.event, "AI pots its called eight %s %s %s %s" % [g.event,bot.aim,t.pots,t.pos[8]])


func _solo() -> void:
	var g := Game.new()
	g.start(Game.BOWLS)
	_shot(g, 1, [1, 2, 0])
	check(g.in_hand and g.left() == 10 and g.bowling.run == 0, "free break")
	_shot(g, 1, [1, 2, 3])
	_shot(g, 4, [])
	check(g.in_hand and g.bowling.marks(0) == "3", "second visit")
	_shot(g, 4, [4, 5, 6, 7, 8, 9, 10])
	check(g.breaking and g.bowling.marks(0) == "3/", "spare")
	g.start(Game.STRAIGHT)
	g.table.place(15, Vector2(-0.48, 0.2))
	_shot(g, 1, range(1, 15))
	check(g.left() == 15 and g.run == 14 and g.table.pos[15] == Vector2(-0.48, 0.2), "continuous rack")
	_shot(g, 15, [])
	check(g.run == 0 and g.best == 14, "high run")
	g.start(Game.GHOST)
	_shot(g, 1, [1, 9])
	check(g.in_hand and g.target() == 2 and g.table.live[9], "ghost break")
	_shot(g, 3, [9])
	check(g.losses == 1 and g.breaking, "ghost foul")
	_shot(g, 1, [])
	_shot(g, 1, [9])
	check(g.wins == 1, "ghost combination")
	g.start(Game.PRACTICE)
	_shot(g, 1, [1, 2])
	g.retry()
	check(g.left() == 15, "retry")
