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
	print("CASH offset ",drawer.offset())
	_check(drawer.offset() > .195 and drawer.offset() <= drawer.high + .003,"cash releases drawer on its runners")
	_check(till.cents == 78903, "sale stays displayed")
	till._keys[8].press()
	_check(till.cents == 3, "next sale")
	drawer.set_offset(.018)
	await _frames(36)
	print("CASH shut ",drawer.offset()," freeze ",drawer.body.freeze," contacts ",drawer.body.get_colliding_bodies()," active ",drawer.is_physics_processing())
	_check(drawer.body.freeze and drawer.offset() < .001, "shuts and latches")
	till._keys[11].press()
	await _frames(31)
	_check(drawer.offset() > .195, "reopens")
	app.grid.set_power(block,false)
	_check(drawer.offset() > .195 and till.cents == 0, "blackout leaves the drawer in place")
	app.grid.set_power(block,true)
	drawer.tidy()
	_check(drawer.body.freeze and till._display.visible, "tidy and restore")
	print("CASH TOTAL ", "PASS" if not _failures else "FAIL"," checks=",_checks," failures=",_failures)
	get_tree().quit(1 if _failures else 0)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
	print("CASH ","PASS " if ok else "FAIL ",label)
