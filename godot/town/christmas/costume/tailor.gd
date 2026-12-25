## One coloured surface per moving part. The cuffs share a mesh on both wrists.
extends "res://town/exteriors/solids.gd"

const SCARLET := Color("DF243D")
const SHADE := Color("A0132A")
const FLEECE := Color("FFF6D9")
const SEAM := Color("D9BDA2")
const BRASS := Color("FFBC26")
const BOOT := Color("341C2F")
const NOD := .58


func _shade(amount := 1.) -> void:
	# Mirrors use the room's unlit projection shader. Give the fabric a soft fold
	# along its sides and a little shade below each roll while cutting it.
	for i in _normals.size():
		var n := _normals[i]
		var dark := .10 - n.y * .10 + absf(n.x) * .075 + n.x * .065
		_colors[i] = _colors[i].darkened(dark * amount)


func _finish() -> ArrayMesh:
	_shade()
	return mesh_with(null)


func cuff() -> ArrayMesh:
	# The cap is on the elbow side. The opposite end slips behind the palm.
	turn(Vector3.ZERO, Vector3.BACK, [SHADE, Vector2(0, .078), Vector2(.047, .078),
		SCARLET, Vector2(.050, .115), Vector2(.053, .136),
		SHADE, Vector2(.052, .141), Vector2(.046, .147), Vector2(0, .147)], 24)
	# Close the light lining around the wrist, including when it bends
	# back to pinch a dashboard dial. Leave the palm clear to grip.
	turn(Vector3.ZERO, Vector3.BACK, [SEAM, Vector2(0, .053), Vector2(.026, .053), Vector2(.047, .048),
		FLEECE, Vector2(.053, .051), Vector2(.057, .058), Vector2(.058, .094),
		Vector2(.054, .104), SEAM, Vector2(.048, .107), Vector2(.037, .107)], 24)
	turn(Vector3.ZERO, Vector3.BACK, [BRASS, Vector2(.05, .114), Vector2(.052, .115),
			Vector2(.052, .118), Vector2(.05, .119)], 24)
	return _finish()


func sleeve(forearm: bool) -> ArrayMesh:
	# Distance along the bone, radius, and depth of each tuck, in mm. A roomy
	# shoulder, a shared round elbow and a narrow end inside the brass band.
	var cut := [
		Vector3(-81,0,0), Vector3(-68,47,0), Vector3(-43,73,0), Vector3(-12,83,0),
		Vector3(26,85,0), Vector3(72,83,0), Vector3(133,79,0), Vector3(183,73,0),
		Vector3(213,70,3), Vector3(227,69,-4), Vector3(241,68,5), Vector3(258,67,2),
		Vector3(271,66,-4), Vector3(286,66,3), Vector3(310,65,0), Vector3(332,61,0),
		Vector3(358,43,0), Vector3(372,0,0)]
	if forearm:
		cut = [
			Vector3(-62,0,0), Vector3(-48,43,0), Vector3(-22,61,0), Vector3(0,65,0),
			Vector3(24,66,3), Vector3(38,67,-4), Vector3(54,68,5), Vector3(68,68,-3),
			Vector3(87,68,3), Vector3(117,67,0), Vector3(161,62,0), Vector3(210,56,0),
			Vector3(234,54,3), Vector3(246,53,-3), Vector3(264,52,3), Vector3(277,50,-2),
			Vector3(288,48,2), Vector3(303,45,0), Vector3(313,38,0), Vector3(321,0,0)]
	var rings: Array[PackedVector3Array] = []
	var shades := PackedColorArray()
	for stop: Vector3 in cut:
		var ring := PackedVector3Array()
		var elbow := stop.x if forearm else 310. - stop.x
		var seam := smoothstep(0.,32.,elbow) * (1. - smoothstep(245.,300.,elbow))
		for i in 20:
			var a := TAU * i / 20.
			var gather := .10 + .90 * smoothstep(-.68,.95,sin(a))
			var r := stop.y + stop.z * gather
			var bias := seam * (cos(a) * 12. + sin(2.*a + elbow*.023) * 4.)
			ring.append(.001 * Vector3(r*cos(a), r*sin(a)*(1. - seam*.06), stop.x + bias))
		rings.append(ring)
		shades.append(SCARLET.darkened(maxf(0.,-stop.z) * .014))
	skin(rings, shades, Vector3.BACK)
	# Local +Y faces the crook on both pieces. Gather cloth there as the
	# elbow closes, leaving the outer seam, shoulder and wrist at full length.
	var bend := PackedVector3Array()
	for p in _points:
		var d := p.z if forearm else .31 - p.z
		var weight := smoothstep(0.,.063,p.y) * smoothstep(0.,.039,d) * (1. - smoothstep(.074,.156,d))
		p.z += (.019 if forearm else -.019) * weight
		p.y += (.006 * cos(133.*d) - .003) * weight
		bend.append(p)
	return _fold("Bend", bend, .63)


