# A flat patch away from the house keeps the same real props, controllers
# and collision paths without a chair or a drain steering the test.
extends RefCounted

const CENTRE := Vector3(55.0, 0.0, 55.0)


func run(t: Node) -> void:
	var wakes := Water._pool.wakes
	if not Settings.pc_detail:
		t.check("the standard house has no wake tracker or spray batch", wakes == null)
	var pan := t._holdable("Loose saucepan", "kitchen") as Carried
	var ball := t._holdable("Loose bowling ball", "basement") as Carried
	if Settings.pc_detail:
		t.check("PC has a spray batch, saucepan and rolling ball", wakes and pan and ball)
		if not wakes or not pan or not ball:
			return
	var slab := StaticBody3D.new()
	slab.collision_layer = Layers.WORLD | Layers.HAND_WORLD
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6.0, 0.10, 6.0)
	shape.shape = box
	slab.add_child(shape)
	t.add_child(slab)
	slab.global_position = CENTRE + Vector3.DOWN * 0.05
	var drying := Water.auto_dry
	Water.set_auto_dry(false)
	await t._frames(3)
	var poured := 0.72 if Settings.pc_detail else 1.5
	var sheet := Water.place_puddle(t, CENTRE, poured) as Water.WaterSheet
	var sliced := false
	for i in 260:
		if sheet._asleep:
			break
		# Stop and resume in both the flow and the colour pass. Every cell
		# must survive a change of buffers even when a step spans ticks.
		if not sheet._begin_step(sheet.step_interval, sheet.step_interval):
			break
		sheet._work(Water.WaterSheet.MOBILE_BUDGET)
		if sheet._phase != 0:
			sliced = true
			sheet._simulate_step(sheet.step_interval)
	var total := 0.0
	for d in sheet._depth:
		total += d
	t.check("a level spill spreads across ticks and retains every litre",
		sliced and sheet._flat.has(1) and sheet._asleep and absf(poured - sheet.water) < .0001 and absf(poured - total * sheet.cell_full_l) < .0001)
	if not Settings.pc_detail:
		t.app.house.tidy()
		slab.queue_free()
		Water.set_auto_dry(drying)
		return
	await t._frames(14)
	var litres := sheet.water
	var cells := sheet._depth.duplicate()
	t.check("the floor sheet has fully settled", sheet._asleep and not sheet.is_physics_processing()
			and not wakes.is_physics_processing() and sheet.wet_at(CENTRE))
	await _hands(t, sheet, wakes)
	await _drop(t, sheet, pan, wakes)
	await _slide(t, sheet, pan)
	await _roll(t, sheet, ball)
	t.check("the spray and wakes leave the solver asleep and every cell unchanged",
			not sheet.is_physics_processing() and not sheet._dirty_tex and sheet._depth == cells and sheet.water == litres)
	t.app.house.tidy()
	await t._frames(6)
	t.check("reset during a crossing clears all wakes, spray and running audio",
			not is_instance_valid(sheet) and Water._pool.rippling.is_empty() and not Water._pool.is_processing()
			and not wakes.is_physics_processing() and not wakes._wash.playing and wakes.multimesh.visible_instance_count == 0
			and wakes._shots.all(func(voice: AudioStreamPlayer3D): return not voice.playing))
	slab.queue_free()
	Water.set_auto_dry(drying)


func _hands(t: Node, sheet: Water.WaterSheet, wakes: Node) -> void:
	var at := CENTRE - Hands.PALM + Vector3.UP * 0.014
	t.left.global_position = at + Vector3.UP * 0.18 + Vector3.LEFT * 0.10
	await t._frames(13)
	await t._go(t.left, t.left.global_position + Vector3.RIGHT * 0.20, 15)
	t.check("passing above the film stays dry", sheet._tracks == 0 and sheet._wave.w == 0.0)
	var recording := Haptics.recording
	Haptics.clear_recorded()
	Haptics.recording = true
	await t._go(t.left, at + Vector3.RIGHT * 0.10, 13)
	await t._frames(4)
	Haptics.recording = recording
	var voice: AudioStreamPlayer3D = wakes._shots[0]
	t.check("a hand lands with a recorded splash, a pulse and a crown of spray",
			sheet._wave.w > 0.0 and wakes.multimesh.visible_instance_count > 0
			and Sounds.takes("puddle_splash").any(func(take: AudioStream): return voice.stream == Sounds.decoded(take))
			and Haptics.recorded.any(func(p: Dictionary): return p.hand == t.left and p.frequency == 152.0))
	Haptics.clear_recorded()
	await t._go(t.left, at + Vector3.LEFT * 0.14, 26)
	var wrote := _track_for(sheet, t.left)
	var clock := sheet._clock
	t.check("a wet hand leaves a moving wake and a continuous wash", wrote > 0.12 and wakes._wash.playing
			and wakes._wash.stream == Sounds.looping("water_stone") and Matter._damp_at(t.left, at))
	await t._frames(12)
	t.check("earlier crests keep travelling after the hand stops", sheet._tracks >= 2 and sheet._clock > clock)
	await t._frames(Engine.physics_ticks_per_second)
	t.check("holding still stops the wash, the spray and the animation", not wakes._wash.playing
			and not wakes.is_physics_processing() and sheet._tracks == 0 and not Water._pool.is_processing())
	t.left.global_position = Vector3(2, 1.5, -2)


