# The book is another player at the bench. A hand can hold the same key,
# add a harmony or change stops while the score is playing.
extends RefCounted

const Score = preload("res://lib/midi_score.gd")
var library := preload("res://lib/songbook.gd").new()
var score := Score.new()
var active := false
var paused := false
var elapsed := 0.
var _cursor := 0
var _held := {}  # Vector2i(division,note) is distinct from hands, computer keys and live MIDI
var _quiet := false
var _previous_stops := 0
var _previous_expression := 0.


func load_book() -> void:
	if library.load_library(true):
		score = library.current.score


func change(organ: Node, delta: int) -> void:
	if library.tunes.size() < 2:
		return
	stop(organ)
	library.choose(delta)
	score = library.current.score
	organ._status()


func available() -> bool:
	return not score.events.is_empty()


func toggle(organ: Node) -> void:
	if not available():
		return
	if active:
		paused = not paused
		silence(organ,paused)
	else:
		_previous_stops = organ.wind.stops
		_previous_expression = organ.wind.expression
		_cursor = 0
		elapsed = 0.
		active = true
		paused = false
		advance(organ,0.)
	organ._status()


func silence(organ: Node, quiet: bool) -> void:
	if not active or quiet == _quiet:
		return
	_quiet = quiet
	for source: Vector2i in _held:
		if quiet:
			organ.release(source)
		else:
			organ.play(source,source.x,source.y)


func stop(organ: Node) -> void:
	if not active:
		return
	for source: Vector2i in _held:
		organ.release(source)
	_held.clear()
	if library.current:
		library.show_spread(0)
	active = false
	paused = false
	_quiet = false
	organ.registration(_previous_stops)
	organ.set_expression(_previous_expression)
	organ._status()


func advance(organ: Node, dt: float) -> void:
	if not active or paused or _quiet:
		return
	var before := int(elapsed)
	elapsed += dt
	var ms := roundi(elapsed * 1000.)
	while _cursor < score.events.size() and score.events[_cursor].x <= ms:
		_apply(organ,score.events[_cursor])
		_cursor += 1
	if library.current:
		library.follow(ms)
	if _cursor == score.events.size():
		stop(organ)
	elif int(elapsed) != before:
		organ._status()


func _apply(organ: Node, event: Vector4i) -> void:
	var channel := event.y & 15
	var source := Vector2i(channel,event.z)
	match event.y >> 4:
		8,9:
			if event.y >> 4 == 9 and event.w > 0:
				if _held.has(source):
					organ.release(source)
				_held[source] = true
				organ.play(source,channel,event.z)
			else:
				_held.erase(source)
				organ.release(source)
		11:
			if event.z == 11:
				organ.set_expression(event.w/127.)
			else:
				for key: Vector2i in _held.keys():
					if key.x == channel:
						organ.release(key)
						_held.erase(key)
		12:
			# An automatic recall must never overwrite a player's combination,
			# even if the SET piston happens to be armed.
			organ.registration(organ.memory[event.z])
			organ.cabinet.push(event.z+1,false)
			if event.x > 0:
				organ.wind.click()


func hint() -> String:
	var label := "Enter   Play"
	if active:
		var action := "Resume" if paused else "Pause"
		var seconds := ceili(score.duration / 1000.)
		label = "%d:%02d / %d:%02d     Enter   %s     Backspace   Stop" % [
				int(elapsed)/60,int(elapsed)%60,seconds/60,seconds%60,action]
	if library.tunes.size() > 1:
		label += "     PgUp / PgDn   Tune"
	return score.title + "     " + label
