# Behaviour "bottle": a capped glass malt-beverage bottle that you can crack open, pour out, drink from,
# shatter into a puddle sized to how much is left inside (dry shards if empty!), or smash against a counter
# while holding the neck to make an impromptu jagged broken-bottle weapon. Opened, knocked against another
# in a toast, or broken with beer in it, somebody may remark on it (lib/drink_talk.gd).
class_name Bottle
extends Node3D

const CAPACITY := 0.35          # litres when full (a classic 350 ml stubby)
const EMPTY_MASS := 0.24        # kilograms of the empty glass bottle
const NECK_MASS := 0.13         # kilograms of the jagged broken neck alone
const GLASS_COLOUR := Color("#6E3B16")
const LABEL_CREAM := Color("#F5EDD6")
const LABEL_RED := Color("#C93628")
const GAME_LABEL := "res://generated/kitchen/beer_label.bin"
const Contents := preload("res://lib/bottle_liquid.gd")
const CAP_GOLD := Color("#E8B83A")
const DRINK_NEAR := 0.16        # metres from the headset's mouth to sip
const DRINK_RATE := 0.11        # litres a second while sipping
const DrinkTalk := preload("res://lib/drink_talk.gd")

var app: Node
var prop: Node3D
var carried: Carried
var body: RigidBody3D
var vessel: Vessel
var sealed := true
var jagged := false             # true once the bottom has been smashed off in your hand

var _intact_parts: Array[Node3D] = []
var _cap_mesh: MeshInstance3D
var _drink: Contents
static var _glass: ShaderMaterial
static var _inside: ArrayMesh
var _jagged_root: Node3D
var _cap_hold: Holdable
var _loose_cap: RigidBody3D
var _pinch: XRController3D
var _pinch_time := 0.0
var _bottom_shards: Shards
var _break_pending := false
var _cap_trigger_ready := false
var _intact_box: AABB
var _intact_shapes: Array[CollisionShape3D] = []
var _neck_shape: CollisionShape3D


# Builds a complete cold bottle prop on a shelf (used by fridge.gd), or wires up one from a room spec.
static func make_on_shelf(main: Node, room_scene: Node3D, solids: Node3D, bottle_name: String, at: Vector3,
		label: StandardMaterial3D = null) -> Bottle:
	var root := MeshInstance3D.new()
	root.name = bottle_name
	root.mesh = _bottle_body_mesh()
	room_scene.add_child(root)
	root.global_position = at

	var info := {"tag": "grabbable", "kind": "prop", "material": "glass", "mass": EMPTY_MASS + CAPACITY}
	root.set_meta("extras", info)
	var c := Carried.make(root, solids, info)
	root.set_meta("carried", c)

	var script := Bottle.new()
	script.name = "bottle (%s)" % bottle_name
	main.house.add_child(script)
	root.set_meta("behaviour", script)
	script.set_meta("room", room_scene)
	script.setup(root, main, label)
	main.house.behaviours.append(script)
	return script


func setup(the_prop: Node3D, main: Node, label: StandardMaterial3D = null) -> void:
	prop = the_prop
	app = main
	carried = prop.get_meta("carried") if prop.has_meta("carried") else null
	if carried == null:
		push_error("bottle: %s has no Carried" % prop.name)
		return
	body = carried.body
	_intact_box = carried.box
	for child in body.get_children():
		if child is CollisionShape3D:
			_intact_shapes.append(child)
	_neck_shape = CollisionShape3D.new()
	var neck := CylinderShape3D.new()
	neck.radius = 0.025
	neck.height = 0.10
	_neck_shape.shape = neck
	_neck_shape.position.y = 0.055
	_neck_shape.disabled = true
	body.add_child(_neck_shape)
	vessel = _find_or_make_vessel()
	vessel.holds = CAPACITY
	vessel.water = CAPACITY
	vessel.set_liquid(Water.AMBER)
	vessel.sealed = true
	vessel.deep = 0.21
	vessel.bottom = Vector2(0.030, 0.030)
	vessel.mouth = Vector2(0.013, 0.013)
	vessel.position = Vector3(0, -0.105, 0)

	_build_visuals(label if label else label_material(game_label()))
	_update_mass()

	carried.on_break = _on_bottle_break
	carried.taken.connect(func(hand):
		_cap_trigger_ready = not app.grabber.pulling_trigger(hand)
		set_process(true))
	carried.released.connect(func(_h):
		_end_pinch()
		set_process(false))
	carried.hit.connect(_clink)
	DrinkTalk.fit(app)
	set_process(false)


