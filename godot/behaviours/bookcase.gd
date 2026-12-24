# Behaviour "bookcase": the sounds of Lisa's books. The books themselves are shared parts from the spec:
# the top shelf's are slides ("moving book ..."), which come out a little and go back, and the bottom
# shelf's are loose parts ("loose book ..."), which come right out and go back into their gaps when let
# go near them. The globe is a spin with its own tick. This only adds what you hear.
#
# How it sounds: a book scrapes softly for as long as it slides on its shelf, out or in, and is silent when it
# stops. The slower it goes, the softer it scrapes. A loose book does so in the hand, until it is all but out of its
# gap. A book that comes home knocks softly on the wood. One pulled as far as it goes just stops: there is nothing
# there for it to strike. Books at rest cost nothing: only those in a hand or on the move are looked at.
#
# With your own episodes the globe has something to say (clips/lisas-room/globe, docs/audio-and-clips.md). Turn it
# round at least half way and let it run out: the voice comes when its ticking is over. Touch it and it is quiet.
extends Node3D

const ShowVoice := preload("res://lib/show_voice.gd")
const IN_GAP := 0.85   # of its depth: so far out a loose book still slides on the shelf. Further, it hangs in the hand
const SCRAPE := -22.0  # decibels: a book pulled quickly, and no book is louder. Paper on wood is softer than any drawer or cupboard
const QUICK := 0.3     # metres a second: a quick pull
const STARTS := 0.03   # metres a second: a book as fast as this begins to scrape. A hand that trembles is slower
const STICKS := 0.015  # metres a second: and slower than this it stands still again
const EVEN := 0.015    # seconds over which the speed is evened out: so soon after the book the scrape ends
const KNOCK := -12.0   # decibels: a book pushed home quickly, as loud as a loose one put back (Carried.go_back)
const LEFT := 0.01     # metres: this far out it has left its place, and knocks when it is back
const HALF_ROUND := PI    # radians: a globe turned less than this was only touched
const AFTER := 0.5        # seconds from its last tick to the voice
const REST := 120.0       # seconds of quiet after it

var app: Node
var prop: Node3D
var globe: Spin
var voice: ShowVoice
var scrape: AudioStreamPlayer3D   # one for all the books. It plays only while one slides
var _turned_from := 0.0   # the globe's angle when it last lay still or was taken
var _astir: Array[Book] = []      # the books in a hand or on the move
var _went := 0.0                  # metres a second: how fast they slid a step ago, all together
var _pace := 0.0                  # and the same evened out


class Book:
	var thing: Holdable      # a Slide or a Carried
	var body: RigidBody3D
	var home: Vector3
	var gap: float           # metres from home: a loose one is in its gap as far as this
	var was: Vector3         # where it was a step ago
	var left := false        # a sliding one: it is out of its place


func setup(the_prop: Node3D, main: Node) -> void:
	prop = the_prop
	app = main
	set_physics_process(false)
	var slides := 0
	var loose := 0
	for node: Node in prop.get_children():
		var part := node as Node3D
		if part == null:
			continue
		if String(part.name).begins_with("moving book"):
			var slide: Slide = part.find_children("*", "Slide", false, false)[0]
			slide.shut_sound = ""   # these are a drawer's, and far too loud for a book. It knocks by itself (_physics_process)
			slide.knock_sound = ""
			var book := _book(slide, slide.body)
			slide.body.sleeping_state_changed.connect(_look_at.bind(book))   # pushed by a hand that does not hold it
			slides += 1
		elif part.has_meta("carried"):
			var carried: Carried = part.get_meta("carried")
			carried.place_sound = "lisa_book_shelve"
			_book(carried, carried.body).gap = carried.box.size.x * IN_GAP
			loose += 1
		elif part.name == &"moving globe":
			_listen_to(part)
	scrape = AudioStreamPlayer3D.new()
	scrape.stream = Sounds.looping("lisa_book_slide")
	scrape.unit_size = Sounds.REACH
	add_child(scrape)
	scrape.global_position = prop.global_position   # in the room whose walls muffle it
	print("BOOKCASE %s: %d sliding books, %d loose books" % [prop.name, slides, loose])


func _book(thing: Holdable, body: RigidBody3D) -> Book:
	var book := Book.new()
	book.thing = thing
	book.body = body
	book.home = body.global_position
	thing.taken.connect(func(_hand): _look_at(book))
	return book


func _look_at(book: Book) -> void:
	if book in _astir:
		return
	book.was = book.body.global_position
	book.left = book.was.distance_to(book.home) > LEFT
	_astir.append(book)
	set_physics_process(true)


# On only while a book is in a hand or on the move.
func _physics_process(dt: float) -> void:
	var speed := 0.0
	for i in range(_astir.size() - 1, -1, -1):
		var book := _astir[i]
		var at := book.body.global_position
		var way := at.distance_to(book.was)
		var out := at.distance_to(book.home)
		book.was = at
		var held := book.thing.holder != null
		if book.thing is Carried:
			if not held:   # it fell, or went into its gap: Carried plays both
				_astir.remove_at(i)
				continue
			if out > book.gap:
				continue
		else:
			if not held and (book.body.freeze or book.body.sleeping):
				_astir.remove_at(i)
			if out > LEFT:
				book.left = true
			elif book.left and out < Slide.LATCHED:
				book.left = false
				Sounds.play("lisa_book_shelve", at, KNOCK + linear_to_db(clampf(_pace / QUICK, 0.3, 1.0)))
		if way > 0.0:
			speed += way / dt
			scrape.global_position = at
	# On a PC there are two steps to each new place of the hand, and a loose book moves in only one of them.
	_pace = lerpf((speed + _went) / 2.0, _pace, exp(-dt / EVEN))
	_went = speed
	if _pace > (STICKS if scrape.playing else STARTS):   # its energy grows as its speed does, from nothing: so it begins and ends without a click
		scrape.volume_db = SCRAPE + linear_to_db(sqrt(minf((_pace - STICKS) / (QUICK - STICKS), 1.0)))
		if not scrape.playing:
			scrape.play(randf() * scrape.stream.get_length())
	elif scrape.playing:
		scrape.stop()
	elif _astir.is_empty():
		_pace = 0.0
		set_physics_process(false)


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
	for book in _astir:   # the books have just gone home at once, which nobody hears
		book.was = book.body.global_position
		book.left = false
	if voice:   # the globe has just gone back, which ends its turning too: this comes after it
		voice.tidy()
	_turned_from = 0.0
