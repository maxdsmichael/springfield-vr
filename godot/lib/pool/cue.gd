# Both players use this shaft. Its local -Z points at the cue ball.
extends Node3D

const Table := preload("res://lib/pool/table.gd")
const PITCH := .075
const GRASP := Basis(Vector3.RIGHT, -PI * .46)
const HAND := "res://addons/godot-xr-tools/hands/scenes/lowpoly/%s_hand_low.tscn"
const SPINS := [Vector2.ZERO, Vector2(0, 0.43), Vector2(0, -0.43), Vector2(-0.37, 0), Vector2(0.37, 0)]
const NAMES := ["Centre", "Follow", "Draw", "Left", "Right"]
var shaft := Node3D.new()
var guide := MeshInstance3D.new()
var contact := MeshInstance3D.new()
var front: Node3D
var back: Node3D
var help := false
var spin := 0
var direction := Vector2.RIGHT
var gap := 0.0
var locked := false
var plant := Vector2.ZERO
var rest := Vector2.ZERO
var bridge_distance := 0.0
var handle_distance := 0.0
var last_speed := 0.0
var _table: Table


func build(table: Table, ink: ShaderMaterial) -> void:
	_table = table
	add_child(shaft)
	if Settings.pc_detail:
		load("res://lib/pc_shapes/poolroom.gd").cue(shaft)
	else:
		_rod(0, 0.009, 0.006, 0.006, Color("#5b9fd6"))
		_rod(0.009, 0.041, 0.006, 0.0065, Color("#fff7dc"))
		_rod(0.041, 0.94, 0.0065, 0.013, Color("#eeb675"))
		_rod(0.94, 0.985, 0.013, 0.013, Color("#ffd578"))
		_rod(0.985, 1.405, 0.013, 0.016, Color("#522435"))
		_rod(1.405, 1.445, 0.016, 0.016, Color("#221927"))
	guide.mesh = BoxMesh.new()
	guide.mesh.size = Vector3(0.003, 0.0015, 1)
	contact.mesh = TorusMesh.new()
	contact.mesh.inner_radius = Table.R - 0.002
	contact.mesh.outer_radius = Table.R
	contact.mesh.rings = 36
	var mint := StandardMaterial3D.new()
	mint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mint.albedo_color = Color("#b4ffdc")
	for item: MeshInstance3D in [guide, contact]:
		item.material_override = mint
		item.set_meta("no_ink", true)
		add_child(item)
	front = _hand("left", "Grip 5", ink)
	back = _hand("right", "Grip Shaft", ink)
	hide()


func _rod(start: float, end: float, tip: float, butt: float, colour: Color) -> void:
	var part := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = tip
	shape.bottom_radius = butt
	shape.height = end - start
	shape.radial_segments = 12
	shape.rings = 0
	part.mesh = shape
	part.position.z = (start + end) * 0.5
	part.rotation.x = -PI / 2
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	part.material_override = mat
	part.set_meta("no_ink", true)
	shaft.add_child(part)


func _hand(side: String, pose: String, ink: ShaderMaterial) -> Node3D:
	# Take a single pose from the shared hand rig. This player has no tracker.
	var hand: Node3D = load(HAND % side).instantiate()
	hand.set_script(null)
	hand.get_node("AnimationTree").active = false
	add_child(hand)
	var anim: AnimationPlayer = hand.find_child("AnimationPlayer", true, false)
	anim.play(pose)
	anim.advance(0)
	anim.pause()
	var skeleton: Skeleton3D = hand.find_child("Skeleton3D", true, false)
	for idx in skeleton.get_bone_count():
		if skeleton.get_bone_name(idx).begins_with("Little_Metacarpal"):
			skeleton.set_bone_pose_scale(idx, Vector3.ONE * 0.001)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("#f2ac58")
	mat.next_pass = ink
	for mesh: MeshInstance3D in hand.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = mat
	if Settings.pc_detail:
		load("res://lib/pc_shapes/poolroom.gd").hand(hand, mat)
	hand.process_mode = Node.PROCESS_MODE_DISABLED
	return hand


func begin(p: Vector2) -> void:
	plant = p
	bridge_distance = clampf(p.distance_to(_table.pos[0]), 0.13, 0.75)
	direction = p.direction_to(_table.pos[0])
	if direction.is_zero_approx():
		direction = Vector2.RIGHT
	gap = 0.035
	locked = false
	last_speed = 0.0
	pose(direction, gap, false)