# A toast: two whole bottles, each in a hand, knocked together.
func _clink(by: Node3D, at: Vector3, _speed: float) -> void:
	var other := Holdable.of(by) as Carried if by else null
	if carried.holder == null or jagged or other == null or other == carried or other.holder == null:
		return
	var its: Variant = other.looks.get_meta("behaviour", null)
	if its is Bottle and not its.jagged:
		DrinkTalk.remark(app, "toast", at, 0.6)


func _find_or_make_vessel() -> Vessel:
	for child in prop.get_children():
		if child is Vessel:
			return child
	var v := Vessel.new()
	v.body = body
	prop.add_child(v)
	return v


func _build_visuals(label: StandardMaterial3D) -> void:
	var drawn: GDScript = load("res://lib/pc_shapes/bottles.gd") if Settings.pc_detail else null
	if prop is MeshInstance3D:
		_intact_parts.append(prop)
		if not _glass:
			_glass = ShaderMaterial.new()
			_glass.shader = preload("res://shaders/bottle_glass.gdshader")
			_glass.set_shader_parameter(&"glass", GLASS_COLOUR)
		prop.set_meta(&"shard_colour", GLASS_COLOUR)
		prop.material_override = _glass
		if drawn:
			prop.mesh = drawn.glass()
	# An opaque ink hull would black out the view through the glass.
	if not _inside:
		_inside = _lathe(Contents.PROFILE, 32 if drawn else 14)
	_drink = Contents.new()
	_drink.mesh = _inside
	prop.add_child(_drink)
	_intact_parts.append(_drink)
	vessel.draw_contents = _show_contents
	_drink.fill(Vector3.UP, 1.0, vessel.liquid, 0.0)
	# A paper sleeve. Two facets per glass facet keep the glass corners under the print.
	var band := MeshInstance3D.new()
	band.name = "Label"
	var band_cyl := CylinderMesh.new()
	band_cyl.top_radius = 0.0338
	band_cyl.bottom_radius = 0.0338
	band_cyl.height = 0.048 if label.albedo_texture else 0.064
	band_cyl.radial_segments = 28
	band_cyl.cap_top = false
	band_cyl.cap_bottom = false
	band_cyl.rings = 0
	band.mesh = drawn.label(label) if drawn else band_cyl
	band.material_override = label
	band.position = Vector3(0, -0.022, 0)
	prop.add_child(band)
	_intact_parts.append(band)

	if not label.albedo_texture:
		var stripe := MeshInstance3D.new()
		var stripe_cyl := CylinderMesh.new()
		stripe_cyl.top_radius = 0.0342
		stripe_cyl.bottom_radius = 0.0342
		stripe_cyl.height = 0.018
		stripe_cyl.radial_segments = band_cyl.radial_segments
		stripe_cyl.cap_top = false
		stripe_cyl.cap_bottom = false
		stripe_cyl.rings = 0
		stripe.mesh = drawn.stripes() if drawn else stripe_cyl
		stripe.material_override = _flat(LABEL_RED)
		stripe.position = Vector3(0, -0.022, 0)
		prop.add_child(stripe)
		_intact_parts.append(stripe)
		for paper: MeshInstance3D in [band, stripe]:
			Stuff.whole(paper, "paper")

	# Gold crown cap on the top rim.
	_cap_mesh = MeshInstance3D.new()
	var cap_cyl := CylinderMesh.new()
	cap_cyl.top_radius = 0.0155
	cap_cyl.bottom_radius = 0.0168
	cap_cyl.height = 0.010
	cap_cyl.radial_segments = 12
	cap_cyl.rings = 0
	_cap_mesh.mesh = cap_cyl
	_cap_mesh.material_override = _flat(CAP_GOLD)
	_cap_mesh.position = Vector3(0, 0.106, 0)
	if drawn:
		drawn.cap(_cap_mesh)
	prop.add_child(_cap_mesh)
	if app and app.house:
		app.house.outline(_cap_mesh)

	# Off-hand holdable right on the cap: hold the bottle in one hand and pinch/flick the cap with the other.
	_cap_hold = Holdable.new()
	_cap_hold.part = _cap_mesh
	_cap_hold.within = 0.025
	_cap_hold.priority = 3
	_cap_hold.allowed = func(hand: XRController3D) -> bool:
		return sealed and not jagged and carried.holder != null and hand != carried.holder
	_cap_hold.taken.connect(func(hand: XRController3D):
		if app and app.grabber:
			app.grabber.finish_action(hand)
		uncap(hand))
	_cap_mesh.add_child(_cap_hold)

	# The jagged broken bottle neck, hidden until smashed in a hand.
	_jagged_root = _build_jagged_neck()
	_jagged_root.visible = false
	prop.add_child(_jagged_root)


