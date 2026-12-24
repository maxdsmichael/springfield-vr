# Run in the town with --run-shot-script res://tests/town/school_drums.gd.
# Exercise the same desktop first-hit ray, controller sweeps and Grabber
# in an ordinary rehearsal, a MIDI concert or the full orchestra.
extends Node

const Kit := preload("res://town/band/drum_play.gd")
const Surface := Kit.Surface
var failures := 0
var checks := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("DRUM FAIL ", label)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _ray(kit: Kit, start: Vector3, finish: Vector3) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(start, finish, kit.PROBE)
	return kit.get_world_3d().direct_space_state.intersect_ray(ray)


func _spot(kit: Kit, drum: Surface, start: Vector3, finish: Vector3, expected: StringName) -> Dictionary:
	var touch := _ray(kit, drum.to_global(start), drum.to_global(finish))
	var owner: Node = touch.get("collider")
	var label := String(drum.skin) + " " + String(expected)
	_check(owner == drum, label + " ray, got " + str(owner))
	if owner == drum:
		_check(drum.surface(drum.to_local(touch.position)) == expected, label + " material")
	return touch


func _bongo(kit: Kit, drum: Surface) -> void:
	var tip := drum.to_global(Vector3.UP * .047)
	var end := drum.to_global(Vector3.DOWN * .016)
	var regular: Array = kit.samples.groups[drum.skin].clips
	var wood := regular
	if kit.samples.stick_heads.has(drum.skin):
		wood = kit.samples.stick_heads[drum.skin].clips
	for stick in [false, true]:
		var stroke := Kit.Stroke.new()
		if stick:
			stroke.tool = kit.sticks[0]
		var slot := kit._cursor
		kit.sweep(stroke, tip, .016)
		_check(kit.sweep(stroke, end, .016) > 0., "bongo contact")
		_check(kit.voices[slot].stream in (wood if stick else regular), "bongo implement and head")
	var slot := kit._cursor
	_check(kit.tap(_ray(kit, tip, end)), "desktop bongo")
	_check(kit.voices[slot].stream in wood, "desktop stick")


func _check_strokes(kit: Kit, snare: Surface) -> void:
	var tap := _spot(kit, snare, Vector3(0, .22, 0), Vector3.DOWN * .08, &"snare")
	if not tap.get("collider") == snare:
		return
	var slot := kit._cursor
	_check(kit.tap(tap), "desktop head")
	var player := kit.voices[slot]
	var strong := player.stream
	_check(strong in kit.samples.groups.snare.clips and player.playing, "wires on")
	_check(player.global_position.distance_to(tap.position) < .001, "sound at the hit")
	var stick := Kit.Stroke.new()
	var a := snare.to_global(Vector3.UP * .048)
	var b := snare.to_global(Vector3.DOWN * .014)
	slot = kit._cursor
	_check(kit.sweep(stick, a, .016) == 0., "pickup")
	_check(kit.sweep(stick, b, .016) > 3., "fast downstroke")
	_check(kit.sweep(stick, b, .04) == 0., "resting")
	_check(kit.sweep(stick, a, .015) == 0., "lift")
	_check(kit._cursor == (slot + 1) % kit.voices.size(), "one attack across the head")
	_check(kit.sweep(stick, b, .016) > 3., "second downstroke")
	var second := kit.voices[(slot + 1) % kit.voices.size()]
	_check(second.stream != kit.voices[slot].stream, "same layer alternates")
	_check(kit.sweep(stick, a + Vector3.UP, .016) == 0., "tracking jump")
	var slow := Kit.Stroke.new()
	kit.sweep(slow, snare.to_global(Vector3.UP * .005), .016)
	_check(kit.sweep(slow, snare.to_global(Vector3.DOWN * .004), .016) > 0., "light tap")
	_check(kit.voices[(kit._cursor + kit.voices.size() - 1) % kit.voices.size()].volume_db < second.volume_db - 6., "velocity")
	for zone: StringName in [&"snare_shell", &"snare_rim"]:
		var y := -.057 if zone == &"snare_shell" else -.006
		var side := Kit.Stroke.new()
		kit.sweep(side, snare.to_global(Vector3(0, y, .217)), .016)
		slot = kit._cursor
		_check(kit.sweep(side, snare.to_global(Vector3(0, y, .148)), .016) > 0., String(zone))
		_check(kit.voices[slot].stream in kit.samples.groups[zone].clips, "correct recording " + String(zone))


