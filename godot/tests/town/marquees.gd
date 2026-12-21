extends Node
## Run in the PC town at 72 Hz. Use the player's controllers and the real hand
## selector, including when two hands reach for the same letter.
const Board := preload("res://town/lots/marquee.gd")
var _town: Node
var _rig: Player
var _down := {}
var _failed := 0
var _count := 0


func _check(ok: bool, label: String) -> void:
	_count += 1
	if not ok:
		_failed += 1
		print("MARQUEE FAIL ", label)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _hold(hand: XRController3D, at: Vector3) -> void:
	hand.global_transform = Transform3D(Basis.IDENTITY, at)
	await _frames(4)
	_down[hand] = true
	await _frames(7)


func _let_go(hand: XRController3D) -> void:
	_down[hand] = false
	await _frames(8)
	hand.position.y = .24


func _swing(board: Board, hand: XRController3D, raising: bool) -> void:
	var pin := Vector3(0, Board.Case.TOP, Board.Case.PANE)
	var bar := Vector3(0, .756, .267) - pin
	var start := board.lid.angle()
	var finish := deg_to_rad(84.) if raising else 0.
	await _hold(hand, board.to_global(pin + bar.rotated(Vector3.LEFT, start)))
	_check(board.lid.holder == hand, board.name + " take the lift bar")
	for i in 52:
		var a := lerpf(start, finish, smoothstep(0., 51., i))
		hand.global_position = board.to_global(pin + bar.rotated(Vector3.LEFT, a))
		await _frames(1)
	await _frames(14)
	await _let_go(hand)
	await _frames(12)
	print(board.name, " lift angle ", rad_to_deg(board.lid.angle()))
	_check(board.lid.body.freeze, "glass stays put after release")
	_check(absf(board.lid.angle() - (board.lid.high if raising else 0.)) < .01, "hinge stop")


func _pick(board: Board, hand: XRController3D, index: int) -> void:
	await _hold(hand, board.to_global(board.socket(index) + Vector3.BACK * .027))
	var piece := _town.grabber.held(hand) as Carried
	_check(piece != null and piece.get_meta("origin_slot") == index, "lift " + str(index))
	if piece:
		for i in 21:
			hand.global_position.z += .018
			await _frames(1)
		await _frames(12)


func _press(board: Board, hand: XRController3D, index: int) -> void:
	var target := board.to_global(board.socket(index) + Vector3.BACK * .05)
	var start := hand.global_position
	for i in 32:
		hand.global_position = start.lerp(target + Vector3.BACK * .17, (i+1.) / 32.)
		await _frames(1)
	for i in 12:
		hand.global_position.z -= .17 / 12.
		await _frames(1)
	await _frames(12)
	await _let_go(hand)


func _proof(board: Board) -> void:
	for ch: String in Board.TYPE:
		var mesh: Mesh = board._moulds[ch][0]
		var front := 0.
		var faces := mesh.get_faces()
		for i in range(0, faces.size(), 3):
			front += maxf(0., (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i]).z) * .5
		_check(front > .002 and mesh.get_aabb().size.z > .04, ch + " has a face and pegs")
	for key: String in board._messages:
		board.post(key)
		for row in 3:
			_check(board.read_row(row) == board._messages[key][row], key + " fits in row " + str(row))
		for i in Board.COUNT:
			var ch: String = board._edits[key][i]
			var glyph := board._mounted[i]
			_check(not glyph.visible if ch == " " else glyph.visible and glyph.mesh == board._moulds[ch][0],
					key + " printed slot " + str(i))
	board.post("summer")


