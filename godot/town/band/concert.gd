# The school keeps its original one-draw rehearsal mesh for normal visits
# and the intro. Only a local score equips the podium for a concert.
extends Node3D

const Pulse := preload("res://town/band/pulse.gd")
const Sections := preload("res://town/band/sections.gd")
const Parts := preload("res://town/band/parts.gd")
const Players := preload("res://town/band/players.gd")
const Shop := preload("res://town/band/workshop.gd")
const Chair := preload("res://town/band/chair.gd")
const Percussion := preload("res://town/band/percussion.gd")
const Plucked := preload("res://town/band/plucked.gd")
const Band := Shop.Band
const Baton := preload("res://town/band/baton.gd")
const Fixtures := preload("res://town/opening/bounds.gd")
const Room := preload("res://town/opening/music.gd")
const ROOM := Room.ROOM
const BOUNDS := AABB(Vector3(-4.32, -.4, -10.86), Vector3(8.64, 4.5, 10.86))
const DESK := Transform3D(Basis(Vector3.RIGHT, -1.083), Vector3(0, 1.154, -4.33))
const Orchestra := preload("res://town/band/orchestra.gd")
var orchestra: Orchestra
var score := Parts.new()
var players := Players.new()
var chairs: Array[Chair] = []
var percussion: Array[Percussion] = []
var harp := Plucked.new()
const Celesta := preload("res://town/band/celesta.gd")
var celesta: Celesta
const DrumPlay := preload("res://town/band/drum_play.gd")
var drums := DrumPlay.new()
var active := false
var paused := false
var elapsed := 0.
var pages: Array[Holdable] = []
var _app: Node
var _rehearsal: MeshInstance3D
var _paper: MeshInstance3D
var _at_rest: ArrayMesh
var _at_play: ArrayMesh
var _live: Node3D
var _controls: Node3D
var baton: Baton
var folios := preload("res://town/band/folios.gd").new()
var _inside := false
var _cursor := 0
var _beat := 0
var _silent := false
var pulse: Pulse
var sections := Sections.new()
var desktop := preload("res://town/band/desktop.gd").new()
var _slip: MeshInstance3D
var _cards: Array[Mesh] = []
var _when := PackedInt32Array()
var _card := 0
var _return_rate := 1.
var _parked := false


func setup(app: Node) -> void:
	_app = app
	transform = ROOM
	set_process(false)
	var args := OS.get_cmdline_user_args()
	if "--band-play" in args:
		app.player_positioned.connect(_arrive, CONNECT_ONE_SHOT)
	var path := Media.folder("band").path_join("concert.mid")
	var folder := Media.folder("band").path_join("orchestra")
	if "--midi-band" not in args and "--marimba" not in args and FileAccess.file_exists(folder.path_join("score.json")):
		var book := Parts.new()
		if book.load_orchestra(folder):
			score = book
			orchestra = Orchestra.new()
		else:
			push_warning("Incomplete orchestra library. Looking for concert.mid instead.")
	var playable := orchestra != null or score.load_book(path, "--marimba" in args)
	var shop := Shop.new()
	shop.paint = preload("res://town/band/varnish.gd").finish()
	if not players.load_celesta():
		push_warning("Reimport the celesta as mono 16-bit PCM.")
		if not orchestra:
			_equip_drums(shop)
			return
	else:
		celesta = Celesta.new()
		add_child(celesta)
		celesta.build(app, shop, players, score if playable and not orchestra else null)
	if not playable:
		_equip_drums(shop)
		if FileAccess.file_exists(path) or "--band-play" in args:
			push_warning("The podium needs a playable band/concert.mid in your media folder.")
		return
	if score.ignored:
		push_warning("School band omitted %d notes outside its instrumentation." % score.ignored)
	_rehearsal = app.shells.get_node("School band")
	_live = Node3D.new()
	_live.hide()
	add_child(_live)
	if not _build(shop):
		_live.queue_free()
		_live = null
		_equip_drums(shop)
		return
	_equip_drums(shop)
	_book(shop)
	_app.opening.camera_active.connect(_cinema)
	_reset_stage()
	# Keep the music clock stopped even if the film pauses the tree.
	process_mode = PROCESS_MODE_ALWAYS


