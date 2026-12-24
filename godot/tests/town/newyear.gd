extends Node
## New Year at Town Hall, tick by tick: every number and its moment, the one lamp that is wrong, both ways
## to let the ball go, the one blow on the real roof, and everything that may come between. Run in the PC
## town at 72 Hz.
const Flaps := preload("res://town/seasons/newyear/flaps.gd")
const Ball := preload("res://town/seasons/newyear/ball.gd")
const Landing := preload("res://town/travel/landing.gd")
const TICK := 1.0 / 72.0
const BLOCK := "C3"
const OPERATOR := Vector3(-57.70, -.34, 86.15)
const ZERO := 1.75         # seconds from the latch to the roof
const QUICK_COUNT := [[7, 0.0], [6, .25], [5, .5], [4, .75], [3, 1.0], [2, 1.25], [1, 1.5], [0, 1.75]]

var _town: Node
var _show: Node3D
var _rig: Player
var _down := {}
var _squeeze: Callable
var _failed := 0
var _count := 0
var _log := []            # what changed, to what, and when on the show's clock
var _last := []
var _hits := []
var _shards := []
var _mended := 0
var _wet := 0
var _set := 0             # times somebody set the house's clocks
var _born: Array[String] = []
var _first := []           # all that happened in the first show
var _fresh := []           # how the stage stood as it began
var _sky := Rockets.new()
var _real: Node3D          # the fireworks themselves, or null where they are not built yet


# Stands in for the fireworks, which last for almost a minute. It says when it was asked.
class Rockets extends Node3D:
	var long := 3.0
	var asked := PackedFloat32Array()
	var stops := 0

	func show_at(seconds: float) -> void:
		asked.append(seconds)
		visible = seconds < long

	func stop() -> void:
		stops += 1
		hide()


func _check(ok: bool, label: String, seen: Variant = "") -> void:
	_count += 1
	if not ok:
		_failed += 1
		print("NEW YEAR FAIL ", label, "  ", seen)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


# Until the show's clock has reached this moment.
func _reach(when: float) -> void:
	for i in 72 * 30:
		if _show.clock >= when - .0005 or _show.state in ["ready", "off", "done"]:
			return
		await get_tree().physics_frame


func _over() -> void:
	for i in 72 * 40:
		if _show.state == "done":
			return
		await get_tree().physics_frame
	_check(false, "the show ends", [_show.state, _show.clock])


# After each tick, what is different.
func _listen() -> void:
	var shown: PackedInt32Array = _show.flaps.shown
	var astray := 0
	if _show.state == "stuck" and _show.clock < 9.9:
		for i in shown.size():
			astray += int(shown[i] != 8 and i != Flaps.LONE and (i < Flaps.YEAR or i > Flaps.LONE))
	var year := 0
	for i in 4:
		year = year * 10 + shown[Flaps.YEAR + i]
	var now := [_show.state, shown[Flaps.HALL], shown[Flaps.LONE], year, shown[-1], astray]
	for i in now.size():
		if _last.is_empty() or now[i] != _last[i]:
			_log.append([["state", "hall", "lone", "year", "street", "astray"][i], now[i], _show.clock])
	_last = now


func _start() -> void:
	_log.clear()
	_last.clear()
	_hits.clear()
	_shards.clear()
	_show.start()
	_listen()


func _said(what: String) -> Array:
	return _log.filter(func(e: Array) -> bool: return e[0] == what).map(func(e: Array) -> Array: return [e[1], e[2]])


# The same things in the same order, each on its tick.
func _same(seen: Array, want: Array, slack := TICK * .5) -> bool:
	if seen.size() != want.size():
		return false
	for i in want.size():
		if seen[i][0] != want[i][0] or absf(seen[i][1] - want[i][1]) > slack:
			return false
	return true


func _hands() -> Vector3:
	return _show.clocks._paint.get_shader_parameter("hands") / TAU * 60.0


# Seconds from the real time to the house's own. None, or one if a second ends in between.
func _house_ahead() -> int:
	var real := Time.get_time_dict_from_system()
	var house: Dictionary = _town.house.time_dict()
	return posmod((house.hour - real.hour) * 3600 + (house.minute - real.minute) * 60 + house.second - real.second, 86400)


func _awake(root: Node) -> Array[String]:
	var found: Array[String] = []
	for node: Node in [root] + root.find_children("*", "", true, false):
		if node.can_process() and (node.is_processing() or node.is_physics_processing()):
			found.append(str(root.get_path_to(node)))
	return found


