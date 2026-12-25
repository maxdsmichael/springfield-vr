# The family cars share a relay for the direction indicators and the red
# switch below the radio. The relay has power even with the key out.
extends Node

const Trim := preload("res://lib/car_trim.gd")
const CarPanel := preload("res://lib/car_panel.gd")
const BEAT := .375       # seconds per half cycle, 80 flashes a minute
# The left bay of the console. The right edge of this bezel is x=-110.5
# mm and the adjacent speaker slots begin at -106. The plate is square
# to the dash so the lower corners stay clear at every button depth.
const SWITCH := Vector3(-.149, .670, -.478)

var button: PushButton
var active := false      # both sides
var turn := 0            # -1 left, 1 right, 0 cancelled
var lit := false         # bright half of the cycle
var _car: Node3D
var _relay := Timer.new()
var _sides := {}
var _cap: ShaderMaterial
var _turned := false


func setup(one: Node3D) -> void:
	name = "Hazard lights"
	_car = one
	one.set_meta("hazards", self)
	_switch()
	for side: int in [-1, 1]:
		var lamps := Node3D.new()
		lamps.name = "Left indicators" if side < 0 else "Right indicators"
		lamps.hide()
		one.prop.add_child(lamps)
		_sides[side] = lamps
		_arrow(lamps, side)
		_lenses(lamps, side)
	add_child(_relay)
	_relay.wait_time = BEAT
	_relay.timeout.connect(func() -> void: _show(not lit))
	one._one.app.house.tidying.connect(tidy)
	set_physics_process(false)


func toggle(_hand: XRController3D = null) -> void:
	active = not active
	button.stays = active
	turn = 0
	_start()


func signal_turn(side: int) -> void:
	if active or turn == side:
		return
	turn = signi(side)
	_start()


func tidy() -> void:
	active = false
	button.stays = false
	turn = 0
	_relay.stop()
	set_physics_process(false)
	_show(false, true)


func _start() -> void:
	_turned = turn != 0 and _car._steer * turn >= .30
	set_physics_process(turn != 0)
	if active or turn:
		_relay.start()
		_show(true)
	else:
		_relay.stop()
		_show(false)


# A lane correction or turning the opposite way does not trip the stalk.
func _physics_process(_dt: float) -> void:
	var angle: float = _car._steer * turn
	if not _car.driven or (_turned and angle <= .07):
		signal_turn(0)
	elif angle >= .30:
		_turned = true


func _show(on: bool, quiet := false) -> void:
	if not quiet and _car.driven and on != lit:
		Sounds.play("car_indicator_on" if on else "car_indicator_off", button.part.global_position, -14.)
	lit = on
	_cap.set_shader_parameter("powered", active and on)
	for side: int in _sides:
		_sides[side].visible = on and (active or side == turn)


func _switch() -> void:
	var dash: RefCounted = _car._one.dashboard
	var socket := Node3D.new()
	socket.name = "Hazard switch"
	_car.prop.add_child(socket)
	socket.position = SWITCH
	# The fixed back sits above the slats. The nickel lip folds into
	# a dark well with a real opening for the key, even at full travel.
	dash.panel(Vector3.BACK * 2, 77, 62, 8, .7, CarPanel.BLACK, .4)
	_surround(dash)
	dash.finish(socket, "Hazard socket")
	dash.panel(Vector3.FORWARD * 1.5, 61, 45, 6, 4.5, Color("#601524"), 1.5)
	dash.panel(Vector3.ZERO, 60.4, 44.4, 6, 5, Color("#BB1525"), 2.4, .43)
	dash.panel(Vector3.BACK * .7, 55.6, 39.6, 4, 2, Color("#D52632"), .9, .72)
	_triangle(dash)
	var face: MeshInstance3D = dash.finish(socket, "moving hazard switch", Vector3.BACK * 14.5)
	var legend := Trim.letter(face, "HAZARDS", Vector3(0, -.0125, .0012), .0074, CarPanel.CREAM)
	legend.font_size *= 2
	legend.pixel_size *= .5
	_cap = CarPanel.material()
	face.material_override = _cap
	button = Trim.button(face, .006)
	button.push_to_release = true
	button.pressed.connect(toggle)
	_car.wheel.others.append(face)
	# The car collected its other moving colliders in _hang just before
	# this switch was added. Keep its click target moving with the dash.
	for body: StaticBody3D in face.find_children("*", "StaticBody3D", false, false):
		if body not in _car.bodies:
			_car.bodies.append(body)


