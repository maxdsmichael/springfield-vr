# Both wall buttons run the same sectional garage door.
#
# How it feels: press the button by the house door and the opener on the ceiling starts to hum. The
# door rises in its tracks: its sections climb straight up beside the doorway, turn the corner at the
# top one after another, and run back under the ceiling, so the door ends lying flat overhead, as a
# real sectional garage door does. At the top it stops with a clunk and the hum stops. Press again and
# it comes back down, and settles on the floor with a thud. Press while it is moving and it stops where
# it is; the next press sends it the other way. A thrown thing that strikes the button presses it too.
# The wagon's liftgate must latch before the shutter can come down, while the wagon stands in its way.
# In the town cars drive in and out here. Coming down, the door turns round over one and goes up again.
#
# The doorway leads out onto the driveway (rooms/front-porch). The door stops the body like a wall
# while any of it hangs in the doorway: a block as big as the shut door rides up with its bottom edge,
# so you walk under it once it is high enough, and it is gone when the door is all the way up. Shut, the
# door hides the garage from the driveway and the driveway from the garage (RoomView asks shut()).
#
# Why sections: a door in one piece, its foot in the side tracks and its top in the ceiling tracks,
# sweeps a long way into the garage as it tips (a ladder sliding down a wall), through the back of the
# car. Sections bend round the corner of the track and stay close to it.
#
# What the spec gives the prop (rooms/garage/spec.json, "garage door opener"):
#   "moving garage door button" and the porch's "moving outside garage button" run the same opener.
#   "moving garage door section 1"   the door's sections, from the bottom up: flat boxes standing just
#   ... "section 4"                  inside the doorway, one on top of the other
#   "moving garage door section N ..."  anything else named so rides on that section: a rib, the handle
#   "garage door opener motor"       where the hum comes from
# The tracks are drawn by the spec; the path the door follows is worked out here: straight up as high
# as the door's top when shut, round a corner of radius CORNER, then straight back under the ceiling.
# It does no work each frame while the door stands still.
extends Node3D

signal moved                # it starts, stops or stands somewhere else now

var seconds := 8.0          # bottom to top, or top to bottom (a test may make it quicker)
const CORNER := 0.2         # metres: the radius of the bend where the side tracks meet the ceiling tracks
const HUM_LOUD := -4.0      # decibels
const GATHERS := 0.2        # seconds until it runs at full speed, when it starts half way. So long it takes to stop, too
const OVER_CAR := 0.1       # metres: this far over a car it begins to turn round

var app: Node
var prop: Node3D
var button: PushButton
var outside_button: PushButton
var wagon: Node             # its liftgate and the door move through the same space (marges_car.gd)
var sections: Array[MeshInstance3D] = []   # from the bottom up
var opening := 0.0          # 0 shut, 1 all the way up: how far along its run the door is
var heading := 0            # +1 going up, -1 coming down, 0 standing still
var _pace := 0.0            # how fast it runs that way now, -1 to 1
var presses := 0            # how many times the button was pressed: for the room's test
var _last := -1             # the way it last moved, so a press after a stop sends it back
var _shut: Array[Transform3D] = []   # each section's place when shut, in the prop's frame
var _feet: Array[Vector3] = []       # the middle of each section's bottom edge on the doorway side, shut, in the prop's frame
var _height := 0.0          # metres, the whole door's height
var _hum: AudioStreamPlayer3D
var _wall: StaticBody3D     # what stops the body: as big as the shut door, riding up with its bottom edge
var _wall_at := Vector3.ZERO   # where it stands when the door is shut, in the prop's frame


