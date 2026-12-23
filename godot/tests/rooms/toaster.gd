# The existing paddle still sets the cycle. On PC the small wheel next
# to it changes the time, even after the lever has latched.
extends RefCounted

const Spoken := preload("res://tests/spoken.gd")


func run(t: Node) -> void:
	var toast: Node = t._behaviour("toaster (", "kitchen")
	t.check("the toaster and paddle are fitted", toast and toast.lever)
	if not toast:
		return
	await _advice(t, toast)
	if not Settings.pc_detail:
		t.check("standard keeps the original two-second toaster", not toast.dial and not toast.lift
				and toast.duration == 2.0 and not toast.is_processing())
		return
	t.check("the PC toaster has a lift and shade wheel", toast.dial and toast.lift)
	if not toast.dial or not toast.lift:
		return
	var lever: PushButton = toast.lever
	var dial: Knob = toast.dial
	t.check("a fresh slice stands in each slot", toast.bread.size() == 2)
	if toast.bread.size() < 2:
		return
	var slice: Carried = toast.bread[0]
	var other: Carried = toast.bread[1]
	var up := slice.body.global_position
	var hz := Engine.physics_ticks_per_second
	t.app.player.spawn(lever.part.global_position + Vector3(.24, -1.01, .87), 0)
	await t._frames(8)
	var rest: Vector3 = toast.lift.global_position
	var origin := dial.part.global_position
	var before: Basis = t.left.global_basis
	await t._go(t.left, origin)
	await t._grip(t.left, true)
	t.check("pinching the wheel leaves the toaster on the counter", dial.holder == t.left and not lever.thing.holder)
	var axis := dial.part.global_basis * dial.axis
	for i in 12:
		t.left.global_basis = Basis(axis, deg_to_rad(4.0 * (i+1))) * before
		await t.get_tree().process_frame
	await t._grip(t.left, false)
	t.left.global_basis = before
	await t._go(t.left, origin + Vector3.UP * .33)
	t.check("two marks clockwise snap to 2.64 seconds", is_equal_approx(toast.duration, 2.64)
			and is_equal_approx(dial.angle, toast.STEP * 2.0))
	await t._press(lever)
	await t._frames(hz / 2)
	t.check("the real paddle lowers both racks and the elements heat", lever.stays and lever.depth > .035
			and is_equal_approx(rest.y - toast.lift.global_position.y, lever.depth)
			and is_equal_approx(toast.heat, 1.0))
	t.check("the slices descend with the rack and both start to toast",
			absf(up.y - slice.body.global_position.y - lever.depth) < .002 and toast.shade[0] > .05
			and is_equal_approx(toast.shade[0], toast.shade[1]))
	_grip_cue(t, lever.thing, true)
	var left: float = toast._timer.time_left
	dial.turn_to(0.0)
	toast._set_shade(null)
	t.check("turning back counts the time already elapsed", absf(left - toast._timer.time_left - .64) < .001)
	t.app.house.set_mains(false)
	var partial: float = toast.shade[0]
	t.check("lost supply releases the spring but retains residual heat", not lever.stays
			and toast._timer.is_stopped() and toast.heat > .95)
	await t._frames(hz / 4)
	t.check("the carriage rises while the case cools", rest.distance_to(toast.lift.global_position) < .001
			and toast.heat > 0.0 and toast.heat < .92)
	await t._press(lever)
	await t._frames(hz)
	t.check("unpowered it stays cold and asleep", not lever.stays and not toast.is_processing() and toast.heat == 0.0)
	_grip_cue(t, lever.thing, false)
	t.check("the outage lifted the slices without further browning", up.distance_to(slice.body.global_position) < .002
			and toast.shade[0] == partial)
	await t._go(t.left, up + Vector3.UP * .04)
	await t._grip(t.left, true)
	t.check("pinching the crust picks up just one slice", slice.holder == t.left and not lever.thing.holder)
	await t._go(t.left, up + Vector3(.33,.32,.06))
	t.app.house.set_mains(true)
	dial.turn_to(dial.low)
	toast._set_shade(null)
	await t._press(lever)
	await t._frames(hz * 2)
	t.check("the light setting releases on its own and the wires cool", not lever.stays
			and is_equal_approx(toast.duration, 1.04) and toast.heat == 0.0 and not toast.is_processing())
	t.check("only the slice inside browned", toast.shade[0] == partial and toast.shade[1] > partial + .2)
	await t._go(t.left, up + Vector3.UP * .115)
	await t._frames(12)
	await t._grip(t.left, false)
	await t._frames(6)
	t.check("releasing over the opening seats the bread in the empty slot", slice.seat == lever.thing
			and up.distance_to(slice.body.global_position) < .002 and other.seat == lever.thing)
	await t._press(lever)
	await t._frames(6)
	toast.tidy()
	t.check("tidying restores the centre mark and cancels heat immediately", toast.duration == 2.0
			and dial.angle == 0.0 and not lever.stays and toast.heat == 0.0
			and toast._timer.is_stopped() and not toast.is_processing() and toast.shade[0] == 0.0 and toast.shade[1] == 0.0)