# Rounded outside shoulder, narrow highlight, rolled inner edge and sleeve.
# Each section is a continuous band. All dashboard dimensions are in mm.
func _surround(dash: RefCounted) -> void:
	var nickel: Color = dash.trim
	var rays: PackedVector3Array = dash._outline(Vector3.ZERO, 2, 2, 1, 6)
	var last: PackedVector3Array = dash._outline(Vector3.ZERO, 77, 61, 8, 6)
	var previous := Vector2(-1, 0)
	for band: Array in [[-.65, 1.4, CarPanel.BLACK], [0., 2., CarPanel.INK],
			[.55, 9.6, nickel.darkened(.52)], [1.1, 11.6, nickel.darkened(.26)],
			[1.8, 12.45, nickel], [2.6, 12.7, nickel.lightened(.26)], [3.35, 12.45, nickel],
			[4., 11.65, nickel.darkened(.35)], [4.5, 11., CarPanel.INK], [5.4, 10.2, CarPanel.BLACK],
			[5.5, 2., CarPanel.BLACK]]:
		var inset: float = band[0]
		var depth: float = band[1]
		var rim: PackedVector3Array = dash._outline(Vector3.BACK * depth, 75 - 2 * inset, 59 - 2 * inset, 8 - inset * .5, 6)
		var normals := PackedVector3Array()
		for ray in rays:
			normals.append((ray * (depth - previous.y) + Vector3.BACK * (inset - previous.x)).normalized())
		dash._ink(band[2], 0., .73)
		dash._band(last, rim, normals, normals)
		last = rim
		previous = Vector2(inset, depth)


# Rounded corners on the printed triangle. The concentric rings leave
# an ink hairline on both sides of the ivory band with no crossing lines.
func _triangle(dash: RefCounted) -> void:
	var rays := PackedVector3Array()
	var corners := PackedVector3Array()
	for i in 3:
		var direction := PI * .5 + TAU * i / 3.
		for j in 9:
			var a := direction + (j / 4. - 1.) * PI / 3.
			rays.append(Vector3(cos(a), sin(a), 0))
			corners.append(Vector3(13.3 * cos(direction), 3.1 + 12. * sin(direction), 0))
	var normals := PackedVector3Array()
	normals.resize(rays.size())
	normals.fill(Vector3.BACK)
	var outer := PackedVector3Array()
	for layer: Array in [[2.4, .80, CarPanel.INK], [1.65, 1.02, CarPanel.INK],
			[-1., 1.05, CarPanel.CREAM], [-1.65, .80, CarPanel.INK]]:
		var ring := PackedVector3Array()
		for i in rays.size():
			var pad: float = layer[0]
			# Once inside the corner radius, contract the triangle itself.
			var point := corners[i].lerp(Vector3.UP * 3.1, maxf(0., .5 - pad) / 6.)
			ring.append(point + rays[i] * maxf(.5, pad) + Vector3.BACK * layer[1])
		if not outer.is_empty():
			dash._ink(layer[2], .92 if layer[2] == CarPanel.CREAM else 0., .2)
			dash._band(outer, ring, normals, normals)
		outer = ring


