# Behaviour "teddy_bear": an old bear with something to say. The bear itself is a loose thing from the spec.
#
# How it feels: hold it and squeeze (the trigger). It gives in your hand and says its next line, quietly, as if
# it came from inside. Hold it against your chest for three seconds and it takes the long one, a song. Let go
# and it falls silent.
#
# Without your own episodes it is a soft bear that gives when you squeeze it. Its filling rustles either way.
#
# It works only while a hand has it.
extends Node3D

const ShowVoice := preload("res://lib/show_voice.gd")
const QUIET := -7.0         # decibels: a small voice, for the one who holds it
const RUSTLE := -22.0       # and its filling is quieter still
const HUG_TIME := 3.0       # seconds against the chest
const CHEST := 0.36         # metres below the middle of your head...
const AHEAD := 0.14         # ...and this far in front: where a hugged bear is
const AT_CHEST := 0.20      # metres: the bear this near that point is hugged
const HUG_REST := 120.0     # seconds before it sings again
const SQUASH := Vector3(1.07, 0.90, 1.07)
# Where a hand holds it, in its own frame: by an arm or a leg [from, to, radius], or by its head. Its shape for the
# physics is one hull, solid between the arms and the head, which kept an open hand in the air beside it.
const LIMBS := [[Vector3(0.068, 0.069, -0.005), Vector3(0.112, 0.005, 0.047), 0.027], [Vector3(-0.068, 0.069, -0.005), Vector3(-0.112, 0.005, 0.047), 0.027],
		[Vector3(0.045, -0.044, 0.030), Vector3(0.048, -0.042, 0.126), 0.031], [Vector3(-0.045, -0.044, 0.030), Vector3(-0.048, -0.042, 0.126), 0.031]]
const HEAD := Vector3(0, 0.142, 0.002)
const HEAD_ROUND := 0.064
const NESTLE := 0.12        # seconds it takes to come into the hand

var app: Node
var bear: Carried
var voice: ShowVoice
var song: ShowVoice
var hugged := 0.0           # seconds it has been against the chest
var _squeezed := false
var _nestling: Tween


func setup(prop: Node3D, main: Node) -> void:
	app = main
	bear = prop.get_meta("carried")
	var middle := bear.box.get_center()
	voice = ShowVoice.on(prop, "rumpus-room/teddy", middle)
	song = ShowVoice.on(prop, "rumpus-room/teddy-hug", middle)
	for each: ShowVoice in [voice, song]:
		each.loud = QUIET
		each.player.max_db = QUIET   # at arm's length a voice is at its loudest, and this is what caps it
	song.pause = HUG_REST
	bear.taken.connect(func(hand: XRController3D):
		_nestle(hand)
		set_process(true))
	bear.released.connect(func(_hand): _let_go())
	set_process(false)


# The hand you see closes round the nearest limb, or on the head. And the bear comes to your own hand, turned as it
# was: that reached into it, and would stay a hand's breadth from the one you see.
func _nestle(hand: XRController3D) -> void:
	if _nestling:
		_nestling.kill()
	var seen: Node3D = app.grabber.anchor_of(hand)
	var fingers := Hands.fingers(hand)
	if seen == null or fingers == null:
		return
	var here := bear.body.global_transform
	var palm := here.affine_inverse() * (hand.global_transform * Hands.GRIP)
	var nearest := palm.distance_to(HEAD) - HEAD_ROUND
	var held := []
	for limb: Array in LIMBS:
		var away := palm.distance_to(Geometry3D.get_closest_point_to_segment(palm, limb[0], limb[1])) - limb[2] as float
		if away < nearest:
			nearest = away
			held = limb
	if held:
		var along: Vector3 = held[1] - held[0]
		var frame := here * Transform3D(Basis(Quaternion(Vector3.UP, along.normalized())), (held[0] + held[1]) * 0.5)
		seen.global_transform = fingers.fit_handle(frame, held[2], along.length() * -0.5, along.length() * 0.5, hand.global_transform)
		fingers.close_round(bear.touches, seen.global_transform)
	else:
		var bends := {}
		var turned := hand.global_basis.orthonormalized()
		seen.global_transform = Transform3D(turned, here * HEAD - turned * fingers.fit_ball(HEAD_ROUND, bends))
		fingers.cup(bends)
	_nestling = create_tween()
	_nestling.tween_property(bear, "_grip:origin", bear._grip.origin - hand.to_local(seen.global_position), NESTLE)


func _process(dt: float) -> void:
	var hand: XRController3D = bear.holder
	if hand == null:
		_let_go()
		return
	var squeezing: bool = app.grabber.pulling_trigger(hand)
	if squeezing != _squeezed:
		_squeeze(squeezing)
		if squeezing:
			Hands.buzz(hand, 0.10, 0.05)
			voice.say(0.25)
	if not at_chest():
		hugged = 0.0
	elif hugged < HUG_TIME and not voice.talking():
		hugged += dt
		if hugged >= HUG_TIME and song.say(0.0):   # once for each hug
			Hands.buzz(hand, 0.08, 0.10)


# Whether it is held against your chest. Looking down at it tips the head's own forward to the floor, so the
# way you face is taken from its forward and its up together.
func at_chest() -> bool:
	var head: Transform3D = app.head.global_transform
	var facing := head.basis.y - head.basis.z
	facing.y = 0.0
	var chest := head.origin + Vector3.DOWN * CHEST + facing.normalized() * AHEAD
	return (bear.body.global_transform * bear.box.get_center()).distance_to(chest) < AT_CHEST


func _squeeze(on: bool) -> void:
	if on == _squeezed:   # nobody squeezed it when it is put down or tidied
		return
	_squeezed = on
	Sounds.play("bear_squeeze" if on else "bear_release", bear.body.global_transform * bear.box.get_center(), RUSTLE)
	bear.looks.scale = SQUASH if on else Vector3.ONE


func _let_go() -> void:
	set_process(false)
	if _nestling:
		_nestling.kill()
	hugged = 0.0
	_squeeze(false)
	voice.stop()
	song.stop()


func tidy() -> void:
	_let_go()
	voice.tidy()
	song.tidy()
