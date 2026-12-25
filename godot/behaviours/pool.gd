# The study supplies the bar and seating. The game owns everything on the bed.
extends Node3D

const Game := preload("res://lib/pool/game.gd")
const Table := Game.Table
const Bot := preload("res://lib/pool/opponent.gd")
const Cue := preload("res://lib/pool/cue.gd")
const Furniture := preload("res://lib/pool/furniture.gd")
const Balls := preload("res://lib/pool/balls.gd")

var prop: Node3D
var app: Node
var game := Game.new()
var table := game.table
var bot := Bot.new()
var cue := Cue.new()
var furniture := Furniture.new()
var balls := Balls.new()
var audio := preload("res://lib/pool/audio.gd").new()
var bridge := Holdable.new()
var butt := Holdable.new()
var movers: Array[Holdable] = []
var calls: Array[PushButton] = []
var selected := Game.EIGHT
var _ai_time := 0.0
var _started := false
var _confirm := false
var _busy := false
var _drag_offset := Vector2.ZERO
var _tip_rest := Vector3.ZERO
var _notice := ""
var _front := CueHand.new()
var _back := CueHand.new()


# A player can plant a palm at any angle. Ease the whole wrist onto the
# moving shaft, including its cuff. Only the grip offset gets eased back
# on release, so the real hand can move or take something else immediately.
class CueHand extends Node3D:
	const SEAT := .18
	var _from: Transform3D
	var _age := 0.
	var _real: XRController3D
	var _seen: XRToolsCollisionHand

	func _ready() -> void:
		# Finish releasing even if a jump puts the room to sleep.
		process_mode = PROCESS_MODE_PAUSABLE
		process_physics_priority = -95  # before the collision hand
		set_physics_process(false)

	func begin(hand: XRController3D) -> void:
		clear()
		var seen := Hands.collision_hand(hand)
		_from = seen.global_transform if seen else hand.global_transform
		_age = 0. if seen else SEAT
		# Use the authored bridge and shaft poses. The default squeeze
		# would close every finger around the box of the entire table.
		var wrap := Hands.fingers(hand)
		if wrap:
			wrap.open()

	func seat(anchor: Node3D, goal: Transform3D, dt: float) -> void:
		_age += dt
		anchor.global_transform = _from.interpolate_with(goal, smoothstep(0., SEAT, _age)) if _age < SEAT else goal

	func withdraw(hand: XRController3D) -> void:
		_seen = Hands.collision_hand(hand)
		if not _seen:
			return
		_real = hand
		global_transform = _seen.global_transform
		_from = hand.global_transform.affine_inverse() * global_transform
		_age = 0.
		_seen.add_target_override(self, 1)
		set_physics_process(true)

	func _physics_process(dt: float) -> void:
		_age += dt
		if _age >= SEAT or not is_instance_valid(_real) or not is_instance_valid(_seen) \
				or _seen.mode != XRToolsCollisionHand.CollisionHandMode.COLLIDE:
			clear()
			return
		global_transform = _real.global_transform * _from.interpolate_with(Transform3D.IDENTITY, smoothstep(0., SEAT, _age))

	func clear() -> void:
		if is_instance_valid(_seen):
			_seen.remove_target_override(self)
		_seen = null
		_real = null
		set_physics_process(false)

	func _exit_tree() -> void:
		clear()


func setup(the_prop: Node3D, main: Node) -> void:
	prop = the_prop
	app = main
	global_transform = prop.global_transform.translated_local(Vector3.UP * 0.069)
	add_child(furniture)
	furniture.build()
	if Settings.pc_detail:
		load("res://lib/pc_shapes/poolroom.gd").cabinet(prop)
	add_child(balls)
	balls.build(table)
	add_child(cue)
	cue.build(table, app.house.ink_material)
	add_child(audio)
	audio.build()
	table.impact.connect(audio.hit)
	furniture.pressed.connect(_button)
	_controls()
	tidy()


func _controls() -> void:
	add_child(_front)
	add_child(_back)
	# A grip on the cloth plants either hand. Only then can the other take
	# the back of the cue. The normal Grabber handles grip and trigger edges.
	bridge.part = prop
	bridge.within = 0.16
	bridge.allowed = _near_white
	bridge.taken.connect(_plant)
	bridge.released.connect(_lift)
	add_child(bridge)
	var socket := Node3D.new()
	add_child(socket)
	butt.part = socket
	butt.within = 1.13
	butt.allowed = _behind
	butt.taken.connect(_grip)
	butt.released.connect(_loosen)
	socket.add_child(butt)
	for i in 16:
		var centre := Node3D.new()
		add_child(centre)
		var mover := Holdable.new()
		mover.priority = 3
		mover.within = 0.066
		mover.taken.connect(_take_ball.bind(i))
		mover.released.connect(_put_ball)
		centre.add_child(mover)
		movers.append(mover)
	for i in 6:
		var button := PushButton.new()
		furniture.rings[i].add_child(button)
		button.build(Vector3.DOWN, 0.006)
		button.pressed.connect(_call.bind(i))
		calls.append(button)


