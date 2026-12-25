# The station wagon and the sedan share their controls and their wash. Cabin measurements are
# relative to the car floor. Both models inherit their parking angle from the room. In the town
# they can drive: town/vehicle/family_car.gd. In the house app they stay parked.
extends Node3D

const Trim := preload("res://lib/car_trim.gd")
const Dashboard := preload("res://lib/car_dashboard.gd")
const CarWash := preload("res://lib/car_wash.gd")
const Cabin := preload("res://lib/climate/cabin.gd")
const Shell := preload("res://lib/climate/car_shell.gd")
const SnowBrush := preload("res://lib/snow_brush.gd")
const Radio := preload("res://lib/car_radio.gd")
const Shade := preload("res://lib/car_shade.gd")

const DRIVER_EYE_LOCAL := Vector3(-0.42, 1.10, -0.08)
const DRIVER_STAND_LOCAL := Vector3(-1.28, 0.0, -0.22)
const SEAT_GRAB_LOCAL := Vector3(-0.58, 0.84, -0.22)
const SAT_NEAR := 0.1       # metres: your seat is this one. It leans a little on its springs
const SAT_ASIDE := 0.1      # metres
const HORN_LOCAL := Vector3(-0.42, 0.827, -0.43)
const HORN_LOUD := -2.0     # dB, in the house app: with Sounds.REACH that is as loud as in the town (family_car.gd)
const GATE_SWEEP := AABB(Vector3(-.69, .41, 1.96), Vector3(1.38, 1.39, .99))   # shut, open and on its way, the liftgate stays in there
const REMOTE_REACH := 25.0   # metres from the garage door
const STROKE := CarWash.STROKE
# At these moments of _wipe_time a stroke begins. Each recording rubs for .6 s at the pitch it is played with, and thumps as the blades turn.
const STROKES := {2.4: "out", 1.8: "back", 1.2: "out", .6: "back"}
const WET_WEATHER := ["rain", "storm", "hurricane"]
const HELD_ON := .5         # seconds holding WASH to leave the motor on in town
const SOAKS := .4           # a second: a car of the town that comes out into the rain is wet all over in 2.5 s,
const DRIES := .02          # and under a roof it dries in 50
const SWITCH_LOCAL := Vector3(-0.626, 0.751, -0.496)
const HEADLIGHTS_LOCAL := [Vector3(-0.697, 0.594, -2.388), Vector3(0.697, 0.594, -2.388)]   # the middles of the two headlight lenses

var sedan := false
var app: Node
var prop: MeshInstance3D
var driver_seat: Holdable
var horn_button: PushButton
var headlight_button: PushButton
var garage_button: PushButton   # on the visor. PC detail only
var headlights_on := false
var braking := false
var honks := 0
var doors: Array[Door] = []
var lids: Array[Hinge] = []
var _gate: Hinge
var wash := CarWash.new()
var radio := Radio.new()
var dashboard: Dashboard
var cabin: Cabin            # its air and what that leaves on the glass. Only where it can be driven and has its heater
var climate: Node           # the clock that air runs by (lib/climate/climate.gd)
var shell: Shell            # its outside: the snow, the water and the ice that the weather leaves on it
var brush: SnowBrush        # and the tool that lies on its back seat to clear them
var frame: Node3D
var car: Node3D             # what drives it. None in the house app
var _horn: AudioStreamPlayer3D     # only there. In the town that one has it
var washer_button: PushButton
var washer_tank: Node
var _wipers: Node3D         # the town cars have a separate switch below WASH
var wiper_switch: Knob
var wipers_on: bool:
	get: return _stay_on or _wipers != null and _wipers.running != _wipers.OFF
var _blades: Array[Node3D] = []
var _blade_position := 0.0
var _wipe_time := 0.0
var _wipe_rate := 1.0
var _stay_on := false       # they sweep until it is pressed again
var _held := Timer.new()    # and this waits while it is in,
var _presses: XRController3D     # by this hand
var _wet := 0.0             # how much of the rain falls on it, 0 to 1. In the town only
var _weather_time := 0.0
var _mode := ""             # the weather where there is no weather node: what --weather says
var _opener: Node           # the garage door,
var _bulb: Node             # and the lamp in there
var _weather: Node
var _flashes: Tween
var _yard: Node

var _beam_root: Node3D
var _head_lenses: MeshInstance3D   # the car's own lenses: parts of the prop
var _tail_lenses: MeshInstance3D
var _lens_on_mat: Material
var _tail_on_mat: Material
var _brake_mat: Material


