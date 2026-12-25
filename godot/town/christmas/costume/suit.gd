## A temporary costume over the town player's existing gestures. The mirrors
## still own projection, head tracking, the live fingers and mitten swaps.
extends Node3D

const Tailor := preload("res://town/christmas/costume/tailor.gd")
const Arms := preload("res://town/christmas/costume/sleeves.gd")
const SCULPT := "homer_studio.glb"
const ARTIST_MODEL := "28747276e0cb44a49ca6b1e6a8246d53"

var has_sculpt := false
var _costume: Array[Node3D] = []
var _originals := {}
var _wearing := false


func setup(app: Node, trunk: Node3D = null) -> void:
	if not _costume.is_empty():
		return
	var face := _head()
	has_sculpt = face != null
	var hat := Tailor.new().hat(has_sculpt)
	var beard := Tailor.new().beard(has_sculpt)
	var coat := Tailor.new().coat()
	var cuff := Tailor.new().cuff()
	var sleeve: Array[ArrayMesh] = [Tailor.new().sleeve(false), Tailor.new().sleeve(true)]
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.next_pass = app.player.hand_ink
	var live := Arms.new()
	live.head = app.head
	live.trunk = trunk
	live.collar = -.061 if face else 0.
	live.name = "Santa sleeves"
	live.hide()
	app.player.add_child(live)
	_costume.append(live)
	for hand: XRController3D in app.player.hands:
		var seen := Hands.collision_hand(hand)
		if seen:
			var rim := _piece(seen, "Santa cuff", cuff, paint)
			var side := -1 if Hands.side(hand) == "left" else 1
			rim.position.x = side * .009
			live.add_arm(rim, side, sleeve, paint)
	# Called once at load. No scene searches or file reads when changing clothes.
	for mirror: Node in get_tree().get_nodes_in_group("mirrors"):
		if not mirror.glass_mesh or mirror.app != app:
			continue
		var head: Node3D = mirror._refl_head
		var body: Node3D = mirror._refl_torso
		for item: Node3D in body.get_children():
			_originals[item] = item.visible
		for item: Node3D in head.get_children():
			if has_sculpt or item.name == "Hair":
				_originals[item] = item.visible
		# Give the mirror a painted surface so it can cache the same
		# sRGB vertex colours and outline for every piece of this suit.
		var cap := _piece(head, "Santa hat", hat, paint)
		var dye: ShaderMaterial = mirror._surface_mat(cap, 0, true)
		cap.material_override = dye
		cap.ignore_occlusion_culling = true
		var skin: ShaderMaterial
		if face:
			skin = mirror._make_refl_mat(Color.WHITE, false, null, 2)
			skin.next_pass = dye.next_pass
			_piece(head, "Santa face", face, skin)
		var whiskers := _piece(head, "Santa beard", beard, dye)
		var jacket := _piece(body, "Santa coat", coat, dye)
		jacket.position.y = live.collar
		var arms := Arms.new()
		arms.live = live
		arms.jacket = jacket
		arms.beard = whiskers
		arms.cap = cap
		arms.skin = skin
		arms.position = jacket.position
		arms.name = "Santa sleeves"
		arms.hide()
		body.add_child(arms)
		_costume.append(arms)
		for pair: Dictionary in mirror._refl_hands:
			var seen := Hands.collision_hand(pair.controller)
			if not seen:
				continue
			var wrist := _piece(pair.reflection, "Santa cuff", cuff, dye)
			wrist.transform = pair.source.global_transform.affine_inverse() * seen.get_node("Santa cuff").global_transform
			arms.add_arm(wrist, -1 if Hands.side(pair.controller) == "left" else 1, sleeve, dye)


func _piece(parent: Node3D, label: String, mesh: Mesh, paint: Material) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name = label
	item.mesh = mesh
	item.material_override = paint
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	item.ignore_occlusion_culling = paint is ShaderMaterial
	item.set_meta("no_ink", true)
	item.hide()
	parent.add_child(item)
	_costume.append(item)
	return item