func _fingerprint() -> Array:
	return [_log.duplicate(true), _hits.duplicate(true), _shards.duplicate(true), _show.ball._at.duplicate(),
			_show.ball._popped.keys(), _show.ball._ball.position.y]


# How the stage stands.
func _stage() -> Array:
	return [_show.state, _show.clock, _show.release, _show.ball.height(), _show.ball.hit, _show.ball._at.duplicate(), _show.ball._popped.keys(),
			_show.ball._paint.get_shader_parameter("crush"), _show.ball._paint.get_shader_parameter("whole"), _show.flaps.shown.duplicate(), _hands(),
			_show.clocks._paint.get_shader_parameter("cracked"), _show.stand._slide.visible, _show.stand._slide.position, _show.stand.handle.grip.enabled,
			_show.stand.burnt(), _show.roof.keep.call(), _show.banner.spent()]


func _hold(hand: XRController3D, at: Vector3) -> void:
	hand.global_transform = Transform3D(Basis.IDENTITY, at)
	await _frames(4)
	_down[hand] = true
	await _frames(7)


func _let_go(hand: XRController3D) -> void:
	_down[hand] = false
	await _frames(8)
	hand.position.y = .24


# A fingertip that comes at the button from in front and goes on past its face.
func _poke(button: PushButton) -> void:
	for i in 24:
		var tip: Vector3 = button._out_at() - button._into * lerpf(.10, button._face - button.travel - .004, i / 23.0)
		PushButton.fake_tips = [[tip, tip]]
		await _frames(1)
	PushButton.fake_tips = []
	await _frames(12)


func _mouse(pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	_town.travel._input(event)


func _power(on: bool) -> void:
	_town.grid.set_power(BLOCK, on)


# The calendar puts the show up and takes it down. One that does not know New Year yet leaves it to us.
func _dress(on: bool) -> void:
	if _town.seasons.HOLIDAYS.has("newyear"):
		_town.seasons._set_event("newyear" if on else "none")
		_town.seasons._apply()
	else:
		_show.dress(on)


func run(town: Node) -> void:
	_town = town
	_show = town.new_year
	_rig = town.player
	_squeeze = town.grabber.squeeze
	town.grabber.squeeze = func(c: XRController3D, _threshold: float) -> bool: return _down.get(c, false)
	_real = _show.shells
	_show.add_child(_sky)
	_show.shells = _sky
	_show.crashed.connect(func(at: Vector3, normal: Vector3, speed: float) -> void: _hits.append([_show.clock, at, normal, speed]))
	_show.shard.connect(func(at: Vector3, velocity: Vector3) -> void: _shards.append([at, velocity]))
	_show.replayed.connect(func() -> void: _mended += 1)
	_show.banner.tipped.connect(func() -> void: _wet += 1)
	town.house.time_set.connect(func() -> void: _set += 1)
	get_tree().physics_frame.connect(_listen)
	get_tree().node_added.connect(func(node: Node) -> void:
		var up := node   # what the fire takes hold of near the burning roof is not the show's
		while up and not up.has_meta(&"fuel") and not up.has_meta(&"burns"):
			up = up.get_parent()
		if up:
			return
		if _show.is_ancestor_of(node) or _show.roof.is_ancestor_of(node) or node is AudioStreamPlayer3D:
			_born.append(node.stream.resource_path if node is AudioStreamPlayer3D and node.stream else str(town.get_path_to(node))))
	town.seasons._scene("night", "winter", "flurries")
	await _frames(20)
	await _undressed()
	await _untouched()
	await _by_hand()
	await _by_mouse()
	await _held_short()
	await _interrupted()
	await _fireworks()
	print("NEW YEAR %d checks, %d failures" % [_count, _failed])
	get_tree().quit(1 if _failed else 0)
	await get_tree().create_timer(60.0).timeout


# ---------- before New Year, and how it is put up ----------

func _undressed() -> void:
	_check(_show.state == "off" and not _show.visible and not _show.roof.visible, "nothing before New Year")
	_check(_ray(Vector3(-57, 14, 55.8), Vector3(-57, 12, 55.8)).get("collider") != _show.roof.body, "no boards to touch")
	_check(_awake(_show).is_empty(), "asleep while put away", _awake(_show))
	var usual: Vector3 = _town.destinations.square
	_show.start()
	_check(_show.state == "off", "START does nothing before New Year")
	_dress(true)
	await _frames(3)
	_check(_show.state == "ready" and _show.visible and _show.roof.visible, "dressed and waiting")
	_check(_show.clock < 0.0 and _hands().z < -9.9 and _hands().z > -10.1, "the clocks wait at ten to", _hands())
	_check(_show.flaps.shown[Flaps.HALL] == 10 and _show.flaps.shown[Flaps.LONE] == 10 and _show.flaps.shown[-1] == 10, "tens all over town")
	_check(_awake(_show).is_empty(), "asleep while it waits", _awake(_show))
	_town.landscape.finish()
	var white: float = _town.landscape.roofs.get_shader_parameter("snow")
	_check(white > .7, "the roofs are white, though only a few flakes fall", white)
	_boards()
	_sign()
	_view()
	var at: Vector3 = _town.destinations.square
	var feet := Landing.new().check(_show.get_world_3d().direct_space_state, at, 1.65)
	_check(at != usual and feet.is_finite() and feet.distance_to(at) < .06, "stop 9 is a free spot behind the desk", feet)
	_dress(false)
	_check(_town.destinations.square == usual, "the usual stop 9 comes back")
	_town.landscape.finish()
	_check(_town.landscape.roofs.get_shader_parameter("snow") < .3, "and the usual thin snow of light flurries", _town.landscape.roofs.get_shader_parameter("snow"))
	_dress(true)
	await _frames(3)


# The wood: what is drawn is what is solid, whole from end to end.
func _boards() -> void:
	var roof: Node3D = _show.roof
	var edge: MeshInstance3D = roof.edge
	_check(roof.get_parent() == _town and not _show.is_ancestor_of(roof), "the boards belong to the town")
	_check(roof.body.get_meta("prop") == edge and edge.get_meta("extras").material == "wood", "the boards say they are wood")
	_check(roof.body.get_child(0).shape.get_faces() == edge.mesh.get_faces(), "solid where it is drawn")
	var holes := 0
	for i in 116:
		var x := -5.75 + i * .1
		var top := 13.23 - absf(x) * .3657
		for z: float in [55.68, 55.9, 55.975]:
			var met := _ray(Vector3(-55 + x, top + .5, z), Vector3(-55 + x, top - .12, z))
			holes += int(met.get("collider") != roof.body)
	_check(holes == 0, "wood without a gap from end to end", holes)


# The old sign keeps behind its paper and inside its own board, or the joke is out before the paper burns.
func _sign() -> void:
	var enamel: MeshInstance3D = _show.banner.find_child("Enamel sign", true, false)
	var astray := 0
	for p: Vector3 in enamel.mesh.get_faces():
		astray += int(p.z > _show.banner._wave(p.x, p.y) - .003 or absf(p.x) > 4.56 or p.y > .45 or p.y < -.51)
	_check(astray == 0, "nothing of the old sign shows beside the paper", astray)


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return _show.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Layers.WORLD | Layers.FURNITURE))