func setup(the_prop: Node3D, main: Node) -> void:
	app = main
	prop = the_prop as MeshInstance3D
	frame = prop
	if "weather" in app:
		_weather = app.weather
		_weather.climate_changed.connect(look_out)
		climate = _weather.climate
	else:
		var args := OS.get_cmdline_user_args()
		var i := args.find("--weather")
		if i >= 0 and i+1 < args.size():
			_mode = args[i+1]
	_build_driver_seat()
	_build_controls()
	_build_bodywork()
	if Settings.pc_detail:
		Shade.under(frame)
	_build_lights()
	_apply_lights()
	radio.setup(frame, sedan, dashboard)
	_build_washers()
	if climate:
		shell = Shell.new()
		shell.fit(self, climate.sky)
		brush = SnowBrush.new()
		add_child(brush)
		brush.fit(self)
	if app.has_meta("town"):
		car = load("res://town/vehicle/family_car.gd").new()   # the house app has no such file
		add_child(car)
		car.fit(self)
		if dashboard:
			_connect_heater()
		_wipers = load("res://town/vehicle/wiper_switch.gd").new()
		wiper_switch = _wipers.install(self)
		if dashboard:
			wiper_switch.taken.connect(dashboard.hold_heat.bind(app.grabber))
	else:
		_horn = AudioStreamPlayer3D.new()
		_horn.name = "horn"
		_horn.stream = horn_sound()
		_horn.position = Vector3(0,.65,-2.1)
		_horn.volume_db = HORN_LOUD
		_horn.unit_size = Sounds.REACH
		frame.add_child(_horn)
		horn_button.let_up.connect(_end_honk)
	if shell and cabin == null:
		shell.enrol(climate)
	set_physics_process(false)


# The cabin is one mesh and each liner travels on its own door. The shared hinges handle contact,
# latching, handle grips and tidy. Wash rays need the sloping window and sill of each actual skin.
func _build_bodywork() -> void:
	Trim.new().contact(frame, sedan)
	var cabin := Trim.new().cabin(frame, sedan)
	var interior := StaticBody3D.new()
	interior.collision_layer = Layers.HAND_WORLD
	interior.collision_mask = 0
	interior.set_meta("surface", "cloth")
	var seats := CollisionShape3D.new()
	var seat_shape := cabin.mesh.create_trimesh_shape()
	seat_shape.backface_collision = true
	seats.shape = seat_shape
	interior.add_child(seats)
	cabin.add_child(interior)
	var shapes: GDScript = load("res://lib/pc_shapes/cabins.gd") if Settings.pc_detail else null
	if shapes:
		shapes.cabin(cabin, sedan)
		for side: String in ["left", "right"]:
			Trim.solid(frame.get_node("visor " + side))

	var panels: Array = [prop]
	for panel: MeshInstance3D in prop.find_children("moving car door *", "MeshInstance3D", false, false):
		var hinges := panel.find_children("*", "Door", false, false)
		if hinges.is_empty():
			continue
		var door := hinges[0] as Door
		doors.append(door)
		panels.append(panel)
		var skin := door.body.get_child(0) as CollisionShape3D
		skin.shape = panel.mesh.create_convex_shape()
		skin.position = Vector3.ZERO
		var side := -1.0 if String(panel.name).ends_with("left") else 1.0
		var rear := "rear" in String(panel.name)
		var lining := Trim.new().liner(frame, panel, side, rear)
		if shapes:
			shapes.liner(lining, side, rear, sedan)
		if not rear:
			var mirror_shape := CollisionShape3D.new()
			var housing := BoxShape3D.new()
			housing.size = Vector3(0.18, 0.10, 0.13)
			mirror_shape.shape = housing
			door.body.add_child(mirror_shape)
			mirror_shape.global_position = frame.to_global(Vector3(side * 0.965, 0.90, -0.68))
	# The upper surfaces are their own wash sections. Keep them on the
	# shared hinges so leaning, gripping, pushing and Tidy agree on the pose.
	for panel: MeshInstance3D in prop.find_children("moving car *", "MeshInstance3D", false, false):
		if panel in panels:
			continue
		var joints := panel.find_children("*", "Hinge", false, false)
		if joints.is_empty():
			continue
		var lid := joints[0] as Hinge
		lid.stay_open_within = deg_to_rad(5)
		var skin := lid.body.get_child(0) as CollisionShape3D
		skin.shape = panel.mesh.create_convex_shape()
		skin.position = Vector3.ZERO
		lids.append(lid)
		panels.append(panel)
		_lid_feedback(lid, panel)
		if panel.name == &"moving car liftgate":
			_gate = lid
			# Both may move through the same space. A descending shutter
			# owns it until it is parked overhead and the motor has stopped.
			lid.allowed = func(_hand: XRController3D) -> bool:
				return _opener != null and (_opener.opening >= 1.0 and _opener.heading == 0 or not gate_meets(_opener.doorway()))
	for panel: MeshInstance3D in panels:
		_panel_paint(panel)
	add_child(wash)
	wash.roams = app.has_meta("town")
	wash.setup(prop, panels, sedan)
	wash.finished.connect(_clean)
	for door in doors:
		wash.bind_body(door.body, door.part as MeshInstance3D)
	for lid in lids:
		wash.bind_body(lid.body, lid.part as MeshInstance3D)
	for body in app.house._solids.get_children():
		if body is StaticBody3D and body.get_meta("prop", null) == prop and body.collision_layer == Layers.HAND_WORLD:
			wash.bind_body(body, prop)


