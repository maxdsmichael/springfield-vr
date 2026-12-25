# A car in its town. What you hear of the town in a shut cabin and in an open one, what of the car's own sounds rides along,
# and that all of it is silent when the car stands. Its wheels on the ground that is drawn, and what rain, snow and the
# night do to it. Then once without a single recording of the road.
# --xr-mode off --fixed-fps 72 -- --pc-detail --run-shot-script res://tests/town/drive/town.gd
# In a window it counts the draw calls, too.
# PART=_missing: only what is called so.
extends "res://tests/town/drive/trip.gd"

const EXPECTED := Vector2(12.0, 2500.0)    # dB off, and the low-pass three octaves down from 20 kHz
const LONG := 30                           # pictures: longer than the cabin takes to shut your ears

var walls: SoundWalls
var _heard: Array[AudioStreamPlayer3D] = []     # what was played once since _listen()
var _errors := Errors.new()


# Every error that Godot writes, of a script or of its own.
class Errors extends Logger:
	var lines := PackedStringArray()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor: bool, type: int, _traces: Array[ScriptBacktrace]) -> void:
		if type != ERROR_TYPE_WARNING:
			lines.append("%s %s (%s, %s:%d)" % [code, rationale, function, file, line])


func run(the_app: Node) -> void:
	await _ready_all(the_app)
	walls = app.house.walls
	if OS.get_environment("PART"):
		for one in OS.get_environment("PART").split(","):
			await call(one)
	else:
		_horns()
		for car: Node3D in [sedan, wagon]:
			await _cabin(car)
			await _rides_along(car)
			await _to_the_floor(car)
			await _key_from_outside(car)
		await _door_loudness()
		await _blows()
		await _on_drawn_ground()
		await _dry_cabins()
		await _soaked()
		await _sweeps()
		await _tracks_and_grip()
		await _by_night()
		await _film()
		await _small_things()
		await _letter_boxes()
		await _draw_calls()
		await _missing()
	await _done()


# ---------- helpers ----------

# What the walls take from the open air: dB, and the low-pass in Hz.
func _town() -> Vector2:
	var i := AudioServer.get_bus_index(walls.yard_bus)
	var slot := AudioServer.get_bus_effect_count(i) - 2
	var cut: AudioEffectLowPassFilter = AudioServer.get_bus_effect(i, slot)
	return Vector2(-walls._bus_db(i), cut.cutoff_hz if AudioServer.is_bus_effect_enabled(i, slot) else SoundWalls.BRIGHT)


func _own(player: AudioStreamPlayer3D) -> bool:
	return walls._at[player].room == walls._car_room and (player.bus == &"Walls own car" or AudioServer.get_bus_send(AudioServer.get_bus_index(player.bus)) == &"Walls own car")


# All that sounds from this car now, without its radio.
func _playing(car: Node3D) -> Array:
	return car.prop.find_children("*", "AudioStreamPlayer3D", true, false).filter(func(p: AudioStreamPlayer3D) -> bool:
		return p.playing and p.get_parent() != car._one.radio).map(func(p: Node) -> String: return p.name)


func _listen(on: bool) -> void:
	_heard.clear()
	var take := func(node: Node) -> void:
		if node is AudioStreamPlayer3D:
			_heard.append(node)
	if on:
		get_tree().node_added.connect(take)
		set_meta("take", take)
	else:
		get_tree().node_added.disconnect(get_meta("take"))


func _name(player: AudioStreamPlayer3D) -> String:
	return player.stream.resource_path.get_file().get_basename()


# ---------- the cabin ----------

func _cabin(car: Node3D) -> void:
	var title := _title(car)
	_stand_at(car, Vector3(-20, 0, land.zs[3] + LANE), -PI / 2)
	await _beside(car, 1.75)
	await _frames(LONG)
	var before := _town()
	_check(before == Vector2(0, 20000), "%s: on the street the town is as it is, %.1f dB and %.0f Hz" % [title, before.x, before.y])
	await _in(car)
	await _frames(LONG)
	var shut := _town()
	_check(shut.is_equal_approx(EXPECTED), "%s: in it with all shut the town is %.2f dB softer and cut at %.0f Hz" % [title, shut.x, shut.y])
	var other: Node3D = wagon if car == sedan else sedan
	_check(_own(car._one.radio.programme) and _own(car._one.radio.hiss) and _own(car._voice) and _own(car._nose) and _own(car._engine._voices[0].player)
			and not _own(other._one.radio.programme) and not _own(other._voice), "%s: its radio, its clicks, its horn and its engine go by no wall, those of the other car do" % title)
	var click := Sounds.play("knob_click", car.prop.to_global(Vector3(0, .8, -.4)))
	var outside := Sounds.play("knob_click", car.prop.to_global(Vector3(3, .8, -.4)))
	_check(_own(click) and not _own(outside), "%s: nor does a click in it, but one on the street does" % title)
	var doors: Array = car._one.doors
	for k in 4:
		doors[k].set_angle(doors[k].high if doors[k].high > -doors[k].low else doors[k].low)
		await _frames(LONG)
		var now := _town()
		_check(absf(now.x - (9.0 - 3.0 * k)) < .01, "%s: %d open: %.2f dB" % [title, k + 1, now.x])
	for door: Door in doors:
		door.set_angle(0)
	await _frames(LONG)
	_check(_town().is_equal_approx(EXPECTED) and car._engine.shut == 1.0, "%s: all shut again: %.2f dB, and the engine knows it" % [title, _town().x])
	await _x()
	var steps := 0
	for i in 72 * 5:
		await _frames(1)
		if driver.car == null:
			steps += 1
			if walls.cabin_share == 0.0:
				break
	_check(steps <= 23 and _town() == Vector2(0, 20000), "%s: out of it all is there again after %.2f s, %.2f dB" % [title, steps / 72.0, _town().x])
	await _frames(2)
	_check(not _own(car._one.radio.programme) and not _own(car._voice) and walls._in_room[walls._car_room].is_empty(), "%s: and what is in it is behind walls like everything else" % title)
	await _frames(72 * 5)
	_go_home(car)


# ---------- on the road ----------