func wear(enabled: bool) -> void:
	if enabled == _wearing:
		return
	_wearing = enabled
	for item: Node3D in _originals:
		if is_instance_valid(item):
			item.visible = not enabled and _originals[item]
	for item in _costume:
		if is_instance_valid(item):
			item.visible = enabled


func _exit_tree() -> void:
	wear(false)
	for item in _costume:
		if is_instance_valid(item):
			item.queue_free()


# Optional local Character Studio fitting mesh by johnlabrada3D (CC BY 4.0).
# Select only the painted head. There must never be a second pair of fixed hands.
static func _head() -> Mesh:
	var path := Media.folder("models").path_join(SCULPT)
	if not FileAccess.file_exists(path) and OS.has_feature("editor") and "--media" not in OS.get_cmdline_user_args():
		path = ProjectSettings.globalize_path("res://").path_join("../media/models").path_join(SCULPT).simplify_path()
	if not FileAccess.file_exists(path):
		return null
	var state := GLTFState.new()
	if GLTFDocument.new().append_from_file(path, state) != OK:
		return null
	var credit: String = state.json.get("asset", {}).get("copyright", "")
	if not ARTIST_MODEL in credit or state.get_meshes().size() != 1:
		return null
	var model: ImporterMesh = state.get_meshes()[0].mesh
	if not model or model.get_surface_count() != 1:
		return null
	var data := model.get_surface_arrays(0)
	if data.size() != Mesh.ARRAY_MAX or data[Mesh.ARRAY_VERTEX] == null or data[Mesh.ARRAY_COLOR] == null \
			or data[Mesh.ARRAY_NORMAL] == null or data[Mesh.ARRAY_INDEX] == null:
		return null
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var paint: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var triangles: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	if paint.size() != points.size() or normals.size() != points.size() or triangles.size() % 3:
		return null
	var remap := PackedInt32Array()
	remap.resize(points.size())
	remap.fill(-1)
	var out := Tailor.new()
	var eyes := PackedVector2Array()
	# In this 1.83 m study the eyes are at 1.55 m. Reverse its +Z front and
	# keep even the nose behind the tracked eyes when leaning up to the glass.
	for i in points.size():
		if points[i].y < 1.28:
			continue
		remap[i] = out._points.size()
		var p := points[i] * Vector3(-1,1,-1)
		out._points.append((p + Vector3(0,-1.55,.277)) * .74 + Vector3(0,.008,-.075))
		out._normals.append(normals[i] * Vector3(-1,1,-1))
		var colour := paint[i].linear_to_srgb()
		# Ink the underside of the lip. The mirror projection has no directional light.
		if p.y > 1.335 and p.y < 1.37 and p.z < -.168 and absf(p.x) < .091:
			colour = colour.darkened(.92 * smoothstep(.48, .88, -normals[i].y))
		out._colors.append(colour)
		# The supplied head paints the pupils directly onto the white sclera.
		# Mark that continuous surface so its gaze can move without a second mesh.
		var at: Vector3 = out._points[-1]
		var grey := absf(colour.r-colour.b) < .15 and absf(colour.g-colour.b) < .15
		var eye := grey and absf(at.x) < .105 and at.y > -.036 and at.y < .071 and at.z < .063
		eyes.append(Vector2.RIGHT if eye else Vector2.ZERO)
	for i in range(0, triangles.size(), 3):
		var a := remap[triangles[i]]
		var b := remap[triangles[i + 1]]
		var c := remap[triangles[i + 2]]
		if a >= 0 and b >= 0 and c >= 0:
			out._indices.append(a)
			out._indices.append(b)
			out._indices.append(c)
	if out._indices.is_empty():
		return null
	var arrays := out._finish().surface_get_arrays(0)
	arrays[Mesh.ARRAY_TEX_UV] = eyes
	var face := ArrayMesh.new()
	face.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	face.set_meta("credit", credit + " Fitted to the moving mirror costume.")
	return face
