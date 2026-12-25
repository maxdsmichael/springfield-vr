extends SceneTree
## Run with the creator project as --path and an ignored output directory
## after --. Bake just the dressed preview, with no scripts or profile data.

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not args[0].is_absolute_path() or not DirAccess.dir_exists_absolute(args[0]):
		printerr("Give an existing local directory for the holiday guests.")
		quit(1)
		return
	var Actor = load("res://character/sheet_actor.gd")
	var Detail = load("res://character/resident_view.gd")
	if not Actor or not Detail:
		quit(1)
		return
	# Fit the other three people on the creator's adult armature. All six
	# use the same level builder and can take a parcel at the right wrist.
	var Resident = load("res://character/actor.gd")
	var costumes := load(get_script().resource_path.get_base_dir().path_join("holiday_tailoring.gd")).new() as RefCounted
	for id: String in ["lisa","moe","apu","ned","lenny","lovejoy"]:
		var actor: Node3D
		if id in ["ned","lenny","lovejoy"]:
			actor = Resident.new()
			actor.build("adult", {})
			costumes.dress(self, actor, id)
		else:
			actor = Actor.new()
			actor.build(id, {})
			if not actor.apply({"palette":"studio"}, {}):
				quit(1)
				return
			_overcoat(actor, id)
		var lod: Node3D = Detail.new()
		if not lod.prepare(actor):
			quit(1)
			return
		print("Detail levels ", id, " ", lod.triangles)
		lod._full.name = "Near"
		lod._street.name = "Street"
		lod._far.name = "Far"
		var model := Node3D.new()
		model.name = id
		_copy(lod, model, model, {})
		lod.free()
		var packed := PackedScene.new()
		var path := args[0].path_join(id + ".scn")
		if packed.pack(model) != OK or ResourceSaver.save(packed, path, ResourceSaver.FLAG_COMPRESS) != OK:
			quit(1)
			return
		print("Prepared ", id)
		model.free()
	quit()


func _copy(from: Node3D, to: Node3D, top: Node3D, paints: Dictionary) -> void:
	for part: Node3D in from.get_children():
		var child: Node3D
		if part is MeshInstance3D:
			child = MeshInstance3D.new()
			child.mesh = part.mesh
			var original: ShaderMaterial = part.material_override
			if not paints.has(original):
				var copy: ShaderMaterial = original.duplicate()
				var shader := Shader.new()
				shader.code = original.shader.code
				copy.shader = shader
				paints[original] = copy
			child.material_override = paints[original]
			child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			child.set_meta("no_ink", true)
		else:
			child = Node3D.new()
		child.transform = part.transform
		child.name = part.name
		child.visible = part.visible
		to.add_child(child)
		child.owner = top
		_copy(part, child, top, paints)


const WOOL := Color("fff0cf")
const Pattern := preload("res://character/modelling.gd")
const Winter := preload("res://character/outerwear.gd")


