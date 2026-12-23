# Behaviour "light_switch": a wall switch. It turns the lights of its own room off and on, or of the room
# its spec names in "switches": the porch light's switch is in the hall, by the front door.
#
# How it feels: touch it with a fingertip and it clicks over. Anything thrown at it flips it too.
# The room does not get real lamps (House.light explains): with the lights off, everything in the room
# is drawn darker, and what glows by itself, like the TV picture, stands out.
extends Node3D

var app: Node
var plate: MeshInstance3D
var room: Node3D   # the room whose lights it turns
var home: Node3D   # the room it is in, which it rests with
var on := true
var touch: TouchPoints
var click := AudioStreamPlayer3D.new()
var _next_on := 0
var _next_off := 0
var _middle: Vector3
var _switches := ""   # the other room it lights, from its spec ("switches"), or ""


func setup(prop: Node3D, main: Node) -> void:
	app = main
	plate = prop as MeshInstance3D
	home = plate
	while home.get_parent() != app.house:
		home = home.get_parent()
	room = home
	_switches = String(House.extras(prop).get("switches", ""))
	_middle = plate.global_transform * plate.mesh.get_aabb().get_center()
	touch = TouchPoints.new({"switch": _middle}, 0.045)
	# Keep the click local even when leaning in. The normal distance gain
	# otherwise brings an ear-height switch right back up to full volume.
	click.volume_db = -21.0
	click.max_db = -9.0
	click.unit_size = 0.8
	add_child(click)
	click.global_position = _middle
	app.house.lit.connect(func(where: Node3D, lights_on: bool):   # a ceiling lamp's chain switched the room: the switch follows
		if where == room and lights_on != on:
			on = lights_on
			_turn_plate())
	app.house.finished_loading.connect(_rest_with_room, CONNECT_ONE_SHOT)


# The switch rests with its room, as the room's buttons do (RoomView, "Rooms that rest"): only a hand
# in the room can touch it, so it needn't look for fingertips every frame while nobody is there. A
# thrown thing still flips it (hit), and so does the room's ceiling lamp (house.lit).
func _rest_with_room() -> void:
	if _switches != "":   # found now, not in setup: that room may load after this one (the TV room before the back yard)
		room = app.house.get_node_or_null(_switches)
		if room == null:
			# A partial build (build.py loads only the rooms that are built) can leave out the room it lights:
			# the hall without the front porch. It then switches nothing, said once here, and not its own room
			# instead, which has a switch of its own. It needn't look for fingertips either.
			push_warning("The %s in %s switches %s, which isn't built: it does nothing." % [plate.name, home.name, _switches])
			set_process(false)
			return
	var workers: Variant = app.house.view._workers.get(String(home.name))
	if workers is Array:
		workers.append(self)


func _process(_dt: float) -> void:
	if not touch.poll(app.hands).is_empty():
		flip()


func hit(_by: Node3D, _at: Vector3, _speed: float) -> void:
	flip()


func flip() -> void:
	if room == null:   # its room isn't built (_rest_with_room): no click, nothing to switch
		return
	var takes := Sounds.takes("wall_off" if on else "wall_on")
	if not takes.is_empty():
		var index := _next_off if on else _next_on
		click.stream = Sounds.decoded(takes[index % takes.size()])
		click.play()
		if on:
			_next_off += 1
		else:
			_next_on += 1
	set_lights(not on)


# The room's lights off or on, the lever turned to match. flip() clicks first; "Lights: all off / all
# on" in the settings (main.gd) comes straight here, so a dozen switches don't clatter at once.
func set_lights(want: bool) -> void:
	if on == want or room == null:   # "Lights: all off" reaches a switch whose room isn't built too
		return
	on = want
	_turn_plate()
	app.house.light(room, on)
	print("LIGHTS %s %s" % [room.name, "on" if on else "off"])


# The little lever points the other way: the plate turns upside down about its own middle, flat on its wall.
func _turn_plate() -> void:
	var size := (plate.global_transform * plate.mesh.get_aabb()).size
	var out := Vector3.ZERO
	out[size.min_axis_index()] = 1.0
	var over := Basis(out, PI)
	plate.global_transform = Transform3D(over, _middle - over * _middle) * plate.global_transform


func tidy() -> void:
	set_lights(true)
