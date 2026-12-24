# Behaviour "bookcase": the sounds of Lisa's books. The books themselves are shared parts from the spec:
# the top shelf's are slides ("moving book ..."), which come out a little and go back, and the bottom
# shelf's are loose parts ("loose book ..."), which come right out and go back into their gaps when let
# go near them. The globe is a spin with its own tick. This only adds what you hear.
#
# How it sounds: a book starting out of the shelf, or taken out of its gap, gives a soft papery scrape,
# softer still when it is drawn slowly. A loose book put back in its gap lands with a soft knock.
#
# With your own episodes the globe has something to say (clips/lisas-room/globe, docs/audio-and-clips.md). Turn it
# round at least half way and let it run out: the voice comes when its ticking is over. Touch it and it is quiet.
extends Node3D

const ShowVoice := preload("res://lib/show_voice.gd")
const IN_GAP := 0.03   # metres: a book taken this near its place is being drawn out of the shelf
const STARTS := 0.004  # metres: it scrapes as it starts, not once it is far enough out to stay there
const SCRAPE := -20.0  # decibels: a book pulled quickly. Paper on wood is softer than any drawer or cupboard
const QUICK := 0.3     # metres a second, that early on its way: a quick pull. A slow one is 6 dB softer
const KNOCK := -18.0   # decibels: a book put back
const HALF_ROUND := PI    # radians: a globe turned less than this was only touched
const AFTER := 0.5        # seconds from its last tick to the voice
const REST := 120.0       # seconds of quiet after it

var app: Node
var prop: Node3D
var globe: Spin
var voice: ShowVoice
var _turned_from := 0.0   # the globe's angle when it last lay still or was taken


func setup(the_prop: Node3D, main: Node) -> void:
	prop = the_prop
	app = main
	var slides := 0
	var loose := 0
	for node: Node in prop.get_children():
		var part := node as Node3D
		if part == null:
			continue
		if String(part.name).begins_with("moving book"):
			var slide: Slide = part.find_children("*", "Slide", false, false)[0]
			slide.opens_at = STARTS
			slide.opened.connect(func(): _scrape(slide.part.global_position, slide._speed))
			slides += 1
		elif part.has_meta("carried"):
			var book: Carried = part.get_meta("carried")
			var home := book.body.global_position
			book.taken.connect(func(_hand):
				if book.body.global_position.distance_to(home) < IN_GAP:   # out of its gap, not up off the floor
					_scrape(home, 0.0))   # only now taken: it has no speed yet
			book.put_back.connect(func(): Sounds.play("lisa_book_shelve", book.body.global_position, KNOCK))
			loose += 1
		elif part.name == &"moving globe":
			_listen_to(part)
	print("BOOKCASE %s: %d sliding books, %d loose books" % [prop.name, slides, loose])


func _scrape(at: Vector3, speed: float) -> void:
	Sounds.play("lisa_book_slide", at, SCRAPE + linear_to_db(clampf(speed / QUICK, 0.5, 1.0)))


func _listen_to(part: Node3D) -> void:
	globe = part.find_children("*", "Spin", false, false)[0]
	voice = ShowVoice.on(prop, "lisas-room/globe", part.transform * (part as MeshInstance3D).get_aabb().get_center())
	voice.pause = REST
	voice.player.process_mode = Node.PROCESS_MODE_ALWAYS   # walk away and it is said to its end
	globe.taken.connect(func(_hand):
		voice.stop()
		_turned_from = globe.angle())
	globe.spun.connect(func(_speed): voice.stop())
	globe.stopped.connect(func():
		if absf(globe.angle() - _turned_from) > HALF_ROUND:
			voice.say(AFTER)
		_turned_from = globe.angle())


func tidy() -> void:
	if voice:   # the globe has just gone back, which ends its turning too: this comes after it
		voice.tidy()
	_turned_from = 0.0
