# Behaviour "dishwasher": the built-in under-counter dishwasher left of the kitchen sink.
#
# The room's spec builds all of it (models/dishwasher.glb): a hollow tub, a door that folds down on a
# hinge ("moving dishwasher door"), two wire racks on slides ("moving dishwasher rack lower" and
# "... upper") and the start button on the control strip ("moving dishwasher button"). This only says
# what they do:
#   - The racks come out only while the door lies wide open, and while a rack is out the door stops
#     against it: push the rack in and the door lifts. The oven has the same door and racks, and its
#     behaviour keeps them apart for both (behaviours/oven.gd, `watch`).
#   - Door shut, the button runs a hot-water cycle ("dishwasher_run") with a status lamp, and washes
#     whatever lies inside: soot off, water out. It runs only with the door shut: opening the door
#     part way through stops the pump at once and holds the cycle (`paused`, the lamp goes amber), and
#     shutting it again carries on with the time that was left. The button stops a cycle, running or held.
#   - The sound of the pump comes from the tub itself.
extends Node3D

const CYCLE_SECONDS := 5.0
const AJAR := deg_to_rad(6.0)      # further open than this, the pump won't run
const TUB := AABB(Vector3(-0.27, 0.13, -0.30), Vector3(0.54, 0.71, 0.565))   # the inside of the tub, in the prop's own frame
const LAMP := Vector3(0.14, 0.815, 0.293)   # on the control strip, beside the button

var app: Node
var prop: Node3D
var door: Hinge
var racks: Node3D       # keeps the door and the racks out of each other (behaviours/oven.gd)
var start_button: PushButton
var door_open := false
var running := false   # the pump is going
var paused := false    # part way through a cycle, held while the door is open or power is out
var time_left := 0.0
var runs := 0
var cleaned_items := 0

var _led_mat: StandardMaterial3D
var _pump_sound: AudioStreamPlayer3D


func setup(the_prop: Node3D, main: Node) -> void:
	app = main
	prop = the_prop
	door = prop.find_child("moving dishwasher door", true, false).find_children("*", "Hinge", false, false)[0]
	var slides: Array[Slide] = []
	for part in prop.find_children("moving dishwasher rack*", "", true, false):
		slides.append_array(part.find_children("*", "Slide", false, false))
	racks = preload("res://behaviours/oven.gd").new()
	add_child(racks)
	racks.watch(door, slides, app.house)
	start_button = prop.find_child("moving dishwasher button", true, false).find_children("*", "PushButton", false, false)[0]
	start_button.pressed.connect(func(hand): toggle_cycle(hand))
	door.opened.connect(func(): set_physics_process(true))
	door.shut.connect(func(): Sounds.play("laundry_shut", door.part.global_position, -4.0, 1.08))

	var lamp := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.007
	ball.height = 0.014
	ball.radial_segments = 12
	ball.rings = 6
	lamp.mesh = ball
	_led_mat = StandardMaterial3D.new()
	_led_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_led_mat.albedo_color = Color(0.18, 0.22, 0.20)
	lamp.material_override = _led_mat
	lamp.position = LAMP
	prop.add_child(lamp)
	if Settings.pc_detail:
		var drawn: GDScript = load("res://lib/pc_shapes/cooking.gd")
		drawn.pilot_lamp(lamp)
		app.house.finished_loading.connect(func(): drawn.seat(lamp, prop), CONNECT_ONE_SHOT)

	_pump_sound = AudioStreamPlayer3D.new()
	_pump_sound.stream = Sounds.looping("dishwasher_run")
	_pump_sound.unit_size = 1.6
	if Settings.pc_detail:
		app.house.tidying.connect(_stop_cycle.bind(false))
	add_child(_pump_sound)
	_pump_sound.global_position = prop.to_global(TUB.get_center())   # the sound comes from the tub itself

	set_physics_process(false)


# Put the door wide open or shut at once (tidying up, test hooks).
func set_door_open(open_now: bool) -> void:
	if not open_now:
		racks.tidy()
	door.set_angle(door.high if open_now else 0.0)
	racks.set_physics_process(true)   # set_angle tells nobody
	_door_moved()


func supply_changed(powered: bool) -> void:
	_door_moved()
	if not powered:
		_led_mat.albedo_color = Color(0.18, 0.22, 0.20)
	elif paused:
		_led_mat.albedo_color = Color(0.95, 0.65, 0.15)
	set_physics_process(powered and (running or door_open))


# Check the actual door angle before restarting after a blackout.
func _door_moved() -> void:
	door_open = door.angle() > AJAR
	var powered: bool = app.house.appliances_on
	if (door_open or not powered) and running:
		_pump(false)
		paused = true
		if powered:
			_led_mat.albedo_color = Color(0.95, 0.65, 0.15)
	elif paused and powered and not door_open:
		paused = false
		_pump(true)


func toggle_cycle(hand: Node = null) -> void:
	if not app.house.appliances_on:
		return
	_door_moved()
	if running or paused:
		_stop_cycle(false)
		return
	if door_open:
		Sounds.play("knob_click", start_button.part.global_position, -4.0, 0.85)
		return
	time_left = CYCLE_SECONDS
	runs += 1
	_pump(true)
	if hand is XRController3D:
		Haptics.clack(hand, 0.5)
	set_physics_process(true)


# The pump starts or stops: its sound, and the lamp green while it goes.
func _pump(on: bool) -> void:
	running = on
	if on:
		_led_mat.albedo_color = Color(0.25, 0.95, 0.45)
		if not _pump_sound.playing:
			_pump_sound.play()
	else:
		_pump_sound.stop()


func _stop_cycle(completed: bool) -> void:
	_pump(false)
	paused = false
	time_left = 0.0
	_led_mat.albedo_color = Color(0.35, 0.85, 0.95) if completed else Color(0.18, 0.22, 0.20)
	if completed:
		_wash_contents()
		Sounds.play("knob_chunk", prop.to_global(TUB.get_center()), -2.0, 1.15)


func _wash_contents() -> void:
	var to_tub := prop.global_transform.affine_inverse()
	for h in get_tree().get_nodes_in_group(Holdable.GROUP):
		if h is Carried:
			var c := h as Carried
			if TUB.has_point(to_tub * c.body.global_position):
				cleaned_items += 1
				Fire.scorch_carried(c, -1.0)
				Fire.clear_marks(c.seen())
				c.body.set_meta("washed_clean", true)
				for v: Vessel in c.body.find_children("*", "Vessel", true, false):
					v.take(v.water, &"dishwasher")   # washed down its drain
				if c.looks:
					for v: Vessel in c.looks.find_children("*", "Vessel", true, false):
						v.take(v.water, &"dishwasher")   # washed down its drain


func _physics_process(dt: float) -> void:
	_door_moved()
	if running:
		time_left -= dt
		if time_left <= 0.0:
			_stop_cycle(true)
	if not (running or (door_open and app.house.appliances_on)):
		set_physics_process(false)


func tidy() -> void:
	_stop_cycle(false)
	set_door_open(false)
	set_physics_process(false)