func _rides_along(car: Node3D) -> void:
	var title := _title(car)
	await _in_and_awake(car)
	_check(car._engine.running and car._engine.awake and "road" not in _playing(car), "%s: the engine runs at %.0f, and standing there is no road to hear" % [title, car._engine.rpm])
	_stand_at(car, Vector3(-190, 0, land.zs[3] + LANE), -PI / 2)
	_stick(left, Vector2(0, 1))
	await _frames(72)
	var pulls: float = car._engine.load
	var leans: float = car._sway.basis.get_euler().x
	for i in 72 * 10:
		if car.speed == car.top:
			break
		await _frames(1)
	await _frames(72)
	_check(pulls > .9 and leans > .005 and absf(car._gas - car.CRUISES) < .001 and car._engine.load < .5, "%s: a stick held forward: the engine works at %.2f and lifts the nose by %.4f, at full speed only at %.2f" % [title, pulls, leans, car._engine.load])
	var one: Node = car._one
	var honks: int = one.honks
	one.horn_button.press(null)
	one.horn_button.down = false             # held in, as far as it knows
	var off := 0.0
	var loudest := -INF
	var softest := INF
	var held := true
	var spent := 0
	for i in 72:
		await _frames(1)
		var want: Vector3 = car.prop.global_transform * Vector3(0, .65, -2.1)
		off = maxf(off, maxf(car._horn.global_position.distance_to(want), car._nose.global_position.distance_to(want)))
		loudest = maxf(loudest, walls.heard_db(car._horn))
		softest = minf(softest, walls.heard_db(car._horn))
		held = held and car._horn.playing
		spent += walls.cost_us
	_check(car.speed > 11.9 and off < .01 and held and one.honks == honks + 1, "%s: the horn held for a second at %.1f m/s stays %.4f m from its nose" % [title, car.speed, off])
	_check(loudest - softest < .5 and absf(loudest + .6) < 1.0, "%s: as loud all the while, %.1f to %.1f dB at your ear" % [title, softest, loudest])
	one.horn_button.let_up.emit()
	_check(not car._horn.playing and car._nose.playing, "%s: let go it ends" % title)
	_check(absf(car._road.volume_db + 9.3) < .2 and _own(car._road), "%s: the road under it %.1f dB at %.1f m/s" % [title, car._road.volume_db, car.speed])
	print("     the walls of all sounds cost %.0f us a picture with the car at full speed, the engine %.0f turns, load %.2f" % [spent / 72.0, car._engine.rpm, car._engine.load])
	_check(car._engine.rpm > 1300 and car._engine.gear == 3, "%s: the engine turns at %.0f in its gear %d" % [title, car._engine.rpm, car._engine.gear])
	_stick(left, Vector2.ZERO)
	await _nothing(car)
	await _frames(4)
	_check("road" not in _playing(car), "%s: it stands, and the road is silent" % title)
	await _finger_on_horn(car)
	await _out()
	await _frames(72 * 6)
	_check(_playing(car).is_empty() and not driver.is_physics_processing(), "%s: left alone nothing of it sounds, and nothing works: %s" % [title, _playing(car)])
	_go_home(car)


# Each car has a horn of its own. All its three recordings are there, and no sample is missing between them, nor where the held
# tone comes round: the mixer plays the one at loop_end and goes on with the one after loop_begin.
func _horns() -> void:
	for car: Node3D in [sedan, wagon]:
		var one: Node = car._one
		var start := Sounds.stream(one.horn_file("start")) as AudioStreamWAV
		var hold := Sounds.stream(one.horn_file("hold")) as AudioStreamWAV
		var end := Sounds.stream(one.horn_file("end"))
		_check(start != null and hold != null and end != null, "%s: its horn has all its three recordings" % _title(car))
		if start == null or hold == null:
			continue
		var sound: AudioStreamWAV = car._horn.stream
		_check(sound.format == AudioStreamWAV.FORMAT_16_BITS and sound.data == start.data + hold.data and sound.loop_begin * 2 == start.data.size()
				and (sound.loop_end + 1) * 2 == sound.data.size() and sound.data.decode_s16(sound.loop_end * 2) == sound.data.decode_s16(sound.loop_begin * 2),
				"%s: it goes on without a gap, %.2f s and then round and round in %.2f" % [_title(car), start.get_length(), hold.get_length()])
	_check(sedan._horn.stream.data != wagon._horn.stream.data and sedan._horn.volume_db == wagon._horn.volume_db and sedan._horn.pitch_scale == 1.0 and wagon._horn.pitch_scale == 1.0,
			"the two cars have different horns, equally loud and at the pitch of their files")


# As long as a finger keeps the pad in, and no longer. A click of the mouse is a short one.
func _finger_on_horn(car: Node3D) -> void:
	var title := _title(car)
	var button: PushButton = car._one.horn_button
	var out := button._out_at()
	var into: Vector3 = ((button.part.get_parent() as Node3D).global_basis * button._push).normalized()     # its own is as old as the last finger there
	var home := out - into * (button._face - button.travel - .002)
	var off := out - into * (button._face + .05)
	PushButton.fake_tips = [[off, off]]
	await _frames(4)
	var before: bool = car._horn.playing
	PushButton.fake_tips = [[home, home]]
	await _frames(6)
	var steps := 0
	while car._horn.playing and steps < 60:
		steps += 1
		await _frames(1)
	PushButton.fake_tips = [[off, off]]
	await _frames(6)
	_check(not before and steps == 60 and not car._horn.playing and car._nose.playing, "%s: a finger on the pad: it sounds while that is in (%d of 60 pictures), and ends as it comes out" % [title, steps])
	PushButton.fake_tips = []
	var honks: int = car._one.honks
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED      # in a window the first click only catches the cursor
	await _click(button.part.global_position)
	player.head.rotation = Vector3.ZERO
	_check(car._one.honks == honks + 1 and not car._horn.playing, "%s: a click of the mouse honks once, and it ends" % title)


