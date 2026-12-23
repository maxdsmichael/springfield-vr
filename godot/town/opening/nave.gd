# The voices of the church, from the owner's own episodes: the sermon, which a hand on the pulpit's open book
# starts and ends, and the congregation, which sings when the organ's hymn sheet is touched (town/organ/organ.gd).
# They share one echo, and they end when you walk out of the church, as the recital does.
extends Node3D

const ShowVoice := preload("res://lib/show_voice.gd")
const Plate := preload("res://town/touch_plate.gd")
const RoomReverb := preload("res://lib/room_reverb.gd")
const EYE := preload("res://town/fronts/swing.gd").EYE
const BUS := &"Church nave"
# The church is no room of the house's plan, so nobody has surveyed it for the echo. These are its walls, its
# boards and pews, its windows, the cushions and the carpet, in square metres (opening/church.gd).
const SURVEY := {"volume": 1250.0, "spans": [12.8, 6.4, 14.8],
		"areas": {"plaster": 330.0, "ceiling": 200.0, "wood": 290.0, "glass": 45.0, "cloth": 30.0, "carpet": 40.0}}
const CARRIES := 5.0   # metres (unit_size): a sermon is still clear in the last pew
const DESK := Vector3(0, 1.736, -12.682)   # on the pulpit's book, where its box stops a hand

var sermon: ShowVoice
var singing: ShowVoice
var page := Plate.new()


func setup(app: Node) -> void:
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, BUS)
		RoomReverb.new(SURVEY, Settings.pc_detail).install(AudioServer.bus_count - 1)
	sermon = _voice(app, "church/pulpit", DESK + Vector3.UP * .3)
	singing = _voice(app, "church/organ", Vector3(0, 1.6, -6.06))   # from the pews
	add_child(page)
	page.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2), DESK)
	page.setup(Vector3(1.0, .665, .15), sermon)
	page.touched.connect(func():
		Sounds.play("paper_rustle", page.global_position, -6.0)
		sermon.toggle(.5))
	var inside := Area3D.new()
	inside.collision_layer = 0
	inside.collision_mask = EYE
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(13, 6.6, 15.3)
	shape.position = Vector3(0, 3.1, -7.2)
	inside.add_child(shape)
	inside.area_exited.connect(func(_eye: Area3D):
		sermon.stop()
		singing.stop())
	add_child(inside)


func _voice(app: Node, group: String, at: Vector3) -> ShowVoice:
	var voice: ShowVoice = ShowVoice.on(self, group, at)
	voice.player.unit_size = CARRIES
	voice.player.bus = BUS
	app.house.tidying.connect(voice.tidy)
	return voice