func _call(_hand: XRController3D, i: int) -> void:
	if _busy or game.ai or game.over or game.mode != Game.EIGHT or game.target() != 8:
		return
	game.called = i
	game.event = "Called 8   •   " + Table.NAMES[i]
	_notice = ""
	_refresh()


func _point(hand: XRController3D) -> Vector2:
	var p := to_local(hand.global_transform * Hands.GRIP)
	return Vector2(p.x, p.z)


func _near_white(hand: XRController3D) -> bool:
	# Stay in reach of the stroke. A grip across the table shouldn't pull
	# the visible hand a metre away from the controller.
	return _point(hand).distance_to(table.pos[0]) <= 0.78


func _behind(hand: XRController3D) -> bool:
	var p := _point(hand)
	var at := to_local(hand.global_position)
	var behind := (cue.plant - p).dot(cue.direction)
	return hand != bridge.holder and absf(at.y) < 0.60 and behind > 0.10 and p.distance_to(cue.plant) > 0.15


func _plant(hand: XRController3D) -> void:
	_confirm = false
	_notice = ""
	selected = game.mode
	_tip_rest = hand.global_position
	cue.begin(_point(hand))
	butt.part.position = to_local(hand.global_position)
	_front.begin(hand)
	Hands.set_pose(hand, app.grabber, "Grip 5")
	_align_hands()
	_refresh()


func _grip(hand: XRController3D) -> void:
	cue.grip(_point(hand))
	_back.begin(hand)
	Hands.set_pose(hand, app.grabber, "Grip Shaft")
	_align_hands()
	_refresh()


func _align_hands(dt := 0.) -> void:
	var planted: Node3D = app.grabber.anchor_of(bridge.holder)
	if planted:
		var left := 1.0 if Hands.side(bridge.holder) == "left" else -1.0
		_front.seat(planted, global_transform * cue.bridge_pose(left, cue.bridge_distance), dt)
	if butt.holder:
		var handle: Node3D = app.grabber.anchor_of(butt.holder)
		if handle:
			_back.seat(handle, global_transform * cue.grip_pose(cue.handle_distance), dt)


func _loosen(hand: XRController3D) -> void:
	_back.withdraw(hand)
	if bridge.holder:
		cue.begin(cue.plant)
		_align_hands()
		_refresh()


func _lift(hand: XRController3D) -> void:
	_front.withdraw(hand)
	if butt.holder:
		app.grabber.finish_action(butt.holder)
	if not _busy:
		cue.hide()
	_refresh()


func _take_ball(hand: XRController3D, i: int) -> void:
	balls.picked = i
	_drag_offset = table.pos[i] - _point(hand)
	balls.draw_balls(0)
	_refresh()


func _put_ball(_hand: XRController3D) -> void:
	balls.picked = -1
	balls.draw_balls(0)
	_refresh()


func _drag() -> void:
	var i := balls.picked
	var hand := movers[i].holder
	if not hand:
		return
	var p := _point(hand) + _drag_offset
	p.x = clampf(p.x, Table.R - Table.X, Table.X - Table.R)
	p.y = clampf(p.y, Table.R - Table.Z, Table.Z - Table.R)
	if table.free_at(i, p) and p != table.pos[i]:
		table.place(i, p)
		movers[i].part.position = Vector3(p.x, Table.R, p.y)
		balls.draw_balls(0)


func _button(key: String) -> void:
	if _busy or bridge.holder or balls.picked >= 0:
		return
	_notice = ""
	if key != "RACK":
		_confirm = false
	match key:
		"GAME":
			selected = (selected + 1) % Game.MODES.size()
		"RACK":
			if not _confirm and not game.over and _started:
				_confirm = true
			else:
				_start(selected)
				return
		"SKILL":
			bot.skill = (bot.skill + 1) % Bot.LEVELS.size()
			_notice = "8-ball opponent   •   " + Bot.LEVELS[bot.skill]
		"GUIDE":
			cue.help = not cue.help
			_notice = "Aim guide   •   " + ("On" if cue.help else "Off")
		"SPIN":
			cue.spin = (cue.spin + 1) % Cue.SPINS.size()
			_notice = "Cue tip   •   " + Cue.NAMES[cue.spin]
		"RETRY":
			if game.mode == Game.PRACTICE:
				game.retry()
				balls.reset()
			else:
				_notice = "Retry is for free practice"
	_refresh()


func tidy() -> void:
	_start(Game.EIGHT)


func _start(mode: int) -> void:
	for item: Holdable in movers:
		if item.holder:
			app.grabber.finish_action(item.holder)
	if bridge.holder:
		app.grabber.finish_action(bridge.holder)
	_front.clear()
	_back.clear()
	cue.hide()
	cue.spin = 0
	_ai_time = 0
	_confirm = false
	_started = false
	_busy = false
	selected = mode
	_notice = ""
	game.start(mode)
	audio.roll(table)
	balls.reset()
	_refresh()