# What the operator must be able to see, standing and seated, and from where you arrive.
func _view() -> void:
	var arrival: Vector3 = _town.destinations.square
	var hidden: Array[String] = []
	var statue: MeshInstance3D = _town.find_child("Founder monument", true, false)
	var bronze := statue.mesh.generate_triangle_mesh()
	for eye: Vector3 in [OPERATOR + Vector3.UP * 1.65, OPERATOR + Vector3.UP * 1.15, arrival + Vector3.UP * 1.65, arrival + Vector3.UP * 1.15]:
		var marks := {
			"ball at the top": Vector3(-55, 21.4, 56.4), "point of the roof": Vector3(-55, 13.35, 56.05),
			"west end": Vector3(-60.6, 11.3, 56.05), "east end": Vector3(-49.4, 11.3, 56.05),
			"clock": _show.clocks.GABLE + Vector3.BACK * .1, "top of the clock": _show.clocks.GABLE + Vector3(0, .75, .1),
			"countdown, left": Vector3(-63.1, 7.6, 56.1), "countdown, right": Vector3(-61.3, 7.6, 56.1),
			"the 2": Vector3(-49.4, 7.6, 56), "the 6": Vector3(-46.4, 7.6, 56),
			"bucket": _show.banner.BUCKET + Vector3.BACK * .3, "HAPPY": Vector3(-58.2, 9.35, 56.1),
			"left lantern": Vector3(-58.6, 3.83, 73.75),
		}
		for what: String in marks:
			var way: Vector3 = marks[what]
			var met := _ray(eye, way)
			if not met.is_empty() or not bronze.intersect_segment(statue.to_local(eye), statue.to_local(way)).is_empty():
				hidden.append("%s from %s" % [what, eye])
	_check(hidden.is_empty(), "nothing stands in the way", hidden)


# ---------- a whole show, and the same again ----------

