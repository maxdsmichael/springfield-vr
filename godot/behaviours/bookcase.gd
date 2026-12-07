# Behaviour "bookcase": the sounds of Lisa's books. The books themselves are shared parts from the spec:
# the top shelf's are slides ("moving book ..."), which come out a little and go back, and the bottom
# shelf's are loose parts ("loose book ..."), which come right out and go back into their gaps when let
# go near them. The globe is a spin with its own tick. This only adds what you hear.
#
# How it sounds: a book starting out of the shelf, or taken out of its gap, gives a soft papery scrape.
# A loose book put back in its gap lands with a soft knock.
extends Node3D

const IN_GAP := 0.03   # metres: a book taken this near its place is being drawn out of the shelf

var app: Node
var prop: Node3D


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
			slide.opened.connect(func(): Sounds.play("lisa_book_slide", slide.part.global_position, -4.0))
			slides += 1
		elif part.has_meta("carried"):
			var book: Carried = part.get_meta("carried")
			var home := book.body.global_position
			book.taken.connect(func(_hand):
				if book.body.global_position.distance_to(home) < IN_GAP:   # out of its gap, not up off the floor
					Sounds.play("lisa_book_slide", home, -4.0))
			book.put_back.connect(func(): Sounds.play("lisa_book_shelve", book.body.global_position))
			loose += 1
	print("BOOKCASE %s: %d sliding books, %d loose books" % [prop.name, slides, loose])