# The tyres screech from the moment they slide until it stands, and stop when they grip.
func _to_the_floor(car: Node3D) -> void:
	var title := _title(car)
	await _in_and_awake(car)
	for grips: bool in [false, true]:
		_stand_at(car, Vector3(-150, 0, land.zs[3] + LANE), -PI / 2)
		_stick(left, Vector2(0, 1))
		car.speed = car.top
		await _frames(10)
		_stick(left, Vector2(0, -1))
		var steps := 0
		while not car._skid.playing and steps < 30:
			steps += 1
			await get_tree().physics_frame
		var fast: float = car.speed
		var lasts: float = fast / car.brake + car.soft * .5
		steps = 0
		if grips:
			await _frames(30)
			_check(car._skid.playing, "%s: it slides at %.1f m/s" % [title, car.speed])
			_stick(left, Vector2.ZERO)
			while car._skid.playing and steps < 72:
				steps += 1
				await get_tree().physics_frame
			_check(steps >= 6 and steps <= 10, "%s: it grips, and the screech is gone after %.2f s" % [title, steps / 72.0])
		else:
			while car.speed != 0.0 and steps < 72 * 5:
				steps += 1
				await get_tree().physics_frame
			_check(absf(steps / 72.0 - lasts) < .15, "%s: from %.1f m/s it stands after %.2f s, and its recording after %.2f" % [title, fast, steps / 72.0, lasts])
		await _nothing(car)
	await _out_home(car)


# You reach in and turn the key. It runs without you until you turn it back.
func _key_from_outside(car: Node3D) -> void:
	var title := _title(car)
	_stand_at(car, Vector3(-20, 0, land.zs[3] + LANE), -PI / 2)
	await _beside(car, 1.75)
	await _frames(72 * 3)
	_check(not driver.is_physics_processing(), "%s: nobody works" % title)
	car._key.turn_to(car.KEY_WAY)
	car._key.turned.emit(1)                  # as a hand does it
	await _frames(72 * 6)
	_check(car.state == car.READY and car._engine.running and car._engine.rpm > 600 and driver.car == null and driver.is_physics_processing(),
			"%s: the key turned from outside, and six seconds later the engine still runs at %.0f" % [title, car._engine.rpm])
	_check(car._engine.shut == 0.0 and not _own(car._engine._voices[0].player), "%s: heard from outside" % title)
	car._key.turn_to(0.0)
	car._key.turned.emit(-1)
	await _frames(72 * 5)
	_check(car.state == car.PARKED and _playing(car).is_empty() and not driver.is_physics_processing(), "%s: turned back it is off, and nobody works: %s" % [title, _playing(car)])
	_go_home(car)


# ---------- its doors ----------

# Each of the three recordings, once and as loud as it was measured. And the click of the lever.
func _door_loudness() -> void:
	_stand_at(sedan, Vector3(-20, 0, land.zs[3] + LANE), -PI / 2)
	await _beside(sedan, 1.75)
	var door: Door = sedan._one.doors[0]
	var out := door.high if door.high > -door.low else door.low
	for take: Array in [["car_door_shut_1", 1.6, -4.0], ["car_door_shut_2", 2.6, -4.0], ["car_door_shut_3", 5.0, -3.0]]:
		door.set_angle(out * .2)
		await _frames(4)
		_listen(true)
		door.closing_speed = take[1]
		door.set_angle(0.0)
		door.shutting.emit()
		await _frames(1)
		var players := _heard.filter(func(p: AudioStreamPlayer3D) -> bool: return is_instance_valid(p) and p.stream)
		_check(players.size() == 1 and _name(players[0]) == take[0] and players[0].volume_db == take[2] and players[0].unit_size == 1.0,
				"at %.1f radians a second the door sounds once, %s at %.0f dB" % [take[1], _name(players[0]) if players else "nothing", players[0].volume_db if players else 0.0])
		_listen(false)
		await _frames(40)
	var pull := door.part.find_child("inner pull", true, false) as Node3D
	_listen(true)
	await _go(right, pull.global_position - sedan.global_basis.x * .05)
	await _grip(right, true)
	var opens := _heard.filter(func(p: AudioStreamPlayer3D) -> bool: return is_instance_valid(p) and p.stream and _name(p) == "car_door_open")
	_check(door.holder == right and opens.size() == 1 and opens[0].volume_db == -4.0, "a hand at its lever: the lock opens with one click (%d)" % opens.size())
	_listen(false)
	await _grip(right, false)
	await _frames(20)
	_go_home(sedan)


# The leaf and the blow in its recording come home in the same picture or the next, eased shut or slammed. And the click of a
# lid's latch comes as it leaves that, not six degrees later.
func _blows() -> void:
	_stand_at(sedan, Vector3(-20, 0, land.zs[3] + LANE), -PI / 2)
	await _beside(sedan, 1.75)
	var hits := {"car_door_shut_1": sedan.DOOR_HITS[0], "car_door_shut_2": sedan.DOOR_HITS[1], "car_door_shut_3": sedan.DOOR_HITS[2], "car_hood_shut": sedan.HOOD_HITS, "car_trunk_shut": sedan.TRUNK_HITS}
	for leaf: Hinge in [sedan._one.doors[0]] + sedan._one.lids:
		var way := signf(leaf.high + leaf.low)
		for fast: float in [1.5, 2.6, 5.0]:
			leaf.set_angle(way * deg_to_rad(20.0))
			leaf.closing_speed = 0.0
			_listen(true)
			var blow := INF
			var home := 0
			while not leaf.body.freeze and home < 72:
				if absf(leaf.angle()) > leaf.shut_within:
					leaf._swing_at(-way * fast)
				await get_tree().physics_frame
				home += 1
				for player in _heard:
					if is_instance_valid(player) and player.stream and hits.has(_name(player)) and blow == INF:
						blow = home / 72.0 + hits[_name(player)] - player.get_playback_position()
			_check(leaf.angle() == 0.0 and absf(blow - home / 72.0) < .028, "%s at %.1f radians a second: the blow is %.0f ms after it is home" % [leaf.part.name, fast, (blow - home / 72.0) * 1000.0])
			_listen(false)
			await _frames(40)
		if leaf is Door:                       # that clicks as a hand takes it
			continue
		_listen(true)
		leaf._latch(false)
		leaf.body.global_transform = leaf._open_by(way * deg_to_rad(1.0))
		leaf.set_physics_process(true)
		await _frames(3)
		var clicks := _heard.filter(func(p: AudioStreamPlayer3D) -> bool: return is_instance_valid(p) and p.stream and _name(p).ends_with("_open")).size()
		_check(clicks == 1, "%s: one degree out of its latch it has clicked (%d)" % [leaf.part.name, clicks])
		_listen(false)
		leaf.set_angle(0.0)
		await _frames(20)
	_go_home(sedan)


