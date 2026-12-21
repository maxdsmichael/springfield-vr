# Run through the actual fingertip controls and the real sliding joint.
extends Node

var _checks := 0
var _failures := 0


func run(app: Node) -> void:
	await _frames(10)
	var till = app.get_node_or_null("Groceries/Register")
	if not till or not till.drawer:
		_check(false, "register with drawer mounted")
		get_tree().quit(1)
		return
	var drawer: Slide = till.drawer
	app.player.spawn(Vector3(103.13,-.34,1.944),PI/2)
	await _frames(30)
	var block: String = app.lots[app.index.kwik].block
	_check(till._keys.size() == 12 and drawer.body.freeze, "twelve keys and latched tray")
	app.grid.set_power(block,false)
	till._keys[0].press()
	till._keys[11].press()
	await _frames(4)
	_check(drawer.body.freeze and not till._display.visible and till.cents == 0, "unpowered register")
	app.grid.set_power(block,true)
	for i in [6,3,1]:
		till._keys[i].press()
	_check(till.cents == 148 and till._segments.visible_instance_count == 28, "both displays show 1.48")
	till._keys[9].press()
	_check(till.cents == 0, "clear")
	for i in [0,1,2,10,8,2]:
		till._keys[i].press()
	_check(till.cents == 78903, "five digit limit")
	till._keys[11].press()
	await _frames(35)
	_check(drawer.offset() > .195 and drawer.offset() <= drawer.high + .003,"cash releases drawer on its runners")
	_check(till.cents == 78903, "sale stays displayed")
	till._keys[8].press()
	_check(till.cents == 3, "next sale")
	drawer.set_offset(.018)
	await _frames(36)
	_check(drawer.body.freeze and drawer.offset() < .001, "shuts and latches")
	till._keys[11].press()
	await _frames(31)
	_check(drawer.offset() > .195, "reopens")
	app.grid.set_power(block,false)
	_check(drawer.offset() > .195 and till.cents == 0, "blackout leaves the drawer in place")
	app.grid.set_power(block,true)
	drawer.tidy()
	_check(drawer.body.freeze and till._display.visible, "tidy and restore")
	await _desktop_checkout(app, till)
	print("CASH TOTAL ", "PASS" if not _failures else "FAIL"," checks=",_checks," failures=",_failures)
	get_tree().quit(1 if _failures else 0)


# Aim at the real caps from two clerk positions. A slanting ray used to
# press the next row as well, even though the key signals worked in isolation.
func _desktop_checkout(app: Node, till: Node) -> void:
	var previous := Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var head: Node3D = app.player.head
	var sequence := ["1","2","3","4","5","clear","6","7","8","9","0","clear","2","9","9","cash"]
	for at in [Vector3(102.95,-.34,1.944),Vector3(103.05,-.34,2.126)]:
		head.rotation = Vector3.ZERO
		app.player.spawn(at, PI/2)
		await _frames(18)
		var amount := 0
		for k in sequence:
			var button: PushButton = till._keys[till.KEYS.find(k)]
			var key := button.part as MeshInstance3D
			var bounds := key.mesh.get_aabb()
			head.look_at(key.to_global(bounds.get_center()+Vector3.UP*bounds.size.y*.5),Vector3.UP)
			await _frames(3)
			var event := InputEventKey.new()
			event.physical_keycode = KEY_Q
			event.pressed = true
			app.travel._input(event)
			await _frames(11)
			event.pressed = false
			app.travel._input(event)
			await _frames(10)
			if k == "clear":
				amount = 0
			elif k != "cash":
				amount = amount * 10 + int(k)
			var open: bool = till.drawer.offset() > .16
			_check(till.cents == amount and open == (k == "cash"),
					"desktop Q %s from %s reads %d expected %d" % [k,at,till.cents,amount])
		till.drawer.tidy()
	Input.mouse_mode = previous


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
	print("CASH ","PASS " if ok else "FAIL ",label)