func _drop(t: Node, sheet: Water.WaterSheet, pan: Carried, wakes: Node) -> void:
	_place(pan, CENTRE + Vector3.UP * 0.30)
	pan.knock_free()
	pan.body.linear_velocity = Vector3.DOWN * 0.40
	for i in Engine.physics_ticks_per_second:
		await t.get_tree().physics_frame
		if sheet._wave.w > 0.0:
			break
	var hit := sheet._wave
	t.check("a falling pan launches a ring and airborne droplets", hit.w > 0.0 and wakes._count > 0
			and Vector2(hit.x - CENTRE.x, hit.y - CENTRE.z).length() < 0.21)
	var through := 0
	for i in 12:
		await t.get_tree().physics_frame
		through += _inside_pan(pan, wakes)
	t.check("the impact spray clears the outside of the saucepan", through == 0)
	t.check("the impact front leaves the landing point", sheet._wave.z > hit.z and sheet._wave.w > 0.0)
	pan.tidy()
	await t._frames(Engine.physics_ticks_per_second + 8)


# Check the animated spray against the actual mesh width. The handle
# lengthens one axis and must not move the centre of the bowl.
func _inside_pan(pan: Carried, wakes: Node) -> int:
	var cup := Vessel.on_body(pan.body)
	var size: Vector3 = pan.looks.mesh.get_aabb().size
	var radius := minf(size.x, size.z) * 0.5
	var inside := 0
	for i in wakes._count:
		var drop = wakes._drops[i]
		var dt: float = drop.age
		var point := cup.to_local(drop.start + drop.velocity * dt - Vector3.UP * (4.905 * dt * dt))
		if point.y >= 0 and point.y <= cup.deep and Vector2(point.x, point.z).length() < radius:
			inside += 1
	return inside


func _slide(t: Node, sheet: Water.WaterSheet, pan: Carried) -> void:
	_place(pan, CENTRE + Vector3.LEFT * 0.14 + Vector3.UP * 0.005)
	t.right.global_position = CENTRE + Vector3.LEFT * 0.14 + Vector3.UP * 0.16
	t.squeezing[t.right] = true
	t.app.grabber.take(t.right, pan)
	await t._frames(12)
	var wakes := Water._pool.wakes
	var spraying := 0
	var through := 0
	var start: Vector3 = t.right.global_position
	for i in 60:
		t.right.global_position = start + Vector3.RIGHT * (0.28 * (1.0 - absf((i - 29) / 30.0)))
		await t.get_tree().physics_frame
		if wakes._count > 0:
			spraying += 1
			through += _inside_pan(pan, wakes)
		if i == 29:
			t.check("the pan leaves a wake as it crosses the spill", _track_for(sheet, pan) > 0.11)
	t.check("spray stays outside even as the pan reverses (%d intrusions in %d spray ticks)" % [through, spraying],
			spraying > 5 and through == 0 and Vessel.on_body(pan.body).water == 0.0)
	t.check("the dragged pan draws a track with its base, below the dry grip",
			pan.holder == t.right and _track_for(sheet, pan) > 0.11 and pan.wet_at(CENTRE + Vector3.LEFT * 0.14)
			and not Matter._damp_at(t.right, t.right.global_position))
	t.squeezing[t.right] = false
	t.app.grabber.release(t.right)
	t.right.global_position = Vector3(2, 1.5, -2)
	pan.tidy()
	await t._frames(Engine.physics_ticks_per_second + 8)


func _roll(t: Node, sheet: Water.WaterSheet, ball: Carried) -> void:
	_place(ball, CENTRE + Vector3.LEFT * 0.62 + Vector3.UP * 0.004)
	ball.knock_free()
	ball.body.linear_velocity = Vector3.RIGHT * 1.85
	ball.body.angular_velocity = Vector3.FORWARD * (1.85 / 0.107)
	await t._frames(roundi(Engine.physics_ticks_per_second * 0.62))
	var distance := _track_for(sheet, ball)
	t.check("an unheld rolling ball leaves a travelling wake behind it (%.2f m)" % distance,
			ball.holder == null and ball.body.global_position.x > CENTRE.x + 0.15 and distance > 0.25
			and sheet.material_override.get_shader_parameter(&"wake_count") > 1)


func _place(item: Carried, foot: Vector3) -> void:
	item.body.freeze = true
	var bounds := item.body.global_transform * item.box
	var middle := bounds.get_center()
	item.body.global_position += foot - Vector3(middle.x, bounds.position.y, middle.z)


func _track_for(sheet: Water.WaterSheet, who: Node) -> float:
	var length := 0.0
	for i in sheet._tracks:
		if sheet._writers[i] == who.get_instance_id():
			var span := sheet._paths[i]
			length += Vector2(span.z - span.x, span.w - span.y).length()
	return length