# The fitting-room overcoat has stationary arms. Cut the same patterns at
# the shoulder and elbow so every gift pose keeps its original hand sockets.
func _overcoat(actor: Node3D, id: String) -> void:
	if id in ["lisa", "moe", "apu"]:
		# Seen from a child's height, the creator's line under the lip
		# reads well. At adult eye height, trace its front edge instead.
		var profile := preload("res://character/sheet_heads.gd").new()
		var points := []
		var widths := []
		for i in 45:
			var t := (i - 22.) / 22.
			var a := (1.28 if id == "moe" else 1.19) * t
			var point: Vector3 = profile._section(id, profile.PROFILES[id][7 if id == "apu" else 8], a)
			if id == "lisa":
				point = point.lerp(profile._section(id, profile.PROFILES[id][9], a), .85*t*t)
			elif id == "apu":
				point = point.lerp(profile._section(id, profile.PROFILES[id][8], a), .73*t*t)
			else:
				point.y -= .006*t*t
			points.append(point + Vector3(sin(a)*.002, 0., .003*cos(a)))
			widths.append(.0039 - .0021*pow(t,4))
		profile.cord(points, widths, Color("381916"))
		if id == "apu":
			# Preserve the two strokes of the original moustache.
			for s in [-1, 1]:
				profile.stroke([Vector3(.007*s,-.112,.21), Vector3(.035*s,-.119,.209),
						Vector3(.064*s,-.131,.194)], [.0024,.0058,.0015], profile.PUPIL, 5)
		actor._smile.mesh = profile.mesh(null)
	var rows: Array = Winter.FIT[id]
	var tint := Color(Winter.TINT[id])
	var child := id == "lisa"
	var radius: float = {"lisa":.052, "moe":.087, "apu":.102}[id]
	var trim := WOOL if child else tint.darkened(.34)
	var coat := Pattern.new()
	coat.round_shell([[rows.front()[0],0,0]] + rows + [[rows.back()[0],0,0]], tint, 28, 2)
	var seam := []
	var widths := []
	for row: Array in rows:
		seam.append(Vector3(0, row[0], row[2] + row[3] + .001))
		widths.append(.002 if child else .004)
	coat.stroke(seam, widths, tint.darkened(.35), 2)
	var line := Pattern.curve(seam, 4)
	var heights := [.283,.627] if child else [.115,.35,.585,.82]
	var next := 1
	for h: float in heights:
		var y := lerpf(rows.front()[0], rows.back()[0], h)
		while line[next].y < y:
			next += 1
		var spot: Vector3 = line[next-1].lerp(line[next], inverse_lerp(line[next-1].y, line[next].y, y))
		var size := .017 if child else .014
		coat.oval(spot, Vector3(size,size,.01), tint.darkened(.55), 0, 12, 6)
		coat.oval(spot + Vector3.BACK*.006, Vector3(size*.8,size*.8,.008), WOOL, 0, 12, 6)
	if child:
		# Leave the summer dress and necklace beneath the winter layer out
		# of the bake. The spiky hem otherwise shows through the fur.
		var base := preload("res://character/sheet_clothes.gd").new()
		base._neck(id)
		base._legs(id)
		actor.coat.mesh = base.mesh(null)
		coat.round_shell([[.473,0,0],[.485,.126,.092],[.527,.124,.088],
				[.551,.096,.069],[.543,0,0]], tint.lightened(.24), 24, 2)
		for side: float in [-1,1]:
			var x := .076 * side
			coat.shell([[.058,.045,.048,0,x],[.126,.048,.051,-.003,x],
					[.214,.048,.053,0,x]], WOOL, 16)
			coat.shell([[.091,.048,.051,-.002,x],[.103,.048,.052,-.002,x]], tint.lightened(.31), 16)
			coat.stroke([Vector3(.089*side,.546,.024), Vector3(.099*side,.521,.08),
					Vector3(.069*side,.496,.118), Vector3(.01*side,.463,.132)],
					[.035,.045,.044,.016], tint.lightened(.24), 3, 12)
		var edge := coat._p.size()
		coat.round_shell([[.191,0,0],[.194,.181,.173],[.208,.209,.198],
				[.229,.206,.193],[.247,.193,.181],[.247,.161,.154]], WOOL, 32, 2)
		for i in range(edge, coat._p.size()):
			var p := coat._p[i]
			p.y += .004 * sin(16 * atan2(p.z,p.x) + 1.5)
			coat._p[i] = p
		_hat(actor)
	else:
		var neck: Array = rows.back()
		coat.round_shell([[neck[0]-.08,neck[1],neck[2],neck[3]],
				[neck[0]-.038,neck[1]*1.18,neck[2]*1.19,neck[3]],
				[neck[0]+.021,neck[1]*1.03,neck[2]*1.08,neck[3]],
				[neck[0]+.014,0,0,neck[3]]], trim, 24, 2)
	actor._part(actor._body, "Overcoat", coat.mesh(null))
	for arm: MeshInstance3D in actor._sleeves:
		var elbow: MeshInstance3D = arm.get_node("Forearm")
		var hand: MeshInstance3D = elbow.get_node("Hand")
		if child:
			# Rest her mittens outside the bell-shaped hem. The offered
			# hand uses the same shoulder origin and forearm lengths.
			arm.rotation.z = actor._sleeves[arm] * .648
			arm.rotation.x = -.33
			elbow.rotation.x = -.48
		arm.mesh = _sleeve(-elbow.position.y, radius, tint)
		elbow.mesh = _sleeve(-hand.position.y, radius, tint, trim, .67 if id=="moe" else .88)
		hand.mesh = _mitten(actor._sleeves[arm], tint.lightened(.31) if child else trim)