func _build_jagged_neck() -> Node3D:
	var root := Node3D.new()
	root.name = "jagged neck"
	if Settings.pc_detail:
		load("res://lib/pc_shapes/bottles.gd").neck(root, _glass)
		return root
	var neck := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 0.0145
	tube.bottom_radius = 0.025
	tube.height = 0.085
	tube.radial_segments = 12
	tube.rings = 0
	neck.mesh = tube
	neck.material_override = _flat(GLASS_COLOUR)
	neck.position = Vector3(0, 0.060, 0)
	root.add_child(neck)
	if app and app.house:
		app.house.outline(neck)

	var lip := MeshInstance3D.new()
	var ring := CylinderMesh.new()
	ring.top_radius = 0.016
	ring.bottom_radius = 0.0155
	ring.height = 0.008
	ring.radial_segments = 12
	ring.rings = 0
	lip.mesh = ring
	lip.material_override = _flat(GLASS_COLOUR)
	lip.position = Vector3(0, 0.102, 0)
	root.add_child(lip)

	# Five sharp asymmetrical glass fangs around the broken shoulder, like a movie bar-fight bottle.
	var fang_heights := [0.042, 0.028, 0.048, 0.031, 0.044]
	for i in 5:
		var a := TAU * float(i) / 5.0
		var fang := MeshInstance3D.new()
		var prism := PrismMesh.new()
		prism.size = Vector3(0.018, fang_heights[i], 0.006)
		prism.left_to_right = 0.35 if i % 2 == 0 else 0.65
		fang.mesh = prism
		fang.material_override = _flat(GLASS_COLOUR)
		var r := 0.023
		fang.position = Vector3(cos(a) * r, 0.018 - fang_heights[i] * 0.35, sin(a) * r)
		fang.rotation = Vector3(PI, -a + PI * 0.5, 0.0)
		root.add_child(fang)
		if app and app.house:
			app.house.outline(fang)
	return root