func _equip_drums(shop: Shop) -> void:
	if _live:
		_live.add_child(drums)
	else:
		add_child(drums)
	drums.build(_app, shop, players, percussion if _live else [])
	if _live and orchestra:
		drums.samples.assign_sticks(score)


func _build(shop: Shop) -> bool:
	var furniture := Shop.S.new()
	var layout := Band.new()
	_paper = _app.shells.get_node("Music room prints")
	_at_rest = _paper.mesh
	_at_play = _paper.get_meta("posters")
	var stick := shop.part(_live, "Baton", Shop.baton)
	baton = Baton.new()
	stick.add_child(baton)
	baton.taken.connect(_take)
	baton.released.connect(_let_go)
	baton.allowed = func(_hand): return _inside and not _blocked()
	if orchestra:
		return orchestra.build(self, shop)
	layout.seat(furniture, true)
	var bars_at := Band._turned(-.26, Vector3(2.46, .012, -4.53))
	var harp_at := Band._turned(.36, Vector3(-2.52, .012, -4.65))
	layout.music_stand(furniture, Parts.BARS, bars_at, -.682, .48, 1.267)
	layout.music_stand(furniture, Parts.HARP, harp_at, .31, .48, 1.0)
	layout.keyboard_stand(furniture, Parts.KEYBOARD, Celesta.PLACE.translated_local(Celesta.REST))
	layout.desks[Parts.COUNT] = DESK
	folios.build(_live, score, layout.desks)
	furniture.bake(_live, "Chairs and desks", _app.shells.paint, 0)
	var seats: Array[Vector3] = []
	seats.resize(Parts.COUNT)
	for i in 18:
		var at := Band.place(-1 if i < 9 else 1, (i % 9) / 3, i % 3)
		if i == Parts.SNARE:
			seats[i] = _drum(shop, i, at.translated_local(Vector3(0, 0, .16)))
			seats[Parts.RIDE] = _drum(shop, Parts.RIDE, at.translated_local(Vector3(.42, 0, .17)))
			continue
		var chair := Chair.new()
		chair.build(_live, shop, score, i, at)
		seats[i] = chair.point
		chairs.append(chair)
	seats[Parts.BARS] = _drum(shop, Parts.BARS, bars_at)
	seats[Parts.HARP] = harp.build(_live, shop, score, Parts.HARP, harp_at)
	seats[Parts.KEYBOARD] = Celesta.PLACE * Celesta.SOUND
	if not players.build(self, score, seats):
		return false
	_furniture(layout.desks, bars_at, harp_at)
	return true


