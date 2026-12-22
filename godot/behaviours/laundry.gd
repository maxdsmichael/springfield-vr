# Behaviour "laundry": a washer or a dryer. Its lid or door swings and its drum turns by themselves, as
# every hinge and spin does. This adds the machine: press its button with the lid or door shut and the
# drum turns by itself for a while, rumbling, then stops with a buzz. Opening the lid or door stops it,
# as a real one does. Pressed while open, it only buzzes.
#
# What the spec gives the prop (rooms/basement/spec.json has a washer and a dryer):
#   - one part with a "spin": the drum
#   - one part with a "hinge": the lid or the door
#   - one part with a "button": the start button
# Sounds: "<prop>_run" while it runs (washer_run, dryer_run), "laundry_done" when it stops,
# "laundry_shut" when the lid or door shuts. It does no work at all while it stands still.
extends Node3D

const RUN := 6.0       # seconds a run lasts
const KICK := 0.25     # seconds between the motor's pushes while it runs
const SPEED := {"washer": 5.0, "dryer": 3.5}   # radians a second the drum turns at; 4 for any other

var prop: Node3D
var drum: Spin
var door: Hinge
var button: PushButton
var running := false
var interrupted := false
var _powered := true
var runs := 0                     # how many times it has started: for the room's test
var _timer: Timer
var _left := 0.0                  # seconds left of this run
var _sound: AudioStreamPlayer3D   # the run's rumble, stopped early if the door opens


func setup(the_prop: Node3D, main: Node) -> void:
	prop = the_prop
	var spins := prop.find_children("*", "Spin", true, false)
	var hinges := prop.find_children("*", "Hinge", true, false)
	var buttons := prop.find_children("*", "PushButton", true, false)
	drum = spins[0] if spins else null
	door = hinges[0] if hinges else null
	button = buttons[0] if buttons else null
	var porthole := prop.find_child("dryer door window", true, false) as MeshInstance3D
	if porthole != null:
		var gmat := StandardMaterial3D.new()
		gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		gmat.roughness = 0.2
		gmat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		gmat.albedo_color = Color(0.68, 0.84, 0.92, 0.24)
		porthole.material_override = gmat
		porthole.set_meta("no_ink", true)
		for child in porthole.get_children():
			if child is MeshInstance3D and main and "house" in main and child.material_override == main.house.ink_material:
				(child as MeshInstance3D).mesh = ArrayMesh.new()
	if drum == null or door == null or button == null:
		push_warning("laundry %s: needs a spin, a hinge and a button" % prop.name)
		return
	button.pressed.connect(func(_hand): start())
	door.opened.connect(stop)
	door.shut.connect(func(): Sounds.play("laundry_shut", door.part.global_position))
	_timer = Timer.new()
	_timer.wait_time = KICK
	_timer.timeout.connect(_kick)
	add_child(_timer)
	if Settings.pc_detail:
		main.house.tidying.connect(stop)
	print("LAUNDRY %s: drum, %s and button" % [prop.name, door.part.name])


# Whether the lid or door is shut, so it may run.
func is_shut() -> bool:
	return absf(door.angle()) < deg_to_rad(3.0)


func supply_changed(powered: bool) -> void:
	_powered = powered
	if not powered and running:
		running = false
		interrupted = true
		_timer.paused = true   # the drum coasts without further pushes
		if is_instance_valid(_sound):
			_sound.stream_paused = true
	elif powered and interrupted:
		if not is_shut():
			stop()
		elif prop.name == &"washer":
			start()   # dryer waits for a fresh push


func start() -> void:
	if running or not _powered:
		return
	if not is_shut():
		Sounds.play("laundry_done", button.part.global_position, -8.0, 1.4)   # a short, cross buzz: shut it first
		return
	running = true
	if interrupted:
		interrupted = false
		_timer.paused = false
		if is_instance_valid(_sound):
			_sound.stream_paused = false
		return
	runs += 1
	_left = RUN
	_sound = Sounds.play("%s_run" % prop.name, drum.part.global_position, -2.0)
	_kick()
	_timer.start()


# The lid or door opened, or "Tidy the room": the motor stops, and the drum runs down by itself.
func stop() -> void:
	if not running and not interrupted:
		return
	interrupted = false
	running = false
	_timer.stop()
	_timer.paused = false
	if is_instance_valid(_sound):
		_sound.stop()
		_sound.queue_free()
	_sound = null


# Each push keeps the drum turning at its speed, against its drag. At the end of the run, the buzzer.
func _kick() -> void:
	if not running:
		return
	_left -= KICK
	if _left <= 0.0:
		stop()
		Sounds.play("laundry_done", button.part.global_position)
		return
	drum.spin_at(SPEED.get(String(prop.name), 4.0))


func tidy() -> void:
	stop()