func _lid_feedback(lid: Hinge, panel: MeshInstance3D) -> void:
	# Play at the latch. Gripping a raised hood or just touching the
	# grip shouldn't make a second release sound.
	var edge := panel.mesh.get_aabb()
	var latch := edge.get_center()
	latch.z = edge.position.z if panel.name == &"moving car hood" else edge.end.z
	latch.y = edge.position.y
	if panel.name == &"moving car liftgate":
		latch = panel.transform.affine_inverse() * Vector3(0,.71,2.287)
	lid.unlatched.connect(func():
		if car:
			car.lid_opened(lid, panel.to_global(latch))
		else:
			Sounds.play("toaster_pop", panel.to_global(latch), -5, .88)
		if lid.holder:
			Haptics.clack(lid.holder, .42))
	lid.shutting.connect(func():
		var weight := clampf((lid.closing_speed - Hinge.CLOSING) / 4.0, 0, 1)
		if car:
			car.lid_shut(lid, panel.to_global(latch), weight)
			return
		var take := "garage_door_clunk" if weight > .55 else "laundry_shut"
		Sounds.play(take, panel.to_global(latch), lerpf(-7,-1,weight), .92))


func gate_open() -> bool:
	return _gate.holder != null or not _gate.body.freeze or absf(_gate.angle()) > Hinge.LATCHED


# As the wagon stands now, its liftgate would swing through this doorway. Out in the street, or parked deep in the garage,
# it is free.
func gate_meets(doorway: AABB) -> bool:
	return doorway.intersects(frame.global_transform * GATE_SWEEP)


# Out of its place at home, somewhere in the town.
func away() -> bool:
	return car != null and car.away


func _build_driver_seat() -> void:
	var spot := Node3D.new()
	spot.name = "car driver seat"
	spot.position = SEAT_GRAB_LOCAL
	frame.add_child(spot)

	driver_seat = Holdable.new()
	driver_seat.locks_hand = false
	driver_seat.priority = -1
	driver_seat.within = 0.24
	driver_seat.measure = func(p: Vector3) -> float:
		var box := AABB(SEAT_GRAB_LOCAL - Vector3(0.38, 0.28, 0.34), Vector3(0.76, 0.56, 0.68))
		var at := frame.to_local(p)
		return at.distance_to(at.clamp(box.position, box.end))
	# Sitting in it, and with your head somewhere else than the seat's: a squeeze sets your view again.
	driver_seat.allowed = func(hand: XRController3D) -> bool:
		if not _sat_in():
			return _driver_door_open()
		return car != null and not car.rolling and hand.get_has_tracking_data() \
				and app.player.head.global_position.distance_to(app.player.seat_eye) > SAT_ASIDE
	driver_seat.taken.connect(func(_hand: XRController3D):
		if _sat_in():
			app.player.reseat(true)
		else:
			sit())
	spot.add_child(driver_seat)
	spot.add_to_group("seats")


# Behind its wheel, wherever it stands now.
func sit() -> void:
	app.player.sit(frame.to_global(DRIVER_EYE_LOCAL), frame.global_rotation.y, frame.to_global(DRIVER_STAND_LOCAL))


func _sat_in() -> bool:
	return frame.to_global(DRIVER_EYE_LOCAL).distance_to(app.player.seat_eye) < SAT_NEAR


func _driver_door_open() -> bool:
	for door in doors:
		if door.part.name == &"moving car door front left":
			return door.angle() > deg_to_rad(20.0)
	return true


# Both original models use one glass colour. Keep the windows out of the
# opaque ink hull. Pack every other swatch in vertex colours so a whole
# engine or a two-tone door still takes just one opaque draw per panel.
func _panel_paint(panel: MeshInstance3D) -> void:
	var source := panel.mesh as ArrayMesh
	var opaque := SurfaceTool.new()
	opaque.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glass: Array = []
	var glass_flags := 0
	for i in source.get_surface_count():
		var material := source.surface_get_material(i) as BaseMaterial3D
		var colour := material.albedo_color if material else Color.WHITE
		var data := source.surface_get_arrays(i)
		if colour.to_html(false) == "9cddea":
			glass = data
			glass_flags = Stuff.kept(source, i)
			continue
		var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		opaque.set_color(colour)
		for j in indices.size() if not indices.is_empty() else vertices.size():
			var index := indices[j] if not indices.is_empty() else j
			opaque.set_normal(normals[index])
			opaque.add_vertex(vertices[index])
	opaque.index()
	var body := opaque.commit()
	panel.mesh = body
	panel.set_surface_override_material(0, null)
	if glass.is_empty():
		return
	for child in panel.get_children():
		if child is MeshInstance3D and child.material_override == app.house.ink_material:
			child.mesh = body
	# Give the glass its own surface and keep it out of the hull above.
	var combined := ArrayMesh.new()
	combined.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, body.surface_get_arrays(0))
	combined.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, glass, [], {}, glass_flags)
	combined.surface_set_name(1, "car_glass")
	var pane := StandardMaterial3D.new()
	pane.albedo_color = Color(.64,.89,.96,.24)
	pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	combined.surface_set_material(1, pane)
	panel.mesh = combined
	panel.set_surface_override_material(1, null)
	panel.set_meta("glass_surfaces", [1])