func _switch(app: Node, kit: Kit, snare: Surface) -> void:
	var tension := kit.strainer
	var hand: XRController3D = app.player.right
	var click := tension.paddle.to_global(tension.GRIP)
	var touch := _ray(kit, click + tension.global_basis.x * .1, click - tension.global_basis.x * .024)
	_check(touch.get("collider") == tension.catch_body and kit.tap(touch), "tap throw-off")
	await _frames(15)
	_check(not kit.samples.engaged and tension.slack > .99, "released wires")
	var half := tension.SPANS / 2
	var left := tension.wire_frames[half - 1] * (Vector3.RIGHT * tension.SPAN)
	var right := tension.wire_frames[half].origin
	_check(left.distance_to(right) < .0005 and left.y < .575, "wire clearance")
	_check(tension.wire_frames[0].origin.y > .589, "wire ends stay anchored")
	if DisplayServer.get_name() != "headless":
		_check(tension.strands.get_instance_transform(half).is_equal_approx(tension.wire_frames[half]), "visible wire position")
	var slot := kit._cursor
	snare.hit(null, snare.global_position, 1.75)
	_check(kit.voices[slot].stream in kit.samples.groups.open.clips, "open drum recording")
	_check(app.band.players.drums == kit.samples, "performance follows the same switch")
	app.grabber.take(hand, tension.grip)
	_check(not app.grabber.held(hand), "one grip, one flip")
	await _frames(15)
	_check(kit.samples.engaged and tension.slack < .001, "taut wires")
	for stick in kit.sticks:
		stick.stop = Plane(Vector3.UP, 0.)
		var planted := Transform3D(Basis(Vector3.RIGHT, PI - .48), Vector3.UP * .32)
		var corrected := stick.constrained(planted)
		_check(absf((corrected * (Vector3.UP * stick.length)).y) < .0005, "bead stops at skin")
		_check((corrected * (Vector3.UP * stick.balance)).distance_to(planted * (Vector3.UP * stick.balance)) < .0005, "pivot at grip")
		stick.stop = Plane()
		app.grabber.take(hand, stick)
		_check(stick.holder == hand and absf(stick.tip().distance_to(hand.global_position) - .273) < .001, "held maple stick")
		app.grabber.release(hand)
	await _frames(35)
	for stick in kit.sticks:
		_check(stick.part.transform.is_equal_approx(stick.automatic), "stick returns to clip")


func _desktop(app: Node, kit: Kit, snare: Surface) -> void:
	var eye: Transform3D = app.head.global_transform
	var cursor := kit._cursor
	app.head.look_at(snare.global_position)
	var press := InputEventKey.new()
	press.keycode = KEY_Q
	press.pressed = true
	get_viewport().push_input(press)
	await _frames(4)
	press.pressed = false
	get_viewport().push_input(press)
	await _frames(2)
	app.head.global_transform = eye
	_check(kit._cursor == (cursor + 1) % kit.voices.size(), "one Q press from standing height")
	_check(kit.voices[cursor].stream in kit.samples.groups.snare.clips, "desktop ray meets head")


func run(app: Node) -> void:
	var kit: Kit = app.band.drums
	app.band.stop()
	var expected := 11 if app.band.orchestra else (1 if app.band._live else 2)
	_check(kit.surfaces.size() == expected, "all drum bodies")
	if not kit.surfaces.is_empty():
		var snare := kit.surfaces[0]
		var stand := snare.to_global(Vector3(.48, -.71, -.257))
		app.player.spawn(stand, 0.)
		await _frames(12)
		_check(kit.ready_to_play and kit.samples.engaged, "wake at snare")
		_check(kit.samples.groups.size() == 19, "loaded all articulations")
		for drum in kit.surfaces:
			_spot(kit, drum, Vector3.UP * .084, Vector3.DOWN * .05, drum.skin)
			_spot(kit, drum, Vector3(.02, .084, .018), Vector3(.02, -.05, .018), drum.skin)
			var r := drum.top + .010
			_spot(kit, drum, Vector3(r, .076, 0), Vector3(r, -.048, 0), drum.rim)
			_spot(kit, drum, Vector3(0, -.061, r + .025), Vector3(0, -.061, r - .063), drum.shell)
			if drum.skin in [&"bongoH", &"bongoL"]:
				_bongo(kit, drum)
				var opening := Vector3.DOWN * drum.depth
				var inside := _ray(kit, drum.to_global(opening + Vector3.DOWN * .045),
						drum.to_global(opening + Vector3.UP * .049))
				_check(inside.is_empty(), "open bongo throat")
				_spot(kit, drum, Vector3(0, -.027, r + .03), Vector3(0, -.027, r - .02), drum.rim)
			if drum.skin in [&"kick", &"bass"]:
				_spot(kit, drum, Vector3.DOWN * (drum.depth + .09), Vector3.DOWN * (drum.depth - .04), drum.skin)
		await _desktop(app, kit, snare)
		_check_strokes(kit, snare)
		await _switch(app, kit, snare)
		kit._camera(true)
		_check(not kit.ready_to_play and not kit.strainer.grip.enabled, "hands off during opening")
		kit._camera(false)
		app.player.spawn(app.band.to_global(Vector3(0, .012, -3.)), PI)
		await _frames(12)
		_check(not kit.ready_to_play and not kit.is_physics_processing(), "idle offstage")
	print("DRUM ", "FAIL" if failures else "PASS", " checks=", checks, " failures=", failures)
	if failures:
		get_tree().quit(1)
		await get_tree().create_timer(60.).timeout