# The carpet on each riser is a landing surface. Keep the gaps between
# chairs open to a standing visitor, including the line behind a desk.
func _furniture(desks: Dictionary, bars: Transform3D, harp_at: Transform3D) -> void:
	var old := _app.get_node("Roads/Rehearsal furniture") as StaticBody3D
	old.collision_layer = 0
	var solid := StaticBody3D.new()
	solid.name = "Concert furniture"
	solid.collision_layer = Layers.WORLD | Layers.HAND_WORLD
	solid.collision_mask = 0
	add_child(solid)
	for side: int in [-1, 1]:
		for row in 3:
			var middle := Vector3(side * 2.105, .098 + row * .218, -6.40 - row * 1.67)
			Fixtures.fit(solid, Transform3D(Basis.IDENTITY, middle), Vector3(2.96, .038, 1.659))
	for c in chairs:
		var at := c.root.transform
		if c.seat == 8:
			Fixtures.fit(solid, at.translated_local(Vector3(0, .41, .13)), Vector3(.47, .82, .25))
			continue
		var offset := -.47 if c.slide else (-.172 if c.seat == 6 else 0.)
		Fixtures.fit(solid, at.translated_local(Vector3(0, .24, offset)), Vector3(.46, .48, .41))
		Fixtures.fit(solid, at.translated_local(Vector3(0, .70, offset - .222)), Vector3(.45, .44, .054))
	for i in Parts.COUNT + 1:
		var panel: Transform3D = desks[i]
		var w := Vector3(1.024, .563, .014) if i == Parts.COUNT else Vector3(.505, .345, .014)
		# The face of the desk is the limit. The tabs and cork sit above it.
		Fixtures.fit(solid, panel.translated_local(Vector3(0, 0, -.007)), w)
		if i == Parts.KEYBOARD:
			continue
		var floor_y := .012
		if i < 18:
			floor_y = .117 + ((i % 9) / 3) * .218
		elif i == Parts.RIDE:
			floor_y = .553
		var rise := panel.origin.y - floor_y
		Fixtures.fit(solid, Transform3D(Basis.IDENTITY, panel.origin - Vector3.UP * (.5 * rise)),
				Vector3(.048, rise, .048))
	Fixtures.fit(solid, bars.translated_local(Vector3.UP * .46), Vector3(1.27, .92, .491))
	Fixtures.fit(solid, harp_at.translated_local(Vector3(-.078, .70, 0)), Vector3(.88, 1.40, .139))
	for drum in percussion:
		if drum.seat != Parts.BARS:
			var h := .535 if drum.seat == Parts.SNARE else 1.03
			Fixtures.fit(solid, drum.stage.transform.translated_local(Vector3.UP * h * .5), Vector3(.34, h, .34))


func _drum(shop: Shop, index: int, at: Transform3D) -> Vector3:
	var drum := Percussion.new()
	percussion.append(drum)
	return drum.build(_live, shop, score, index, at)


func _book(shop: Shop) -> void:
	_controls = Node3D.new()
	_controls.transform = DESK
	add_child(_controls)
	_near(false)
	_slip = shop.part(_controls, "Rehearsal notes", _instructions)
	_slip.rotation.x = .78
	_slip.position = Vector3(0, .262, .002) + _slip.basis.y * .067
	_slip.hide()
	_cards.append(_slip.mesh)
	_when.append(-1)
	if orchestra:
		var bar := 0
		var triple := false
		var pace := 0
		for q in score.patterns.size():
			if score.patterns[q] != 0:
				continue
			bar += 1
			var three := score.patterns[q + 1] == Pulse.OUT
			var bpm := roundi(60. / score.periods[q])
			if bpm != pace or three != triple:
				if q > 0:
					_card_mesh(shop, q - (3 if triple else 4), triple,
							"NEXT    BAR %d    %d/4    %d BPM" % [bar, 3 if three else 4, bpm])
				_card_mesh(shop, q, three, "%d/4      %d BPM" % [3 if three else 4, bpm])
			triple = three
			pace = bpm
	for i in 3:
		var label: String = ["PLAY / PAUSE", "STOP", "CONDUCT"][i]
		var tab := shop.part(_controls, label.replace("/", ""), func():
			var b := Shop.S.new()
			var tint: Color = [Band.NAVY, Band.RED, Band.BRASS][i]
			b.box(Vector3.ZERO, Vector3(.205, .064, .008), tint)
			b.lettering(label, Vector3(0, 0, .0045), .177, .030, Band.INK if i == 2 else Band.PAPER)
			return b)
		tab.position = Vector3([-.23, .23, 0.][i], -.272, .065)
		var grip := Holdable.new()
		grip.locks_hand = false
		grip.within = .052
		grip.taken.connect(_page.bind(i))
		tab.add_child(grip)
		pages.append(grip)
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = preload("res://town/fronts/swing.gd").EYE
	var trigger := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = BOUNDS.size
	trigger.shape = bounds
	trigger.position = BOUNDS.get_center()
	area.add_child(trigger)
	area.area_entered.connect(func(_eye: Area3D): _near(true))
	area.area_exited.connect(func(_eye: Area3D): _near(false))
	add_child(area)