func _build_controls() -> void:
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("#342A30")
	dark.roughness = 0.7

	var dash_mat := StandardMaterial3D.new()
	dash_mat.albedo_color = Color("#4A3642")
	dash_mat.roughness = 0.82

	# 0. Cabin dashboard shelf, firewall bulkhead & steering column so the hollow engine bay / wheel arches
	# are cleanly closed off when sitting in the driver's seat:
	var firewall := MeshInstance3D.new()
	firewall.name = "car cabin dash"
	var fw_box := BoxMesh.new()
	fw_box.size = Vector3(1.36, 0.48, 0.16)
	firewall.mesh = fw_box
	firewall.material_override = dash_mat
	firewall.position = Vector3(0.0, 0.67, -0.63)
	frame.add_child(firewall)
	app.house.outline(firewall)

	if Settings.pc_detail:
		dashboard = Dashboard.new(sedan)
		dashboard.build(frame)
		# The deeper dash needs room behind the top of the rim. Keep the
		# parked wheel upright enough to see all three instruments through it.
		var tilt := Basis(Vector3.RIGHT, deg_to_rad(-11.0))
		var pad := dashboard.wheel(frame, HORN_LOCAL + Vector3(0,-.014,.049), tilt)
		horn_button = Trim.button(pad, .012)   # it turns with the wheel, so it goes in along the wheel's own line
		horn_button.pressed.connect(honk)
		headlight_button = Trim.button(dashboard.headlights(frame), .012)
		headlight_button.pressed.connect(toggle_headlights)
		garage_button = Trim.button(dashboard.remote(frame), .005)
		garage_button.pressed.connect(_call_door)
		return

	var col_mesh := MeshInstance3D.new()
	col_mesh.name = "steering column"
	var col_cyl := CylinderMesh.new()
	col_cyl.top_radius = 0.036
	col_cyl.bottom_radius = 0.044
	col_cyl.height = 0.22
	col_cyl.radial_segments = 10
	col_mesh.mesh = col_cyl
	col_mesh.material_override = dark
	var wheel_basis := Basis(Vector3.RIGHT, deg_to_rad(62.0))
	col_mesh.transform = Transform3D(wheel_basis, HORN_LOCAL + wheel_basis * Vector3(0.0, -0.10, 0.0))
	frame.add_child(col_mesh)
	app.house.outline(col_mesh)

	# 1. Steering wheel rim + centre horn pad:
	var wheel_rim := MeshInstance3D.new()
	wheel_rim.name = "steering wheel"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.145
	torus.outer_radius = 0.172
	torus.rings = 32
	torus.ring_segments = 8
	wheel_rim.mesh = torus
	wheel_rim.material_override = dark
	wheel_rim.transform = Transform3D(wheel_basis, HORN_LOCAL)
	frame.add_child(wheel_rim)
	app.house.outline(wheel_rim)

	var horn_mesh := MeshInstance3D.new()
	horn_mesh.name = "moving car horn"
	var hm := CylinderMesh.new()
	hm.top_radius = 0.047
	hm.bottom_radius = 0.051
	hm.height = 0.024
	hm.radial_segments = 12
	horn_mesh.mesh = hm
	horn_mesh.material_override = dark
	# Seat the pad on the end of the column, along the tilted wheel's own axis.
	horn_mesh.transform = Transform3D(wheel_basis, HORN_LOCAL + wheel_basis.y * .022)
	frame.add_child(horn_mesh)
	Trim.solid(horn_mesh)
	app.house.outline(horn_mesh)
	horn_button = PushButton.new()
	horn_mesh.add_child(horn_button)
	horn_button.build(-wheel_basis.y, 0.012)
	horn_button.pressed.connect(func(hand):
		honk(hand))

	var wheel := Trim.new()
	for sign_x in [-1,1]:
		wheel.bar(Vector3(sign_x*.094, 0, .008),Vector3(.124,.022,.026),Color("#46343F"))
		wheel.bar(Vector3(sign_x*.099, .012, .008),Vector3(.091,.004,.012),Color("#BB9B83"))
	wheel.bar(Vector3(0,0,.093),Vector3(.036,.022,.128),Color("#46343F"))
	wheel.finish(wheel_rim, "wheel spokes")
	var badge := Trim.letter(horn_mesh, "✦", Vector3(0,.0125,0), .036)
	badge.rotation.x = -PI/2
	var stalk := Trim.new()
	stalk.bar(Vector3(-.527,.788,-.454),Vector3(.169,.015,.016),Color("#A9B4AF"),-.09)
	stalk.cushion(Vector3(-.603,.796,-.454),Vector3(.054,.028,.027),Color("#302733"))
	if sedan:
		stalk.bar(Vector3(-.340,.821,-.458),Vector3(.175,.012,.014),Color("#CBC0B5"),.32)
		stalk.cushion(Vector3(-.261,.848,-.458),Vector3(.052,.025,.026),Color("#352837"))
	stalk.finish(frame,"column stalks")
	# Both switches sit proud of the dash. Their sockets run back into its face.
	var sockets := Trim.new()
	sockets.bar(Vector3(SWITCH_LOCAL.x, SWITCH_LOCAL.y, -.53), Vector3(.027,.027,.048), Color("#46343F"))
	sockets.bar(Vector3(-.645,.682,-.533), Vector3(.048,.032,.033), Color("#302733"))
	sockets.finish(frame, "dashboard sockets")
	# 2. Chrome dashboard headlight pull-knob:
	var sw_mesh := MeshInstance3D.new()
	sw_mesh.name = "moving car headlights"
	var sm := CylinderMesh.new()
	sm.top_radius = 0.020
	sm.bottom_radius = 0.020
	sm.height = 0.024
	sm.radial_segments = 10
	sw_mesh.mesh = sm
	var chrome := StandardMaterial3D.new()
	chrome.albedo_color = Color("#E4E8EC")
	chrome.roughness = 0.35
	sw_mesh.material_override = chrome
	sw_mesh.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), SWITCH_LOCAL)
	frame.add_child(sw_mesh)
	Trim.solid(sw_mesh)
	app.house.outline(sw_mesh)
	headlight_button = PushButton.new()
	sw_mesh.add_child(headlight_button)
	headlight_button.build(Vector3.FORWARD, 0.012)
	headlight_button.pressed.connect(func(hand):
		toggle_headlights(hand))