# Shape the free hand on approach. Measure from the controller, since curling the
# fingers moves their tips enough to switch a pose straight back off. The Grabber
# still decides when the cap is taken.
func _cap_pose(hand: XRController3D, dt: float) -> void:
	if _pinch:
		var reach := _pinch.to_global(Hands.FINGERS)
		if not sealed:
			_pinch_time += dt
		if _pinch_time > 0.18 or _pinch == hand or app.grabber.held(_pinch) \
				or reach.distance_squared_to(_cap_mesh.global_position) > 0.14 * 0.14:
			_end_pinch()
	elif sealed:
		for other: XRController3D in app.hands:
			if other == hand or app.grabber.held(other):
				continue
			if other.to_global(Hands.FINGERS).distance_squared_to(_cap_mesh.global_position) < 0.095 * 0.095:
				_pinch = other
				_pinch_time = 0.0
				Hands.set_pose(other, self, Hands.HOLDING)
				break


func _end_pinch() -> void:
	if _pinch:
		Hands.clear_pose(_pinch, self)
		_pinch = null


func _process(dt: float) -> void:
	if jagged or carried.broken:
		_end_pinch()
		set_process(false)
		return
	var hand: XRController3D = carried.holder
	if hand and (sealed or _pinch):
		_cap_pose(hand, dt)
	# Pulling the trigger while holding a capped bottle flicks the cap off with your thumb.
	if sealed and hand != null and app and app.grabber:
		if not app.grabber.pulling_trigger(hand):
			_cap_trigger_ready = true
		elif _cap_trigger_ready:
			uncap(hand)
			return
	# Open bottle held up to your mouth and tipped: drink from it!
	if not sealed and hand != null and vessel.free_water() > 0.0 and app and app.head:
		var mouth_world := prop.global_transform * Vector3(0, 0.105, 0)
		var head_mouth := (app.head as Node3D).global_transform * Vector3(0, -0.08, -0.08)
		var up_dot := prop.global_basis.y.normalized().dot(Vector3.UP)
		if mouth_world.distance_to(head_mouth) < DRINK_NEAR and up_dot < 0.75:
			vessel.take(DRINK_RATE * dt, &"drunk")
			Haptics.rub(hand, 0.4, 1.0, 0.08, 120.0)


# The recording includes the brief pressure release. The metal cap flies loose.
func uncap(by_hand: XRController3D = null) -> void:
	if not sealed or jagged or carried.broken:
		return
	sealed = false
	vessel.sealed = false
	_cap_mesh.visible = false
	var top := prop.global_transform * Vector3(0, 0.108, 0)
	Sounds.play("crown_cap", top)
	if by_hand:
		Haptics.clack(by_hand, 0.6)
	elif carried.holder:
		Haptics.clack(carried.holder, 0.55)
	_spawn_flying_cap(top)
	DrinkTalk.opened(app, top)
	set_process(carried.holder != null)


func _spawn_flying_cap(at: Vector3) -> void:
	if is_instance_valid(_loose_cap):
		_loose_cap.queue_free()
	var solids := body.get_parent()
	if solids == null:
		return
	_loose_cap = RigidBody3D.new()
	_loose_cap.name = "BottleCap"
	_loose_cap.set_meta("surface", "metal")
	_loose_cap.collision_layer = Layers.ITEMS
	_loose_cap.collision_mask = Layers.WORLD | Layers.HAND_WORLD | Layers.ITEMS
	_loose_cap.mass = 0.015
	_loose_cap.continuous_cd = true
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.016
	cyl.height = 0.010
	shape.shape = cyl
	_loose_cap.add_child(shape)
	var look := MeshInstance3D.new()
	look.mesh = _cap_mesh.mesh
	look.material_override = _cap_mesh.material_override
	look.set_surface_override_material(0, _cap_mesh.get_surface_override_material(0))
	Stuff.show(look, 0)
	_loose_cap.add_child(look)
	solids.add_child(_loose_cap)
	_loose_cap.global_transform = Transform3D(prop.global_basis, at + prop.global_basis.y * 0.015)
	# Send the disc out of the bottle's silhouette. A straight launch disappears above the eye.
	var across := (app.head as Node3D).global_basis.x if app and app.head else prop.global_basis.x
	var up := prop.global_basis.y.normalized()
	var flick := across.slide(up).normalized()
	if carried.holder and Hands.side(carried.holder) == "left":
		flick = -flick
	_loose_cap.linear_velocity = body.linear_velocity + up * 1.52 + flick * 0.97
	_loose_cap.angular_velocity = Vector3(randf_range(-12, 12), randf_range(-8, 8), randf_range(-12, 12))


