extends Node3D
## Each visitor uses the creator's dressed preview, baked locally without
## behaviour scripts. A mittened helper can cover a missing costume.

const SIZE := Vector2i(596, 178)
var guests := {}
var _eyes := {}
var _viewer: Node3D
var _view := SubViewport.new()
var _note := MeshInstance3D.new()
var _words := Label.new()
var _sender := Label.new()
var _expire := Timer.new()
var _reactions := {}
var _reaches := {}
var _speaking := {}
var _line := 0
var _tails: Array[Polygon2D] = []
var _paper: Panel


func setup(viewer: Node3D = null) -> void:
	_viewer = viewer
	# One world-space speech bubble shared between all six doorsteps.
	_view.size = SIZE
	_view.disable_3d = true
	_view.transparent_bg = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	var card := Panel.new()
	_paper = card
	card.add_theme_stylebox_override("panel", Menu._box(Menu.CREAM,5,28,5))
	card.size = Vector2(SIZE.x,SIZE.y-24)
	_view.add_child(card)
	for text: Label in [_sender, _words]:
		card.add_child(text)
		text.position = Vector2(27,13 if text == _sender else 48)
		text.size = Vector2(SIZE.x-54,35 if text == _sender else 96)
		text.add_theme_color_override("font_color",Color("9b2942") if text == _sender else Menu.INK)
		text.add_theme_font_size_override("font_size",23 if text == _sender else 28)
	_sender.add_theme_font_override("font", Menu.font())
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for i in 2:
		var tail := Polygon2D.new()
		var a := float(i) * 7.
		tail.polygon = PackedVector2Array([Vector2(460+a,148-i*4),Vector2(509-a,148-i*4),Vector2(500-i*5,177-i*12)])
		tail.color = Menu.INK if i == 0 else Menu.CREAM
		_tails.append(tail)
		_view.add_child(tail)
	var bubble := StandardMaterial3D.new()
	bubble.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bubble.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# A shop window and its light spill may share a transparent pass.
	# Keep the text in front of those layers, with depth testing intact.
	bubble.render_priority = 12
	bubble.disable_fog = true
	bubble.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bubble.albedo_texture = _view.get_texture()
	var paper := QuadMesh.new()
	paper.material = bubble
	paper.size = Vector2(SIZE) * .00194
	_note.mesh = paper
	_note.set_meta("no_ink",true)
	_note.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_note.visibility_range_end = 6.
	_note.hide()
	add_child(_note)
	add_child(_expire)
	_expire.one_shot = true
	_expire.timeout.connect(_next_line)


func visit(stop: Dictionary, at: Vector3, paint: Material) -> Transform3D:
	var file := "res://media/guests/%s.scn" % stop.actor
	var packed := load(file) as PackedScene if ResourceLoader.exists(file) else null
	var guest: Node3D
	if packed:
		guest = packed.instantiate()
	else:
		guest = preload("res://town/christmas/parcels/helper.gd").build(stop.color,paint)
	guest.hide()
	add_child(guest)
	guest.global_position = at
	guest.rotation.y = .09
	guests[stop.id] = guest
	var eyes := guest.find_child("Eyes",true,false) as MeshInstance3D
	if eyes and _viewer:
		var gaze := preload("res://town/christmas/gaze.gd").new()
		guest.add_child(gaze)
		gaze.setup(eyes, _viewer, stop.actor)
		_eyes[stop.id] = gaze
	# The character has no HurtBox or interactor. Keep the player outside
	# their footprint without adding the person to any grab or hit group.
	var body := StaticBody3D.new()
	body.name = "Standing room"
	var bound := CollisionShape3D.new()
	var size := CapsuleShape3D.new()
	size.radius = .24
	size.height = 1. if packed and stop.actor == "lisa" else 1.57
	bound.shape = size
	bound.position.y = size.height * .5
	body.collision_layer = 0
	body.collision_mask = 0
	body.add_child(bound)
	guest.add_child(body)
	# Pose the right arm once. Use the actual wrist on this costume, so
	# a child receives at a different height from a tall adult.
	var arm := _arm(guest,"Right")
	var centre := guest.to_global(Vector3(-.28,1.058,.435))
	if arm:
		var elbow := arm.get_node("Forearm") as Node3D
		var hand := elbow.get_node("Hand") as Node3D
		var small: bool = stop.actor == "lisa"
		var rest := [arm.rotation,elbow.rotation,hand.rotation]
		arm.rotation = Vector3(-1.26 if small else -.69,-.46 if small else 0.,-.17)
		elbow.rotation = Vector3(-.76 if small else -.95,0,.065)
		hand.global_basis = guest.global_basis * Basis(Vector3.RIGHT,-PI/2) * Basis.from_scale(hand.global_basis.get_scale())
		centre = hand.to_global(Vector3(0,-.061,0)) + Vector3.UP * (.131 if small else .145)
		if small:
			centre += guest.global_basis.z * .030 - guest.global_basis.x * .036
		_reaches[stop.id] = {"joints":[arm,elbow,hand], "rest":rest, "out":true,
			"ready":[arm.rotation,elbow.rotation,hand.rotation], "motion":null}
	return Transform3D(guest.global_basis,centre)