# ---------- the ground that you see ----------

var _shapes := {}           # mesh -> its triangles
var _near := []             # what is drawn about here
var _near_at := Vector3.INF


# How high the ground is drawn under a point: the highest triangle from 6 cm over it to 12 cm under it.
func _drawn_at(at: Vector3) -> float:
	if at.distance_to(_near_at) > 4.0:
		_near_at = at
		_near.clear()
		for mesh: MeshInstance3D in app.find_children("*", "MeshInstance3D", true, false):
			if not mesh.mesh is ArrayMesh or not mesh.is_visible_in_tree() or player.is_ancestor_of(mesh) or app.car.is_ancestor_of(mesh) \
					or [sedan, wagon].any(func(car: Node3D) -> bool: return car.prop == mesh or car.prop.is_ancestor_of(mesh)):
				continue
			var box: AABB = mesh.global_transform * mesh.get_aabb()
			if box.grow(6.0).has_point(at):
				_near.append([mesh, box.grow(.13)])
	var high := NAN
	for one: Array in _near:
		if not one[1].has_point(at):
			continue
		var mesh: MeshInstance3D = one[0]
		if not _shapes.has(mesh.mesh):
			_shapes[mesh.mesh] = mesh.mesh.generate_triangle_mesh()
		var into := mesh.global_transform.affine_inverse()
		var met: Dictionary = _shapes[mesh.mesh].intersect_segment(into * (at + Vector3.UP * .06), into * (at + Vector3.DOWN * .12))
		if met:
			var y: float = (mesh.global_transform * (met.position as Vector3)).y
			high = y if is_nan(high) else maxf(high, y)
	return high


# How far the lowest point of each wheel is over the ground you see, millimetres.
func _gaps(car: Node3D) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for wheel: Node3D in car._model.wheels if car == app.car else car.axles:
		var foot: Vector3 = wheel.global_position + Vector3.DOWN * (car._axle if car == app.car else car.RADIUS)
		out.append((foot.y - _drawn_at(foot)) * 1000.0)
	return out


# No tyre sinks into the road or floats over it, parked or on its way.
func _on_drawn_ground() -> void:
	for car: Node3D in [app.car, sedan, wagon]:
		_touches(car, "in the morning", 1.0)
	var z: float = land.zs[3]
	var x: float = land.xs[4]
	var kwik: Dictionary = app.lots[app.index.kwik]
	var places := {
		"the middle of a street": [Vector3(60, 0, z + LANE), -PI / 2, 1.0],
		"a crossing, askew": [Vector3(x + .5, 0, z + 1.5), .6, 1.0],
		"a gutter": [Vector3(66, 0, land.zs[1] + 2.4), -PI / 2, 1.0],
		"a hill": [Vector3(land.xs[1] + 40.0, 0, land.zs[4] + LANE), -PI / 2, 1.5],
		"the walk before our house": [Vector3(23, 0, 12.2), -PI / 2, 1.0],
		"a forecourt": [Vector3(kwik.entry.x + 3.0, 0, kwik.entry.z + 4.5), 0.0, 1.0],
		"a lawn": [Vector3(-125, 0, 8.0), 0.0, 1.0],
		"the foot of our drive": [Vector3(13.4, 0, 9.4), 0.0, 1.0],
		"halfway out of it": [Vector3(13.4, 0, 10.5), 0.0, 1.0],
		"two wheels on a pavement": [Vector3(40, 0, z - HALF_ROAD + 1.014), -PI / 2, 1.0],
	}
	for car: Node3D in [sedan, wagon, app.car]:
		for title: String in places:
			_stand_at(car, places[title][0], places[title][1])
			_touches(car, title, places[title][2])
			await _frames(1)
		_go_home(car)
		app.car._reset_pose()
	# And on the way: a street is level, so there it holds in every step.
	await _in_and_awake(sedan)
	_stick(left, Vector2(0, 1))
	var worst := 0.0
	for i in 72 * 3:
		await _frames(1)
		if i % 9 == 0:
			for gap: float in _gaps(sedan):
				worst = maxf(worst, absf(gap))
	_check(sedan.speed > 5.0 and worst < 1.0, "at %.1f m/s no tyre is further than %.2f mm off the street" % [sedan.speed, worst])
	await _nothing(sedan)
	await _out_home(sedan)


func _touches(car: Node3D, place: String, within: float) -> void:
	var gaps := _gaps(car)
	var worst := 0.0
	for gap in gaps:
		worst = maxf(worst, absf(gap)) if is_finite(gap) else INF
	_check(worst < within, "%s, %s: its tyres touch the ground you see, %s mm" % [_title(car), place, Array(gaps).map(func(g: float) -> String: return "%.1f" % g)])


# ---------- rain ----------

# As in shaders/rain.gdshader.
func _falls_in(p: Vector3, wagon_shape: bool) -> bool:
	var rake := clampf(p.y - .87, 0.0, .58)
	return not (absf(p.x) < .87 and p.y < 1.53 and p.y > .27 and p.z > -1.09 + rake * .80 and p.z < (2.22 - rake * .35 if wagon_shape else 1.60 - rake * .80))


# The share of its cabin that a drop could be seen in, from the glass before you to the glass behind.
func _wet_inside(car: Node3D) -> float:
	var air: ShaderMaterial = app.weather.fall.air
	var bit := 2 if car == wagon else 1
	if not int(air.get_shader_parameter("cabins")) & bit:
		return 1.0
	var into: Transform3D = air.get_shader_parameter("to_wagon" if car == wagon else "to_sedan")
	var wet := 0
	var all := 0
	for y: float in [.5, .85, 1.0, 1.15, 1.26]:
		var up := clampf((y - .85) / .45, 0.0, 1.0)
		var back := lerpf(2.20, 2.02, up) if car == wagon else lerpf(1.56, 1.04, up)
		for i in 21:
			for x: float in [-.69, -.4, 0.0, .4, .69]:
				all += 1
				wet += int(_falls_in(into * (car.prop.global_transform * Vector3(x, y, lerpf(lerpf(-1.01, -.50, up), back, i / 20.0))), car == wagon))
	return float(wet) / all