# A cream strip clipped behind the top edge of the score. The diagram
# uses the same corners as the automatic baton. In and out mirror for a
# left-handed conductor.
func _card_mesh(shop: Shop, q: int, triple: bool, label: String) -> void:
	_cards.append(_instructions(triple, label).mesh_with(shop.paint))
	_when.append(q)


func _instructions(triple := false, label := "HOLD HIGH    LIFT    DOWN") -> Shop.S:
	var b := Shop.S.new()
	b.box(Vector3.ZERO, Vector3(.844, .134, .005), Band.PAPER)
	for side: float in [-1., 1.]:
		b.box(Vector3(side * .402, -.048, .003), Vector3(.020, .045, .004), Band.RED)
		b.rod(Vector3(side * .402, -.055, -.015), Vector3(side * .402, -.055, .007), .005, Band.BRASS)
	b.lettering(label, Vector3(.075, .028, .003), .56, .038, Band.NAVY)
	b.lettering("1 DOWN    2 OUT    3 UP" if triple else "1 DOWN    2 IN    3 OUT    4 UP", Vector3(.075, -.028, .003), .56, .033, Band.INK)
	var origin := Vector3(-.31, -.024, .003)
	var pattern := PackedInt32Array([0, 2, 3] if triple else [0, 1, 2, 3])
	for i in pattern.size():
		var p := origin + Vector3(Pulse.POINTS[pattern[i]] * .255, 0, 0)
		b.lettering(str(i + 1), p + Vector3.DOWN * .018, .018, .021, Band.NAVY)
		for j in range(1, 13):
			var v := Pulse.trace(i + j / 12., pattern)
			var next := origin + Vector3(v.x * .255, v.y * .212, 0)
			b.rod(p, next, .002, Band.RED, 5)
			p = next
	return b


func _near(inside: bool) -> void:
	_inside = inside
	if not inside:
		stop()
	_cinema(_app.opening.active)


func _cinema(filming: bool) -> void:
	var on := _inside and not filming
	baton.present(on)
	if not on:
		if baton.holder:
			_app.grabber.release(baton.holder)
		baton.tidy()
	_controls.visible = on
	_controls.process_mode = PROCESS_MODE_INHERIT if on else PROCESS_MODE_DISABLED
	_show_band(on)


func _arrive() -> void:
	_app.player.spawn(to_global(Vector3(0, .012, -2.80)), PI)
	if _live:
		_near(true)
		toggle()


func available() -> bool:
	return _live != null and BOUNDS.has_point(to_local(_app.head.global_position))


func _blocked() -> bool:
	return _app.menu.visible or _app.opening.active or _app.seasons.is_open()


func _page(hand: XRController3D, i: int) -> void:
	if not available() or _blocked():
		return
	match i:
		0: toggle()
		1: stop()
		2: invite(not get_viewport().use_xr and hand == _app.player.right)


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or not available() or _blocked():
		return
	match event.keycode:
		KEY_ENTER, KEY_KP_ENTER: toggle()
		KEY_BACKSPACE: stop()
		KEY_B:
			if desktop.active:
				_app.grabber.finish_action(baton.holder)
			elif not get_viewport().use_xr:
				invite(true)


func _podium() -> bool:
	var eye := to_local(_app.head.global_position)
	return absf(eye.x) < 1.22 and eye.z > -4.64 and eye.z < -1.94


func invite(flat := false) -> void:
	if not _inside or not available() or not _podium() or _blocked():
		return
	var hand: XRController3D = _app.player.right
	if flat and _app.grabber.held(hand) not in [null, baton, pages[2]]:
		return
	stop()
	_wait_for_baton()
	if flat:
		if pages[2].holder == hand:
			_app.grabber.finish_action(hand)
		desktop.begin(_app.head, global_basis)
		if not baton.holder:
			baton.tidy()
			hand.global_position = baton.part.to_global(Baton.CORK.get_center())
			_app.grabber.take(hand, baton)
		_app.travel.set_physics_process(true)