func _show_contents(up: Vector3, share: float, colour: Color, foam: float) -> void:
	_drink.fill(up, share, colour, foam)
	_update_mass()


func _update_mass() -> void:
	if body and not jagged:
		var kg := EMPTY_MASS + clampf(vessel.water, 0.0, CAPACITY)
		if not is_equal_approx(body.mass, kg):
			body.mass = kg


# Intercepts Carried's shatter:
# - Free-thrown / dropped: leaves a golden puddle proportional to `vessel.water` (none if empty!), then shatters whole.
# - Held in a hand and smashed: bursts the bottom into shards + proportional puddle, while keeping the jagged neck in your hand!
func _on_bottle_break(holder_now: XRController3D, _speed: float) -> bool:
	if _break_pending:
		return true
	var remaining := vessel.empty()   # its stream's too
	vessel.sealed = true
	var where := body.global_position
	if remaining > 0.01:   # beer, not a last drop
		DrinkTalk.remark(app, "spill", where, 1.2)
	var ignore: Array[RID] = [body.get_rid()]
	if holder_now != null and not jagged:
		_break_pending = true
		_smash_into_neck.call_deferred(holder_now, where, remaining, ignore)
		return true
	if remaining > 0.0:   # however little: Water.splash writes down what is too little to see
		_do_splash.call_deferred(where, remaining, ignore)
	return false   # Carried.shatter() bursts the rest of the glass


func _do_splash(where: Vector3, litres: float, ignore: Array[RID]) -> void:
	if is_inside_tree():
		Water.splash(get_world_3d(), get_tree().current_scene, where, litres, Water.AMBER, ignore)


func _smash_into_neck(hand: XRController3D, where: Vector3, remaining: float, ignore: Array[RID]) -> void:
	if not _break_pending or jagged or carried.broken:
		return
	_break_pending = false
	jagged = true
	sealed = false
	Sounds.play("break_glass", where)
	if hand:
		Haptics.thud(hand, 0.95)
	for p in _intact_parts:
		if p == prop and prop is MeshInstance3D:
			(prop as MeshInstance3D).material_override = _invisible()
			for child in prop.get_children():
				if child is MeshInstance3D and String(child.name).begins_with("Ink"):
					child.visible = false
		else:
			p.visible = false
	_cap_mesh.visible = false
	_jagged_root.visible = true
	for shape in _intact_shapes:
		shape.disabled = true
	_neck_shape.disabled = false
	carried.box = AABB(Vector3(-0.025, 0.005, -0.025), Vector3(0.05, 0.10, 0.05))
	body.mass = NECK_MASS
	body.set_meta("sharp", true)
	var bottom_box := AABB(Vector3(-0.034, -0.105, -0.034), Vector3(0.068, 0.11, 0.068))
	if is_instance_valid(_bottom_shards):
		_bottom_shards.queue_free()
	_bottom_shards = Shards.burst(body.get_parent(), body.global_transform, bottom_box, GLASS_COLOUR, carried._moving)
	if remaining > 0.0:   # however little: Water.splash writes down what is too little to see
		Water.splash(get_world_3d(), get_tree().current_scene, where, remaining, Water.AMBER, ignore)