# In the car you sit in no rain falls, nor in the other one next to it.
func _dry_cabins() -> void:
	app.weather.configure("storm", "summer")
	var z: float = land.zs[3] + LANE
	var red: Node3D = app.car
	for pair: Array in [[sedan, wagon], [wagon, sedan], [wagon, red], [sedan, red]]:
		var other: Node3D = pair[1]
		_stand_at(sedan, Vector3(150, 0, z), -PI / 2)
		_stand_at(red, Vector3(120, 0, z), -PI / 2)
		_stand_at(pair[0], Vector3(-20, 0, z), -PI / 2)
		_stand_at(other, Vector3(-13, 0, z), -PI / 2)
		await _beside(pair[0], 1.75)
		await _in(pair[0])
		_check(_wet_inside(pair[0]) == 0.0, "storm, in the %s: no drop inside" % _title(pair[0]))
		if other != red:
			_check(_wet_inside(other) == 0.0, "and none in the %s next to it" % _title(other))
		elif pair[0] == wagon:
			_check(app.weather.fall.air.get_shader_parameter("to_sedan").is_equal_approx(red.global_transform.affine_inverse()), "and none in the red car next to it")
		else:
			_check(driver.dry_sedan(red.global_position) == sedan.prop, "with the red car next to it, too: there is room for one of their shape, and that is yours")
		_stand_at(pair[0], Vector3(-60, 0, z), -PI / 2)
		await _frames(4)
		_check(_wet_inside(pair[0]) == 0.0 and (other == red or _wet_inside(other) == 1.0), "it goes where you go")
		await _out()
	await _beside(red)
	_check(driver.dry_sedan(player.head.global_position) == red, "on foot it is the sedan next to you")
	red._reset_pose()
	sedan.go_home()
	wagon.go_home()
	app.weather.configure("clear", "summer")
	app.house.tidy()
	await _frames(4)


# It gets wet by where it stands, all over and not at once. In the garage never, whatever the door does.
func _soaked() -> void:
	app.weather.configure("storm", "summer")
	var door: Node = wagon._one._opener
	await _frames(72)
	_check(wagon._one.wash._weather == Vector2.ZERO and sedan._one.wash._weather.x > .3, "storm: the wagon is dry in the garage, the sedan on the drive is not (%.2f)" % sedan._one.wash._weather.x)
	door.press()
	for i in 72 * 20:
		await _frames(1)
		if door.opening >= 1.0:
			break
	await _frames(72)
	_check(door.opening == 1.0 and wagon._one.wash._weather == Vector2.ZERO, "and dry with its door up")
	_stand_at(wagon, Vector3(-20, 0, land.zs[3] + LANE), -PI / 2)
	var most := 0.0
	var was := 0.0
	for i in 72 * 5:
		await _frames(1)
		var now: float = wagon._one.wash._weather.x
		most = maxf(most, now - was)
		was = now
	_check(was == 1.0 and most < .02, "after 5 s in the street it is wet (%.2f), at most %.3f of it in one picture" % [was, most])
	wagon.go_home()
	await _frames(72 * 5)
	var inside: float = wagon._one.wash._weather.x
	await _frames(72 * 5)
	_check(inside < was and wagon._one.wash._weather.x < inside, "back in the garage it dries, %.2f after 5 s and %.2f after 10" % [inside, wagon._one.wash._weather.x])
	# A car that rolls looks up again and again, a parked one never.
	wagon.open = true
	await _frames(72)
	_check(wagon.open and not driver.is_physics_processing(), "parked it asks nothing")
	app.house.tidy()
	await _frames(72 * 4)
	await _in_and_awake(wagon)
	_stick(left, Vector2(0, 1))
	await _frames(40)
	wagon.open = false
	var steps := 0
	while not wagon.open and steps < 72:
		steps += 1
		await _frames(1)
	_check(steps <= 30, "on the way it knows within %.2f s that nothing is over it any more" % (steps / 72.0))
	await _nothing(wagon)
	wagon.open = false
	await _frames(72)
	_check(not wagon.open, "it stands, and asks no more")
	await _out_home(wagon)
	app.weather.configure("clear", "summer")
	app.house.tidy()
	await _frames(72 * 5)


func _turn_wipers(one: Node, choice: int) -> void:
	var knob: Knob = one.wiper_switch
	var axis := (knob.part.global_basis * knob.axis).normalized()
	var twist: float = (knob.low + choice * one._wipers.PITCH - knob.angle) / knob.FOLLOW
	await _go(left, knob.part.global_position, 6)
	await _grip(left, true)
	_check(knob.holder == left, "driver takes the wiper dial")
	var start := left.global_basis
	for i in 12:
		left.global_basis = Basis(axis, twist * (i + 1) / 12.0) * start
		await _frames(1)
	await _grip(left, false)
	_check(one._wipers.mode == choice, "wiper dial clicks to %d" % choice)