# A pair of green arrows between the instruments, above the column.
func _arrow(group: Node3D, side: int) -> void:
	var dash: RefCounted = _car._one.dashboard
	var at := Vector3(-424 + side * 74, 818, -462)
	var green := Color("#63FF87")
	dash.line(Vector3.ZERO, Vector2(-10 * side, 0), Vector2(9 * side, 0), 4., green, .94)
	dash.stroke(Vector3.BACK * .2, [Vector2(2 * side, 7), Vector2(10 * side, 0), Vector2(2 * side, -7)], 4., green, .94)
	var arrow: MeshInstance3D = dash.finish(group, "Arrow", at)
	var glow := CarPanel.material()
	glow.set_shader_parameter("powered", true)
	arrow.material_override = glow
	arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# Bake only the selected glass triangles into one lit surface per side.
# Keep the original lenses and their paint intact so the headlamps and
# brake lights can change independently between flashes.
func _lenses(group: Node3D, side: int) -> void:
	var body: MeshInstance3D = _car.prop
	var tail: MeshInstance3D = _car._one._tail_lenses
	var bright := SurfaceTool.new()
	bright.begin(Mesh.PRIMITIVE_TRIANGLES)
	if _car._one.sedan:
		# The sedan's amber lenses are in the wings. Repeat the signal
		# around the outer headlight, leaving the white beam in its bowl.
		_glass(bright, body, 6, Vector3(side * .931, .553, -2.014), Vector3(.03, .035, .071))
		_glass(bright, _car._one._head_lenses, 1, Vector3(side * .798, 0, .05), Vector3(.081, .081, .03), true)
		_glass(bright, tail, 0, Vector3(side * .80, 0, 0), Vector3(.14, .105, .05))
	else:
		# On the wagon the lower amber lamps face forwards. The outer
		# pair of red lenses flash and the inner pair stay on the brakes.
		_glass(bright, body, 8, Vector3(side * .508, .3415, -2.45), Vector3(.070, .022, .01))
		_glass(bright, body, 8, Vector3(side * .944, .518, -2.014), Vector3(.02, .013, .042))
		_glass(bright, body, 9, Vector3(side * .944, .520, 2.050), Vector3(.02, .013, .042))
		_glass(bright, tail, 0, Vector3(side * .6875, 0, 0), Vector3(.115, .045, .01))
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo = true
	var lamp := MeshInstance3D.new()
	lamp.name = "Flashing lenses"
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp.mesh = bright.commit()
	lamp.material_override = glow
	group.add_child(lamp)


# The body drawings have dedicated amber and red paint slots, shared
# with the dipstick and a few engine parts. Select only the lens in each.
func _glass(out: SurfaceTool, part: MeshInstance3D, slot: int, centre: Vector3, half: Vector3, ring := false) -> void:
	if part.mesh.has_meta("from"):   # the body's remaining slots after wheel_cut
		var from: PackedInt32Array = part.mesh.get_meta("from")
		slot = from.find(slot)
	if slot < 0 or slot >= part.mesh.get_surface_count():
		return
	var arrays := part.mesh.surface_get_arrays(slot)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(points.size()))
	var place := Transform3D.IDENTITY if part == _car.prop else part.transform
	var front := (place * centre).z < 0
	var edge := Color("#FF7B08") if front else Color("#FA1B09")
	var core := Color("#FFF797") if front else Color("#FFAE62")
	var box := AABB(centre - half, half * 2)
	for i in range(0, index.size(), 3):
		var a := points[index[i]]
		var b := points[index[i + 1]]
		var c := points[index[i + 2]]
		if not box.has_point(a) or not box.has_point(b) or not box.has_point(c):
			continue
		if ring and minf(a.distance_to(centre), minf(b.distance_to(centre), c.distance_to(centre))) < .054:
			continue
		for j in range(i, i + 3):
			var k := index[j]
			var p := points[k] - centre
			var r := Vector2(p.x, p.y).length()
			var uv := p / half
			var away := Vector2(uv.z if half.x < .04 else uv.x, uv.y).length()
			var hot := 1. - smoothstep(.1, 1.12, away)
			if ring:
				hot = 1. - smoothstep(.001, .024, absf(r - .063))
			out.set_color(edge.lerp(core, hot).srgb_to_linear())
			out.add_vertex(place * (points[k] + normals[k] * .0015))
