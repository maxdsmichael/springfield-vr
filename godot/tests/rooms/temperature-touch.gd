# Exercise the same grip path for a mug, its contents and the loose ice.
extends RefCounted

var dishes := preload("res://tests/rooms/freezing.gd").new()


func run(t: Node) -> void:
	var grab: HandGrabber = t.app.grabber
	var mug := dishes._vessel(t, "blue mug")
	var item := t._holdable("Loose blue mug", "kitchen") as Carried
	t.check("a portable mug is available", mug and item and mug.body == item.body)
	if not mug or not item:
		return
	var tap: Node = t._behaviour("tap", "kitchen")
	t.check("missing solids and the sink have no portable vessel",
			Vessel.on_body(null) == null and tap and Vessel.on_body(tap.basins[0].body) == null)
	mug.add(.06, Water.COLOUR, Water.HOT_TAP)
	var mild := _take(grab, t.left, item)
	t.check("normal hot tap water gives the usual grip", mug.thermal_state() == 0 and _ordinary(mild))
	grab.release(t.left)
	mug.warm(.6, Time.get_ticks_msec())
	var hot := _take(grab, t.left, item)
	if not Settings.pc_detail:
		t.check("the standard house keeps its original grip", Vessel.on_body(item.body) == null and _ordinary(hot))
		grab.release(t.left)
		t.app.house.tidy()
		return
	t.check("the hot mug gives its new hand one long pulse", Vessel.on_body(item.body) == mug
			and mug.thermal_state() == 1 and _pulse(hot, t.left, 136.0, .076) and grab.held(t.left) == item)
	var other := _take(grab, t.right, item)
	t.check("the other grip gets its own pulse", _pulse(other, t.right, 136.0, .076) and grab.held(t.right) == item)
	grab.release(t.right)
	grab.release(t.left)
	mug.take(mug.water, &"drunk")
	t.check("drinking the last sip clears the cue immediately", mug.thermal_state() == 0)
	mug.tidy()

	var fridge: Node = t._behaviour("fridge", "kitchen")
	var box: AABB = fridge._freezer_box
	var shelf := box.get_center()
	shelf.y = box.position.y + .002
	dishes._place(mug, shelf)
	mug.add(.06)
	await t._frames(4)
	mug.ice.advance(90.0)
	dishes._place(mug, Vector3(6.14, 1.05, -1.6))
	var cold := _take(grab, t.left, item)
	t.check("ice inside the mug gives one short high pulse", mug.thermal_state() == -1
			and _pulse(cold, t.left, 210.0, .036))
	grab.release(t.left)
	var piece: Node = t.app.weather.loose_ice.available()
	if piece and mug.ice.litres > 0.0:
		piece.fill(mug)
		piece.global_position = t.right.global_position
		var loose := _take(grab, t.right, piece.grip)
		t.check("the cold cue follows the block out of the mug", mug.thermal_state() == 0
				and _pulse(loose, t.right, 210.0, .036))
	else:
		t.check("the frozen portion can be lifted", false)
	t.app.house.tidy()
	await t._frames(4)


func _take(grab: HandGrabber, hand: XRController3D, item: Carried) -> Array[Dictionary]:
	var was_recording := Haptics.recording
	Haptics.clear_recorded()
	Haptics.recording = true
	grab.take(hand, item)
	Haptics.recording = was_recording
	var pulses := Haptics.recorded.duplicate()
	Haptics.clear_recorded()
	return pulses


func _ordinary(pulses: Array[Dictionary]) -> bool:
	# Without a collision hand the standard grip is silent.
	return pulses.is_empty() or (pulses.size() == 1 and pulses[0].frequency == 195.0)


func _pulse(pulses: Array[Dictionary], hand: XRController3D, hz: float, seconds: float) -> bool:
	return pulses.size() == 1 and pulses[0].hand == hand and pulses[0].frequency == hz \
			and pulses[0].seconds == seconds and pulses[0].strength > .28
