# A roll is a run at the table, ending with the first miss or a clear.
# Keep rolls as well as frame boundaries. A spare needs the next roll,
# a strike needs two and scoring must wait until those rolls exist.
extends RefCounted

var rolls: Array[int] = []
var frames: Array[int] = [0]
var run := 0
var finished := false


func finish_run() -> String:
	var index := frames.back() as int
	var last := frames.size() == 10
	var which := rolls.size() - index
	rolls.append(run)
	run = 0
	var score := rolls.back() as int
	var spare := (which == 1 or (which == 2 and rolls[index] == 10)) and rolls[-2] < 10 and rolls[-2] + score == 10
	var result := "Spare!" if spare else ("Strike!" if score == 10 else "%d down" % score)
	if last:
		finished = which == 2 or (which == 1 and rolls[index] != 10 and not spare)
	elif score == 10 or which == 1:
		frames.append(rolls.size())
	return result


func new_rack() -> bool:
	if finished:
		return false
	var count := rolls.size() - int(frames.back())
	if count == 0:
		return true
	if frames.size() < 10:
		return false
	return rolls[-1] == 10 or (count == 2 and rolls[-2] != 10)


func marks(f: int) -> String:
	if f >= frames.size():
		return ""
	var end := frames[f + 1] if f + 1 < frames.size() else rolls.size()
	var s := ""
	for i in range(frames[f], end):
		var is_pair := i > frames[f] and (i == frames[f] + 1 or rolls[frames[f]] == 10)
		if is_pair and rolls[i - 1] < 10 and rolls[i] + rolls[i - 1] == 10:
			s += "/"
		else:
			s += "X" if rolls[i] == 10 else ("–" if rolls[i] == 0 else str(rolls[i]))
	return s


func displayed_score() -> String:
	# A strike has already earned ten even while both bonus rolls are pending.
	# Only completed frames belong in the official running total.
	if not finished:
		var pending := 0
		for f in frames.size() - 1:
			var start := frames[f]
			if rolls.size() - start < 3 and (rolls[start] == 10 or rolls[start] + rolls[start + 1] == 10):
				pending += rolls[start]
				if start + 1 < rolls.size():
					pending += rolls[start + 1]
		for i in range(frames.back(), rolls.size()):
			pending += rolls[i]
		if pending > 0:
			return "%d+" % (total() + pending)
	return str(total())


func total(through := 9) -> int:
	var sum := 0
	for f in mini(through + 1, frames.size()):
		var start := frames[f]
		if f == 9:
			if finished:
				for i in range(start, rolls.size()):
					sum += rolls[i]
			break
		if start + 1 >= rolls.size():
			break
		var pair := rolls[start] + rolls[start + 1]
		if rolls[start] == 10 or pair == 10:
			if start + 2 >= rolls.size():
				break
			sum += rolls[start + 2]
		sum += pair
	return sum