func _wait_for_baton() -> void:
	drums.performing(true)
	pulse = Pulse.new()
	pulse.setup(score.notes[0].beat, score.notes[-1].beat, score.quarters_at(score.duration),
			score.patterns, score.periods)
	_card = 0
	_slip.mesh = _cards[0]
	_slip.show()
	desktop.section = -1
	sections.release()
	set_process(baton.holder != null)


func _take(_hand: XRController3D) -> void:
	if pulse:
		pulse.rebase()
		sections.release()
		set_process(true)


func _let_go(hand: XRController3D) -> void:
	if desktop.active:
		desktop.active = false
		_app.travel._rest()
		# The settings pointer borrows the simulated hand. Let the
		# Grabber release it, but keep the conductor's place.
		if pulse and _app.menu.visible and hand in _app.grabber.resting:
			_parked = true
			return
	if not pulse or pulse.state == Pulse.BOW:
		return
	if active and pulse.state != Pulse.LOST:
		# Pass the piece back at this tempo. Ease into the written pace
		# without seeking, repeating an attack or cutting off the chord.
		_return_rate = score.beats[_beat].z / pulse.period
		_slip.hide()
		sections.release()
		pulse = null
	else:
		stop()


func toggle() -> void:
	if not _live:
		return
	if active:
		paused = not paused
		_quiet(paused)
		return
	if pulse:
		stop()
	_cursor = 0
	active = true
	_reset_stage()
	players.begin()
	advance(0.)
	_show_band(true)
	set_process(true)


func stop() -> void:
	if not active and not pulse:
		return
	pulse = null
	_slip.hide()
	sections.release()
	sections.attention.fill(0.)
	_return_rate = 1.
	_parked = false
	if desktop.active:
		_app.grabber.finish_action(baton.holder)
	active = false
	paused = false
	_silent = false
	players.stop()
	_reset_stage()
	set_process(false)


func _reset_stage() -> void:
	drums.performing(active or pulse != null)
	for c in chairs:
		c.reset()
	for d in percussion:
		d.reset(active)
	harp.reset()
	if orchestra:
		orchestra.reset()
	elif celesta:
		celesta.rewind()
	_beat = 0
	elapsed = -.65
	_conduct(0.)


func _show_band(on: bool) -> void:
	_live.visible = on
	_rehearsal.visible = not on
	_paper.mesh = _at_play if on else _at_rest


func _quiet(on: bool) -> void:
	if _silent != on:
		_silent = on
		if pulse:
			pulse.suspended = true
			sections.release()
		if active:
			players.pause(on)


func _process(dt: float) -> void:
	var blocked := _blocked() or get_tree().paused
	if _parked and not blocked:
		_parked = false
		var hand: XRController3D = _app.player.right
		if _podium() and not _app.grabber.held(hand):
			desktop.active = true
			desktop.move(_app.player, global_basis, players, sections, 0.)
			_app.grabber.take(hand, baton)
			_app.travel.set_physics_process(true)
		else:
			_let_go(hand)
	_quiet(paused or blocked)
	if _silent:
		return
	if pulse and not _podium() and baton.holder:
		_app.grabber.finish_action(baton.holder)
	if pulse:
		_follow(dt)
	elif active:
		if players.following:
			_return_rate = move_toward(_return_rate, 1., dt * .72)
			var settled := _return_rate == 1.
			for i in score.lines.size():
				players.level[i] = move_toward(players.level[i], 0., dt * 19.)
				sections.attention[i] = move_toward(sections.attention[i], 0., dt * .52)
				if players.level[i] != 0. or sections.attention[i] != 0.:
					settled = false
			if settled:
				players.following = false
		advance(dt * _return_rate)