func _clean() -> void:
	# A pair of parking flashes, then leave the switch exactly as the driver set it.
	_flashes = create_tween()
	for i in 2:
		_flashes.tween_callback(func():
			_head_lenses.material_override = _lens_on_mat
			_tail_lenses.material_override = _tail_on_mat
			Sounds.note("note_music_box", frame.to_global(Vector3(0,.7,-2)), 7 + 5*i, -7))
		_flashes.tween_interval(.15)
		_flashes.tween_callback(_apply_lights)
		_flashes.tween_interval(.12)


func _build_washers() -> void:
	var key: MeshInstance3D
	if dashboard:
		key = dashboard.washer(frame)
	else:
		key = Trim.block(frame, "moving washer", Vector3(-.645,.682,-.498), Vector3(.056,.039,.042), "#455761")
		Trim.letter(key, "WASH", Vector3(0,0,.0215), .009)
	washer_button = Trim.button(key, .009)
	washer_button.pressed.connect(_press_wash)
	washer_button.let_up.connect(_held.stop)
	_held.one_shot = true
	_held.wait_time = HELD_ON
	_held.timeout.connect(_leave_on)
	add_child(_held)
	for i in 2:
		var parts := Trim.new()
		parts.bar(Vector3(.34,0,0),Vector3(.50,.012,.013),Color("#342737"))
		parts.bar(Vector3(.17,.012,0),Vector3(.34,.012,.021),Color("#564951"))
		parts.bar(Vector3(.34,.009,0),Vector3(.348,.009,.018),Color("#BBB5B0"))
		_blades.append(parts.finish(frame, "wiper %d" % i))
		if dashboard:
			load("res://lib/pc_shapes/cabins.gd").wiper(_blades[i])
	_blade_angle(0)
	if sedan:
		Trim.letter(frame, "2 0 2 V X X", Vector3(0,.559,2.292), .052, Color("#392B40"))
	else:
		var plate := Trim.new()
		plate.cushion(Vector3(0,.342,2.443), Vector3(.376,.15,.046), Color("#4C4140"))
		plate.cushion(Vector3(0,.342,2.469), Vector3(.355,.128,.009), Color("#FADE97"))
		for x in [-.132, .132]:
			plate.bar(Vector3(x,.388,2.475),Vector3(.011,.007,.004),Color("#766975"))
		plate.finish(frame, "tailgate plate", "painted_metal")
		Trim.letter(frame, "S I M P", Vector3(0,.342,2.475), .067, Color("#3B3344"))
	_find_garage.call_deferred()


func _find_garage() -> void:
	for b in app.house.behaviours:
		if b.has_method("door_box"):
			_opener = b
		elif b.name == &"lamp (ceiling bulb)":
			_bulb = b
		elif not sedan and b.has_method("set_snow") and b.get_meta("room", null) == get_meta("room"):
			_yard = b
	if _opener and not sedan:
		_opener.wagon = self
		_opener.moved.connect(look_out)
	if _opener and dashboard:
		_opener.moved.connect(func() -> void: dashboard.door_moves(_opener.heading != 0))
	look_out()