func _untouched() -> void:
	_start()
	_fresh = _stage()
	_check(_show.state == "count" and is_equal_approx(_show.clock, -3.0), "three seconds to look up")
	await _reach(-1.0)
	_check(_show.flaps.shown[-1] == Flaps.BLANK, "the lamps go blank first")
	_born.clear()
	await _reach(2.9)
	_check(absf(_hands().z + 8.0) < .05, "eight seconds to go on the clocks", _hands())
	_check(absf(_show.ball.height() - (21.4 - 13.28 - .9)) < .01, "two steps down", _show.ball.height())
	await _reach(3.0 + 8 * TICK)
	_check(absf(_show.ball.height() - (21.4 - 13.28 - .9 - .12)) < .03, "seven is due, and it snags", _show.ball.height())
	await _reach(3.5)
	_check(_trying() == _show.flaps.shown.size() - 4, "every card in town starts for seven", _trying())
	await _reach(4.0 - TICK)
	_check(_trying() == 0 and absf(_show.ball.height() - (21.4 - 13.28 - .9)) < .01, "and goes back to eight, the ball too")
	await _reach(4.25)
	_check(_trying() == 0 and _show.flaps.shown[Flaps.LONE] == 7, "one lamp believes in seven")
	_check(not _show.stand.handle.grip.enabled and not _show.stand._slide.visible, "no handle yet")
	await _reach(4.9)
	_show.pull()
	_check(_show.state == "stuck", "nothing to pull before five")
	await _reach(5.2)
	_check(_show.stand.handle.grip.enabled and _show.stand._slide.visible, "the red handle is out")
	_check(_show.stand._alarm.get_shader_parameter("power") > 1.0, "and its plate lights up")
	await _over()
	_check(_same(_said("state"), [["count", -3.0], ["stuck", 3.0], ["fall", 10.0], ["done", _show.clock]]), "count, stuck, fall, done", _said("state"))
	var numbers := [[Flaps.BLANK, -3.0], [10, 0.0], [9, 1.0], [8, 2.0]]
	for entry: Array in QUICK_COUNT:
		numbers.append([entry[0], 10.0 + entry[1]])
	_check(_same(_said("hall"), numbers), "the numbers on the hall, each on its tick", _said("hall"))
	var street := _said("street").slice(1)    # the first of them is the ten it had
	_check(street.size() == numbers.size(), "the last lamp in the street shows them all", street)
	for i in mini(street.size(), numbers.size()):
		var late: float = street[i][1] - numbers[i][1]
		_check(street[i][0] == numbers[i][0] and late > 0.0 and late < .35, "the street answers the hall", [street[i], numbers[i]])
	var alone := _said("lone").filter(func(e: Array) -> bool: return e[1] > 2.5 and e[1] < 9.9)
	_check(_same(alone, [[7, 4.0], [8, 4.5]]), "the rogue 7, for half a second", alone)
	_check(alone.size() == 2 and roundi((alone[1][1] - alone[0][1]) / TICK) == 36, "exactly 36 ticks")
	_check(_said("astray").size() == 1, "and on no other board", _said("astray"))
	var lamp: Vector3 = _show.flaps._places[Flaps.LONE].origin
	_check(Vector2(lamp.x, lamp.z).distance_to(Vector2(-58.6, 73.6)) < .05, "it is the left lantern of the square", lamp)
	_check(_same(_said("year"), [[2026, -3.0], [2027, 11.75]]), "2026 turns to 2027 at midnight", _said("year"))
	var alone_in_it: Array = _show._beats.filter(func(b: Array) -> bool: return b[0] > 3.95 and b[0] < 4.95).map(func(b: Array) -> String: return b[1].get_method())
	_check(alone_in_it == ["_try_again", "_sorry"], "in that second one horn is all there is to hear", alone_in_it)
	_check(absf(_show.release - 10.0) < TICK * .5, "the latch gives way eight seconds after the first eight", _show.release)
	_blow(10.0)
	_check(_hands() == Vector3.ZERO, "every clock stands at twelve", _hands())
	_check(_set == 0 and _house_ahead() < 2, "the house keeps its own time", [_set, _house_ahead()])
	_check(_show.clocks._paint.get_shader_parameter("cracked") == 1.0, "the cracks have run out")
	_check(_show.ball._ball.is_visible_in_tree() and _show.ball._paint.get_shader_parameter("crush") > .99
			and absf(_show.ball.height() - _show.ball._ridge - .40) < .01, "the wreck stays on the point of the roof", _show.ball.height())
	_check(_awake(_show).is_empty(), "asleep when it is done", _awake(_show))
	_check(_born.is_empty(), "nothing new is made during a show", _born)
	_first = _fingerprint()
	_mended = 0
	_start()
	_check(_mended == 1 and _show.state == "count" and _show.clock == -3.0, "START on a finished show puts all back and starts")
	var now := _stage()
	for i in now.size():
		_check(now[i] == _fresh[i], "part %d of the stage stands as it did before the first show" % i, [now[i], _fresh[i]])
	_check(_show.clocks._paint.get_shader_parameter("cracked") == 0.0 and _show.flaps.shown[Flaps.YEAR + 3] == 6
			and _show.ball._popped.is_empty() and not _show.ball.hit, "a whole wall, 2026 and a whole ball")
	await _over()
	_the_same("a replay is the same")


