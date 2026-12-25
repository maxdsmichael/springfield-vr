## Fit once to the collision hands after steering, grabbing and finger poses.
## The reflected coat and sleeves borrow the same pose, including the folds.
extends Node3D

const Tailor := preload("res://town/christmas/costume/tailor.gd")
const Mirror := preload("res://behaviours/mirror.gd")
const WRIST := Vector3(0, 0, .112)
const LENGTH := .63

var head: Node3D
var trunk: Node3D
var collar := 0.
var live: Node3D
var jacket: MeshInstance3D
var beard: MeshInstance3D
var cap: MeshInstance3D
var skin: ShaderMaterial
var _age := 0.
var _last_right := Vector3.ZERO
var _last_forward := Vector3.ZERO
var _swing := Vector2.ZERO
var _speed := Vector2.ZERO
var _eyes := Vector2.ZERO
var _blink_at := 1.43
var _wrists: Array[Node3D] = []
var _sides: Array[float] = []
var _panels: Array[MeshInstance3D] = []
var _last := PackedVector3Array()
var _coat := Transform3D.IDENTITY
var _mirror_parts: Array[MeshInstance3D] = []


func _ready() -> void:
	process_priority = 1 if head else 2
	visibility_changed.connect(_wake)
	_wake()


func _wake() -> void:
	set_process(is_visible_in_tree())
	if not is_visible_in_tree():
		_last_right = Vector3.ZERO
		_swing = Vector2.ZERO
		_speed = Vector2.ZERO


func add_arm(wrist: Node3D, side: float, cut: Array[ArrayMesh], dye: Material) -> void:
	_wrists.append(wrist)
	_sides.append(side)
	_last.append(Vector3.INF)
	for i in cut.size():
		var part := MeshInstance3D.new()
		part.mesh = cut[i]
		part.material_override = dye
		part.ignore_occlusion_culling = head == null
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.set_meta("no_ink", true)
		add_child(part)
		_panels.append(part)
		if live:
			_mirror_parts.append(live._panels[2 * live._sides.find(side) + i])


func _expression(dt: float) -> void:
	_age += dt
	if skin:
		var pulse := _blink_at - _age
		var blink := smoothstep(0., .124, pulse) * (1. - smoothstep(.124, .207, pulse))
		if pulse < 0.:
			_blink_at = _age + 3.28 + .67 * sin(_age * 1.38)
		var look := Vector2(.0012 * sin(_age * 2.1), .001 * cos(_age * 1.72))
		var beat := fmod(_age, 6.34)
		if beat > .76 and beat < 1.57:
			look += Vector2(.005,.0035)  # the hat
		elif beat > 3.29 and beat < 4.21:
			look += Vector2(-.0025,-.007)  # the beard
		_eyes = _eyes.lerp(look, 1. - exp(-23.*dt))
		skin.set_shader_parameter("expression", Vector4(_eyes.x,_eyes.y,blink,1.))
	var right := cap.global_basis.x.normalized()
	var forward := -cap.global_basis.z.normalized()
	if _last_right != Vector3.ZERO:
		var pitch := (_last_forward - forward).dot(Vector3.UP)
		var yaw := (_last_right - right).dot(forward)
		_speed += Vector2(pitch,yaw).limit_length(.1) * 26.
	_last_right = right
	_last_forward = forward
	# The pom trails the head, then swings to rest. A slight tip to one
	# side under gravity affects only the soft half of the hat.
	var rest := Vector2(-right.y*.68, forward.y*.75)
	_speed += ((rest-_swing)*131. - _speed*8.6) * dt
	_swing = (_swing + _speed*dt).limit_length(.86)
	cap.set_blend_shape_value(0, _swing.x)
	cap.set_blend_shape_value(1, _swing.y)


