extends Node3D
## Press-in letters live at fixed pitches. Only the two letters that can be in
## hands need loose physics bodies. All the other pieces share a set of moulds.
const Batch := preload("res://town/exteriors/batch.gd")
const Notices := preload("res://town/lots/notices.gd")
const Case := preload("res://town/lots/sign_case.gd")
const TYPE := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
const COLS := 17
const COUNT := 3 * COLS
const PITCH := .178
const ROWS := [1.68, 1.32, 1.02]
const RACK := .806
const SPACING := .084
const FRONT := .066
const CLEAR := deg_to_rad(72.)

var lid := Hinge.new()
var message := ""
var _messages: Dictionary
var _edits := {}
var _sockets := Node3D.new()
var _mounted: Array[MeshInstance3D] = []
var _moulds: Dictionary
var _loose: Array[Carried] = []
var _near := false
var _grabber: HandGrabber


# A fixed grip on the front of a letter, or on one of the little labelled bins.
# A narrow I and a wide W need the same target. Distance still breaks ties.
class Socket extends Holdable:
	var half := Vector3(.041, .065, .012)

	func _reach_box() -> AABB:
		return AABB(-half, half * 2.)

	func reach(point: Vector3) -> float:
		var p := part.to_local(point)
		return p.distance_to(p.clamp(-half, half))


static func install(town: Node) -> void:
	var moulds := typecase(town.shells.paint)
	for id: String in ["school", "row-03"]:
		var church := id == "row-03"
		var board = new()
		board.name = "Church marquee" if church else "School marquee"
		var offset := Vector3(4.65, 0, 2.85) if church else Vector3(-5.75, 0, 3.52)
		board.position = town.lots[town.index[id]].entry + offset
		town.storefronts.add_child(board)
		board.setup(church, town.shells.paint, town.shells.lights.glazing, moulds, town.grabber)
		town.storefronts.boards[id] = board
		town.house.tidying.connect(board.tidy)


static func typecase(paint: Material) -> Dictionary:
	var letters := {}
	for letter: String in TYPE:
		var text := TextMesh.new()
		text.font = ThemeDB.fallback_font
		text.font_size = 64
		text.curve_step = 1.5
		text.depth = .04
		text.text = letter
		var box := text.get_aabb()
		var size := Vector3(minf(.145 / box.size.x, .183 / box.size.y),
				.204 / box.size.y, .024 / box.size.z)
		var shape := Batch.new()
		var faces := text.get_faces()
		var center := box.get_center()
		for i in range(0, faces.size(), 3):
			var a := (faces[i] - center) * size
			var b := (faces[i + 2] - center) * size
			var c := (faces[i + 1] - center) * size
			var face := (b - a).cross(c - a).z > 0.
			shape.face(a, b, c, Color("fffdf3") if face else Color("b2bdcb"))
		# Pegs catch in the slots behind the face. Put them on actual strokes,
		# even on an I, a diagonal or the two open sides of a C.
		for y: float in [-.06, .06]:
			var x := _pin(faces, center, size, y)
			shape.box(Vector3(x, y, -.022), Vector3(.011, .006, .024), Color("b2bdcb"))
		var mesh := shape.mesh_with(paint)
		letters[letter] = [mesh, mesh.create_convex_shape(true, false)]
	return letters


# The first two intersections with the front outline bound a solid stroke.
static func _pin(faces: PackedVector3Array, center: Vector3, size: Vector3, y: float) -> float:
	var crossings: Array[float] = []
	for i in range(0, faces.size(), 3):
		if faces[i].z == faces[i + 1].z and faces[i].z == faces[i + 2].z:
			continue
		for j in 3:
			var a := (faces[i + j] - center) * size
			var b := (faces[i + (j + 1) % 3] - center) * size
			if a.z > 0 and b.z > 0 and (a.y <= y) != (b.y <= y):
				crossings.append(lerpf(a.x, b.x, inverse_lerp(a.y, b.y, y)))
	crossings.sort()
	return (crossings[0] + crossings[1]) * .5 if crossings.size() >= 2 else 0.