# Weather wets the glass. Only the driver can choose to run the motor.
func _sweeps() -> void:
	for mode: String in ["storm", "rain"]:
		app.weather.configure(mode, "summer")
		var one: Node = sedan._one
		_stand_at(sedan, Vector3(-20, 0, land.zs[3] + LANE), -PI / 2)
		await _beside(sedan, 1.75)
		await _in(sedan)
		await _frames(72 * 4)
		_check(one._wipe_time == 0.0 and _both_rest(), "%s: engine off, the wipers rest, and neither car does a thing" % mode)
		_stick(left, Vector2(0, 1))
		await _frames(START + 30)
		await _nothing(sedan)
		var home: Transform3D = one._blades[0].transform
		_check(not one.wipers_on and one._wipe_time == 0.0, "%s: starting the engine leaves the wipers off" % mode)
		var fast := mode == "storm"
		var choice: int = one._wipers.HIGH if fast else one._wipers.LOW
		await _turn_wipers(one, choice)
		_check(one.wipers_on and one.wiper_switch.part in sedan.wheel.others, "the dial is within reach of a hand on the rim")
		var sweeps := 0
		var jump := 0.0
		var was: Transform3D = one._blades[0].transform
		var before: float = one._wipe_time
		for i in 72 * 4:
			await _frames(1)
			sweeps += int(one._wipe_time > before)
			before = one._wipe_time
			jump = maxf(jump, was.basis.x.angle_to(one._blades[0].transform.basis.x))
			was = one._blades[0].transform
		_check((sweeps in [4, 5] if fast else sweeps in [2, 3]) and jump < deg_to_rad(5.), "%s: %d smooth strokes in four seconds, %.1f degrees a picture at most" % [mode, sweeps, rad_to_deg(jump)])
		_check(one.wash._wash_water == 0.0, "and no water of its own goes on the glass")
		_check(one._stroke_sound("out") == "car_wiper_wet_out", "in the rain the rubber is heard on wet glass")
		one.washer_button.press(null)
		var waits := 0
		while one.wash._wash_water == 0.0 and waits < 72 * 3:
			waits += 1
			await _frames(1)
		_check(waits > 0 and waits <= 72 * 1.5, "WASH in the middle of it: that stroke ends, and it washes after %.1f s" % (waits / 72.0))
		sedan.open = false
		await _frames(72 * 3)
		_check(one.wipers_on and one._wipe_time > 0.0, "after WASH the switch keeps the blades going even under a roof")
		sedan.open = true
		for i in 110:
			if one._wipe_time > .99:
				break
			await _frames(1)
		await _turn_wipers(one, one._wipers.OFF)
		_check(not one.wipers_on and one._wipe_time > 0.0 and not home.is_equal_approx(one._blades[0].transform), "turning off doesn't snap the blades down")
		await _frames(110)
		_check(one._wipe_time == 0.0 and home.is_equal_approx(one._blades[0].transform) and _both_rest(), "after the return the blades lie down and both cars rest")
		await _turn_wipers(one, one._wipers.AUTO)
		_check(one._wipers.running == choice, "AUTO chooses the right speed in " + mode)
		await _out()
		await _frames(72 * 5)
		_check(not one.wipers_on and one._wipe_time == 0.0 and not driver.is_physics_processing(), "getting out parks the blades")
		_check(one._wipers.mode == one._wipers.AUTO, "the unpowered dial stays where it was left")
		one._wipers.tidy()
		_go_home(sedan)
		await _frames(72 * 4)
		_check(_both_rest() and one.wash._weather.x > .6, "%s: home again it gets wet, and then both cars rest" % mode)
	app.weather.configure("clear", "summer")
	app.house.tidy()
	_check(_both_rest(), "and after Tidy")
	# On a clear day nobody sees a car dry. So it does not work on for 50 s in the garage.
	_stand_at(wagon, Vector3(-20, 0, land.zs[3] + LANE), -PI / 2)
	_check(wagon.open and _both_rest(), "a clear day: out in the street the wagon rests")
	var tank: Node = wagon._one.washer_tank
	for sprays: bool in [false, true]:
		tank.water = tank.SHOT if sprays else 0.0
		wagon._one._wash_glass(null)
		for way: String in ["out", "back"]:
			var sound: String = wagon._one._stroke_sound(way)
			_check(sound == "car_wiper_%s_%s" % ["wet" if sprays else "dry", way] and not Sounds.takes(sound).is_empty(),
					"WASH with %s: %s" % ["a last measure" if sprays else "an empty bottle", sound])
		for i in 72 * 6:
			if _both_rest():
				break
			await _frames(1)
	tank.tidy()
	_check(_both_rest(), "and after both it rests again")
	wagon.go_home()
	_check(not wagon.open and _both_rest() and wagon._one._wet == 0.0, "and so it does back in the garage")
	await _frames(4)


func _both_rest() -> bool:
	return not sedan._one.is_processing() and not wagon._one.is_processing()


# ---------- snow ----------

func _tracks_and_grip() -> void:
	var marks: Node = app.house.wheel_marks
	var took := {}
	for mode: String in ["clear", "snow", "storm"]:
		app.weather.configure(mode, "winter" if mode == "snow" else "summer")
		await _in_and_awake(sedan)
		marks.clear()
		_stand_at(sedan, Vector3(-150, 0, land.zs[3] + LANE), -PI / 2)
		var from := sedan.global_position
		_stick(left, Vector2(0, 1))
		var steps := 0
		while sedan.speed < 6.0 and steps < 72 * 10:
			steps += 1
			await _frames(1)
		took[mode] = steps / 72.0
		var rolled := from.distance_to(sedan.global_position)
		var wants := int(rolled / .30) * 4
		if mode == "clear":
			_check(marks.laid == 0 and sedan.brake == sedan.FEEL.family.brake, "a dry street stays clean")
		else:
			_check(marks.laid > wants * .7 and marks.laid <= wants + 4, "%s: four tracks behind it, %d pieces on %.1f m" % [mode, marks.laid, rolled])
			_check(absf(took.clear / took[mode] - .8) < .04 and is_equal_approx(sedan.brake, sedan.FEEL.family.brake * .8),
					"%s: it takes %.2f s to 6 m/s and not %.2f, and brakes with %.1f" % [mode, took[mode], took.clear, sedan.brake])
			_stick(left, Vector2(0, -1))
			await _frames(20)
			_check(not sedan._skid.playing, "and no tyre screeches there")
		await _nothing(sedan)
		await _out_home(sedan)
		await _frames(72 * 5)
	app.weather.configure("clear", "summer")
	sedan._look_up()
	_check(sedan.brake == sedan.FEEL.family.brake, "at home again, dry, all of the brake is there")


# ---------- light ----------

# What shines on a road like a headlight: the red car's, the film's two and those of the family.
func _pools() -> Array:
	return app.find_children("*", "SpotLight3D", true, false).filter(func(l: SpotLight3D) -> bool:
		return l.light_color == Color("ffedbb") and l.is_visible_in_tree()).map(func(l: SpotLight3D) -> Node: return l.get_parent())