# The button on the visor. Too far away, or without power, it only says no.
func _call_door(hand: XRController3D) -> void:
	Sounds.play("lamp_click", garage_button.part.global_position, -6, 1.07)
	if _opener and app.house.appliances_on and frame.global_position.distance_to(_opener.closed_center()) < REMOTE_REACH:
		_opener.press()
		_light_garage()
	elif hand:
		Haptics.play(hand, [[195., .5, .03], [0., 0., .09], [195., .5, .03]])


# The car itself wants out, whatever the door does now. False: no power.
func open_garage() -> bool:
	if not app.house.appliances_on:
		return false
	if _opener.heading < 1:
		_opener.next_up()
		_opener.press()
	_light_garage()
	return true


# After dusk the lamp in there comes on with the door.
func _light_garage() -> void:
	var now := House.time_weights(app.house.solar_hour)
	if _bulb and now.z + now.w > .5:
		_bulb.set_lights(true)


# It stands in the garage, and the door is not up. The way out is 1 ahead or -1 back. Else 0.
func way_out() -> int:
	if _opener == null or _opener.opening >= 1.0 or not app.house.view.rooms.garage.has_point(frame.to_global(Vector3(0,.5,0))):
		return 0
	return 1 if frame.to_local(_opener.closed_center()).z < 0.0 else -1


# Nothing moves the door now, and it is not up.
func door_waits() -> bool:
	return _opener.heading == 0


# One press washes the glass. Held in by who drives, it leaves the wipers on, and the next press stops them. In a parked car
# nobody would stop them.
func _press_wash(hand: XRController3D) -> void:
	if _stay_on:
		wipers_off()
		return
	_wash_glass(hand)
	if car:
		_presses = hand
		_held.start()


func _leave_on() -> void:
	_stay_on = washer_button.down and car.driven
	if _stay_on:
		car.say("knob_click", -8.0)
		if _presses:
			Haptics.tick(_presses, .5)
		look_out()


func wipers_off() -> void:
	_stay_on = false
	_held.stop()
	_presses = null


func _wash_glass(hand: XRController3D) -> void:
	if (washer_tank or _wipers) and _wipe_time > 0.0:
		if _wipers:
			_wipers.request_wash()
		return   # the switch starts one complete pair of strokes
	_wipe_time = 2 * STROKE
	_wipe_rate = 1.0
	set_process(true)
	if washer_tank:
		wash.washer(washer_tank.pump(hand))
		return
	wash.washer()
	Sounds.play("hose_rewind", frame.to_global(Vector3(0,.86,-1)), -16, 1.5)


func _sweep_snow(t: float) -> void:
	if shell and t != _blade_position:
		shell.wipe(_blade_position, t)
	_blade_position = t


func _blade_angle(t: float) -> void:
	# Front glass slopes the same way in both cars. Use its own plane for
	# the arm and the wipe mask, with the rubber 10 mm below the arm.
	var a := t + CarWash.ARC.x
	var along := Vector3(-cos(a), .657*sin(a), .754*sin(a)).normalized()
	var across := along.cross(Vector3(0,.754,-.657)).normalized()
	var pose := Basis(along, across.cross(along), across)
	for i in _blades.size():
		_blades[i].transform = Transform3D(pose, _screen(CarWash.BLADES[i], 0.0))
	_sweep_snow(t)
	wash.wipe(t, _wipe_time)


func _screen(x: float, up: float) -> Vector3:
	return Vector3(x, .85354 + up*.657, -1.01557 + up*.754)


# The weather, the roof over the car or the ignition changed. A parked car never has to ask.
func look_out() -> void:
	_meet_weather()
	if cabin:
		cabin.wake()
	set_process(_busy())


func _connect_heater() -> void:
	car.wheel.others.append(dashboard.mode.part)
	dashboard.mode.taken.connect(dashboard.hold_heat.bind(app.grabber))
	# The two dials are all the heater knows. What they do to the glass is the cabin's air to work out.
	if climate:
		cabin = Cabin.new()
		cabin.fit(self, climate)
		dashboard.mode.turned.connect(cabin.wake.unbind(1))
		dashboard.heat.turned.connect(cabin.wake.unbind(1))


# What takes longer than one look: the wipers move, the car gets wet or dries, the garage
# door runs over the wagon's tail.
func _busy() -> bool:
	if _wipe_time > 0.0 or not sedan and _opener != null and _opener.heading != 0:
		return true
	return car != null and _wet != float(car.open)