# To the last bit: what happened when, the blow, and where every splinter lies.
func _the_same(label: String) -> void:
	var now := _fingerprint()
	for i in now.size():
		_check(now[i] == _first[i], label + ": " + ["log", "blow", "hot splinters", "where they lie", "sockets", "wreck"][i])


# Cards that are on their way to a number they will not reach.
func _trying() -> int:
	var f: Node = _show.flaps
	var n := 0
	for i in f.shown.size():
		n += int(f._moving[i] and f._how[i] == Flaps.TRY)
	return n


# One blow, on the drawn point of the roof, at zero.
func _blow(release: float) -> void:
	_check(_hits.size() == 1, "one crash", _hits.size())
	if _hits.is_empty():
		return
	var at: Vector3 = _hits[0][1]
	var peak := Vector3(0, -INF, 0)
	for p: Vector3 in _show.roof.edge.mesh.get_faces():
		if p.y > peak.y + .0001 or absf(p.y - peak.y) < .0001 and absf(p.z - at.z) < absf(peak.z - at.z):
			peak = p
	_check(absf(at.x + 55) < .03 and absf(at.y - peak.y) < .03, "on the drawn point of the roof", [at, peak])
	var met := _ray(at + Vector3.UP * .1, at + Vector3.DOWN * .1)
	_check(met.get("collider") == _show.roof.body, "which is the real wood")
	_check(absf(_hits[0][0] - release - ZERO) <= TICK + .0001, "at zero, to the tick", _hits[0][0] - release)
	_check(_hits[0][3] > 6.0 and _hits[0][3] < 9.0 and _hits[0][2].y > .9, "from above, and hard", _hits[0])
	var sides := [[], []]
	var missed := []
	for i in _shards.size():
		var s: Array = _shards[i]
		sides[int(s[1].x > 0.0)].append(s)
		var landed := _lands(s[0], s[1])
		if not landed.is_finite() or absf(landed.x + 55) > 5.75 or landed.z < 55.62 or landed.z > 56.0:
			missed.append([s, landed])
		elif landed.distance_to(_show.ball._at[Ball.POPPED + i]) > .06:
			missed.append(["drawn elsewhere", landed, _show.ball._at[Ball.POPPED + i]])
	_check(_shards.size() == 18 and sides[0].size() == 9, "nine hot splinters to each side", [_shards.size(), sides[0].size()])
	_check(missed.is_empty(), "each comes down on the wood, and is seen to lie there", missed)
	for side: Array in sides:
		for age: float in [.12, .3]:
			_check(_round(side, age) > .35, "and they do not fly in a row", _round(side, age))
	print("NEW YEAR contact ", at, " drawn peak ", peak, " speed %.3f after %.5f s, drop %.3f m" % [_hits[0][3], _hits[0][0] - release, _show.ball._drop])


# How round a cloud of splinters is, seen from the square: 0 in one row, 1 when it is as high as it is wide.
func _round(cloud: Array, age: float) -> float:
	var middle := Vector3.ZERO
	for s: Array in cloud:
		middle += (s[0] + s[1] * age) / cloud.size()
	var xx := 0.0
	var yy := 0.0
	var xy := 0.0
	for s: Array in cloud:
		var off: Vector3 = s[0] + s[1] * age - middle
		xx += off.x * off.x
		yy += off.y * off.y
		xy += off.x * off.y
	var more := sqrt(pow((xx - yy) * .5, 2.0) + xy * xy)
	return sqrt(((xx + yy) * .5 - more) / ((xx + yy) * .5 + more))


func _lands(at: Vector3, way: Vector3) -> Vector3:
	for i in 144:
		way.y -= 9.8 * TICK
		var met := _ray(at, at + way * TICK)
		if met:
			return met.position if met.collider == _show.roof.body else Vector3.INF
		at += way * TICK
	return Vector3.INF


