# Rotate a cross section around the head normal. The same triangles stop
# a hand, a desktop ray and a fast tip passing right through a thin hoop.
extends StaticBody3D

signal struck(voice: StringName, point: Vector3, speed: float, with_stick: bool)

const SIDES := 32
var skin: StringName
var rim: StringName
var shell: StringName
var depth: float
var top: float
var bottom: float
var collar: float


func fit(frame: Transform3D, drum: StringName, edge: String, radius: float, length: float) -> void:
	transform = frame
	skin = drum
	rim = StringName(edge + "_rim")
	shell = StringName(edge + "_shell")
	depth = length
	top = radius - .009
	bottom = .87 * radius - .009
	collar = .015
	var section := PackedVector2Array([Vector2.ZERO, Vector2(radius, 0),
			Vector2(radius + .006, .005), Vector2(radius + .006, -.013),
			Vector2(radius, -.019), Vector2(.87 * radius, .019 - depth),
			Vector2(.89 * radius, .014 - depth), Vector2(.89 * radius, -depth), Vector2(0, -depth)])
	if skin == &"snare" or skin == &"bass":
		# The snare has a flat metal counterhoop. The concert bass has
		# wider wooden hoops and is playable on both faces of its cradle.
		var small := skin == &"snare"
		top = .169 if small else .344
		bottom = top
		collar = .016 if small else .034
		var lip := .005 if small else .012
		var hoop := .187 if small else .373
		section = PackedVector2Array([Vector2.ZERO, Vector2(top, 0),
				Vector2(top + .004, lip), Vector2(hoop, lip), Vector2(hoop, -collar),
				Vector2(radius, -collar - .003), Vector2(radius, collar - depth + .003),
				Vector2(hoop, collar - depth), Vector2(hoop, -depth - lip),
				Vector2(top + .004, -depth - lip), Vector2(top, -depth), Vector2(0, -depth)])
	elif skin == &"bongoH" or skin == &"bongoL":
		# A rolled hide above the counterhoop and no second head below.
		var throat := .71 * radius
		top = radius - .002
		bottom = -1.
		collar = .04
		section = PackedVector2Array([Vector2.ZERO, Vector2(top, 0),
				Vector2(radius + .002, -.008), Vector2(radius + .002, -.02),
				Vector2(radius + .011, -.023), Vector2(radius + .011, -.036),
				Vector2(radius, -.041), Vector2(radius - .004, -.067),
				Vector2(.83 * radius, -.119), Vector2(throat, .04 - depth),
				Vector2(throat, .024 - depth), Vector2(throat + .011, .019 - depth),
				Vector2(throat + .011, -depth), Vector2(throat - .012, -depth)])
	elif String(skin).begins_with("kettle"):
		bottom = -1.
		section = PackedVector2Array([Vector2.ZERO, Vector2(radius, 0),
				Vector2(radius + .005, .007), Vector2(radius + .005, -.014),
				Vector2(radius - .009, -.033), Vector2(.92 * radius, -.12),
				Vector2(.82 * radius, -.227), Vector2(.63 * radius, -.30),
				Vector2(.30 * radius, -.35), Vector2(0, -depth)])
	elif skin == &"kick":
		section[-2] = Vector2(.239, -depth)
	collision_layer = Layers.HAND_WORLD | Layers.WORLD
	collision_mask = 0
	var hull := ConcavePolygonShape3D.new()
	hull.set_faces(_faces(section))
	var shape := CollisionShape3D.new()
	shape.shape = hull
	add_child(shape)
	# Fixed-prop contact path for a thrown or swung object.
	set_meta(&"prop", self)
	set_meta(&"behaviour", self)


static func _faces(profile: PackedVector2Array) -> PackedVector3Array:
	var faces := PackedVector3Array()
	# Keep the centre and the two principal axes away from triangle seams.
	# They are the most common sight lines, especially on the vertical kick.
	var hub := Vector3(.013, 0, .009)
	for i in SIDES:
		var a := Vector3.RIGHT.rotated(Vector3.DOWN, TAU * (i + .37) / SIDES)
		var b := Vector3.RIGHT.rotated(Vector3.DOWN, TAU * (i + 1.37) / SIDES)
		var left := hub
		var right := hub
		for j in range(1, profile.size()):
			var p := profile[j]
			var next_left := a * p.x + Vector3.UP * p.y
			var next_right := b * p.x + Vector3.UP * p.y
			if p.x == 0.:
				next_right += hub
			if p.x > 0.:
				faces.append_array(PackedVector3Array([left, next_left, next_right]))
			if j > 1:
				faces.append_array(PackedVector3Array([left, next_right, right]))
			left = next_left
			right = next_right
	return faces


func surface(p: Vector3) -> StringName:
	var r := p.x * p.x + p.z * p.z
	if p.y >= -collar:
		return skin if r < top * top else rim
	if (skin == &"bongoH" or skin == &"bongoL") and p.y <= .023 - depth:
		return rim
	if bottom > 0. and p.y <= collar - depth:
		return skin if r < bottom * bottom else rim
	return shell


func hit(_by: Node3D, at: Vector3, speed: float) -> void:
	strike(at, speed, false)


func strike(at: Vector3, speed: float, with_stick: bool) -> void:
	if speed >= .17:
		struck.emit(surface(to_local(at)), at, speed, with_stick)