# With episodes, an empty toaster pushed down gets some advice: it pops when that is over, or when a hand takes
# the lever to lift it. After the second piece it is just a toaster for some minutes.
func _advice(t: Node, toast: Node) -> void:
	var lever: PushButton = toast.lever
	toast.voice.lend([Spoken.CLIP, Spoken.CLIP])
	var take_out := func() -> void:   # tidying puts the bread back in
		for i in toast.bread.size():
			toast.bread[i].knock_free()
			toast.bread[i].body.global_position += Vector3(-0.3, 0.5, 0.25 * i)
	if not toast.bread.is_empty():
		toast._on_pressed(null)
		t.check("with bread in it, it is just a toaster", lever.stays and not toast.voice.talking() and not toast._timer.is_stopped())
		toast.tidy()
		take_out.call()
	await t._press(lever)
	t.check("empty and pushed down, somebody is about to speak", lever.stays and toast.voice.talking() and not toast.voice.player.playing)
	t.check("from the toaster", await Spoken.begins(t, toast.voice, 1)
			and toast.voice.player.global_position.distance_to(lever.part.global_position) < 0.1)
	t.check("the lever stays down while he speaks", lever.stays)
	await Spoken.quiet(t, toast.voice)
	t.check("and pops when he has finished", not lever.stays)
	await Spoken.wait(t, 0.3)
	await t._press(lever)
	t.check("the next time the other piece", await Spoken.begins(t, toast.voice, 2))
	if lever.grip:
		var at := lever.part.global_transform * (lever.part as MeshInstance3D).mesh.get_aabb().get_center()
		await t._go(t.left, at + Vector3(0, 0.2, 0.2))
		await t._go(t.left, at)
		await t._grip(t.left, true)
		t.check("a hand that takes the lever ends it early", lever.grip.holder == t.left and not lever.stays and not toast.voice.talking())
		await t._go(t.left, at + Vector3(0, 0.05, 0))
		await t._grip(t.left, false)
		await t._go(t.left, at + Vector3(0, 0.3, 0.2))
	toast._pop()
	await Spoken.quiet(t, toast.voice)
	await Spoken.wait(t, 0.3)
	await t._press(lever)
	t.check("then it is just a toaster again", lever.stays and not toast.voice.talking() and not toast._timer.is_stopped())
	toast.tidy()
	take_out.call()
	await Spoken.wait(t, 0.3)   # the lever comes up
	await t._press(lever)
	t.check("a tidied one begins again", await Spoken.begins(t, toast.voice, 1))
	toast.supply_changed(false)
	t.check("a power cut silences him, and none comes without power", not toast.voice.talking() and not toast.voice.say())
	toast.supply_changed(true)
	toast.voice.say(0.0)
	toast.tidy()
	t.check("tidying silences it without a pop", not lever.stays and not toast.voice.talking() and await Spoken.quiet(t, toast.voice))
	toast.voice.lend([])
	take_out.call()
	await Spoken.wait(t, 0.3)
	await t._press(lever)
	t.check("without episodes it only toasts", lever.stays and not toast.voice.talking() and not toast._timer.is_stopped())
	toast.tidy()
	await t._frames(6)


func _grip_cue(t: Node, item: Carried, warm: bool) -> void:
	var previous := Haptics.recording
	Haptics.clear_recorded()
	Haptics.recording = true
	t.app.grabber._pickup_feedback(t.right, item, true)
	Haptics.recording = previous
	var pulses := Haptics.recorded
	t.check("one grip pulse, longer only while warm", pulses.size() == 1 and pulses[0].hand == t.right
			and (pulses[0].frequency == 136.0 and pulses[0].seconds == .076) == warm)
	Haptics.clear_recorded()