func _by_night() -> void:
	app.house.set_time_of_day("night")
	await _frames(4)
	for car: Node3D in [sedan, wagon]:
		var title := _title(car)
		var one: Node = car._one
		_stand_at(car, Vector3(-20, 0, land.zs[3] + LANE), -PI / 2)
		await _beside(car, 1.75)
		await _in(car)
		_check(not one.headlights_on and _pools().is_empty(), "%s by night: its lamps are off until its engine runs" % title)
		_stick(left, Vector2(0, 1))
		var steps := 0
		while car.state != car.READY and steps < START * 2:
			steps += 1
			await _frames(1)
		await _frames(2)
		_check(one.headlights_on and _pools() == [car.prop] and not one._beam_root.visible and one._tail_lenses.material_override == one._tail_on_mat, "%s: it wakes, and its lamps go on. One light on the road: %s" % [title, _pools()])
		await _nothing(car)
		_stand_at(car, Vector3(-60, 0, land.zs[3] + LANE), -PI / 2)
		_stick(left, Vector2(0, 1))
		await _frames(72)
		_check(one._tail_lenses.material_override == one._tail_on_mat, "%s: it pulls away" % title)
		_stick(left, Vector2(0, -1))
		await _frames(2)
		_check(one._tail_lenses.material_override == one._brake_mat, "%s: the tail lenses are brighter while it brakes" % title)
		_stick(left, Vector2.ZERO)
		await _frames(2)
		_check(one._tail_lenses.material_override == one._tail_on_mat, "%s: and no longer" % title)
		await _nothing(car)
		one.headlight_button.press(null)
		await _frames(2)
		_check(_pools().is_empty() and one._tail_lenses.material_override == null, "%s: the button on the dash puts them out" % title)
		one.headlight_button.press(null)
		await _frames(2)
		_check(_pools() == [car.prop], "%s: and on" % title)
		await _out()
		_check(_pools().is_empty(), "%s: nobody in it: no light on the road" % title)
		await _frames(72 * 2)
		_check(not one.headlights_on, "%s: they had gone on by themselves, so they went off with the engine" % title)
		_go_home(car)
	app.house.set_time_of_day("day")
	await _frames(4)


# ---------- what it costs to draw ----------

# From the seat, and from the same place without the car.
func _draw_calls() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for car: Node3D in [sedan, wagon]:
		await _in_and_awake(car)
		app.mirrors.set_process(false)     # their small pictures are not the car, and two are never alike. drive/mirrors.gd counts them
		var with: int = await _draws()
		car.prop.hide()
		var without: int = await _draws()
		car.prop.show()
		app.mirrors.set_process(true)
		_check(with - without <= 60, "%s: from the seat %d draw calls, from there without a car %d" % [_title(car), with, without])
		await _out_home(car)


func _draws() -> int:
	for i in 6:
		await RenderingServer.frame_post_draw
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)


# ---------- the film ----------

# It has cars of its own. One of the family's that is out is in no picture of it, nor is what lies in one, at home or out.
func _film() -> void:
	var film: Node = app.opening
	var door: Vector3 = app.destinations.moes
	await _in_and_awake(sedan)
	_check(film.refusal() == "Get out or step off first.", "driving, the film says: %s" % film.refusal())
	_stand_at(sedan, Vector3(door.x + 3, 0, land.zs[2] - HALF_ROAD + 1.35), PI / 2)
	await _out()
	await _frames(72)
	_check(film.refusal() == "" and sedan.away and not wagon.away, "out of it at the tavern it says nothing")
	var things: Array[Carried] = [_find("milk carton one"), _find("aisle soap jug 2")]
	await _lay(things[0], sedan.prop.global_transform * Transform3D(Basis(), Vector3(.41, .75, .1)))
	await _lay(things[1], wagon.prop.global_transform * Transform3D(Basis(), Vector3(.41, .75, .1)))
	var drawn := func(car: Node3D) -> Array:
		return ([car.prop] + car.prop.find_children("*", "VisualInstance3D", true, false) + car._one.find_children("*", "VisualInstance3D", true, false)).filter(
				func(part: Node3D) -> bool: return part.is_visible_in_tree())
	var before := {sedan: drawn.call(sedan), wagon: drawn.call(wagon)}
	film.begin(true)
	_check(film.active, "the film runs")
	var out := {}
	var home := {}
	var carried := {}
	for frame in range(0, film.FRAMES, 13):
		film.pose(frame)
		for part: Node3D in before[sedan]:
			if part.is_visible_in_tree():
				out[part.name] = frame
		for part: Node3D in before[wagon]:
			if film._drive._driveway and part.is_visible_in_tree():
				home[part.name] = frame
		for thing in things:
			if thing.seen().is_visible_in_tree():
				carried[thing.body.name] = frame
	_check(before[sedan].size() > 50 and out.is_empty(), "%d parts of the sedan, and none in a picture of the film: %s" % [before[sedan].size(), out])
	_check(home.is_empty() and carried.is_empty(), "none of the wagon while the film is in our drive %s, nor what lies in one of them %s" % [home, carried])
	film.finish()
	await _frames(2)
	_check(drawn.call(sedan) == before[sedan] and drawn.call(wagon) == before[wagon] and things.all(func(thing: Carried) -> bool: return thing.seen().is_visible_in_tree()),
			"after it both are there again, and what lies in them")
	for thing in things:
		thing.tidy()
	_go_home(sedan)
	await _frames(4)


# ---------- small things on the road ----------