# ---------- the desk ----------

func _by_hand() -> void:
	var cards: Node = _show.flaps
	cards.tell(7, 9.0, Flaps.TRY)
	cards.lone(8, 9.0, Flaps.BACK)
	cards.tick(9.2)
	_check(cards._fallen(Flaps.HALL, cards._now) > .5 and cards._sorry == 9.0, "a card half over, and the lone lamp swinging")
	_show.reset()
	_check(_show.state == "ready", "reset waits for START")
	_check(cards._fallen(Flaps.HALL, cards._now) in [0.0, 1.0] and cards._sorry == -INF, "and stills them both")
	_rig.spawn(OPERATOR, 0.0)
	await _frames(15)
	var stand: Node3D = _show.stand
	_check(stand._controls.can_process(), "the desk wakes up for somebody near")
	for control: PushButton in [stand.start, stand.handle, stand.pail]:
		var at := control.part.global_position
		var away := Vector2(at.x - OPERATOR.x, at.z - OPERATOR.z).length()
		_check(away < .85 and at.y - OPERATOR.y > .8 and at.y - OPERATOR.y < 1.25, "within reach, standing or seated", [at, away])
	stand.handle.press()    # as a snowball on the desk does
	_check(not stand.handle.stays, "nothing works a handle that is still inside")
	_power(false)
	await _frames(3)
	_check(_show.flaps._lit[Flaps.HALL] == 0.0 and not _show.ball._light.visible, "a power cut while it waits puts it out")
	await _poke(stand.start)
	_check(_show.state == "ready", "without power START only clicks")
	_power(true)
	await _frames(3)
	_log.clear()
	_last.clear()
	_hits.clear()
	_shards.clear()
	var clicked := [false]
	stand.start.pressed.connect(func(_hand: XRController3D) -> void: clicked[0] = _show._voices.button.playing)
	await _poke(stand.start)
	_check(_show.state == "count" and clicked[0], "a fingertip on START, and it is heard to click", [_show.state, clicked])
	for moment: float in [-1.5, 1.4, 3.6]:
		await _reach(moment)
		var stood: float = _show.clock
		var hung: float = _show.ball.height()
		_power(false)
		await _frames(30)
		_check(_show.clock == stood and _show.ball.height() == hung, "a power cut holds the clock", [moment, _show.clock])
		_check(not _show.ball._light.visible and _show.flaps._lit[Flaps.HALL] == 0.0, "and the lights are out")
		_power(true)
		await _frames(3)
		_check(_show.clock > stood and _show.clock < stood + 4 * TICK, "and it goes on from there")
	await _reach(5.35)
	var bar: Node3D = stand.handle.part
	var left: XRController3D = _rig.left
	var at := bar.global_position
	await _hold(left, at)
	_check(_town.grabber.held(left) == stand.handle.grip, "the left hand has the red handle", _town.grabber.held(left))
	for i in 20:
		left.global_position = at + Vector3.DOWN * .12 * (i + 1) / 20.0
		await _frames(1)
	_check(_show.state == "fall", "one tug down lets it go", _show.state)
	var release: float = _show.release
	_check(release > 5.4 and release < 6.2, "at the tug, not at ten", release)
	await _reach(release + .6)
	_power(false)
	var lamp: int = _show.flaps.shown[Flaps.LONE]
	await _let_go(left)
	_check(bar.position.y < .82, "the handle stays down", bar.position.y)
	await _reach(release + 2.7)
	_blow(release)
	_check(_show.flaps.shown[Flaps.HALL] == 0 and _show.flaps.shown[Flaps.YEAR + 3] == 7 and _hands() == Vector3.ZERO,
			"after the latch nothing needs power")
	_check(_show.flaps.shown[Flaps.LONE] == lamp and _show.flaps._lit[Flaps.LONE] == 0.0, "a dark lamp keeps its number", lamp)
	_power(true)
	await _frames(40)
	_check(_show.flaps.shown[Flaps.LONE] == 0, "and catches up when it is lit again", _show.flaps.shown[Flaps.LONE])
	var numbers := QUICK_COUNT.map(func(e: Array) -> Array: return [e[0], release + e[1]])
	_check(_same(_said("hall").slice(-8), numbers), "seven to one at four a second", _said("hall"))
	var right: XRController3D = _rig.right
	at = stand.pail.part.global_position
	_wet = 0
	await _hold(right, at)
	_check(_town.grabber.held(right) == stand.pail.grip, "the right hand has the blue handle")
	for i in 20:
		right.global_position = at + Vector3.DOWN * .12 * (i + 1) / 20.0
		await _frames(1)
	await _let_go(right)
	await _frames(20)
	_check(_show.banner._water.visible, "water is falling")
	await _frames(150)
	_check(_wet == 1 and not _show.banner._water.visible, "the bucket has tipped, once", _wet)
	_show.banner.tip()
	await _frames(80)
	_check(_wet == 1, "and it is empty now")
	await _over()
	await _hold(left, bar.global_position)
	_check(_town.grabber.held(left) == stand.handle.grip, "a hand on the red handle again")
	_town.house.tidy()
	await _frames(4)
	_check(_show.state == "ready" and _show.flaps.shown[Flaps.YEAR + 3] == 6 and bar.position.y > .85, "Tidy puts the show back")
	_check(_town.grabber.held(left) == null and not stand.handle.stays, "and the handle goes out of the hand")
	await _let_go(left)


