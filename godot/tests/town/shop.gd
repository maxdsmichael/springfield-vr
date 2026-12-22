# Walk in and out of the store and listen. --pc-detail --run-shot-script res://tests/town/shop.gd
extends Node

const NAMES := ["shop_bell", "shop_door_open", "shop_door_close", "till_key", "till_open", "till_shut", "slide_shut"]
const STREET := Vector3(100, -.34, 10)
const DOORSTEP := Vector3(100, -.34, 3)
const AISLE := Vector3(100, -.34, .5)
var _names := {}
var _heard: Array[String] = []
var _checks := 0
var _failures := 0


func run(app: Node) -> void:
	await _frames(10)
	for sound: String in NAMES:
		_check(not Sounds.takes(sound).is_empty(), sound + " is shipped")
		for take in Sounds.takes(sound):
			_names[take] = sound
	get_tree().node_added.connect(_added)
	var hum = app.get_node("Groceries/Hum")
	var block: String = app.lots[app.index.kwik].block
	app.player.spawn(STREET, 0)
	await _frames(120)
	_check(_playing(hum) == 0, "nothing hums from the street")
	_heard.clear()
	app.player.spawn(DOORSTEP, 0)
	await _frames(20)
	_check(_heard.count("shop_bell") == 1 and _heard.count("shop_door_open") == 1, "one bell and one door, heard %s" % [_heard])
	_heard.clear()
	app.player.spawn(AISLE, 0)
	await _frames(100)
	_check(_heard == ["shop_door_close"], "the doors close behind you, heard %s" % [_heard])
	_check(_playing(hum) == hum.PLACES.size(), "every machine hums inside")
	app.grid.set_power(block, false)
	_check(_playing(hum) == 0, "a power cut silences them")
	app.grid.set_power(block, true)
	_check(_playing(hum) == hum.PLACES.size() and not hum.is_processing() and not hum.is_physics_processing(), "power starts them again")
	var till = app.get_node("Groceries/Register")
	_heard.clear()
	till._keys[3].press()
	till._keys[11].press()
	till._keys[11].press()
	await _frames(35)
	_check(_heard.count("till_key") == 3 and _heard.count("till_open") == 1, "keys click, the open drawer rings once, heard %s" % [_heard])
	till.drawer.set_offset(.018)
	await _frames(40)
	_check(_heard.count("till_shut") == 1 and not _heard.has("slide_shut"),
			"the till shuts once with its own sound, heard %s" % [_heard])
	app.player.spawn(STREET, 0)
	await _frames(20)
	_check(_playing(hum) == 0, "the hum stays in the store")
	print("SHOP TOTAL ", "FAIL" if _failures else "PASS", " checks=", _checks, " failures=", _failures)
	if _failures:
		get_tree().quit(1)
		await get_tree().create_timer(60.0).timeout


func _added(node: Node) -> void:
	if not node is AudioStreamPlayer3D:
		return
	# The sound worker can finish between opening and closing the drawer.
	# Compare with the decoded take available when this player starts.
	for take: AudioStream in _names:
		if node.stream == take or node.stream == Sounds.decoded(take):
			_heard.append(_names[take])
			return


func _playing(hum: Node) -> int:
	var count := 0
	for voice: AudioStreamPlayer3D in hum._voices:
		count += int(voice.playing)
	return count


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
	print("SHOP ", "PASS " if ok else "FAIL ", label)
