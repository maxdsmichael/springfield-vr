# A player takes a breath when singled out. Hold the empty hand's trigger
# to keep a section's attention while the hand changes height.
extends RefCounted
const Parts := preload("res://town/band/parts.gd")
const Players := preload("res://town/band/players.gd")
const Pulse := preload("res://town/band/pulse.gd")
const GROUPS := [Parts.STRINGS, Parts.HORNS, Parts.SAXES, Parts.SLIDES,
		[Parts.SNARE, Parts.RIDE], [Parts.BARS], [Parts.HARP], [Parts.KEYBOARD]]
var groups := GROUPS
var group := -1
var attention := PackedFloat32Array()
var _candidate := -1
var _dwell := 0.
var _zero := 0.
var _shape := 0.


func _init() -> void:
	attention.resize(Parts.COUNT)


func seat_orchestra() -> void:
	groups = [[1, 0, 5, 6, 8, 32], [13, 12, 10, 3], [4, 9, 2, 11, 14, 22, 23, 24, 25],
			[17, 16, 15, 26, 27, 28, 29], [7, 18, 30, 31], [19], [20], [21]]
	attention.resize(33)


func release() -> void:
	group = -1
	_candidate = -1
	_dwell = 0.
	_shape = 0.


func aim(players: Players, hand: XRController3D, dt: float) -> void:
	if group < 0:
		var found := -1
		var best := cos(deg_to_rad(12.))
		var ray := -hand.global_basis.z
		for i in groups.size():
			for seat: int in groups[i]:
				var direction := hand.global_position.direction_to(players.sources[seat].global_position)
				var score := ray.dot(direction)
				if score > best:
					best = score
					found = i
		if found != _candidate:
			_candidate = found
			_zero = hand.global_position.y
			_dwell = 0.
		_dwell += dt
		if found < 0 or _dwell < .105:
			return
		group = found
		Hands.buzz(hand, .23, .03)
	var height := hand.global_position.y - _zero
	_shape = signf(height) * smoothstep(.035, .235, absf(height))


func mix(players: Players, pulse: Pulse, dt: float) -> void:
	# Stagger the loss of nerve. The winds fold before the low strings.
	# Nothing slips off the shared clock, even on the way to a breakdown.
	var breath := pulse.final_breath()
	for i in groups.size():
		var nerve := pulse.confidence
		var gesture := _shape if group == i else 0.
		var sag := 1. - smoothstep(.08, .79 if i >= 1 and i <= 3 else .59, nerve)
		var level := gesture * (6. if gesture > 0. else 17.) + pulse.energy - 16. * sag
		var pose := .060 if i == group else 0.
		pose += .082 * gesture + pulse.accent * .043 - sag * .094
		if pulse.state < Pulse.PLAY:
			pose += pulse.lift * (.14 if pulse.state == Pulse.PREP else .088)
		elif breath > 0.:
			pose += .124 * breath
		elif pulse.state == Pulse.BOW:
			pose = .135 - .285 * smoothstep(.17, .62, pulse.age) + .15 * smoothstep(.62, 1.21, pulse.age)
		elif pulse.state == Pulse.LOST:
			level = -62.
			pose = -.15 * pulse.lift
		var rate := 280. if pulse.state == Pulse.LOST else (51. if group == i else 20.)
		for seat: int in groups[i]:
			players.level[seat] = move_toward(players.level[seat], level, dt * rate)
			attention[seat] = move_toward(attention[seat], pose, dt * 1.18)