func _process(dt: float) -> void:
	if live:
		if not transform.is_equal_approx(live._coat):
			transform = live._coat
			jacket.transform = transform
		for i in _panels.size():
			var seen := _mirror_parts[i]
			if not _panels[i].transform.is_equal_approx(seen.transform):
				_panels[i].transform = seen.transform
				_panels[i].set_blend_shape_value(0, seen.get_blend_shape_value(0))
		_expression(minf(dt,.038))
		# Both reflected parts have a flipped basis. Use the angle between
		# the head and shoulders, independent of which wall holds the mirror.
		var dip := beard.global_basis.z.dot(global_basis.y)
		beard.set_blend_shape_value(0, clampf(dip / sin(Tailor.NOD), 0., 1.))
		return
	var rider := get_parent() as Player
	var seated := rider != null and rider.seated and rider.seat_eye.is_finite()
	var seat := Transform3D(Basis(Vector3.UP, rider.seat_yaw), rider.seat_eye) if seated else Transform3D.IDENTITY
	_shoulders(seated, seat)
	for i in _wrists.size():
		var side := _sides[i]
		# Only a desktop pointer lies exactly along this ray. Its sleeve
		# still belongs in the mirrors, so keep fitting the hidden pieces.
		var aimed := false
		if rider and side > 0. and not seated and not get_viewport().use_xr:
			var palm := head.global_transform.affine_inverse() * rider.right.global_transform
			aimed = palm.basis.z.z > .9999 and palm.origin.z < 0. \
					and Vector2(palm.origin.x, palm.origin.y).length_squared() < .000004
		_wrists[i].visible = not aimed
		_panels[2*i].visible = not aimed
		_panels[2*i+1].visible = not aimed
		var at := _wrists[i].to_global(WRIST)
		var wrist := to_local(at)
		var loading: bool = trunk != null and trunk.ready_to_take
		if not seated and not loading and wrist.distance_squared_to(_last[i]) < 1e-8:
			continue
		_last[i] = Vector3.INF if seated or loading else wrist
		var shoulder := Vector3(side*.183, -.012, .018)
		var reach := wrist - shoulder
		# The shoulder blade slides around the coat as the arm extends.
		shoulder += reach.normalized() * Vector3(.026,.037,.065) * smoothstep(.47,.74,reach.length())
		reach = wrist - shoulder
		var aim := reach.normalized() if reach.length_squared() > .000001 else Vector3.FORWARD
		# Swing an elbow pole with the reach. Projecting a fixed down vector
		# instead would flip the elbow as a hanging wrist passes through it.
		var pole := Quaternion(Vector3.FORWARD, aim) * Vector3(side*.64, -1., 0.).normalized()
		# Ease the last few cm of extension. An out-of-range controller still
		# owns its cuff, but never locks or reverses the elbow.
		var span := reach.length()
		if span > LENGTH - .064:
			span = LENGTH - .064 * exp((LENGTH - .064 - span) / .064)
		var elbow := (shoulder + wrist)*.5 + pole * .5 * sqrt(maxf(0.,LENGTH*LENGTH - span*span))
		if seated:
			var bend := seat.inverse() * to_global(elbow)
			elbow = to_local(seat * above_seat(bend))
		elif loading:
			var bend := over_sill(trunk.to_local(at), trunk.to_local(to_global(elbow)), side)
			elbow = to_local(trunk.to_global(bend))
		else:
			# Carry the elbow around the belt on the way forward.
			var belt := Vector3(elbow.x, 0., elbow.z - .048)
			var room := .239 + .052 * smoothstep(.074,.24,-elbow.y)
			if belt.length_squared() < room*room:
				# A pull across the middle of the coat, as the door swings
				# towards us, rolls the elbow round to the front of the waist.
				var across := (1. - smoothstep(.03,.23,side*wrist.x)) * smoothstep(.0,.12,-wrist.z)
				across *= 1. - smoothstep(.145,room,belt.length())
				var out := Vector3(side * maxf(.065,side*belt.x), 0., belt.z)
				var bend := out.normalized().lerp(Vector3(side*.60,0.,-.8), across)
				elbow += bend.normalized() * room - belt
				# Share the extra distance at the belt between the two bones.
				# Their midpoint plane is perpendicular to the reach.
				if absf(reach.y) > .1:
					var offset := (elbow - (shoulder+wrist)*.5).dot(reach)
					elbow.y -= clampf(offset/reach.y,-.082,.082) * across
		var hinge := aim.cross(pole).normalized()
		var bend := shoulder.direction_to(elbow).dot(elbow.direction_to(wrist))
		var flex := 1. - smoothstep(-.36,.98,bend)
		_fit(_panels[2*i], shoulder, elbow, hinge, flex)
		_fit(_panels[2*i+1], elbow, wrist, hinge, flex)


func _shoulders(seated: bool, seat: Transform3D) -> void:
	var eye := head.global_transform
	var neutral := Mirror.torso_pose(Mirror.head_pose(eye))
	var body := neutral
	# Looking down does not lift the collar. In the car a glance out the
	# side window must not turn the shoulders away from the steering wheel.
	if seated:
		body.basis = seat.basis
	body.origin = eye.origin + body.basis * Vector3(0., collar - .245, .075)
	if not seated:
		var local := body.inverse()
		var turn := 0.
		for i in _wrists.size():
			var to := local * _wrists[i].to_global(WRIST)
			var forward := smoothstep(.20,.55,-to.z)
			turn += _sides[i] * forward * smoothstep(.48,.77,to.length())
		body.basis *= Basis(Vector3.UP, turn*.39)
		body.origin -= body.basis.z * (.026 * absf(turn))
	if not global_transform.is_equal_approx(body):
		global_transform = body
	_coat = neutral.inverse() * body


# Allow the driver to look down at the controls without driving the elbow
# into the pleats. Use the seat frame so a head turn cannot move the door.
static func above_seat(bend: Vector3) -> Vector3:
	return Vector3(maxf(bend.x, -.244), maxf(bend.y, -.39), minf(bend.z, .151))


# The cuff follows the tracked hand. While reaching into the open well,
# the elbow comes over the sill first, so the forearm points downwards.
# Dimensions are in the trunk frame, including its offset from the axle.
static func over_sill(wrist: Vector3, elbow: Vector3, side: float) -> Vector3:
	var weight := (1. - smoothstep(2.095,2.284,wrist.z)) * smoothstep(1.33,1.55,wrist.z)
	weight *= (1. - smoothstep(.59,.79,absf(wrist.x))) * (1. - smoothstep(.99,1.27,wrist.y))
	# Let the elbow stay outside the wrist and well back towards the bumper.
	# Otherwise a downward grip folds the sleeve over the knuckles.
	var splay := maxf(.077, (elbow.x - wrist.x) * side)
	var high := Vector3(clampf(wrist.x + side*splay, -.605, .605), maxf(.995, elbow.y), minf(wrist.z + .264, 2.225))
	return elbow.lerp(high, weight)


func _fit(part: MeshInstance3D, start: Vector3, end: Vector3, hinge: Vector3, flex: float) -> void:
	var along := start.direction_to(end)
	if along.is_zero_approx():
		return
	var inside := along.cross(hinge).normalized()
	var pose := Basis(inside.cross(along), inside, (end - start)/.31)
	var fitted := Transform3D(pose, start)
	if not part.transform.is_equal_approx(fitted):
		part.transform = fitted
	if not is_equal_approx(part.get_blend_shape_value(0), flex):
		part.set_blend_shape_value(0, flex)