func _try_case(board: Board, hand: XRController3D, other: XRController3D) -> void:
	_proof(board)
	_rig.spawn(board.to_global(Vector3(0, 0, 1.49)), 0.)
	await _frames(12)
	var original: String = board._edits.summer
	var first := original.findn("P") if board.name == "School marquee" else original.findn("B")
	var shape := board.lid.body.get_child(0) as CollisionShape3D
	_check(shape.shape.size.x > 3 and shape.shape.size.y > 1.1, "solid pane")
	for x: float in [-1.3, 0., 1.3]:
		var ray := PhysicsRayQueryParameters3D.create(board.to_global(Vector3(x, 1.35, 4.9)),
				board.to_global(Vector3(x, 1.35, .04)),
				Layers.WORLD | Layers.FURNITURE | Layers.HAND_WORLD | Layers.HINGED)
		var hit := board.get_world_3d().direct_space_state.intersect_ray(ray)
		_check(hit.get("collider") == board.lid.body, "unobstructed view of the sign from the sidewalk")
	await _hold(hand, board.to_global(board.socket(first)))
	_check(not _town.grabber.held(hand) is Carried and board._mounted[first].visible,
			"cannot take a letter through glass")
	await _let_go(hand)
	await _swing(board, hand, true)
	if board.lid.angle() < Board.CLEAR:
		return
	_rig.spawn(board.to_global(Vector3(0, 0, 5.)), 0.)
	await _frames(10)
	_check(not board._sockets.can_process(), "open case sleeps when unattended")
	_rig.spawn(board.to_global(Vector3(0, 0, 1.49)), 0.)
	await _frames(10)
	_check(board._sockets.can_process(), "return to an open case")
	await _pick(board, hand, 5)
	_town.seasons.choose("blizzard")
	_check(board._mounted[5].visible, "a letter in hand leaves no hole in a new message")
	await _press(board, hand, 6)
	_check(board.read_row(0) == board._messages.blizzard[0], "a press from the old message cancels")
	_town.seasons.choose("clear")
	_check(board._mounted[5].visible and board._edits.summer == original, "original letter back")
	await _pick(board, hand, first)
	_check(not board._mounted[first].visible, "empty slot while in hand")
	await _hold(other, board.to_global(board.socket(first)))
	_check(_town.grabber.held(other) == null, "one letter cannot be lifted twice")
	await _let_go(other)
	await _press(board, hand, first + 1)
	var swapped: String = board._edits.summer
	_check(swapped[first] == original[first + 1] and swapped[first + 1] == original[first], "swap occupied slots")
	await _pick(board, other, first + 1)
	await _press(board, other, Board.COUNT + 6)
	_check(not board._mounted[first + 1].visible, "return a letter to the bin")
	await _pick(board, other, Board.COUNT + Board.TYPE.find("3"))
	await _press(board, other, first + 1)
	_check(board._edits.summer[first + 1] == "3", "set a spare 3")
	await _pick(board, hand, first)
	var type := _town.grabber.held(hand) as Carried
	await _hold(other, hand.global_position)
	_check(type != null and _town.grabber.held(other) == type and _town.grabber.held(hand) == null,
			"the same letter passes to the other hand")
	await _let_go(hand)
	other.global_position.z += .25
	await _frames(14)
	await _let_go(other)
	_check(board._mounted[first].visible, "missed press returns to its slot")
	await _swing(board, other, false)
	_check(_town.grabber.holding.is_empty() and not board._sockets.can_process(), "grips sleep behind glass")
	var changed: String = board._edits.summer
	_town.seasons.choose("blizzard")
	_check(board.message == "blizzard", "forecast loads another message")
	_town.seasons.begin_film(true)
	_check(board._edits[board.message] == changed, "original season remembers edits")
	_town.seasons.end_film()
	_check(board.message == "blizzard", "film ended")
	_town.seasons.choose("clear")
	_check(board._edits.summer == changed, "spelling survives forecast")
	_town.tidy()
	_check(board._edits.summer == original and board.lid.angle() < .01, "tidy restores spelling and glass")


