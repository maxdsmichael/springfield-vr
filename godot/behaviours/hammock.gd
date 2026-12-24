# Behaviour "hammock": Homer's backyard canvas hammock strung between two shade trees near Flanders' fence.
#
# Pat or grab the canvas sling to lounge back in the hammock facing across the lawn toward Bart's
# treehouse and the barbecue patio; push the stick to hop out onto the grass beside it.
#
# With your own episodes, a talk about where to buy one comes to you as you lie there (clips/back-yard/hammock,
# docs/audio-and-clips.md). Get up and it fades out.
#
# It looks each frame whether you still lie in it, but only while somebody talks.
extends Node3D

const ShowVoice := preload("res://lib/show_voice.gd")
const SETTLED := 0.6     # seconds you lie there, once you see again, before the voice
const REST := 180.0      # seconds of quiet after it

var app: Node
var prop: MeshInstance3D
var seat: Holdable
var voice: ShowVoice
var _eye: Vector3      # where your eyes are when you lie in it


func setup(the_prop: Node3D, main: Node) -> void:
	app = main
	set_process(false)
	prop = the_prop as MeshInstance3D
	if prop == null or prop.mesh == null:
		return
	var ex := House.extras(prop)
	var at: Vector3
	var stand: Vector3
	var eye: Vector3
	var yaw: float
	if ex.has("hammock_seat"):
		var data: Array = ex.hammock_seat
		at = prop.to_global(Vector3(data[0], data[2], -data[1]))
		stand = prop.to_global(Vector3(data[3], data[5], -data[4]))
		eye = at + Vector3.UP * 0.74
		var out := (stand - at).slide(Vector3.UP).normalized()
		yaw = atan2(-out.x, -out.z)
	else:
		var box := prop.global_transform * prop.mesh.get_aabb()
		at = box.get_center()
		var parent_node := prop.get_parent() as Node3D
		var floor_y: float = parent_node.global_position.y if parent_node != null else -0.34
		eye = Vector3(at.x, floor_y + 1.02, at.z)
		stand = Vector3(at.x + 0.78, floor_y, at.z)
		yaw = -PI * 0.5

	var spot := Node3D.new()
	spot.name = "hammock seat"
	prop.add_child(spot)
	spot.global_position = at

	seat = Holdable.new()
	seat.locks_hand = false
	seat.priority = -1
	seat.within = 0.32
	seat.allowed = func(_hand: XRController3D) -> bool:
		return not app.player.seated and not eye.is_equal_approx(app.player.seat_eye)
	seat.taken.connect(func(_hand: XRController3D):
		await app.player.sit(eye, yaw, stand)   # the view has faded out and in again
		if _lying():
			set_process(voice.say(SETTLED)))
	spot.add_child(seat)
	spot.add_to_group("seats")
	spot.set_meta("seat", {"holdable": seat})

	_eye = eye
	voice = ShowVoice.on(spot, "back-yard/hammock", spot.to_local(stand + Vector3.UP * 1.5))   # somebody stands in front of you
	voice.pause = REST


func _lying() -> bool:
	return _eye.is_equal_approx(app.player.seat_eye)


func _process(_dt: float) -> void:
	if not _lying():
		voice.stop()
	if not voice.talking():
		set_process(false)


func tidy() -> void:
	if voice:
		voice.tidy()
