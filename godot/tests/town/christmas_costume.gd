## Run the house with --pc-detail --run-shot-script res://tests/town/christmas_costume.gd
## Add --media <empty folder> to check the regular avatar or --costume-shots <file prefix> for pictures.
extends Node

const SUIT := "res://town/christmas/costume/suit.gd"
var _failures := 0


func run(app: Node) -> void:
	if not ResourceLoader.exists(SUIT):
		_check(false, "the Santa suit is installed")
		get_tree().quit(1)
		return
	var suit: Node = load(SUIT).new()
	app.add_child(suit)
	var mirrors := get_tree().get_nodes_in_group("mirrors").filter(func(m: Node) -> bool: return m.glass_mesh != null)
	_check(not mirrors.is_empty(), "the player can check the outfit in a real mirror")
	suit.setup(app)
	suit.setup(app)
	var face := Media.folder("models").path_join("homer_studio.glb")
	var sculpt := FileAccess.file_exists(face) or (OS.has_feature("editor") and "--media" not in OS.get_cmdline_user_args()
			and FileAccess.file_exists(ProjectSettings.globalize_path("res://").path_join("../media/models/homer_studio.glb")))
	_check(suit.has_sculpt == sculpt, "use the private painted sculpt only when available")
	_check(not suit.is_processing(), "a packed suit sleeps")
	for mirror: Node in mirrors:
		_check(mirror._refl_head.get_node("Face").visible, "preserve the original face before accepting")
	suit.wear(true)
	suit.wear(true)
	for hand: XRController3D in app.player.hands:
		var cuff := Hands.collision_hand(hand).get_node_or_null("Santa cuff") as MeshInstance3D
		_check(cuff != null and cuff.visible and cuff.mesh != null, "fit one cuff on the visible " + Hands.side(hand) + " hand")
		_check(cuff != null and cuff.get_aabb().position.z >= .045, "clear the gripping surface")
	app.player.body.enabled = false
	var head: Camera3D = app.head
	var shared_beard: Mesh
	for mirror: Node in mirrors:
		var glass: Vector3 = mirror._mirror_origin
		var normal: Vector3 = mirror._mirror_normal
		var centre := glass + normal * .79
		app.player.global_position = centre - head.position
		head.look_at(glass)
		var xf := head.global_transform
		app.player.left.global_transform = xf.translated_local(Vector3(-.28, -.29, -.39))
		app.player.right.global_transform = xf.translated_local(Vector3(.29, -.25, -.43))
		await _frames(20)
		var cap := mirror._refl_head.get_node_or_null("Santa hat") as MeshInstance3D
		var coat := mirror._refl_torso.get_node_or_null("Santa coat") as MeshInstance3D
		_check(mirror.active_reflection and cap != null and cap.is_visible_in_tree()
				and coat != null and coat.is_visible_in_tree(), "hat and coat in " + mirror._my_room_name)
		_check(mirror._refl_head.get_node("Face").visible != sculpt, "only one head")
		var beard := mirror._refl_head.get_node_or_null("Santa beard") as MeshInstance3D
		_check(beard != null and beard.is_visible_in_tree()
				and cap != null and beard.material_override == cap.material_override,
				"the beard follows the reflected head and uses the hat paint")
		if beard:
			var bounds := beard.get_aabb()
			_check(bounds.end.y < -.022 and coat != null and bounds.position.y < coat.position.y - .237,
					"keep the eyes clear and taper the beard over the collar")
			_check(beard.mesh.get_surface_count() == 1 and (not shared_beard or shared_beard == beard.mesh),
					"all mirrors share one cut of the beard")
			shared_beard = beard.mesh
		_check(mirror._refl_hands.size() == 2, "keep both live reflected hands")
		var arms := mirror._refl_torso.get_node("Santa sleeves") as Node3D
		_check(arms.is_processing(), "fit the sleeves only while seen")
		_check(cap and cap.get_blend_shape_count() == 2, "two independent directions for the hat tip")
		if mirror._my_room_name == "half-bath" and sculpt:
			var expression: ShaderMaterial = arms.skin
			var blink := 0.
			var glance := 0.
			for i in 125:
				await get_tree().process_frame
				var face_pose: Vector4 = expression.get_shader_parameter("expression")
				blink = maxf(blink, face_pose.z)
				glance = maxf(glance, face_pose.x)
			_check(blink > .72 and glance > .003, "blink and look up at the pom")
		await _shot(mirror._my_room_name)
		if mirror._my_room_name == "half-bath" and "--costume-shots" in OS.get_cmdline_user_args():
			var fov := head.fov
			head.fov = 32
			await _frames(2)
			await _shot("close")
			head.fov = fov
		head.rotate_object_local(Vector3.RIGHT, -.48)
		await _frames(3)
		_check(beard != null and beard.get_blend_shape_count() == 1 and beard.get_blend_shape_value(0) > .5,
				"a nod bends the tip away from the coat")
		if cap and cap.get_blend_shape_count() == 2:
			var first := Vector2(cap.get_blend_shape_value(0), cap.get_blend_shape_value(1))
			await _frames(7)
			var next := Vector2(cap.get_blend_shape_value(0), cap.get_blend_shape_value(1))
			_check(first.distance_to(next) > .01 and next.length() <= .861, "hat keeps swinging after the nod")
		await _shot(mirror._my_room_name + "-cuffs")
		if mirror._my_room_name == "half-bath":
			for pair: Dictionary in mirror._refl_hands:
				var glove := Hands.fingers(pair.controller).mitten
				if glove:
					var bare: MeshInstance3D = pair.source
					bare.hide()
					glove.show()
					await _frames(2)
					var seen := Hands.collision_hand(pair.controller).get_node("Santa cuff") as Node3D
					var reflected := pair.reflection.get_node("Santa cuff") as Node3D
					var target: Transform3D = mirror.reflection_transform() * seen.global_transform
					_check(pair.source == glove and reflected.global_position.distance_to(target.origin) < .005,
							"the cuff follows a mitten as well as a bare hand")
					glove.hide()
					bare.show()
		head.look_at(centre + normal)
		await _frames(22)
		_check(not mirror.active_reflection and not arms.is_processing(), "mirror rests when looking away")
	# On desktop the right palm sits on the camera's aim ray.
	var hand_cuff := Hands.collision_hand(app.player.right).get_node("Santa cuff") as Node3D
	app.player.right.global_transform = head.global_transform.translated_local(Vector3(0, 0, -.32))
	await _frames(14)
	_check(not hand_cuff.visible, "the reaching sleeve leaves the desktop aim point clear")
	var live: Node = app.player.get_node("Santa sleeves")
	# With the wrist on the player's sight line but tilted for a grip, the
	# hand, cuff and two parts of the sleeve must all remain connected.
	for direction in [-1, 1]:
		var hand: XRController3D = app.player.right if direction > 0 else app.player.left
		var cuff := Hands.collision_hand(hand).get_node("Santa cuff") as Node3D
		var part: int = live._wrists.find(cuff) * 2
		var wrist := Basis(Vector3.RIGHT, -.43)
		for i in 19:
			var centre := Vector3((i-9) * .011, 0, -.51)
			var palm := centre - wrist * Vector3(direction * .009, 0, .112)
			hand.global_transform = head.global_transform * Transform3D(wrist, palm)
			await _frames(2)
			_check(cuff.visible and live._panels[part].visible and live._panels[part+1].visible,
					"keep both sleeves on through the sight line")
	app.player.right.global_transform = head.global_transform.translated_local(Vector3(.24, -.22, -.35))
	await _frames(14)
	_check(hand_cuff.visible, "the sleeve comes back with the hand")
	suit.wear(false)
	suit.wear(false)
	for mirror: Node in mirrors:
		_check(mirror._refl_head.get_node("Face").visible and not mirror._refl_head.get_node("Santa hat").visible
				and not mirror._refl_head.get_node("Santa beard").visible
				and not mirror._refl_torso.get_node("Santa coat").visible, "restore " + mirror._my_room_name)
	for hand: XRController3D in app.player.hands:
		_check(not Hands.collision_hand(hand).get_node("Santa cuff").visible, "put the cuff away")
	suit.wear(true)
	suit.queue_free()
	await _frames(2)
	for hand: XRController3D in app.player.hands:
		_check(not Hands.collision_hand(hand).has_node("Santa cuff"), "remove the cuff on unload")
	print("COSTUME ", "PASS" if _failures == 0 else "FAIL", " sculpt=", sculpt)
	get_tree().quit(int(_failures > 0))


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures += 1
	print("COSTUME ", "PASS " if ok else "FAIL ", label)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _shot(label: String) -> void:
	var args := OS.get_cmdline_user_args()
	if "--costume-shots" in args:
		await RenderingServer.frame_post_draw
		var stem := args[args.find("--costume-shots") + 1]
		var file := stem + "-" + label + ".png"
		_check(get_viewport().get_texture().get_image().save_png(file) == OK, file)