func setup(church: bool, paint: Material, glass: Material, moulds: Dictionary,
		grabber: HandGrabber) -> void:
	_grabber = grabber
	_moulds = moulds
	_messages = Notices.CHURCH if church else Notices.SCHOOL
	Case.new().build(self, lid, church, paint, glass)
	_sockets.name = "Letter grips"
	add_child(_sockets)
	_sockets.process_mode = PROCESS_MODE_DISABLED
	lid.opened.connect(func():
		if _near:
			_sockets.process_mode = PROCESS_MODE_INHERIT)
	lid.shut.connect(func(): _sockets.process_mode = PROCESS_MODE_DISABLED)
	# Leaving the case open should not keep 87 grips on the hand's search list.
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = preload("res://town/fronts/swing.gd").EYE
	var shape := CollisionShape3D.new()
	var reach := BoxShape3D.new()
	reach.size = Vector3(7., 4., 3.8)
	shape.position = Vector3(0., 1.5, 1.4)
	shape.shape = reach
	area.add_child(shape)
	area.area_entered.connect(_visit.bind(true))
	area.area_exited.connect(_visit.bind(false))
	add_child(area)
	var labels := Batch.new()
	for i in COUNT + TYPE.length():
		var spare := i >= COUNT
		var point := socket(i)
		var at := Node3D.new()
		if spare:
			labels.lettering(TYPE[i - COUNT], point + Vector3.BACK * .02, .056, .075, Color("ffedc5"))
		else:
			var glyph := MeshInstance3D.new()
			glyph.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			glyph.visibility_range_end = 65.
			glyph.position = point
			add_child(glyph)
			_mounted.append(glyph)
		at.position = point
		_sockets.add_child(at)
		var grip := Socket.new()
		if spare:
			grip.half = Vector3(.018, .031, .012)
		grip.within = .078
		grip.priority = 1
		grip.locks_hand = false
		grip.allowed = _available.bind(i)
		grip.taken.connect(_lift.bind(i))
		at.add_child(grip)
	labels.bake(self, "Spare type", paint, 14)
	for i in 2:
		var piece := MeshInstance3D.new()
		piece.name = "Press letter " + str(i)
		piece.mesh = _moulds["H"][0]
		piece.hide()
		add_child(piece)
		var carried := Carried.make(piece, self, {"material": "plastic", "mass": .044})
		carried.released.connect(_put.bind(carried))
		_park(carried)
		_loose.append(carried)
	post("summer")


func _visit(_eye: Area3D, near: bool) -> void:
	_near = near
	_sockets.process_mode = PROCESS_MODE_INHERIT if near and lid.angle() > lid.shut_within else PROCESS_MODE_DISABLED


func socket(i: int) -> Vector3:
	if i >= COUNT:
		return Vector3((i - COUNT - (TYPE.length() - 1) * .5) * SPACING, RACK, FRONT)
	return Vector3((i % COLS - 8) * PITCH, ROWS[i / COLS], FRONT)


func post(key: String) -> void:
	if key == message:
		return
	message = key
	if not _edits.has(key):
		var cells := ""
		for line: String in _messages[key]:
			assert(line.length() <= COLS)
			cells += (" ".repeat((COLS - line.length()) / 2) + line).rpad(COLS)
		_edits[key] = cells
	for i in COUNT:
		_display(i)


func read_row(row: int) -> String:
	return _edits[message].substr(row * COLS, COLS).strip_edges()


func _in_hand(i: int) -> bool:
	for piece in _loose:
		if piece.enabled and piece.get_meta("edition") == message and piece.get_meta("origin_slot") == i:
			return true
	return false


func _display(i: int) -> void:
	var letter: String = _edits[message][i]
	if letter != " " and not _in_hand(i):
		_mounted[i].mesh = _moulds[letter][0]
		_mounted[i].show()
	else:
		_mounted[i].hide()


func _available(hand: XRController3D, i: int) -> bool:
	return lid.angle() >= CLEAR and to_local(hand.global_position).z > -.01 and (
			i >= COUNT or _mounted[i].visible)


func _lift(hand: XRController3D, i: int) -> void:
	var spare := i >= COUNT
	var ch: String = TYPE[i - COUNT] if spare else _edits[message][i]
	for piece: Carried in _loose:
		if piece.enabled:
			continue
		if not spare:
			_mounted[i].hide()
		piece.set_meta("origin_slot", i)
		piece.set_meta("edition", message)
		piece.set_meta("letter", ch)
		piece.looks.mesh = _moulds[ch][0]
		piece.box = piece.looks.mesh.get_aabb()
		var collider := piece.body.get_child(0) as CollisionShape3D
		collider.shape = _moulds[ch][1]
		collider.disabled = false
		piece.body.position = socket(i) + (Vector3.BACK * .056 if spare else Vector3.ZERO)
		piece.body.collision_layer = Layers.ITEMS
		piece.looks.show()
		piece.enabled = true
		_grabber.take(hand, piece)
		return


func _park(piece: Carried) -> void:
	piece.enabled = false
	piece.looks.hide()
	piece.body.collision_layer = 0
	(piece.body.get_child(0) as CollisionShape3D).disabled = true
	piece.tidy()


func _put(hand: XRController3D, piece: Carried) -> void:
	var source: int = piece.get_meta("origin_slot")
	var ch: String = piece.get_meta("letter")
	var p := to_local(piece.body.global_position)
	_park(piece)
	# A miss cancels the move. A second hand can also lower the glass or
	# change the forecast mid-grip. Neither should eat or duplicate a letter.
	if message == piece.get_meta("edition") and lid.angle() >= CLEAR and p.z > 0. and p.z < .25:
		var col := roundi(p.x / PITCH) + 8
		if col >= 0 and col < COLS:
			for row in ROWS.size():
				if absf(p.y - ROWS[row]) > .144:
					continue
				var target := row * COLS + col
				if not _in_hand(target):
					if source < COUNT:
						_edits[message][source] = _edits[message][target]
					_edits[message][target] = ch
					_display(target)
					Haptics.clack(hand, .22)
				break
		if source < COUNT and absf(p.y - RACK) < .094 and absf(p.x) < 1.54:
			_edits[message][source] = " "
			Haptics.clack(hand, .15)
	if source < COUNT:
		_display(source)


func tidy() -> void:
	_sockets.process_mode = PROCESS_MODE_DISABLED
	_edits.clear()
	var current := message
	message = ""
	post(current)
