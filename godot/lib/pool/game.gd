# House rules. The shot is judged once, after the last ball stops.
extends RefCounted

const Table := preload("res://lib/pool/table.gd")
const Bowling := preload("res://lib/pool/bowlliards.gd")
enum { EIGHT, BOWLS, STRAIGHT, GHOST, PRACTICE }
const MODES := ["8-BALL", "BOWLLIARDS", "14.1   STRAIGHT POOL", "9-BALL   GHOST", "FREE PRACTICE"]
const GROUPS := ["Open", "Solids", "Stripes"]
const RACE := 5

var table := Table.new()
var mode := EIGHT
var ai := false
var suit := 0  # the human's group
var breaking := true
var in_hand := false
var called := -1
var over := false
var event := ""
var run := 0
var best := 0
var wins := 0
var losses := 0
var bowling := Bowling.new()
var _target := 0
var _before := PackedVector2Array()
var _standing := PackedByteArray()


func start(which: int) -> void:
	mode = which
	ai = false
	suit = 0
	run = 0
	wins = 0
	losses = 0
	over = false
	bowling = Bowling.new()
	_rack()
	event = "You break  •  First pot decides groups" if mode == EIGHT else "Break to start"
	if mode == PRACTICE:
		event = "Move any ball  •  Retry repeats a shot"


func _rack() -> void:
	breaking = true
	in_hand = false
	called = -1
	_standing.clear()
	table.clear()
	table.place(0, Table.HEAD)
	var rows := [1, 2, 3, 4, 5]
	var ids := [1, 10, 3, 12, 8, 6, 7, 14, 2, 11, 5, 9, 4, 13, 15]
	if mode == BOWLS:
		rows = [1, 2, 3, 4]
		ids = range(1, 11)
	elif mode == GHOST:
		rows = [1, 2, 3, 2, 1]
		ids = [1, 4, 7, 5, 9, 3, 8, 6, 2]
	_triangle(ids, rows)


func _triangle(ids: Array, rows: Array, skip_apex := false) -> void:
	var k := 0
	for i in rows.size():
		for j in rows[i]:
			if skip_apex and i == 0:
				continue
			var p := Table.FOOT + Vector2(i * sqrt(0.75), j - (rows[i] - 1) * 0.5) * (Table.D + 0.00005)
			table.place(ids[k], p)
			k += 1


func group(ball: int) -> int:
	if ball <= 0 or ball == 8:
		return 0
	return 1 if ball < 8 else 2


func left(g := 0) -> int:
	var n := 0
	for i in range(1, 16):
		if table.live[i] and (g == 0 or group(i) == g):
			n += 1
	return n


func target() -> int:
	if mode == GHOST:
		for i in range(1, 10):
			if table.live[i]:
				return i
	if mode != EIGHT or suit == 0:
		return 0
	var g := 3 - suit if ai else suit
	return 8 if left(g) == 0 else g


func can_hit(i: int) -> bool:
	if mode == EIGHT:
		return _legal(i, target())
	return mode != GHOST or i == target()


func _legal(i: int, want: int) -> bool:
	if want == 8:
		return i == 8
	return i != 8 and (want == 0 or group(i) == want)


func shoot(direction: Vector2, speed: float, offset: Vector2) -> bool:
	if over or table.moving or not table.live[0] or direction.is_zero_approx():
		return false
	_target = target()
	if mode == EIGHT and _target == 8 and called < 0:
		event = "Call the 8  •  Tap a pocket first"
		return false
	if mode == PRACTICE:
		_before = table.pos.duplicate()
		_standing = table.live.duplicate()
	in_hand = false
	table.strike(direction, speed, offset)
	return true


func retry() -> void:
	if mode != PRACTICE or _standing.is_empty() or table.moving:
		return
	table.clear()
	table.pos = _before.duplicate()
	table.live = _standing.duplicate()
	event = "Shot restored"


func _foul() -> String:
	if 0 in table.pots:
		return "Scratch"
	if table.first < 0:
		return "No ball hit"
	if mode == EIGHT and not _legal(table.first, _target):
		return "Hit 8 first" if table.first == 8 else "Hit %d first" % table.first
	if mode == GHOST and table.first != _target:
		return "Hit %d before %d" % [table.first, _target]
	if table.pots.is_empty() and not table.rail_after:
		return "No rail after contact"
	return ""


func finish() -> void:
	var was_break := breaking
	breaking = false
	var foul := _foul()
	var count := table.pots.size() - int(0 in table.pots)
	match mode:
		EIGHT:
			_eight(foul)
		BOWLS:
			_bowls(foul, count, was_break)
		STRAIGHT:
			_straight(foul, count)
		GHOST:
			_ghost(foul, count, was_break)
		PRACTICE:
			event = "%d down  •  %d left" % [count, left()] if foul == "" else foul
			if not table.live[0]:
				_hand()
			if left() == 0:
				event = "Table clear  •  Rack or retry"
	called = -1