func setup(the_prop: Node3D, main: Node) -> void:
	prop = the_prop
	app = main
	button = PushButton.on(prop.find_child("moving garage door button", false, false))
	button.bounce_seconds = 0.5
	button.pressed.connect(_pushed.bind(button))
	_connect_driveway.call_deferred()
	for i in range(1, 10):
		var section := prop.find_child("moving garage door section %d" % i, false, false) as MeshInstance3D
		if section == null:
			break
		sections.append(section)
	for section in sections:
		for part: Node in prop.get_children():   # its rib and handle ride on it
			if String(part.name).begins_with(String(section.name) + " "):
				part.reparent(section)
		var box := section.mesh.get_aabb()
		_shut.append(section.transform)
		_feet.append(section.transform * Vector3(box.get_center().x, box.position.y, box.end.z))   # +z is south: the doorway side
		_height += box.size.y
	var whole := _shut[0] * sections[0].mesh.get_aabb()
	for i in sections.size():
		whole = whole.merge(_shut[i] * sections[i].mesh.get_aabb())
	var block := BoxShape3D.new()
	block.size = Vector3(whole.size.x, whole.size.y, maxf(whole.size.z, 0.1))
	var shape := CollisionShape3D.new()
	shape.shape = block
	_wall = StaticBody3D.new()
	_wall.set_meta("surface", "metal")
	_wall.collision_layer = Layers.DOORS
	_wall.collision_mask = 0
	_wall.add_child(shape)
	_wall_at = whole.get_center()
	_wall.position = _wall_at
	prop.add_child(_wall)
	_hum = AudioStreamPlayer3D.new()
	_hum.stream = Sounds.looping("garage_door_hum")
	_hum.volume_db = HUM_LOUD
	_hum.unit_size = 3.0
	add_child(_hum)
	var motor := prop.find_child("garage door opener motor", false, false) as MeshInstance3D
	_hum.global_position = motor.global_transform * motor.mesh.get_aabb().get_center() if motor else prop.global_position
	set_physics_process(false)
	print("GARAGE DOOR: %d sections, %.2f m high" % [sections.size(), _height])


func _connect_driveway() -> void:
	# Mounted on the porch wall so it still works while the garage rests.
	var driveway: Node = app.house.get_node_or_null("front-porch")
	if driveway:
		outside_button = PushButton.on(driveway.find_child("moving outside garage button", true, false))
		outside_button.pressed.connect(_pushed.bind(outside_button))


func _pushed(_hand: XRController3D, source: PushButton) -> void:
	var face := source.part as MeshInstance3D
	Sounds.play("lamp_click", face.to_global(face.mesh.get_aabb().get_center()), -6, .93)
	press()


func supply_changed(powered: bool) -> void:
	if not powered and heading != 0:
		_stop("")
		next_up()   # a door left halfway up


# Whatever it did before, the next press raises it: a car in here wants out.
func next_up() -> void:
	if heading < 0:
		_stop("")
	_last = -1


# The button was pressed: start, stop, or turn round.
func press() -> void:
	if not app.house.appliances_on:
		return
	presses += 1
	if heading != 0:   # moving: stop where it is
		_stop("")
		return
	if opening <= 0.0:
		heading = 1
	elif opening >= 1.0:
		heading = -1
	else:
		heading = -_last
	if heading < 0 and wagon and wagon.gate_open() and wagon.gate_meets(doorway()):
		heading = 0
		return
	_last = heading
	_pace = 0.0 if opening > 0.0 and opening < 1.0 else float(heading)   # from an end it starts gently by itself (_place)
	_hum.play()
	set_physics_process(true)
	moved.emit()


func _physics_process(dt: float) -> void:
	if heading < 0 and _car_at(_wall.position.y - _wall_at.y - OVER_CAR):
		heading = 1
		_last = 1
		moved.emit()
	_pace = move_toward(_pace, heading, dt / GATHERS)
	opening = clampf(opening + _pace * dt / seconds, 0.0, 1.0)
	_place()
	if opening >= 1.0:
		_stop("garage_door_clunk")
	elif opening <= 0.0:
		_stop("garage_door_thud")


func _stop(sound: String) -> void:
	heading = 0
	_hum.stop()
	set_physics_process(false)
	if sound:
		Sounds.play(sound, door_box().get_center())
	moved.emit()


