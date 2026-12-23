# Reusable detachable AC power cord & plug joining any prop/appliance to the nearest wall outlet.
# Supports duplex upper/lower receptacles per outlet plate, single-draw-call merged cable mesh,
# yank-to-unplug physics when a prop is picked up or dragged away, and push-back-in replugging.
class_name PowerCord
extends Node3D

const DEFAULT_CORD := 1.4
static var BITS := 24 if Settings.pc_detail else 10     # pieces of a hanging cord, and the sides of each
static var SIDES := 10 if Settings.pc_detail else 5
const PLUG := Vector3(0.03, 0.028, 0.028)
const PLUG_IN := 0.05
const PLUG_CLEAR := 0.12

signal unplugged()
signal replugged()

var app: Node
var device: Node3D
var plug: Carried
var plugged := true
var socket := Vector3.ZERO
var cord_from := Vector3.ZERO
var cord_length := DEFAULT_CORD

var _jack_local := Vector3.ZERO
var _floor := 0.012        # half a cord above the floor of the room
var _plug_clear := false
var _cord_socket := Transform3D.IDENTITY
var _cord_mi: MeshInstance3D
var _cord_mesh: ArrayMesh
var _cord_to := Vector3.INF
var _cord_start := Vector3.INF
var _click: AudioStreamPlayer3D


func setup_to_nearest_outlet(owner_node: Node3D, main: Node, jack_local: Vector3, max_dist := 999.0, cord_color := Color(0.20, 0.15, 0.24), click_player: AudioStreamPlayer3D = null) -> bool:
	app = main
	device = owner_node
	_jack_local = jack_local
	_click = click_player
	var search_root := owner_node.get_parent()
	if search_root == null:
		return false

	var best_outlet: MeshInstance3D = null
	var best_d := max_dist
	for child in search_root.get_children():
		if child is MeshInstance3D and String(child.name).begins_with("outlet"):
			var d := (child as Node3D).global_position.distance_to(device.global_position)
			if d < best_d:
				best_d = d
				best_outlet = child as MeshInstance3D
	if best_outlet == null:
		return false
	# Not every floor is at zero: there is a cellar, a floor upstairs and a shelter under a lawn.
	if app and "house" in app and app.house:
		var room: Array = app.house.layout.get("rooms", {}).get(String(search_root.name), [[0.0, 0.0, 0.0]])
		_floor += room[0][1]

	var plate := best_outlet.global_transform * best_outlet.mesh.get_aabb()
	var out := Vector3.ZERO
	var thin := plate.size.min_axis_index()
	out[thin] = 1.0
	var dev_mid := device.global_transform * (device as MeshInstance3D).mesh.get_aabb().get_center() if device is MeshInstance3D and (device as MeshInstance3D).mesh != null else device.global_position
	if out.dot(dev_mid - plate.get_center()) < 0.0:
		out = -out

	var slot_idx := int(best_outlet.get_meta("power_sockets_used", 0))
	best_outlet.set_meta("power_sockets_used", slot_idx + 1)
	var y_off := 0.020 if (slot_idx % 2 == 0) else -0.020
	socket = plate.get_center() + out * (plate.size[thin] + PLUG.x) / 2.0 + Vector3(0.0, y_off, 0.0)
	cord_from = device.to_global(_jack_local)
	cord_length = maxf(DEFAULT_CORD, minf(2.2, cord_from.distance_to(socket) + 0.55))

	var solids: Node = app.house.get_node_or_null("Solids") if app and "house" in app and app.house != null else self
	var body := RigidBody3D.new()
	body.name = "plug " + String(device.name)
	body.mass = 0.05
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = PLUG
	shape.shape = bs
	body.add_child(shape)
	var look := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = PLUG
	look.mesh = bm
	look.material_override = _cord_paint(cord_color)
	if Settings.pc_detail:
		load("res://lib/pc_shapes/cords.gd").plug(look, cord_color)
	body.add_child(look)
	(solids if solids != null else self).add_child(body)
	_cord_socket = Transform3D(Basis(Quaternion(Vector3.RIGHT, out)), socket)
	body.global_transform = _cord_socket
	plug = Carried.new()
	plug.kind = Matter.KINDS.rubber
	plug.box = AABB(-PLUG / 2.0, PLUG)
	plug.looks = look
	body.add_child(plug)
	plug.taken.connect(func(_c: XRController3D): _unplug())
	plug.hit.connect(func(_by: Node3D, _at: Vector3, _speed: float): _unplug())

	_cord_mesh = ArrayMesh.new()
	_cord_mi = MeshInstance3D.new()
	_cord_mi.name = "cord " + String(device.name)
	_cord_mi.set_meta("no_ink", true)
	_cord_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cord_mi.mesh = _cord_mesh
	_cord_mi.material_override = _cord_paint(cord_color)
	_cord_mi.top_level = true
	add_child(_cord_mi)
	_cord_mi.global_transform = Transform3D.IDENTITY

	step()
	return true