func coat() -> ArrayMesh:
	# Rounded shoulders, fur at the neck, and a broad belt over the belly.
	frame.origin.z = .048
	turn(Vector3.ZERO, Vector3.UP, [SEAM, Vector2(0, -.568), Vector2(.208, -.568),
		FLEECE, Vector2(.225, -.552), Vector2(.233, -.508), Vector2(.224, -.500),
		SCARLET, Vector2(.236, -.436), Vector2(.239, -.388), Vector2(.237, -.34),
		BOOT, Vector2(.243, -.335), Vector2(.241, -.253), Vector2(.232, -.247),
		SCARLET, Vector2(.227, -.201), Vector2(.202, -.129), Vector2(.187, -.054),
		Vector2(.181, .010), Vector2(.16, .047), Vector2(.12, .075), Vector2(0, .075)], 32)
	# Front placket follows the cloth and stops at the belt.
	sweep(PackedVector3Array([Vector3(0,-.249,-.226), Vector3(0,-.197,-.221), Vector3(0,-.13,-.196),
		Vector3(0,-.055,-.18), Vector3(0,.006,-.174), Vector3(0,.044,-.145)]),
		[FLEECE, Vector2(.024, 0), Vector2(.024, .322)], 12, Vector2(1,.56))
	for p: Vector3 in [Vector3(0,-.19,-.233), Vector3(0,-.107,-.206), Vector3(0,-.024,-.193)]:
		ball(p, Vector3(.015,.015,.008), BOOT, 14, 6)
		ball(p + Vector3.FORWARD * .005, Vector3(.0125,.0125,.009), BRASS, 14, 6)
	edge = .004
	box(Vector3(0,-.294,-.242), Vector3(.112,.078,.016), BRASS)
	box(Vector3(0,-.294,-.251), Vector3(.084,.052,.008), BOOT)
	box(Vector3(.026,-.294,-.256), Vector3(.060,.011,.010), BRASS)
	# The join stays inside the head even when looking down at the sink.
	ball(Vector3(0,.118,.052), Vector3(.069,.108,.055), Player.HAND_COLOR, 20, 10)
	# Roll the collar back so it fits below the chin.
	frame.origin.z = .057
	frame.basis.z.z = .88
	frame.basis.x.x = 1.13
	turn(Vector3.ZERO, Vector3.UP, [SEAM, Vector2(.09,.015), Vector2(.16,.028), FLEECE,
		Vector2(.17,.048), Vector2(.162,.073), Vector2(.139,.091),
		Vector2(.104,.104), SEAM, Vector2(.075,.096), Vector2(.065,.05)], 28)
	return _finish()


func beard(sculpt: bool) -> ArrayMesh:
	# Winter wear, sheet 45. Leave a shallow bowl in front for the painted
	# muzzle, then curve forward below the chin to clear the coat.
	# Each row gives the height, half width, front and back.
	var outline := [
		Vector4(-.372,0,-.182,-.182), Vector4(-.35,.029,-.187,-.141),
		Vector4(-.303,.071,-.181,-.071), Vector4(-.277,.087,-.17,-.038),
		Vector4(-.264,.092,-.159,-.026), Vector4(-.237,.104,-.132,.007),
		Vector4(-.216,.112,-.107,.041), Vector4(-.207,.113,-.096,.050),
		Vector4(-.197,.114,-.083,.059), Vector4(-.176,.115,-.048,.078),
		Vector4(-.158,.111,-.016,.081), Vector4(-.146,.107,-.008,.081),
		Vector4(-.133,.102,-.024,.079), Vector4(-.119,.101,-.028,.077),
		Vector4(-.105,.102,-.027,.074), Vector4(-.079,.1,-.026,.069),
		Vector4(-.064,.088,-.026,.063), Vector4(-.05,.068,-.028,.041),
		Vector4(-.04,.041,-.03,.015), Vector4(-.031,0,-.016,-.016)]
	var rings: Array[PackedVector3Array] = []
	var shades := PackedColorArray()
	for j in outline.size():
		var row: Vector4 = outline[j]
		var ring := PackedVector3Array()
		for i in 32:
			var a := TAU * i / 32.
			var z := lerpf(row.z,row.w,.5 - .5*sin(a))
			var p := Vector3(row.y*cos(a), row.x, z)
			# The long soft locks at the sides come to points beside the jaw.
			if j in [4, 8, 14]:
				var lock := pow(absf(cos(a)),12.)
				p.x += .02 * cos(a) * lock
				p.y -= .027 * lock
			if sculpt:
				# The elastic sits by the ears. Let the cheeks show above the
				# wide white locks and tuck the fleece under the actual jaw.
				var side := smoothstep(.048,.098,absf(p.x))
				var cheek := smoothstep(-.192,-.087,p.y)
				p.z += cheek * (.021 - .024*side)
				p.x *= 1. - .105 * cheek
				p.y -= .01 * cheek * (1.-side)
				p.x += .014 * smoothstep(.15,.365,-p.y)
				p.z += .024 * smoothstep(.227,.363,-p.y)
				p.y += .021 * smoothstep(.21,.375,-p.y)
			ring.append(p)
		rings.append(ring)
		shades.append(Color("fffaf0"))
	skin(rings, shades)
	# As the chin dips, the tip rests on the coat. Bake a single bend so the
	# mirrors can share it, keeping the roots rigid at the mouth.
	var bend := PackedVector3Array()
	for i in _points.size():
		var p := _points[i]
		var drape := smoothstep(.142,.185,-p.y)
		var clearance := .08 * (1. - smoothstep(.176,.35,-p.y))
		if not sculpt:
			# The stock mirror head is shorter and has a flat painted face.
			drape = smoothstep(.056,.208,-p.y)
			clearance *= .4
			p = Vector3(p.x*.89,p.y*.818,p.z*.77 - .053)
			_points[i] = p
		var resting := p + Vector3.FORWARD * clearance
		bend.append(p.lerp(resting.rotated(Vector3.RIGHT, NOD), drape))
	return _fold("Nod", bend, .58)