# The mouse takes a handle and drags it down. The view turns, and the hand swings round the eye with it.
func _drag(pull: PushButton) -> void:
	_rig.head.look_at(pull.part.global_position)
	_mouse(true)
	await _frames(12)
	_check(_town.grabber.held(_rig.right) == pull.grip, "the mouse takes the handle", _town.grabber.held(_rig.right))
	var move := InputEventMouseMotion.new()
	move.relative = Vector2(0, 2)
	for i in 40:
		_town.travel._input(move)
		await _frames(1)
	_mouse(false)
	await _frames(20)


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	_town.travel._input(event)


func _by_mouse() -> void:
	_town.grabber.squeeze = _squeeze
	var stand: Node3D = _show.stand
	_rig.spawn(Vector3(stand.pail.part.global_position.x, OPERATOR.y, 87.0), 0.0)
	await _frames(15)
	_key(KEY_W, true)
	await _frames(60)
	_key(KEY_W, false)
	await _frames(5)
	var stood := _rig.body.global_position.z
	_check(stood > 86.05 and stood < 86.15, "the foot rail keeps you a step back", stood)
	await _drag(stand.pail)
	_check(stand.pail.stays, "which is far enough to pull a handle with the mouse", stand.pail.depth)
	_rig.spawn(OPERATOR, 0.0)
	await _frames(15)
	_rig.head.look_at(stand.start.part.global_position)
	_key(KEY_Q, true)
	await _frames(20)
	_key(KEY_Q, false)
	_check(_show.state == "count", "Q presses START on the desktop", _show.state)
	if _show.state != "count":
		_show.start()
	await _reach(5.4)
	_rig.spawn(Vector3(OPERATOR.x, OPERATOR.y, 86.5), 0.0)
	await _frames(15)
	await _drag(stand.handle)
	_check(_show.state == "fall", "and the red one from arm's length", [_show.state, stand.handle.depth])
	_mended = 0
	_show.reset()
	_check(_show.state == "ready" and _mended == 1 and _show.clock == -3.0, "reset in the middle of the fall")
	_check(_awake(_show.flaps).is_empty() and not _show.is_physics_processing(), "and nothing runs on")
	_town.grabber.squeeze = func(c: XRController3D, _threshold: float) -> bool: return _down.get(c, false)
	_rig.spawn(Vector3(6, -.34, 11), 0.0)
	await _frames(10)
	_check(not _show.stand._controls.can_process(), "the desk sleeps when everybody has left")


# ---------- the ball never gets there ----------

func _held_short() -> void:
	_sky.long = 60.0
	_sky.asked.clear()
	_show.ball.hold_above = .6
	_start()
	await _reach(5.0)
	_show.pull()
	var release: float = _show.release
	_check(_show.state == "fall" and is_equal_approx(release, 5.0), "the handle works from five on", release)
	await _reach(release + 1.5)
	_check(_show.flaps.shown[Flaps.YEAR + 3] == 6, "still 2026")
	await _reach(release + 5.9)
	_check(_hits.is_empty() and _shards.is_empty(), "no crash and nothing hot", [_hits.size(), _shards.size()])
	_check(_same(_said("year"), [[2026, -3.0], [2027, release + ZERO]]), "midnight strikes all the same", _said("year"))
	_check(_hands() == Vector3.ZERO and _show.clocks._paint.get_shader_parameter("cracked") == 0.0, "twelve, and a whole wall")
	_check(absf(_show.ball.height() - Ball.R - .6 - _show.ball._ridge) < .02, "it hangs above the ridge", _show.ball.height())
	_check(absf(_sky.asked[0]) < TICK * .5, "the first rocket leaves .4 s after the latch", _sky.asked[0])
	var steady := true
	for i in range(1, _sky.asked.size()):
		steady = steady and absf(_sky.asked[i] - _sky.asked[i - 1] - TICK) < .0001
	_check(steady and _sky.asked[-1] > 5.4, "and the sky is asked in every tick", _sky.asked[-1])
	_mended = 0
	_sky.stops = 0
	_show.start()
	_check(_show.state == "fall" and _mended == 0, "START waits until all has come to rest")
	await _reach(release + 6.1)
	_show.start()
	_check(_show.state == "count" and _mended == 1 and _sky.stops == 1, "and then begins again under the last rockets")
	_show.reset()
	_sky.long = 3.0
	_show.ball.hold_above = 0.0