func _hand() -> void:
	in_hand = true
	if not table.live[0]:
		table.spot(0, Table.HEAD)


func _eight(foul: String) -> void:
	if 8 in table.pots:
		var reason := ""
		if _target != 8:
			reason = "Early 8"
		elif foul != "":
			reason = foul
		elif called != table.holes[table.pots.find(8)]:
			reason = "Wrong pocket"
		var won := (reason == "") != ai
		event = ("You win!" if won else "AI wins") + "  •  " + ("Called 8" if reason == "" else reason)
		over = true
		return
	if foul != "":
		ai = not ai
		_hand()
		event = foul + ("  •  AI has ball in hand" if ai else "  •  Move the cue ball")
		return
	var mine := false
	var assigned := 0
	for i in table.pots:
		if i == 8:
			continue
		if suit == 0:
			suit = 3 - group(i) if ai else group(i)
			assigned = group(i)
		if group(i) == (3 - suit if ai else suit):
			mine = true
	if assigned:
		event = ("AI made " if ai else "You made ") + GROUPS[assigned].to_lower()
		event += "  •  You're " + GROUPS[suit].to_lower()
	elif mine:
		event = "AI shoots again" if ai else "Shoot again"
	else:
		ai = not ai
		event = "AI to shoot" if ai else "Your shot"


func _replace_pots() -> void:
	for i in table.pots:
		if i != 0:
			table.spot(i)


func _bowls(foul: String, count: int, was_break: bool) -> void:
	if was_break:
		_replace_pots()
		_hand()
		event = "Ball in hand  •  Run all 10"
		return
	if foul == "":
		bowling.run += count
	else:
		_replace_pots()
	if foul == "" and count > 0 and left() > 0:
		event = "%d down this turn  •  Keep going" % bowling.run
		return
	var result := bowling.finish_run()
	if bowling.finished:
		over = true
		event = "Final score   %d / 300" % bowling.total()
	elif bowling.new_rack():
		_rack()
		event = result + "  •  Break again"
	else:
		_hand()
		event = (result if foul == "" else foul) + "  •  Ball in hand"


func _straight(foul: String, count: int) -> void:
	if foul != "" or count == 0:
		if foul != "":
			_replace_pots()
			_hand()
		event = ("%s  •  Run of %d" % [foul if foul else "Miss", run])
		run = 0
		return
	run += count
	best = maxi(run, best)
	event = "Run of %d" % run
	if left() > 1:
		return
	var ids := []
	var last := -1
	for i in range(1, 16):
		if table.live[i]:
			last = i
		else:
			ids.append(i)
	_triangle(ids, [1, 2, 3, 4, 5], last > 0)
	# Leave the break ball and the white where they stopped unless the rack covers them.
	if last > 0 and not table.free_at(last, table.pos[last]):
		table.spot(last, Table.HEAD if table.free_at(last, Table.HEAD) else Vector2.ZERO)
	if not table.free_at(0, table.pos[0]):
		table.spot(0, Table.HEAD)
		_hand()
	event = "Fresh rack  •  Keep the run going"


func _ghost(foul: String, count: int, was_break: bool) -> void:
	if was_break:
		if not table.live[9]:
			table.spot(9)
		_hand()
		event = "Ball in hand  •  Lowest first"
		return
	if foul == "" and count and table.live[9]:
		event = "Next up   %d" % target()
		return
	if foul == "" and not table.live[9]:
		wins += 1
		event = "You took the rack"
	else:
		losses += 1
		event = (foul if foul else "Miss") + "  •  Ghost scores"
	if maxi(wins, losses) == RACE:
		over = true
		event = "You beat the ghost!" if wins == RACE else "Ghost wins"
	else:
		_rack()


func score() -> String:
	match mode:
		EIGHT:
			if suit == 0:
				return "Open table   •   Solids %d    Stripes %d" % [left(1), left(2)]
			return "You   %s %d left    |    AI   %s %d left" % [GROUPS[suit], left(suit), GROUPS[3 - suit], left(3 - suit)]
		BOWLS:
			return "Frame %d    •    Run %d    •    Score %s" % [bowling.frames.size(), bowling.run, bowling.displayed_score()]
		STRAIGHT:
			return "Run   %d      Best   %d      Left   %d" % [run, best, left()]
		GHOST:
			return "You %d    •    Ghost %d    •    First to %d" % [wins, losses, RACE]
	return "%d on the table" % left()