# Eleven cans and nine mugs lie before it, far apart or in a heap. They go out of its way: none flies, breaks or gets under it.
func _small_things() -> void:
	var things: Array[Carried] = []
	for body: Node in app.house._solids.find_children("Loose *soda can*", "", true, false) + app.house._solids.find_children("Loose *mug*", "", true, false):
		if things.size() < 20:
			things.append(body.get_meta("holdable"))
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var as_set := Engine.physics_ticks_per_second
	for car: Node3D in [sedan, wagon]:
		await _in_and_awake(car)
		# How it goes, its speed, the first one, over how many metres, by the clock of which headset.
		for one: Array in [["one after the other", car.top, 14.0, 25.0, 72], ["in a heap", car.top, 14.0, 6.0, 72], ["in a heap", car.top, 14.0, 6.0, 180],
				["setting off", 0.0, .3, 2.0, 72], ["backwards", 0.0, .5, 5.0, 72]]:
			Engine.physics_ticks_per_second = one[4]
			_stand_at(car, Vector3(-150, 0, land.zs[3] + LANE), -PI / 2)
			var way := -1.0 if one[0] == "backwards" else 1.0
			for thing in things:
				var at := car.to_global(Vector3(dice.randf_range(-1, 1), 0, car._bumper(way) - way * (one[2] + dice.randf() * one[3])))
				at.y = land.G + land.ground(at.x, at.z) + thing.box.size.y * .5 + .005
				thing.body.global_transform = Transform3D(Basis(Vector3.UP, dice.randf() * TAU), at) * Transform3D(Basis(), -thing.box.get_center())
				thing.knock_free()
			await _frames(72)
			_stick(left, Vector2(0, way))
			car.speed = one[1]
			var fastest := 0.0
			var stops := 0
			var was: float = car.speed
			var hit := {}
			for i in one[4] * 4:
				await get_tree().physics_frame
				stops += int(absf(was) > .3 and car.speed == 0.0)
				was = car.speed
				for thing in things:
					fastest = maxf(fastest, thing.body.linear_velocity.length())
					var at := car.to_local(thing.body.global_transform * thing.box.get_center())
					if absf(at.x) < car.size.x * .5 - .1 and at.z > car._bumper(1.0) and at.z < car._bumper(-1.0) and at.y < car.size.y:
						hit[thing.body.name] = at
			_check(fastest > .3 and fastest < 4.0 and hit.is_empty() and stops == 0, "%s, 20 small things %s at %.0f m/s, %d steps: the fastest of them %.2f m/s, in or under the car %s" % [_title(car), one[0], car.speed, one[4], fastest, hit])
			_check(things.all(func(thing: Carried) -> bool: return not thing.broken), "and none is broken")
			await _nothing(car)
		Engine.physics_ticks_per_second = as_set
		await _out_home(car)
	for thing in things:
		thing.tidy()


# ---------- letter boxes ----------

# Eight have a door that moves, but the post of each is solid. A bump there, and the door falls open.
func _letter_boxes() -> void:
	var doors: Array = driver._letter_boxes
	_check(doors.size() == 8, "%d letter boxes have a door" % doors.size())
	await _in_and_awake(sedan)
	for door: Holdable in [doors[7], doors[2]]:
		var box: Node3D = door.part.get_parent()
		var road := box.global_basis.z           # its door looks at the road
		_stand_at(sedan, box.global_position + road * 6.0, atan2(road.x, road.z))
		await _frames(4)
		_listen(true)
		_stick(left, Vector2(0, 1))
		var at_once := 0.0
		var clicks := 0
		var bumps := 0
		for i in 72 * 6:
			var was: float = door._angle
			var pace: float = sedan.speed
			await _frames(1)
			at_once = maxf(at_once, absf(door._angle - was))
			bumps += int(pace > .3 and sedan.speed == 0.0)
			if was == 0.0 and door._angle > 0.0:
				clicks = _heard.filter(func(p: AudioStreamPlayer3D) -> bool: return is_instance_valid(p) and p.stream and _name(p).begins_with("door_unlatch")).size()
		_listen(false)
		var far: float = (sedan.global_transform.affine_inverse() * box.global_position).z - sedan._bumper(1.0)
		_check(bumps == 1 and absf(far) < .1, "the sedan stops at the post of %s, %.2f m before its nose" % [box.name, -far])
		_check(is_equal_approx(door._angle, door._max_rad) and at_once < .2 and clicks == 1 and not door.is_processing(), "its latch jumps, %d click, and its door has fallen open, %.0f degrees, at most %.0f in one picture" % [clicks, rad_to_deg(door._angle), rad_to_deg(at_once)])
		_check(doors.filter(func(other: Holdable) -> bool: return other._angle > .1).size() == 1, "and no other")
		await _nothing(sedan)
		app.streets.tidy()
		_check(door._angle == 0.0, "tidied up it is shut")
	await _out_home(sedan)


# ---------- without the recordings ----------

# Not one drive_* there: no player for them, no error, and the car drives as before. The voice, the nose, the horn and the
# windows' crank have their own.
func _missing() -> void:
	var gone := 0
	for list: Dictionary in [Sounds._files, Sounds._streams, Sounds._loops, Sounds._takes]:
		for sound: String in list.keys():
			if sound.begins_with("drive_"):
				list.erase(sound)
				gone += 1
	for player: Node in [sedan._engine, sedan._road, sedan._skid, sedan._voice, sedan._nose, sedan._horn, sedan._rests]:
		player.get_parent().remove_child(player)
		player.free()
	sedan._engine = null
	sedan._road = null
	sedan._skid = null
	sedan._rests = Timer.new()
	OS.add_logger(_errors)
	sedan._make_sounds()
	await _frames(4)
	var made: Array = sedan.prop.find_children("*", "AudioStreamPlayer3D", true, false).filter(func(p: Node) -> bool: return p.get_parent() == sedan.prop).map(func(p: Node) -> String: return p.name)
	_check(gone > 60 and sedan._engine == null and sedan._road == null and sedan._skid == null and made.size() == 4, "%d names of the road gone: no player for them, only %s" % [gone, made])
	await _in_and_awake(sedan)
	_check(sedan.state == sedan.READY, "it still starts")
	_stand_at(sedan, Vector3(-150, 0, land.zs[3] + LANE), -PI / 2)
	_stick(left, Vector2(0, 1))
	sedan.speed = sedan.top
	await _frames(40)
	_stick(left, Vector2(0, -1))
	await _frames(72)
	await _nothing(sedan)
	await _out_home(sedan)
	await _frames(72 * 5)
	OS.remove_logger(_errors)
	_check(_errors.lines.is_empty() and not driver.is_physics_processing(), "started, driven, braked and left without an error: %s" % "; ".join(_errors.lines))