# ---------- everything that may come between ----------

# The film holds the whole town. The show stands still with it, and goes on afterwards if it was running.
func _film(runs: bool) -> void:
	var stood: float = _show.clock
	var hung: float = _show.ball.height()
	var fallen: float = _show.flaps._fallen(Flaps.HALL, _show.flaps._now)
	_town.opening.playback.start()
	_check(get_tree().paused, "the film starts")
	for i in 40:
		await get_tree().process_frame
	_check(_show.clock == stood and _show.ball.height() == hung and _show.flaps._fallen(Flaps.HALL, _show.flaps._now) == fallen,
			"everything stands still for the film", [stood, _show.clock])
	_town.opening.playback.stop()
	await _frames(3)
	var went: float = _show.clock - stood
	_check(not get_tree().paused and (went > 0.0 and went < 5 * TICK if runs else went == 0.0), "and goes on after it", went)


func _interrupted() -> void:
	_show.banner.queue_free()    # the banner is only a decoration
	await _frames(2)
	await _film(false)
	_start()
	for moment: float in [-2.0, 1.5]:
		await _reach(moment)
		await _film(true)
	await _reach(2.2)
	for stop: int in [8, 0, 8]:    # to the desk, away, and back to it
		_town.travel.jump_to(stop)
		await _frames(110)
		var far: float = _rig.body.global_position.distance_to(_show.ARRIVAL)
		_check(far < .2 if stop == 8 else far > 20.0, "travel to stop %d" % (stop + 1), _rig.body.global_position)
		if stop == 0:
			_town.seasons.forecast("winter", "blizzard")
			_town.seasons.time_of_day("day")
	_check(_show.state == "stuck", "and the show has gone on", [_show.state, _show.clock])
	_show.stand.pail.pressed.emit(null)
	await _over()
	_the_same("through all of it, and without the banner")
	_town.seasons._scene("night", "winter", "flurries")
	# Another holiday, while the roof burns.
	var burning := [true]
	_show.roof.keep = func() -> bool: return burning[0]
	_mended = 0
	_dress(false)
	await _frames(2)
	_check(_show.state == "off" and not _show.visible and _show.clock == -3.0, "another holiday ends the show")
	_check(_show.roof.visible and _ray(Vector3(-57, 14, 55.8), Vector3(-57, 12, 55.8)).get("collider") == _show.roof.body, "a burning roof stays")
	_check(_ray(OPERATOR + Vector3.UP * .6, OPERATOR + Vector3(0, .6, -1)).is_empty(), "the desk is gone")
	_dress(true)
	_check(_mended == 0 and _show.state == "ready", "New Year again does not put it out")
	_start()
	_check(_mended == 1 and _show.state == "count", "START does")
	_dress(false)
	burning[0] = false
	_show.roof.follow()
	_check(not _show.roof.visible and _show.roof.body.collision_layer == 0, "and then the boards can go")
	_dress(true)
	_rig.spawn(OPERATOR, 0.0)
	await _frames(15)
	_dress(false)
	await _frames(5)
	_dress(true)
	await _frames(5)
	_check(_show.stand._controls.can_process(), "the desk is awake for whoever still stands there")
	_check(_awake(_show.flaps).is_empty() and _show.state == "ready", "ready once more")
	_dress(false)


# The real ones, where they are built.
func _fireworks() -> void:
	_show.shells = _real
	if not _real:
		print("NEW YEAR skipped: no fireworks here yet")
		return
	_check(is_equal_approx(_show.FIRST_SHELL + _real.RISE, ZERO), "the first one opens at midnight")
	_dress(true)
	_start()
	await _reach(5.0)
	_show.pull()
	await _reach(5.45)
	_check(_real.visible, "the first rocket is in the air")
	_show.reset()
	_check(not _real.visible, "and a reset clears the sky")
	_dress(false)
