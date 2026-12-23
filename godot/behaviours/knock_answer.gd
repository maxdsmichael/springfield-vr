# Behaviour "knock_answer": a thing that answers when you rap on it with your knuckles: the poster over the
# bed, the clubhouse up in the tree. The knock sounds as on any paper or wood, and the voice comes after it.
#
#   the poster      each rap brings the next line, and a rap while it talks stops it. With the lamps of its room
#                   out it tells another story ("dark"), and then the usual lines for some minutes.
#   the treehouse   rap on its boards, its posts or the board over its door from outside: somebody inside answers.
#                   Rap again and they stop. From inside there is nobody to answer. Its prop is the board over
#                   the door, since the walls are batches, which can't have a behaviour of their own.
#
# Without your own episodes there is only the knock.
#
# It does nothing between raps: the hand tells it (lib/surface_knocks.gd), or Holdable.strike when a thing hits it.
extends Node3D

const ShowVoice := preload("res://lib/show_voice.gd")
const AFTER := 0.6     # seconds from the last knock to the voice
const RUN := 0.7       # seconds: raps nearer to each other than this are one knock on the door
const DOORWAY := [&"entrance header", &"entrance left post", &"entrance right post"]
const TALL := 2.2      # metres from the treehouse's floor to its roof
const MOUTH := 1.0     # metres above that floor: where they talk
const CALLED := 5.0    # decibels: they call out, to be heard through the boards...
const CLEAN := 1.5     # ...but no louder than this close by, where a shout would go past full scale
const DARK_REST := 180.0   # seconds before the poster tells its story for the dark again

var app: Node
var voice: ShowVoice
var dark: ShowVoice          # what the poster says with the lights out, or null
var _club := AABB()          # the inside of the treehouse, in the world
var _rapped_at := -10.0
var _told_at := -1           # how many usual lines had come when it last told that story: never twice running


func setup(prop: Node3D, main: Node) -> void:
	app = main
	if prop.name == &"entrance header":
		var room: Node3D = get_meta("room")
		var ground := room.find_child("treehouse floor", true, false) as MeshInstance3D
		var middle := ground.get_aabb().get_center()
		voice = ShowVoice.on(ground, "back-yard/treehouse", middle + Vector3.UP * MOUTH)
		voice.loud = CALLED
		voice.player.max_db = CLEAN
		_club = ground.global_transform * ground.get_aabb()
		_club.size.y = TALL
		for part in room.find_children("*", "MeshInstance3D", true, false):
			if part.name.ends_with("wall boards") or part.name in DOORWAY:
				part.set_meta("knocked", _knocked)
	else:
		var middle := (prop as MeshInstance3D).get_aabb().get_center()
		voice = ShowVoice.on(prop, "barts-room/krusty", middle)
		dark = ShowVoice.on(prop, "barts-room/krusty-dark", middle)
		dark.pause = DARK_REST
		dark.began.connect(func(_number: int): _told_at = voice.said)
		prop.set_meta("knocked", _knocked)
	for each: ShowVoice in _voices():   # walk away and it talks to its end: a resting room would keep the rest for your return
		each.player.process_mode = Node.PROCESS_MODE_ALWAYS


func _voices() -> Array:
	return [voice, dark] if dark else [voice]


func _knocked(_at: Vector3, _speed: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var same := now - _rapped_at < RUN
	_rapped_at = now
	if _club.has_point(app.head.global_position):
		return
	for each: ShowVoice in _voices():
		if each.talking() and each.player.playing:
			if not same:   # the last raps of the knock that brought it don't send it away
				each.stop()
			return
	if dark and voice.said != _told_at and app.house.glow_share(get_meta("room")) > 0.99:
		dark.stop()   # about to begin, it waits for this rap of the knock too
		if dark.say(AFTER):
			return
	voice.say(AFTER)


# Something thrown at it knocks as well.
func hit(_by: Node3D, at: Vector3, speed: float) -> void:
	if speed >= Door.KNOCK_SPEED:
		_knocked(at, speed)


func tidy() -> void:
	for each: ShowVoice in _voices():
		each.tidy()
	_told_at = -1
	_rapped_at = -10.0