func tidy() -> void:
	_end_pinch()
	_break_pending = false
	jagged = false
	sealed = true
	if body:
		body.remove_meta("sharp")
	for shape in _intact_shapes:
		shape.disabled = false
	_neck_shape.disabled = true
	carried.box = _intact_box
	if prop is MeshInstance3D:
		(prop as MeshInstance3D).material_override = _glass
		for child in prop.get_children():
			if child is MeshInstance3D and String(child.name).begins_with("Ink"):
				child.visible = app.house.ink_nodes.is_empty() or app.house.ink_nodes[0].visible
	for p in _intact_parts:
		p.visible = true
	_cap_mesh.visible = true
	_jagged_root.visible = false
	if is_instance_valid(_loose_cap):
		_loose_cap.queue_free()
		_loose_cap = null
	if is_instance_valid(_bottom_shards):
		_bottom_shards.queue_free()
		_bottom_shards = null
	vessel.water = CAPACITY
	vessel.set_liquid(Water.AMBER)
	vessel.sealed = true
	_drink.fill(Vector3.UP, 1.0, vessel.liquid, 0.0)
	_update_mass()
	set_process(false)


# Smooth lathed stubby beer bottle mesh (21 cm tall, 6.6 cm across), centred at (0, 0, 0) from y = -0.105 to +0.105.
static func _bottle_body_mesh() -> ArrayMesh:
	var profile := [
		Vector2(0.000, -0.105),
		Vector2(0.031, -0.105),
		Vector2(0.033, -0.098),
		Vector2(0.033,  0.005),
		Vector2(0.029,  0.025),
		Vector2(0.017,  0.050),
		Vector2(0.014,  0.096),
		Vector2(0.016,  0.101),
		Vector2(0.013,  0.105),
		Vector2(0.000,  0.105),
	]
	return _lathe(profile, 14)


static func _lathe(profile: Array, segments: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in profile.size() - 1:
		var r0: float = profile[j].x
		var y0: float = profile[j].y
		var r1: float = profile[j + 1].x
		var y1: float = profile[j + 1].y
		for i in segments:
			var a0 := TAU * float(i) / float(segments)
			var a1 := TAU * float(i + 1) / float(segments)
			var p00 := Vector3(cos(a0) * r0, y0, sin(a0) * r0)
			var p10 := Vector3(cos(a1) * r0, y0, sin(a1) * r0)
			var p01 := Vector3(cos(a0) * r1, y1, sin(a0) * r1)
			var p11 := Vector3(cos(a1) * r1, y1, sin(a1) * r1)
			# Godot draws clockwise faces. The glass must face outwards so
			# the ink hull only shows around the edge of the amber bottle.
			if r0 > 0.0001:
				st.add_vertex(p00)
				st.add_vertex(p10)
				st.add_vertex(p01)
			if r1 > 0.0001:
				st.add_vertex(p10)
				st.add_vertex(p11)
				st.add_vertex(p01)
	st.generate_normals()
	return st.commit()


static func game_label() -> Texture2D:
	if not FileAccess.file_exists(GAME_LABEL):
		return null
	var image := Image.new()
	if image.load_png_from_buffer(FileAccess.get_file_as_bytes(GAME_LABEL)) != OK:
		return null
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func label_material(print_texture: Texture2D) -> StandardMaterial3D:
	# CylinderMesh reserves the lower half of the UVs for its end caps. Repeat
	# the game print on both sides, with the seams facing along the shelf.
	var m := _flat(Color.WHITE)
	m.uv1_scale = Vector3(2, 2, 1)
	for path in [Media.quest_dir() + "bottle_label.png", "user://bottle_label.png"]:
		if FileAccess.file_exists(path):
			var img := Image.load_from_file(path)
			if img and not img.is_empty():
				img.generate_mipmaps()
				m.uv1_scale.x = 1.0  # A player's own image wraps once.
				m.albedo_texture = ImageTexture.create_from_image(img)
				return m
	m.albedo_texture = print_texture
	return m if print_texture else _flat(LABEL_CREAM)


static func _flat(colour: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = 1.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return m


static func _invisible() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.99
	m.albedo_color = Color(0, 0, 0, 0)
	return m