static func _cord_paint(col: Color) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	paint.roughness = 1.0
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.albedo_color = col
	return paint


func _unplug() -> void:
	if not plugged:
		return
	plugged = false
	_plug_clear = false
	unplugged.emit()


func step() -> void:
	if plug == null or not is_instance_valid(device):
		return
	cord_from = device.to_global(_jack_local)
	var start := cord_from
	var at := plug.body.global_position
	var pull := at - start
	if pull.length() > cord_length:
		if plug.holder != null and app != null and "grabber" in app and app.grabber != null:
			app.grabber.release(plug.holder)
		if plugged:
			_unplug()
			plug.body.freeze = false
			_plug_clear = true
		var along := pull.normalized()
		at = start + along * cord_length
		plug.body.global_position = at
		plug.body.linear_velocity -= along * maxf(plug.body.linear_velocity.dot(along), 0.0)
	var away := at.distance_to(socket)
	if not plugged and away > PLUG_CLEAR:
		_plug_clear = true
	elif not plugged and _plug_clear and away < PLUG_IN and start.distance_to(socket) < cord_length - PLUG_IN:
		if plug.holder != null:
			Hands.buzz(plug.holder, 0.8, 0.08)
			if app != null and "grabber" in app and app.grabber != null:
				app.grabber.release(plug.holder)
		plug.tidy()
		plug.body.global_transform = _cord_socket
		at = socket
		plugged = true
		if _click != null:
			_click.play()
		else:
			Sounds.play("knob_click", socket, -6.0)
		replugged.emit()

	at += plug.body.global_basis.x * (PLUG.x * 0.49)
	if at.is_equal_approx(_cord_to) and start.is_equal_approx(_cord_start):
		return
	_cord_to = at
	_cord_start = start

	var sag := sqrt(maxf(cord_length * cord_length - start.distance_squared_to(at), 0.0)) * 0.45
	var floor_y := minf(minf(start.y, socket.y), maxf(_floor, device.global_position.y + 0.012))
	var pts: Array[Vector3] = []
	for i in BITS + 1:
		var t := float(i) / float(BITS)
		var p := start.lerp(at, t) - Vector3(0.0, sag * 4.0 * t * (1.0 - t), 0.0)
		p.y = maxf(p.y, floor_y)
		pts.append(p)
	_rebuild_cable(pts)


func _rebuild_cable(pts: Array[Vector3]) -> void:
	_cord_mesh.clear_surfaces()
	var n := pts.size()
	if n < 2:
		return
	const RAD := 0.0042
	var rings: Array = []
	var prev_side := Vector3.RIGHT
	for i in n:
		var tang := (pts[1] - pts[0]) if i == 0 else ((pts[n - 1] - pts[n - 2]) if i == n - 1 else (pts[i + 1] - pts[i - 1]))
		if tang.length_squared() < 1e-6:
			tang = Vector3.DOWN
		else:
			tang = tang.normalized()
		var side := prev_side - tang * prev_side.dot(tang)
		if side.length_squared() < 1e-4:
			var fb := Vector3.UP if absf(tang.y) < 0.85 else Vector3.RIGHT
			side = (fb - tang * fb.dot(tang)).normalized()
		else:
			side = side.normalized()
		prev_side = side
		var binorm := tang.cross(side).normalized()
		var ring := PackedVector3Array()
		for k in SIDES:
			var a := float(k) / float(SIDES) * TAU
			ring.append(pts[i] + (side * cos(a) + binorm * sin(a)) * RAD)
		rings.append(ring)

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	for i in n - 1:
		var r0: PackedVector3Array = rings[i]
		var r1: PackedVector3Array = rings[i + 1]
		var c0 := pts[i]
		var c1 := pts[i + 1]
		for k in SIDES:
			var kn := (k + 1) % SIDES
			var a0 := r0[k]
			var a1 := r0[kn]
			var b0 := r1[k]
			var b1 := r1[kn]
			var na0 := (a0 - c0).normalized()
			var na1 := (a1 - c0).normalized()
			var nb0 := (b0 - c1).normalized()
			var nb1 := (b1 - c1).normalized()
			verts.append_array([a0, b0, a1, a1, b0, b1])
			norms.append_array([na0, nb0, na1, na1, nb0, nb1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	_cord_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)


func tidy() -> void:
	if plug == null:
		return
	plug.tidy()
	plug.body.global_transform = _cord_socket
	_plug_clear = false
	cord_from = device.to_global(_jack_local)
	plugged = cord_from.distance_to(socket) < cord_length
	_cord_to = Vector3.INF
	step()