# Off as soon as nothing of that goes on (_busy).
func _process(dt: float) -> void:
	if _wipe_time > 0:
		var was := _wipe_time
		_wipe_time = maxf(0, _wipe_time - dt * _wipe_rate)
		for at: float in STROKES:
			if was >= at and _wipe_time < at:
				# A picture can straddle either stop, including the return to
				# park between the two sweeps of WASH.
				_sweep_snow(CarWash.ARC.y if STROKES[at] == "back" else 0.0)
				if car:
					car.say(_stroke_sound(STROKES[at]), -7.5, 1.1 * _wipe_rate)
		_blade_angle(CarWash.ARC.y * (.5 - .5*cos(TAU * _wipe_time / STROKE)))
		if _wipe_time == 0.0:
			if _wipers:
				_wipers.parked()
			# A held WASH can keep the motor running even with the ignition
			# off. Let a queued wash or the dial take the next sweep first.
			if _stay_on and _wipe_time == 0.0:
				_wipe_time = STROKE
				_wipe_rate = 1.0
				wash.sweep()
	if car:
		if _wet != float(car.open):
			_wet = move_toward(_wet, float(car.open), dt * (SOAKS if car.open else DRIES))
			if car.open:
				_weather_time = 0
	_weather_time -= dt
	var busy := _busy()
	if _weather_time <= 0.0 or not busy:      # and once more at the end, as it is then
		_weather_time = .4
		_meet_weather()
	set_process(busy)


# Rubber squeaks and rasps on dry glass, and glides on a wet one.
func _stroke_sound(way: String) -> String:
	return "car_wiper_%s_%s" % ["wet" if wash.wetness() > 0.0 else "dry", way]


func _meet_weather() -> void:
	var mode: String = _weather.mode if _weather else _mode
	if car and not mode in WET_WEATHER:       # it gets wet and dries slowly, but only where one can see it
		_wet = float(car.open)
	# Only the tail of the wagon catches windblown rain under the raised shutter.
	var gap := float(_opener.opening) if _opener else 0.0
	# Snow is not painted on by the forecast. What lies on the car is its own weather's doing (shell).
	wash.weather("" if (shell or app.has_meta("town")) and mode in Settings.SNOW_LEVELS else mode, _wet if car else 1.0 if sedan else gap, \
			2.0 if (car.open if car else sedan) else gap)
	if _wipers:
		_wipers.weather(mode)
	radio.set_storm(mode == "storm" or mode == "hurricane")
	if _yard:
		_yard.set_snow(mode in Settings.SNOW_LEVELS, gap)


func _build_lights() -> void:
	_lens_on_mat = _plain(Color(1.0, 0.96, 0.78))
	_tail_on_mat = _plain(Color(1.0, 0.18, 0.14))
	_brake_mat = _plain(Color(1.0, 0.32, 0.30))

	_beam_root = Node3D.new()
	_beam_root.name = "headlight beams"
	frame.add_child(_beam_root)

	_head_lenses = prop.find_child("car head lights", false, false) as MeshInstance3D
	_tail_lenses = prop.find_child("car tail lights", false, false) as MeshInstance3D
	if Settings.pc_detail:
		_build_pc_lights()
		return
	var beam_cone := CylinderMesh.new()
	beam_cone.top_radius = 0.08
	beam_cone.bottom_radius = 0.36
	beam_cone.height = 0.68
	beam_cone.radial_segments = 12
	beam_cone.cap_top = false
	beam_cone.cap_bottom = false
	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam_mat.no_depth_test = false
	beam_mat.albedo_color = Color(1.0, 0.95, 0.72, 0.24)

	var lights := [Vector3(-.703,.594,-2.314),Vector3(.703,.594,-2.314)] if sedan else HEADLIGHTS_LOCAL
	for pos: Vector3 in lights:
		var cone := MeshInstance3D.new()
		cone.mesh = beam_cone
		cone.material_override = beam_mat
		cone.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), pos + Vector3(0.0, -0.05, -0.35))
		_beam_root.add_child(cone)