func _sleeve(length: float, r: float, tint: Color, trim := Color.TRANSPARENT, cuff := 1.) -> Mesh:
	var sleeve := Pattern.new()
	var wrist := r * cuff
	var end := wrist * (.65 if not trim.a else .1)
	sleeve.round_shell([[-length-end,0,0],[-length-end*.68,wrist*.71,wrist*.71],
			[-length,wrist,wrist],[-length*.4,r,r],[0,r,r],
			[r*.67,r*.71,r*.71],[r*.93,0,0]], tint, 16, 2)
	if trim.a:
		sleeve.shell([[-length-.007,0,0],[-length-.006,wrist*1.12,wrist*1.12],
				[-length+wrist*.62,wrist*1.13,wrist*1.13],
				[-length+wrist*.7,wrist,wrist]], trim, 16)
	return sleeve.mesh(null)


func _mitten(side: float, tint: Color) -> Mesh:
	var hand := Pattern.new()
	hand.oval(Vector3(0,-.063,0), Vector3(.071,.095,.049), tint, 0, 16, 9)
	hand.oval(Vector3(-side*.061,-.047,0),Vector3(.031,.053,.034), tint,-side*.48,12,7)
	return hand.mesh(null)


# Pull the knit down over the actual points of Lisa's crown and ears.
# Sample higher along the front to leave both eyes and the brow visible.
func _hat(actor: Node3D) -> void:
	var pattern := preload("res://character/sheet_heads.gd").new()
	var crown := []
	const COUNT := 64
	for row: Array in pattern.PROFILES.lisa:
		var ring := []
		for i in COUNT:
			ring.append(pattern._section("lisa", row, PI*.5 - TAU*i/COUNT))
		crown.append(ring)
	pattern._crown(crown, COUNT)
	var knit := Pattern.new()
	var tint := Color("73c8b8")
	var origin := pattern.SCALP * .001
	var cap := []
	for j in crown.size():
		var ring := []
		for i in COUNT:
			var front := sin(TAU*i/COUNT)
			var start := lerpf(4, 17, smoothstep(.245, .66, front))
			var v := lerpf(start, crown.size()-1, float(j)/(crown.size()-1))
			var p: Vector3 = crown[floori(v)][i].lerp(crown[ceili(v)][i], fmod(v,1.))
			var ear := 1. - smoothstep(.015,.11,absf(p.y+.078))
			ear *= 1. - smoothstep(.04,.14,absf(p.z-.025))
			p.x += signf(p.x) * .044 * ear * smoothstep(.077,.151,absf(p.x))
			var rib := .014 * cos(TAU*i/4.) * (1.-float(j)/crown.size())
			var temple := .047 * (1. - smoothstep(.03,.21,absf(front-.52)))
			ring.append(origin + (p-origin)*(1.084+rib+temple))
		cap.append(ring)
	knit.loft(cap, tint, 1)
	for i in range(2, knit._c.size(), 4):
		knit._c[i] = tint.darkened(.27)
	var radii := []
	radii.resize(COUNT+1)
	radii.fill(.012)
	knit.cord(cap[0] + [cap[0][0]], radii, tint.darkened(.21))
	var pom := Vector3(-.084,.312,-.089)
	knit.oval(pom, Vector3.ONE*.063, WOOL, 0, 14, 8)
	for i in 8:
		var offset := Vector3(cos(TAU*i/8),sin(TAU*i/8),0)*.044
		knit.oval(pom+offset, Vector3(.03,.03,.046), WOOL, 0, 10, 6)
	actor._part(actor._head, "PomHat", knit.mesh(null))
