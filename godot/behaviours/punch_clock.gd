# Behaviour "punch_clock": the clock you start your shift at. Take the card from the rack beside it and push its
# end into the slot: the clock draws it in and stamps it with a clack, and the shift begins with a song. Pull
# the card out again and the song stops.
#
# Without your own episodes there is only the clack. Without power the card goes in and nothing happens.
#
# The prop needs a "punch clock slot" on its face, and the room a loose "punch card", its long side upright.
# It looks for the card only while a hand has it.
extends Node3D

const ShowVoice := preload("res://lib/show_voice.gd")
const MOUTH := Vector3(0.05, 0.045, 0.04)   # metres the card's end may be from the slot: out, up and down, sideways
const DEEP := 0.075         # metres of the card that go in
const DRAWN_IN := 0.16      # seconds
const OUT := 0.08           # metres its end must have been in front of the slot, before the clock takes it again...
const AWAY := 0.2           # ...or this far from it on any side
const LYING := Basis(Vector3.UP, Vector3.RIGHT, Vector3.FORWARD)   # its long side out of the clock, its face up

var app: Node
var card: Carried
var voice: ShowVoice
var stamped := 0            # how many times it has punched, for tests
var inside := false         # the card is in the slot
var _slot: Transform3D      # the middle of the slot, x out of the clock
var _clear := true          # the card has been right out since the last stamp
var _case: Array[StaticBody3D] = []   # the clock's solid shape, which the card passes through until then
var _move: Tween


func setup(prop: Node3D, main: Node) -> void:
	app = main
	var room: Node3D = get_meta("room")
	var slot := prop.find_child("punch clock slot", true, false) as MeshInstance3D
	var box := slot.get_aabb()
	_slot = Transform3D(room.global_basis.orthonormalized(), slot.global_transform * Vector3(box.end.x, box.get_center().y, box.get_center().z))
	card = room.find_child("punch card", true, false).get_meta("carried")
	voice = ShowVoice.on(prop, "plant/punch-clock", prop.to_local(_slot.origin))
	for solid: Node in app.house._solids.get_children():
		if solid is StaticBody3D and solid.has_meta("prop") and (solid.get_meta("prop") == prop or prop.is_ancestor_of(solid.get_meta("prop"))):
			_case.append(solid)
	card.taken.connect(func(_hand):
		_leave()
		set_physics_process(true))
	card.released.connect(func(_hand): set_physics_process(inside))
	card.hit.connect(func(_by, _at, _speed): _leave())
	set_physics_process(false)


# How the card lies when it is in as far as it goes: one end in the clock. Either end goes in, and either face up:
# the way it was nearest to when it was offered.
func _seated() -> Transform3D:
	var held := card.body.global_basis.orthonormalized()
	var best := Basis()
	var nearest := INF
	for way: Basis in [Basis.IDENTITY, Basis(Vector3.UP, PI), Basis(Vector3.RIGHT, PI), Basis(Vector3.BACK, PI)]:
		var lying := _slot.basis * LYING * way
		var turn := (held.inverse() * lying).get_rotation_quaternion().get_angle()
		if turn < nearest:
			nearest = turn
			best = lying
	var middle := _slot * Vector3(card.box.size.y / 2.0 - DEEP, 0, 0)
	return Transform3D(best, middle - best * card.box.get_center())


# The end of the card nearer the clock, from the middle of the slot.
func _end() -> Vector3:
	var half := Vector3.UP * card.box.size.y / 2.0
	var middle := card.box.get_center()
	var one := _slot.affine_inverse() * (card.body.global_transform * (middle - half))
	var two := _slot.affine_inverse() * (card.body.global_transform * (middle + half))
	return one if one.x < two.x else two


func _physics_process(_dt: float) -> void:
	if card.holder == null:
		set_physics_process(false)
		return
	var end := _end()
	if not _clear:   # on its way out, however slowly
		if end.x > OUT or end.length() > AWAY:
			_clear_of_it(true)
	elif end.x < MOUTH.x and end.x > -DEEP and absf(end.y) < MOUTH.y and absf(end.z) < MOUTH.z:
		_draw_in()


# The slot is only drawn: behind it the clock is solid. Its end still in there, the card would be pushed aside as
# a hand pulls it, so until it is right out the two pass through each other, as a handset does its phone.
# Only on a change: Jolt keeps a copy of an exception each time it is added.
func _clear_of_it(now: bool) -> void:
	if now == _clear:
		return
	_clear = now
	for solid in _case:
		if now:
			card.body.remove_collision_exception_with(solid)
		else:
			card.body.add_collision_exception_with(solid)


func _draw_in() -> void:
	var hand := card.holder
	inside = true
	_clear_of_it(false)
	app.grabber.finish_action(hand)   # the hand is still closed, and would take it straight back
	card.body.freeze = true
	card.body.linear_velocity = Vector3.ZERO
	card.body.angular_velocity = Vector3.ZERO
	var from := card.body.global_transform
	var to := _seated()
	Haptics.tick(hand, 0.2)
	_move = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_move.tween_method(func(share: float): card.body.global_transform = from.interpolate_with(to, share), 0.0, 1.0, DRAWN_IN)
	_move.tween_callback(_stamp.bind(hand))


func _stamp(hand: XRController3D) -> void:
	if not voice.powered:
		return
	stamped += 1
	Sounds.play("vcr_latch", _slot.origin, -10.0, 0.85)
	Haptics.thud(hand, 0.35)
	voice.say(0.7)


# The town's power (town/main.gd).
func district_changed(on: bool) -> void:
	voice.powered = on


# Out of the slot: in a hand, or knocked out of it.
func _leave() -> void:
	if not inside:
		return
	inside = false
	if _move:
		_move.kill()
	voice.stop()


func tidy() -> void:
	_leave()
	_clear_of_it(true)
	set_physics_process(false)
	voice.tidy()