# Whether a car of the town is in the doorway, `high` metres over its floor. The house app has none.
func _car_at(high: float) -> bool:
	if not app.has_meta("town_driver"):
		return false
	var hole := doorway()
	var from := Vector3(hole.position.x, hole.position.y + high, hole.get_center().z)
	return app.get_meta("town_driver").car_on(from, from + Vector3(hole.size.x, 0, 0))


# The doorway, as thick as the door: a box in the world.
func doorway() -> AABB:
	var size: Vector3 = _wall.get_child(0).shape.size
	return prop.global_transform * AABB(_wall_at - size * 0.5, size)


# A point on the track, `along` metres from where the door's foot stands when shut, as metres back
# into the garage (north) and metres up from that foot.
func _track(along: float) -> Vector2:
	var corner := PI / 2 * CORNER
	if along <= _height:   # the side tracks: straight up
		return Vector2(0, along)
	if along <= _height + corner:   # the bend
		var a := (along - _height) / CORNER
		return Vector2(CORNER * (1.0 - cos(a)), _height + CORNER * sin(a))
	return Vector2(CORNER + along - _height - corner, _height + CORNER)   # the ceiling tracks: straight back


# Each section between two points on the track, its bottom edge on the first. All the way up, the
# bottom section has come round the bend onto the ceiling tracks. The run eases in and out.
func _place() -> void:
	var run := (_height + PI / 2 * CORNER) * smoothstep(0.0, 1.0, opening)
	var along := run
	_wall.position = _wall_at + Vector3(0, minf(run, _height), 0)
	_wall.get_child(0).disabled = opening >= 1.0
	for i in sections.size():
		var tall := _feet[i + 1].y - _feet[i].y if i + 1 < sections.size() else _height - (_feet[i].y - _feet[0].y)
		var low := _track(along)
		var high := _track(along + tall)
		var tip := atan2(high.x - low.x, high.y - low.y)   # 0 standing, a quarter turn lying flat
		var foot := _feet[0] + Vector3(0, low.y, -low.x)   # north is -z
		sections[i].transform = Transform3D(Basis(Vector3.RIGHT, -tip), foot) * Transform3D(Basis(), -_feet[i]) * _shut[i]
		along += tall
	if heading == 0:   # put there: by Tidy, or by a test
		moved.emit()


# How far the door has tipped at its top, in degrees: 0 standing in the doorway, 90 lying flat overhead.
func angle() -> float:
	var top := sections[-1]
	return rad_to_deg(top.transform.basis.y.angle_to(_shut[-1].basis.y))


# Shut all the way: nothing can be seen through the doorway.
func closed_center() -> Vector3:
	return prop.to_global(_wall_at)


func shut() -> bool:
	return opening <= 0.0


# The box round the whole door as it is now, in the world.
func door_box() -> AABB:
	var box := sections[0].global_transform * sections[0].mesh.get_aabb()
	for section in sections:
		box = box.merge(section.global_transform * section.mesh.get_aabb())
	return box


# A thrown thing that strikes the button or its plate presses it: the button is seen to go in and come
# back out. `at` is the middle of the thing that struck, not the point it touched, so a thing a few
# centimetres thick lands its middle that far off the wall: anything whose middle comes within NEAR of
# the button counts. Strikes on the door, its tracks or the opener (also this prop's parts) are further off.
const NEAR := 0.1   # metres


func hit(by: Node3D, at: Vector3, _speed: float) -> void:
	var mi := button.part as MeshInstance3D
	if button.down or not (mi.global_transform * mi.mesh.get_aabb()).grow(NEAR).has_point(at):
		return
	button.knock(by)


# "Tidy the room": the door shut and still, the button out. Never shut on a car: then it is up.
func tidy() -> void:
	button.reset_knock()
	heading = 0
	_last = -1
	opening = 1.0 if _car_at(_height * 0.4) else 0.0
	_hum.stop()
	set_physics_process(false)
	button.stays = false
	_place()
