# The stairwell's own test, run by tests/test_house.gd (see README.md here): the landing's ceiling lamp and
# its switch by the opening to the upstairs hall.
extends RefCounted

const ROOM := "stairwell"


func run(t: Node) -> void:
	await t._room_light(ROOM)