func _follow(dt: float) -> void:
	if desktop.active:
		desktop.move(_app.player, global_basis, players, sections, dt)
	var point := Vector2.ZERO
	var hand := baton.holder
	var old := pulse.state
	var count := pulse.accepted
	if hand:
		var tip := to_local(baton.tip())
		var left := Hands.side(hand) == "left"
		point = Vector2(-tip.x if left else tip.x, tip.y - to_local(_app.head.global_position).y)
		var free: XRController3D = _app.player.right if left else _app.player.left
		if not _app.grabber.held(free) and _app.grabber.pulling_trigger(free):
			sections.aim(players, free, dt)
		else:
			sections.release()
	pulse.sample(point, dt)
	if hand and (count != pulse.accepted or old != pulse.state):
		Hands.buzz(hand, .14 + .17 * pulse.accent, .032)
	if not active and pulse.state == Pulse.PLAY:
		_cursor = 0
		active = true
		players.begin(true)
	sections.mix(players, pulse, dt)
	if pulse.state == Pulse.LOST:
		# Fold in place. Keep the cork in hand for a fresh preparation.
		players.damp(elapsed)
		_pose(elapsed, dt, pulse.lift)
		if pulse.age > .69:
			players.stop()
			active = false
			_reset_stage()
			_wait_for_baton()
		return
	if not active:
		# Set fingers, slides and bows before the attack. Stay strictly
		# short of the first contact until a downbeat actually lands.
		var lead := lerpf(.24, .019, smoothstep(0., .245, pulse.age))
		var time := score.notes[0].start - lead if pulse.state == Pulse.PREP else -1.
		_pose(time, dt, pulse.lift)
		return
	if pulse.state == Pulse.BOW and pulse.age >= 1.36:
		stop()
		return
	var next := score.seconds_at(pulse.phase)
	var step := maxf(0., next - elapsed) if old >= Pulse.PLAY else dt
	elapsed = maxf(elapsed, next)
	_play(step, pulse.lift)


func advance(dt: float) -> void:
	elapsed += dt
	if elapsed >= score.duration + 1.65:
		stop()
		return
	var lift := smoothstep(-.65, .35, elapsed) * (1. - smoothstep(score.duration + .46, score.duration + 1.6, elapsed))
	_play(dt, lift)


func _play(dt: float, lift: float) -> void:
	while _cursor < score.notes.size() and score.notes[_cursor].start <= elapsed:
		var n := score.notes[_cursor]
		if not n.struck():
			players.play(n)
		_cursor += 1
	players.damp(elapsed)
	_pose(elapsed, dt, lift)
	_conduct(lift)


func _pose(time: float, dt: float, lift: float) -> void:
	var style := sections.attention
	for c in chairs:
		c.move(time, dt, lift, style[c.seat])
	for d in percussion:
		d.move(time, players, style[d.seat])
	harp.move(time, 1. + style[Parts.HARP] * 3.)
	if orchestra:
		orchestra.move(time, dt, lift, style)
	elif celesta:
		celesta.perform(time)


func _conduct(lift: float) -> void:
	while _beat + 1 < score.beats.size() and elapsed >= score.beats[_beat + 1].x:
		_beat += 1
	var mark := score.beats[_beat]
	var beat := mark.y + (elapsed - mark.x) / mark.z
	folios.show_beat(beat)
	if pulse and active:
		while _card + 1 < _when.size() and beat >= _when[_card + 1]:
			_card += 1
			_slip.mesh = _cards[_card]
	var target := Pulse.trace(beat, score.patterns)
	var rest := DESK * Vector3(.466, -.206, .016)
	var grip := Vector3(.32 + target.x * .62, 1.36 + target.y * .59, -3.91)
	var tip := Vector3(.185 + target.x, 1.322 + target.y, -4.26)
	var stick := grip.direction_to(tip)
	var across := stick.cross(Vector3.UP).normalized()
	var pose := Basis(across, stick, across.cross(stick))
	var home := DESK.basis
	baton.guide(Transform3D(home.slerp(pose, lift), rest.lerp(grip, lift)))