func _plain(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	return mat


# On the PC a lit lamp keeps its bowl and its ribs: brightest at the bulb. A faint beam stands before each side, and one
# real light falls on the ground and the garage door. It has a shadow, or it would shine through that door.
func _build_pc_lights() -> void:
	var heads: Array[Vector4] = []
	var tails: Array[Vector4] = []
	for side: float in [-1.0, 1.0]:
		if sedan:
			heads.append(Vector4(side * .603, .594, -2.27, .081))
			heads.append(Vector4(side * .798, .594, -2.27, .081))
			tails.append(Vector4(side * .775, .59, 2.26, .16))
		else:
			heads.append(Vector4(side * .697, .594, -2.34, .119))
			tails.append(Vector4(side * .6875, .338, 2.45, .13))
			tails.append(Vector4(side * .3695, .338, 2.45, .13))
	_lens_on_mat = _lit(_head_lenses, heads, Color(1.0, .90, .66), Color(.80, .50, .22))
	_tail_on_mat = _lit(_tail_lenses, tails, Color(1.0, .34, .22), Color(.50, .025, .03))
	_brake_mat = _lit(_tail_lenses, tails, Color(1.0, .56, .46), Color(.92, .09, .08))

	var cone := CylinderMesh.new()
	cone.top_radius = .10
	cone.bottom_radius = .62
	cone.height = 2.6
	cone.radial_segments = 28
	cone.rings = 6
	cone.cap_top = false
	cone.cap_bottom = false
	var haze := ShaderMaterial.new()
	haze.shader = load("res://shaders/car_beam.gdshader")
	for side: float in [-1.0, 1.0]:
		var beam := MeshInstance3D.new()
		beam.mesh = cone
		beam.material_override = haze
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.transform = Transform3D(Basis(Vector3.RIGHT, PI * .5 - .05), Vector3(side * .7, .53, -3.68))
		_beam_root.add_child(beam)
	var throw := SpotLight3D.new()
	throw.position = Vector3(0, .66, -2.52)     # just before the bumper, so that the car does not stand in its own light
	throw.rotation.x = -.10
	throw.light_color = Color(1.0, .88, .66)
	throw.light_energy = 4.6
	throw.light_specular = .3
	throw.spot_range = 12.0
	throw.spot_angle = 62.0
	throw.spot_angle_attenuation = 1.7      # more than 1: the pool on the ground has no edge
	throw.spot_attenuation = .7
	throw.shadow_enabled = true
	throw.shadow_bias = .04
	throw.distance_fade_enabled = true
	throw.distance_fade_begin = 45.0
	throw.distance_fade_shadow = 25.0
	throw.distance_fade_length = 15.0
	_beam_root.add_child(throw)


# lamps: the middle of each lamp in the car, and how far it reaches.
func _lit(part: MeshInstance3D, lamps: Array[Vector4], core: Color, edge: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/car_lamp.gdshader")
	var places := PackedVector4Array()
	for q in lamps:
		var at := part.transform.affine_inverse() * Vector3(q.x, q.y, q.z)
		places.append(Vector4(at.x, at.y, at.z, q.w))
	mat.set_shader_parameter("lamps", places)
	mat.set_shader_parameter("core", core)
	mat.set_shader_parameter("edge", edge)
	return mat


# Each car has a horn of its own, in three files: "start", "hold" and "end".
func horn_file(part: String) -> String:
	return "car_horn_%s_%s" % ["sedan" if sedan else "wagon", part]


# At load. Its attack and then what is held, in one stream, so that no sample is missing between them. Both files are
# imported uncompressed for that: 16 bits, one channel. Sounds keeps the stream, so this is done once.
func horn_sound() -> AudioStreamWAV:
	var held := Sounds.looping(horn_file("hold")) as AudioStreamWAV
	var attack := Sounds.stream(horn_file("start")) as AudioStreamWAV
	if held and attack and held.loop_begin == 0:
		held.data = attack.data + held.data
		held.loop_begin = attack.data.size() / 2
		held.loop_end += held.loop_begin
	return held


# It sounds as long as the button is in.
func honk(hand: Node = null) -> void:
	honks += 1
	if car:                       # and drives along
		car.horn(true)
	else:
		_horn.play()
	if hand is XRController3D:
		Haptics.pulse(hand, 0.82, 0.12, 145.0)


# In the house app. A new player begins to sound in the next step of the physics. So the horn stops then, and there is no
# hole before its end.
func _end_honk() -> void:
	if _horn.playing:
		Sounds.play(horn_file("end"), _horn.global_position, HORN_LOUD)
		get_tree().physics_frame.connect(_horn.stop, CONNECT_ONE_SHOT)


func toggle_headlights(hand: Node = null) -> void:
	headlights_on = not headlights_on
	Sounds.play("knob_chunk", headlight_button.part.global_position, -18.0, 1.1 if headlights_on else 0.92)
	if hand is XRController3D:
		Haptics.clack(hand, 0.55)
	_apply_lights()


func _apply_lights() -> void:
	if dashboard:
		dashboard.paint.set_shader_parameter("powered", headlights_on)
	if _beam_root:                               # the two cones show it where no light falls on a road
		_beam_root.visible = headlights_on and not away() and not (car and car.driven)
	_head_lenses.material_override = _lens_on_mat if headlights_on else null   # off, they are as the car is painted
	light_tail()
	if car:                                      # one light on the road is enough: that of the car you drive
		car.lamp.visible = headlights_on and car.driven
	var room: Node3D = get_meta("room", null)
	if app and app.house and room:
		app.house.set_glow(room, "car_headlights", Color(0.18, 0.17, 0.13) if headlights_on and not away() else Color.BLACK)


func light_tail() -> void:
	_tail_lenses.material_override = _brake_mat if braking else _tail_on_mat if headlights_on else null


func tidy() -> void:
	if _flashes:
		_flashes.kill()
	headlights_on = false
	_apply_lights()
	if dashboard:
		dashboard.tidy()
	radio.tidy()
	_wipe_time = 0
	wipers_off()
	_wipe_rate = 1.0
	if _wipers:
		_wipers.tidy()
	_blade_angle(0.0)
	if car:                                      # it is at home again (house.gd tells the Driver first)
		_wet = float(car.open)
	else:
		_horn.stop()                             # a finger may still be on it
	if wash != null:
		wash.reset()
	if cabin:
		cabin.reset()
	if shell:
		shell.settle()       # as the scene found it: under the snow of the days before, if it stands outside
	look_out()