func _mouse(pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	_town.travel._input(event)


# Also try the flat game's actual mouse ray. A handle that only works with
# tracked hands could be behind the first surface the mouse meets.
func _desktop(board: Board) -> void:
	var eye := _rig.head
	_rig.spawn(board.to_global(Vector3(0, 0, .822)), 0.)
	await _frames(15)
	eye.look_at(board.to_global(Vector3(0, 1.39, .16)))
	_mouse(true)
	await _frames(12)
	_check(_town.grabber.held(_rig.right) == board.lid, "mouse takes glass")
	for i in 40:
		eye.look_at(board.to_global(Vector3(0, 1.39 + i*.031, .16)))
		await _frames(1)
	await _frames(14)
	_mouse(false)
	await _frames(13)
	_check(board.lid.angle() > Board.CLEAR, "mouse lifts glass")
	var source := Board.COLS + 9
	var before: String = board._edits.summer
	_check(before[source] != " " and before[source] != before[source + 1], "mouse starts over type")
	eye.look_at(board.to_global(board.socket(source)))
	_mouse(true)
	await _frames(16)
	var piece := _town.grabber.held(_rig.right) as Carried
	_check(piece != null and piece.get_meta("origin_slot") == source, "mouse can lift type")
	for i in 27:
		eye.look_at(board.to_global(board.socket(source).lerp(board.socket(source + 1), i/26.)))
		await _frames(1)
	await _frames(12)
	_mouse(false)
	await _frames(13)
	_check(board._edits.summer[source+1] == before[source] and board._edits.summer[source] == before[source+1],
			"mouse swaps two letters")
	# The mouse has a short reach from directly under the open pane.
	eye.look_at(board.to_global(Vector3(0, 1.952, .55)))
	_mouse(true)
	await _frames(9)
	_check(_town.grabber.held(_rig.right) == board.lid, "mouse catches the raised pane")
	for i in 67:
		eye.look_at(board.to_global(Vector3(0, 1.952 - .019*i, .55)))
		await _frames(1)
	_mouse(false)
	await _frames(96)
	_check(board.lid.body.freeze and board.lid.angle() < .01 and not board._sockets.can_process(),
			"glass latches after pulling down with the mouse")
	_town.tidy()


func _desktop_seat() -> void:
	var church: Node3D = _town.get_node("Entrances/row-03")
	_rig.spawn(church.to_global(Vector3(.76,.078,-4.795)), 0.)
	await _frames(18)
	_rig.head.look_at(church.to_global(Vector3(1.272,1.029,-4.795)))
	_mouse(true)
	await _frames(14)
	_mouse(false)
	await _frames(45)
	_check(_rig.seated, "mouse can reach a pew from the aisle")
	_rig.stand()
	await _frames(65)
	_check(not _rig.seated, "mouse player back on foot")


func _sanctuary() -> void:
	var church: Node3D = _town.get_node("Entrances/row-03")
	var site: int = _town.index["row-03"]
	var block: String = _town.grid.block_of(site)
	_town.seasons.choose("night")
	await _frames(8)
	var lamps: Array[OmniLight3D] = []
	for pair in _town.accents._groups[block].items:
		var light := pair[0] as OmniLight3D
		if light and absf(light.position.x - church.global_position.x) < 7.:
			lamps.append(light)
	_check(lamps.size() >= 5, "porch, sign and sanctuary lights")
	for power in [true, false, true]:
		_town.grid.set_power(block, power)
		for lamp in lamps:
			_check(lamp.visible == power, "church lighting follows the power district")
	_town.seasons.choose("clear")
	var seats := church.get_node("Pews")
	_check(seats.get_child_count() == 14 and not seats.can_process(), "pews sleep outside church")
	for side: int in [-1, 1]:
		var hand := _rig.left if side < 0 else _rig.right
		var aisle := church.to_global(Vector3(side*.67,.078,-4.795))
		_rig.spawn(aisle, 0.)
		await _frames(15)
		_check(seats.can_process(), "pews wake in nave")
		await _hold(hand, church.to_global(Vector3(side * 1.62,.65,-4.795)))
		await _let_go(hand)
		await _frames(50)
		_check(_rig.seated and absf(_rig.head.global_position.y - church.global_position.y - 1.332) < .04,
				"sit on cushion")
		_rig.stand()
		await _frames(65)
		_check(not _rig.seated and _rig.body.global_position.distance_to(aisle) < .12, "stand in aisle")


func run(app: Node) -> void:
	_town = app
	_rig = app.player
	var saved: Callable = app.grabber.squeeze
	app.grabber.squeeze = func(c: XRController3D, _threshold: float) -> bool: return _down.get(c, false)
	app.seasons.choose("clear")
	await _frames(12)
	await _try_case(app.storefronts.boards.school, _rig.right, _rig.left)
	await _try_case(app.storefronts.boards["row-03"], _rig.left, _rig.right)
	await _sanctuary()
	app.grabber.squeeze = saved
	if DisplayServer.get_name() == "headless":
		await _desktop(app.storefronts.boards.school)
		await _desktop_seat()
	print("MARQUEES ", "PASS" if not _failed else "FAIL", " checks=", _count, " failures=", _failed)
	if _failed:
		get_tree().quit(1)
		await get_tree().create_timer(60.).timeout