func _fold(label: String, bend: PackedVector3Array, depth: float) -> ArrayMesh:
	_shade(depth)
	var shape := []
	shape.resize(Mesh.ARRAY_MAX)
	shape[Mesh.ARRAY_VERTEX] = bend
	shape[Mesh.ARRAY_NORMAL] = _normals
	var base := []
	base.resize(Mesh.ARRAY_MAX)
	base[Mesh.ARRAY_VERTEX] = _points
	base[Mesh.ARRAY_NORMAL] = _normals
	base[Mesh.ARRAY_COLOR] = _colors
	base[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_blend_shape(label)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, base, [shape])
	return mesh


func hat(sculpt: bool) -> ArrayMesh:
	# The brim follows the crown and dips slightly over one ear.
	frame = Transform3D(Basis(Vector3.FORWARD, .066),
			Vector3(0,.113,.137) if sculpt else Vector3(0,.076,.052))
	var path := flow([Vector3(0,0,0), Vector3(0,.070,0), Vector3(.032,.134,.002),
		Vector3(.111,.163,.008), Vector3(.172,.122,.011), Vector3(.187,.056,-.005),
		Vector3(.177,.014,-.020)], 3)
	var length_m := length(path)
	sweep(path, [SCARLET, Vector2(.094,.01), Vector2(.114,.040),
		Vector2(.104,.09), Vector2(.061,.174), Vector2(.044,.249), Vector2(.02,length_m),
		Vector2(0,length_m)], 28, Vector2(1.04,1), Vector3.BACK)
	turn(Vector3.ZERO, Vector3.UP, [SEAM, Vector2(.070,-.016), Vector2(.115,-.019),
		FLEECE, Vector2(.129,-.015), Vector2(.135,0), Vector2(.134,.028), Vector2(.126,.043),
		Vector2(.110,.047), SEAM, Vector2(.097,.038)], 32)
	var puff := path[-1] - Vector3(0,.012,0)
	ball(puff, Vector3(.045,.046,.044), FLEECE, 16, 9)
	# Two holly leaves and three berries pinned through the rolled brim.
	frame.origin += Vector3(-.081,.009,-.114)
	for sign_f: float in [-1, 1]:
		var tip := Vector3(-.023 + sign_f * .018,.024 + sign_f * .002,-.004)
		pipe(PackedVector3Array([Vector3.ZERO, tip]), .010, .004, Color("168257"), 8)
		rod(tip * .52 + Vector3.FORWARD * .002, tip, .002, Color("58AD62"))
	for p: Vector3 in [Vector3(-.009,.002,-.009), Vector3(.008,.002,-.009), Vector3(0,-.012,-.012)]:
		ball(p, Vector3.ONE * .009, SCARLET)
	# Two pendulum directions. The folded end and pom move together,
	# falling to zero at the seam. Leave the brim and holly rigid.
	var base := _finish().surface_get_arrays(0)
	var made := ArrayMesh.new()
	made.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	var shapes: Array[Array] = []
	for axis in [Vector3(.027,.028,.0),Vector3(0.,.005,.046)]:
		var delta := PackedVector3Array()
		var normals := PackedVector3Array()
		normals.resize(_points.size())
		for p in _points:
			var weight := smoothstep(.092,.164,p.x)
			weight *= 1. - smoothstep(.174 if sculpt else .137, .313 if sculpt else .276, p.y)
			delta.append(axis * weight)
		var shape := []
		shape.resize(Mesh.ARRAY_MAX)
		shape[Mesh.ARRAY_VERTEX] = delta
		shape[Mesh.ARRAY_NORMAL] = normals
		made.add_blend_shape("Swing" if shapes.is_empty() else "Sway")
		shapes.append(shape)
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,base,shapes)
	return made