func _refresh() -> void:
	var human := not _busy and not game.ai and not game.over
	var calling := game.mode == Game.EIGHT and game.target() == 8 and not game.over and not _busy
	var placing := human and not bridge.holder and balls.picked < 0
	bridge.enabled = human and balls.picked < 0 and (not calling or game.called >= 0)
	butt.enabled = human and bridge.holder != null
	for i in 16:
		var movable := game.mode == Game.PRACTICE or (game.in_hand and i == 0)
		movers[i].enabled = (placing and movable and table.live[i]) or balls.picked == i
		movers[i].part.position = Vector3(table.pos[i].x, Table.R, table.pos[i].y)
	for button: PushButton in calls:
		button.set_process(calling and placing)
	furniture.calls(calling, game.called if calling else -1)
	set_physics_process(_busy or bridge.holder != null or balls.picked >= 0 or (game.ai and not game.over))
	_screen()


func _screen() -> void:
	var title: String = Game.MODES[game.mode]
	if game.mode == Game.EIGHT:
		title += "   /   " + Bot.LEVELS[bot.skill].to_upper()
	var status := "AI SHOOTS" if game.ai else ("YOU BREAK" if game.breaking else "YOUR SHOT")
	var hint := "Grip the felt behind the white to aim"
	if game.over:
		status = "GAME OVER"
		hint = "Rack to play again  •  Game changes mode"
	elif _busy:
		status = "AI SHOT" if game.ai else "IN PLAY"
		hint = "Balls in motion"
	elif balls.picked >= 0:
		hint = "Release over clear cloth"
	elif butt.holder:
		hint = "Draw back, then stroke forward   •   " + Cue.NAMES[cue.spin]
	elif bridge.holder:
		hint = "Grip behind the bridge with your other hand"
	elif game.ai:
		hint = "Opponent lining up" if game.called < 0 else "AI calls 8 to " + Table.NAMES[game.called]
	elif game.mode == Game.EIGHT and game.target() == 8:
		hint = "Tap a gold pocket to call the 8" if game.called < 0 else "8 to " + Table.NAMES[game.called]
	elif game.in_hand:
		hint = "Grip the white to move it, or play as it lies"
	elif game.mode == Game.GHOST and not game.breaking:
		hint = "Hit the %d first" % game.target()
	elif game.mode == Game.BOWLS and not game.breaking:
		hint = "Any order  •  Two visits per frame"
	if _notice:
		hint = _notice
	if selected != game.mode or _confirm:
		hint = ("Rack again to restart   •   " if _confirm else "Rack to start   •   ") + Game.MODES[selected]
	furniture.board.refresh(game, title, status, hint)


func strike(way: Vector2, speed: float, spin: Vector2) -> bool:
	if _busy or balls.picked >= 0:
		return false
	audio.opening = game.breaking
	if not game.shoot(way, speed, spin):
		_refresh()
		return false
	_busy = true
	_started = true
	_notice = ""
	_ai_time = 0
	cue.guide.hide()
	cue.contact.hide()
	if bridge.holder:
		Haptics.clack(bridge.holder, clampf(speed * 0.08, 0.16, 0.45))
		if butt.holder:
			Haptics.clack(butt.holder, clampf(speed * 0.23, 0.28, 1))
		app.grabber.finish_action(bridge.holder)
	_refresh()
	return true


func _physics_process(dt: float) -> void:
	if _busy:
		if cue.visible:
			_ai_time += dt
			cue.follow_through(_ai_time)
		audio.step(dt)
		if table.moving:
			table.advance(dt)
			audio.roll(table)
		balls.draw_balls(dt)
		if not table.moving and not balls.falling:
			_busy = false
			cue.hide()
			game.finish()
			balls.draw_balls(0)
			cue.spin = 0
			_ai_time = 0
			_refresh()
	elif game.ai and not game.over:
		_opponent(dt)
	elif balls.picked >= 0:
		_drag()
	elif bridge.holder:
		# Walking or snap turning out of a stance should never launch a ball.
		if bridge.holder.global_position.distance_to(_tip_rest) > 0.30:
			app.grabber.finish_action(bridge.holder)
		elif butt.holder:
			var speed := cue.stroke(_point(butt.holder), dt)
			_align_hands(dt)
			if speed > 0:
				strike(cue.direction, speed, Cue.SPINS[cue.spin])
		elif _front._age < CueHand.SEAT:
			_align_hands(dt)


func _opponent(dt: float) -> void:
	var before := _ai_time
	_ai_time += dt
	if _ai_time < 1.20:
		return
	if before < 1.20:
		bot.plan(game)
		balls.draw_balls(0)
		_refresh()
	var windup := clampf((_ai_time - 2.15) / 0.54, 0.0, 1.0)
	var draw := (0.022 + smoothstep(0, 1, windup) * 0.16) * (1.0 - smoothstep(2.69, 2.88, _ai_time))
	cue.pose(bot.aim, draw, true)
	if _ai_time >= 2.88:
		strike(bot.aim, bot.speed, Vector2.ZERO)