func grip(p: Vector2) -> void:
	rest = p
	handle_distance = clampf(p.distance_to(plant) + bridge_distance - 0.063, 0.36, 1.32)
	direction = p.direction_to(plant)
	gap = 0.035
	locked = false
	last_speed = 0.0


func stroke(p: Vector2, dt: float) -> float:
	# Planting stabilises the bridge. Commit the line only on the backswing,
	# so slight sideways motion during the forward stroke won't steer it.
	if not locked:
		direction = direction.lerp(p.direction_to(plant), 1.0 - exp(-22 * dt)).normalized()
	var draw := (rest - p).dot(direction)
	if draw > 0.035:
		locked = true
	var before := gap
	gap = clampf(0.035 + draw, 0.0, 0.38)
	# A fast stroke can cross the white between controller samples. Keep
	# that last bit of travel when measuring speed, even as the tip stops.
	var speed := (before - (0.035 + draw)) / maxf(dt, 0.001)
	last_speed = maxf(speed, last_speed * exp(-dt * 24.0))
	pose(direction, gap, false)
	if locked and before > 0 and gap <= 0:
		locked = false
		return clampf(1.65 * last_speed, 0.12, Table.MAX_SPEED)
	return 0.0


func pose(way: Vector2, distance: float, machine: bool) -> void:
	position = Vector3.ZERO
	show()
	gap = distance
	var offset: Vector2 = Vector2.ZERO if machine else SPINS[spin]
	var centre := _table.pos[0]
	var line := Vector3(way.x, 0, way.y)
	var across := Vector3(-way.y, 0, way.x)
	var ball := Vector3(centre.x, Table.R, centre.y)
	var tip := ball + Table.R * (across * offset.x + Vector3.UP * offset.y)
	var angle := PITCH
	if absf(centre.x) > 0.98 or absf(centre.y) > 0.42:
		angle = 0.16
	var axis := (line - Vector3.UP * angle).normalized()
	shaft.basis = Basis.looking_at(axis)
	shaft.position = tip - axis * (Table.R + distance)
	front.visible = machine
	back.visible = machine
	if machine:
		front.transform = bridge_pose(1.0, 0.27)
		back.transform = grip_pose(1.06)
	guide.visible = help and not machine
	contact.hide()
	if guide.visible:
		_guide(centre, way)


static func palm_down(side: float) -> Basis:
	return Basis(Vector3.BACK, -side * PI / 2)


func bridge_pose(side: float, reach: float) -> Transform3D:
	var angle := shaft.basis * palm_down(side)
	var at := shaft.position + shaft.basis.z * (reach - Table.R - gap)
	at -= shaft.basis.x * 0.038 * side
	at.y = maxf(0.045, at.y - 0.006)
	return Transform3D(angle, at)


func grip_pose(reach: float) -> Transform3D:
	var angle := shaft.basis * GRASP
	return Transform3D(angle, shaft.position + shaft.basis.z * reach)


func follow_through(time: float) -> void:
	# The white has left the tip. Finish along the original line with the
	# bridge planted, then withdraw the shaft. In first person draw it
	# back over the near rail, out of the player's line of sight.
	var end := .48 if back.visible else .74
	if time >= end:
		hide()
		return
	var lift := smoothstep(.16, end, time)
	position = Vector3.UP * (lift * 0.09)
	var next := -0.085 * (1.0 - pow(1.0 - minf(1, time / 0.125), 2)) + lift * (.23 if back.visible else .72)
	shaft.position += shaft.basis.z * (next - gap)
	gap = next
	if back.visible:
		back.transform = grip_pose(1.06)


func _guide(centre: Vector2, way: Vector2) -> void:
	var x := (Table.X - Table.R - signf(way.x) * centre.x) / maxf(absf(way.x), 0.0001)
	var z := (Table.Z - Table.R - signf(way.y) * centre.y) / maxf(absf(way.y), 0.0001)
	var length := minf(x, z)
	for i in range(1, 16):
		if not _table.live[i]:
			continue
		var delta := _table.pos[i] - centre
		var along := delta.dot(way)
		var cross := delta.cross(way)
		if along > 0 and absf(cross) < Table.D:
			var hit := along - sqrt(maxf(0.0, Table.D * Table.D - cross * cross))
			if hit < length:
				length = hit
				contact.show()
	var start := Vector3(centre.x, 0.003, centre.y)
	var v := Vector3(way.x, 0, way.y)
	guide.basis = Basis.looking_at(v).scaled_local(Vector3(1, 1, maxf(length, 0.001)))
	guide.position = start + v * length * 0.5
	contact.position = start + v * length
