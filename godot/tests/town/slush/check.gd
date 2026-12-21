# PC town, --fixed-fps 72 -- --pc-detail --run-shot-script res://tests/town/slush/check.gd
extends Node

const EPS := .000002
const Valve := preload("res://town/slush/valve.gd")
var _grid: Node
var _site: int
var _checks := 0
var _failed := 0


func run(app: Node) -> void:
	await _frames(10)
	_grid = app.grid
	_site = app.index.kwik
	var grape := app.get_node_or_null("Slush/Grape") as Valve
	var cherry := app.get_node_or_null("Slush/Cherry") as Valve
	var cups: Array[Vessel] = []
	for label in ["coffee station mug 1","coffee station mug 2","counter coffee mug"]:
		var part: Node = app.house.get_node_or_null("kwik/" + label)
		if part:
			for child in part.get_children():
				if child is Vessel and child.body is RigidBody3D:
					cups.append(child)
	var ready := grape != null and cherry != null and cups.size() == 3 and is_instance_valid(WaterDrain.municipal)
	_check(ready,"two installed valves, municipal meter and three portable mugs")
	if ready:
		app.player.spawn(Vector3(101.17,-.34,-1.85),-PI/2)
		await _frames(10)
		app.player.head.look_at(grape.to_global(Valve.SPOUT))
		app.house.view.look(app.player.head)
		app.house.view.settle()
		await _frames(8)
		await _exercise(grape,cherry,cups)
	print("SLUSH TOTAL ", "FAIL" if _failed else "PASS", " checks=",_checks," failures=",_failed)
	if _failed:
		get_tree().quit(1)
		await get_tree().create_timer(60.0).timeout


func _exercise(grape: Valve,cherry: Valve,cups: Array[Vessel]) -> void:
	var block: String = _grid.block_of(_site)
	var before := _meter()
	var start := cups[0].water + cups[1].water + cups[2].water
	await _frames(5)
	_check(_meter() == before and not grape.is_physics_processing() and not cherry.is_physics_processing(),
			"no vessel, no flow, both asleep")
	_check(grape.to_global(Valve.SPOUT).distance_to(Vector3(101.893,.726,-2.065)) < .001 and
			cherry.to_global(Valve.SPOUT).distance_to(Vector3(101.893,.726,-1.635)) < .001,
			"nozzles coincide with shop barrels")
	# Exercise the actual Area3D callbacks. Never call the valves' tick or inject a fill.
	_place(cups[0],grape, .066)
	await _frames(8)
	_check(_meter() == before,"off-centre rim rejects the stream")
	_remove(cups[0],grape)
	await _frames(5)
	_grid.set_power(block,false)
	_place(cups[0],grape)
	await _frames(9)
	_check(_meter() == before and not grape._stream.visible,"cup seated during blackout")
	_grid.set_power(block,true)
	await _frames(18)
	var first := cups[0].water
	_check(first > .001 and cups[0].liquid.is_equal_approx(grape._tint) and grape._stream.visible
			and grape._paddle.position.z < 0,"grape opens under the mug, %.6f L" % first)
	_grid.set_power(block,false)
	var cut := _meter()
	await _frames(7)
	_check(_meter() == cut and cups[0].water == first and not grape._stream.visible,
			"mid-pour outage closes valve")
	_remove(cups[0],grape)
	await _frames(5)
	_grid.set_power(block,true)
	_place(cups[0],cherry)
	await _frames(18)
	var total := cups[0].water
	var expected := grape._tint.lerp(cherry._tint,1.0-first/maxf(total,EPS))
	_check(total > first and cups[0].liquid.is_equal_approx(expected),"cherry blends into existing grape by volume")
	_remove(cups[0],cherry)
	await _frames(6)
	_check(absf(cups[0].water-total) < EPS and not cherry._stream.visible and not cherry.is_physics_processing(),
			"withdrawal, change %.8f L, stream %s, ticking %s" %
			[cups[0].water-total,cherry._stream.visible,cherry.is_physics_processing()])
	_place(cups[1],grape)
	_place(cups[2],cherry)
	# Let a real rigid mug settle on the tray. This catches solid collision
	# hulls spanning the cavity that a frozen placement alone would miss.
	(cups[1].body as RigidBody3D).freeze = false
	await _frames(20)
	_check(grape._stream.visible and cherry._stream.visible,"simultaneous pours, tray supports a loose mug")
	var seconds := maxf(cups[1].holds,cups[2].holds)/Valve.LPS + .5
	await _frames(ceili(seconds*Engine.physics_ticks_per_second))
	_check(absf(cups[1].water-cups[1].holds*Valve.STOP) < EPS and
			absf(cups[2].water-cups[2].holds*Valve.STOP) < EPS,"both stop below brim")
	var delivered := _meter()-before
	var received := cups[0].water + cups[1].water + cups[2].water - start
	_check(absf(delivered-received) < EPS and delivered > 0,
			"kwik meter %.8f L, mug increase %.8f L" % [delivered,received])
	_check(not grape.is_physics_processing() and not cherry.is_physics_processing()
			and not grape._stream.visible and not cherry._stream.visible,"sleep with full cups still in place")


func _place(cup: Vessel,valve: Valve,side := 0.0) -> void:
	var foot := valve.to_global(Vector3(side,.042,Valve.SPOUT.z))
	cup.body.global_position += foot-cup.global_position


func _remove(cup: Vessel,valve: Valve) -> void:
	cup.body.global_position += valve.global_basis.z*.30


func _meter() -> float:
	return _grid.meter(_site).water_litres


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
	print("SLUSH ","PASS " if ok else "FAIL ",label)