func _arm(guest: Node3D, side: String) -> Node3D:
	var part := guest.find_child(side + "Arm", true, false)
	if not part:
		part = guest.find_child(side + "Sleeve",true,false)
	return part as Node3D


func _reach(id: String, metres: float, delivered: bool) -> void:
	if not _reaches.has(id):
		return
	var pose: Dictionary = _reaches[id]
	var offer := delivered or metres < (3.35 if pose.out else 2.95)
	if pose.out == offer:
		return
	pose.out = offer
	if pose.motion:
		pose.motion.kill()
	pose.motion = null
	var goal: Array = pose.ready if offer else pose.rest
	if delivered or metres > 4.5:
		for i in 3:
			pose.joints[i].rotation = goal[i]
	else:
		pose.motion = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
		for i in 3:
			pose.motion.tween_property(pose.joints[i],"rotation",goal[i],.32)


func show_guest(id: String, metres: float, delivered := false) -> void:
	if not guests.has(id):
		return
	var guest: Node3D = guests[id]
	if metres > 4.8 and _speaking.get("id") == id:
		_quiet()
	_reach(id,metres,delivered)
	# Keep complete arms close up, then the creator’s two single-surface
	# reductions. A small margin prevents flicker at the edge of each band.
	var level := 3
	var old := int(guest.get_meta("detail",3))
	for i in 3:
		var band: float = [4.5,12.,32.][i]
		if metres < band * (1.08 if old <= i else .92):
			level = i
			break
	if old == level:
		return
	guest.set_meta("detail",level)
	guest.visible = level < 3
	guest.get_node("Standing room").collision_layer = Layers.FURNITURE if level < 3 else 0
	for i in 3:
		guest.get_node(["Near","Street","Far"][i]).visible = level == i


func greet(stop: Dictionary) -> void:
	_speaking = stop
	_line = 0
	_next_line()
	_wave(guests[stop.id],stop.id)


func _next_line() -> void:
	if _speaking.is_empty() or _line >= _speaking.lines.size():
		_quiet()
		return
	# Play the sniff between the two lines. No stage directions on the card.
	if _speaking.id == "moes" and _line == 1 and _note.visible:
		if _eyes.has("moes"):
			_eyes.moes.sniff()
		_note.hide()
		_expire.start(.94)
		return
	var words: String = _speaking.lines[_line]
	var duration := clampf(.97 + words.length() * .056, 1.91, 4.45)
	if _line == 0:
		duration += .75    # time to draw your hand back and look up
	var homer: bool = _line in _speaking.homer if _speaking.has("homer") else _line % 2 == 1
	if words.begins_with("…"):
		duration += .48
		if _speaking.id == "school" and _eyes.has("school"):
			_eyes.school.sigh()
	_say(_speaking, words, duration, homer)
	_line += 1


func redirect(stop: Dictionary, tag: String) -> void:
	_quiet()
	_say(stop, "Wait, this one says “%s.”" % tag, 3.5)


func _quiet() -> void:
	_speaking = {}
	_note.hide()
	_expire.stop()


func _say(stop: Dictionary, message: String, seconds: float, homer := false) -> void:
	_sender.text = "Homer" if homer else stop.to
	_words.add_theme_font_size_override("font_size", 28 if message.length() <= 46 else 25)
	_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_words.text = message
	var tint := Color("ffedb7") if homer else Menu.CREAM
	_paper.add_theme_stylebox_override("panel", Menu._box(tint,5,28,5))
	_sender.add_theme_color_override("font_color",Color("105548") if homer else Color("9b2942"))
	for tail in _tails:
		tail.visible = not homer
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_note.show()
	_expire.start(seconds)
	var guest: Node3D = guests[stop.id]
	var short: bool = stop.actor == "lisa" and _reaches.has(stop.id)
	_note.global_position = guest.global_position + Vector3(-.78,1.35 if short else 1.88,.09)
	if "--run-shot-script" in OS.get_cmdline_user_args():
		print("TALK ", Engine.get_process_frames(), " ", str(_sender.text), " | ", message)


func _wave(guest: Node3D, id: String) -> void:
	var arm := _arm(guest,"Left")
	if _eyes.has(id):
		_eyes[id].gift(id in ["moes","plant","school"])
	if not arm or _reactions.has(guest) or id in ["moes","plant"]:
		return
	var elbow := arm.get_node("Forearm") as Node3D
	var base := arm.rotation
	var low := elbow.rotation
	var reply := create_tween().set_trans(Tween.TRANS_SINE)
	_reactions[guest] = reply
	reply.tween_property(arm,"rotation",Vector3(-.34,0,1.17),.33)
	reply.parallel().tween_property(elbow,"rotation",Vector3(-.36,0,1.96),.33)
	for i in (2 if id in ["school","flanders"] else 1):
		reply.tween_property(elbow,"rotation:z",1.53,.22)
		reply.tween_property(elbow,"rotation:z",2.19,.22)
	reply.tween_property(arm,"rotation",base,.42)
	reply.parallel().tween_property(elbow,"rotation",low,.42)
	reply.finished.connect(func(): _reactions.erase(guest))


func clear() -> void:
	_quiet()
	for id: String in guests:
		show_guest(id,INF)
