# Listen to the actual players made by taps and landings. These hits all
# happen in one frame so even the shortest take is still available to check.
extends RefCounted

var dishes := preload("res://tests/rooms/freezing.gd").new()
var scene: Node
var hand: XRController3D


func run(t: Node) -> void:
	scene = t.get_tree().current_scene
	var mug := dishes._vessel(t, "blue mug")
	var pan := t._holdable("Loose saucepan", "kitchen") as Carried
	var rag := t._holdable("moving coral towel", "parents-bathroom") as Cloth
	t.check("a mug, metal saucepan and hanging towel are present", mug and pan and rag and rag.soft)
	if not mug or not pan or not rag or not rag.soft:
		return
	hand = XRController3D.new()
	t.add_child(hand)
	var before := scene.get_child_count()
	var recording := Haptics.recording
	Haptics.recording = true
	var tile := StaticBody3D.new()
	t.add_child(tile)
	tile.set_meta("surface", "ceramic")
	var at := Vector3(54, 1, 55)
	var empty := _rap(mug.body, mug.global_position)
	dishes._place(mug, at)
	mug.add(mug.holds * 0.75)
	mug.warm(0.70, Time.get_ticks_msec())
	var amount := mug.water
	var previous := mug._drop_slot
	var full := _rap(mug.body, at + Vector3.RIGHT * 0.03)
	t.check("a knuckle hears the same ceramic mug", _is(empty, "knock_ceramic") and _is(full, "knock_ceramic"))
	if Settings.pc_detail:
		t.check("the filled mug sounds lower and quieter", full.pitch_scale < empty.pitch_scale - 0.06
				and full.volume_db < empty.volume_db - 3.0)
		t.check("one tap disturbs the drink without taking a drop",
				mug._drop_slot != previous and mug._ripple == 1.0 and mug.water == amount)
		t.check("hot contents reach the tapping hand", _pulse(136.0))
	else:
		t.check("standard taps keep the original pitch, level and feel", full.pitch_scale >= 0.97
				and full.volume_db == empty.volume_db and Haptics.recorded.is_empty())
	pan.body.freeze = true
	pan.body.global_position = at
	pan.sound_impact(tile, at, 2.2)
	t.check("a pan rings against tile", _is(scene.get_child(-1), "pan_clang" if Settings.pc_detail else "knock_ceramic"))
	pan.sound_impact(tile, at + Vector3.LEFT, 0.9)
	t.check("a gentle set-down is quieter than dropping the same pan",
			_is(scene.get_child(-1), "land_metal" if Settings.pc_detail else "knock_ceramic")
			and scene.get_child(-1).volume_db < scene.get_child(-2).volume_db)
	tile.set_meta("surface", "carpet")
	pan.sound_impact(tile, at + Vector3.RIGHT, 2.2)
	t.check("a rug hushes even a ringing pan", _is(scene.get_child(-1), "knock_cloth"))
	if Settings.pc_detail:
		_textiles(t, rag, tile, at)
		_flood(t, pan, tile)
	Haptics.recording = recording
	Haptics.clear_recorded()
	for i in range(before, scene.get_child_count()):
		var player := scene.get_child(i) as AudioStreamPlayer3D
		if player:
			player.queue_free()
	hand.queue_free()
	tile.queue_free()
	t.app.house.tidy()
	await t._frames(4)


func _textiles(t: Node, rag: Cloth, tile: Node, at: Vector3) -> void:
	tile.set_meta("surface", "concrete")
	var concrete := _rap(tile, at)
	t.check("a dry hard floor gives one crisp tap", _is(concrete, "knock_concrete") and _pulse(189.0))
	var dry := _rap(rag.soft, at)
	t.check("cloth gives a lower pulse", _is(dry, "knock_cloth") and _pulse(109.0))
	var held := rag.dampen(0.18)
	var before := scene.get_child_count()
	var wet := _rap(rag.soft, at)
	t.check("a soaked towel adds one soft squeeze under a lower thump",
			scene.get_child_count() == before + 2 and _is(scene.get_child(-2), "soap_slip") and _is(wet, "knock_cloth")
			and wet.pitch_scale < dry.pitch_scale - 0.05 and wet.volume_db == dry.volume_db - 4.0)
	t.check("the towel keeps the water and wets the hand", is_equal_approx(held, 0.18)
			and is_equal_approx(held, rag.linen.litres) and Matter._damp_at(hand, at))
	var until := int(hand.get_meta("wet_until_ms", 0))
	tile.set_meta("surface", "plastic")
	t.check("the next plastic tap is wet but cannot refresh the wet hand", _is(_rap(tile, at), "bop_hit_2")
			and int(hand.get_meta("wet_until_ms", 0)) == until)
	hand.set_meta("wet_until_ms", 0)
	t.check("plastic sounds dry again after the contact dries", _is(_rap(tile, at), "knock_plastic"))


func _flood(t: Node, pan: Carried, tile: Node) -> void:
	tile.set_meta("surface", "concrete")
	var at := Vector3(55, 0, 55)
	var pool := Water.place_puddle(t, at, 0.05)
	var depth := Water.spill_mm_at(at)
	var volume := pool.water
	var before := scene.get_child_count()
	pan.body.global_position = at + Vector3.UP * 0.05
	pan.sound_impact(tile, at, 2.2)
	t.check("a deep patch gives one full plop followed by the metal impact",
			depth >= 3.0 and scene.get_child_count() == before + 2
			and _is(scene.get_child(-2), "puddle_splash_3") and _is(scene.get_child(-1), "pan_clang"))
	t.check("only the submerged end is damp and no water is spent on sound",
			pan.wet_at(at) and not pan.wet_at(at + Vector3.RIGHT * 0.2)
			and pool.water == volume and Water.spill_mm_at(at + Vector3.UP * 0.1) == 0.0)
	var wave: Vector4 = pool.material_override.get_shader_parameter(&"contact_wave")
	t.check("one wave starts at the impact", wave.x == at.x and wave.y == at.z and wave.w > 0.0 and pool in Water._pool.rippling)
	Water._pool._process(0.2)
	t.check("the crest travels while the volume stays the same", pool._wave.z > 0.0 and pool.water == volume)
	Water._pool._process(0.20)
	Water._pool._process(0.15)
	t.check("the highlight ends and the shared animation stops",
			pool._wave == Vector4.ZERO and not pool in Water._pool.rippling and not Water._pool.is_processing())
	WaterDrain.record_wiped(pool.water)
	pool.queue_free()


func _rap(target: Node, at: Vector3) -> AudioStreamPlayer3D:
	Haptics.clear_recorded()
	Matter.play_contact(Matter.knock_on(target, -1, "", at), target, hand, at, at, -7.0)
	return scene.get_child(-1) as AudioStreamPlayer3D


func _pulse(frequency: float) -> bool:
	return Haptics.recorded.size() == 1 and Haptics.recorded[0].hand == hand and Haptics.recorded[0].frequency == frequency


func _is(node: Node, cue: String) -> bool:
	if node is AudioStreamPlayer3D:
		for take in Sounds.takes(cue):
			if node.stream == Sounds.decoded(take):
				return true
	return false
