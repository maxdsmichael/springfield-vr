# Run in the town with --pc-detail --run-shot-script res://tests/town/climate.gd.
# The air inside the town's buildings and the family cars (lib/climate), in the real town. Nothing here
# sets a film on any glass: the test changes the weather, the hour or the power, and waits.
# For pictures, run it in a desktop window (no --headless) and add --views with an existing local folder.
extends Node

const MoistAir := preload("res://lib/climate/moist_air.gd")

var _app: Node
var _clock: Node
var _air: RefCounted
var _errors := 0
var _checks := 0
var _folder := ""
var _camera: Camera3D


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_errors += 1
		print("FAIL ", label)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


# Mean frost over the middles of a kind's windows, the coldest and the warmest building of it.
func _of(kinds: Array, storm := -1) -> Array:
	var rime := 0.0
	var mist := 0.0
	var low := 99.0
	var high := -99.0
	var count := 0
	for lot: RefCounted in _air.lots:
		if not lot.kind in kinds or (storm >= 0 and int(lot.storm) != storm):
			continue
		rime += lot.middle.rime()
		mist += lot.middle.mist()
		low = minf(low, lot.temp)
		high = maxf(high, lot.temp)
		count += 1
	return [rime / maxi(count, 1), low, high, count, mist / maxi(count, 1)]


func _report(title: String) -> void:
	var sky: RefCounted = _clock.sky
	print("TOWN AIR %s: %.1f out, wind %.0f m/s" % [title, sky.temp, sky.wind])
	for row: Array in [["homes, one sheet", _air.HOMES, 0], ["homes, storm windows", _air.HOMES, 1], ["shops", ["shop", "king-toots", "kwik"], -1],
			["tavern", ["moes"], -1], ["offices", ["office", "plant", "plant-office"], -1], ["school", ["school", "school-commons"], -1],
			["church", ["church"], -1], ["warehouses", ["warehouse"], -1]]:
		var got := _of(row[1], row[2])
		print("TOWN AIR   %-21s %3d  indoors %5.1f to %5.1f  frost %.2f  mist %.2f" % [row[0], got[3], got[1], got[2], got[0], got[4]])


func run(app: Node) -> void:
	_app = app
	var weather: Node = app.weather
	_clock = weather.climate
	_air = app.indoors
	var sky: RefCounted = _clock.sky
	var lights: Node = app.shells.lights
	var args := OS.get_cmdline_user_args()
	if "--views" in args and DisplayServer.get_name() != "headless":
		_folder = args[args.find("--views") + 1]
	_check(_air != null and _air.lots.size() > 200, "the town's buildings have air of their own")
	_check(lights.glazing.get_shader_parameter("films") == _air.table and _air.table != null, "and their glass reads it")
	var seen := {}
	var doubled := false
	for lot: RefCounted in _air.lots:
		doubled = doubled or seen.has(lot.slot)
		seen[lot.slot] = true
	_check(not doubled, "each building has a place of its own in the table")

	# A grey winter afternoon that has gone on for hours.
	app.house.solar_hour = 15.0
	app.house.daylight_changed.emit(15.0)
	weather.configure("cloudy", "winter")
	_clock.finish()
	_report("grey afternoon")
	var homes := _of(_air.HOMES)
	var sheds := _of(["warehouse"])
	var church := _of(["church"])
	var shops := _of(["shop"])
	_check(homes[1] > 17.5 and homes[2] < 23.5 and homes[2] - homes[1] > 1.5, "homes are warm, each to its own thermostat")
	_check(shops[1] > 17.0, "shops are warm while they are open")
	_check(sheds[2] < sky.temp + 6.0 and sheds[1] > sky.temp - .5, "warehouses have no heating: they are a few degrees above the street")
	_check(church[1] > 5.0 and church[2] < 11.0, "the church is only kept from freezing")
	var filmed := 0
	for lot: RefCounted in _air.lots:
		if lot.sent != Vector4.ZERO:
			filmed += 1
	# The dampest homes have wet rims on any cold day. No more than that.
	var worst := 0.0
	for lot: RefCounted in _air.lots:
		worst = maxf(worst, maxf(lot.sent.x, lot.sent.z))
	_check(filmed < _air.lots.size() / 10 and worst < .2, "a grey day leaves the town's glass clear but for a few wet rims: %d, %.2f" % [filmed, worst])
	var cold := PackedStringArray()
	var cool := PackedStringArray()
	for lot: RefCounted in _air.lots:
		if lot.heater == 0.0:
			cold.append(lot.id)
		elif not _air.heated(lot, 21.5):
			cool.append(lot.id)
	print("TOWN AIR no heating at all (%d): %s" % [cold.size(), ", ".join(cold)])
	print("TOWN AIR heating turned down by half past nine at night (%d): %s" % [cool.size(), ", ".join(cool)])
	_clock.advance(3.0 * 3600.0)
	var busy := false
	for i in 40:
		busy = _air.advance(_clock.STEP)
	_check(not busy, "nothing changes: the town's air goes to sleep")
	await _view("1-grey")

	# What a new day costs: every building and every room worked out afresh, once, while the town loads.
	var began := Time.get_ticks_usec()
	_air.settle()
	var town_ms := (Time.get_ticks_usec() - began) / 1000.0
	began = Time.get_ticks_usec()
	_clock.rooms.settle()
	var house_ms := (Time.get_ticks_usec() - began) / 1000.0
	print("TOWN AIR settling for a new day takes %.0f ms for the town's buildings and %.0f ms for the house" % [town_ms, house_ms])
	_check(town_ms < 400.0 and house_ms < 400.0, "a new day is worked out in well under half a second")

	# The blizzard comes in.
	var started := Time.get_ticks_usec()
	weather.configure("blizzard", "winter")
	_clock.advance(240.0)
	var early := _of(_air.HOMES, 0)
	_clock.advance(360.0)
	var spent := (Time.get_ticks_usec() - started) / 1000.0
	print("TOWN AIR ten minutes of everything (house, cars, town) took %.0f ms: %.2f ms a tick" % [spent, spent / 150.0])
	_report("blizzard, 10 minutes in (30 s at the wall clock)")
	await _view("2-blizzard-10-min")
	var plain := _of(_air.HOMES, 0)
	_clock.advance(1200.0)
	_report("blizzard, 30 minutes in")
	await _view("3-blizzard-30-min")
	plain = _of(_air.HOMES, 0)
	var storm := _of(_air.HOMES, 1)
	sheds = _of(["warehouse"])
	church = _of(["church"])
	_check(early[0] < .1, "four minutes in, hardly a home has frost yet: %.2f" % early[0])
	_check(plain[0] > .6, "half an hour in, warm homes with one sheet of glass have frosted: %.2f" % plain[0])
	_check(storm[0] < .5 * plain[0], "homes with storm windows much less: %.2f" % storm[0])
	_check(sheds[0] < .4 * plain[0], "and unheated warehouses far less than warm homes: %.2f" % sheds[0])
	_check(plain[1] > 16.0, "the homes are still warm behind their frost")
	_clock.advance(3.0 * 3600.0)
	_report("blizzard, three and a half hours in")
	await _view("4-blizzard-3-hours")
	var later := _of(["warehouse"])
	_check(later[0] < sheds[0] + .2 and later[0] < .5, "a warehouse never gathers more than a thin frost, however long it blows: %.2f" % later[0])
	_check(later[2] < sky.temp + 8.0, "its air is nearly as cold as the street by then")
	_check(_of(_air.HOMES, 0)[0] > .97, "while the warm homes have frosted right over")
	var texel: Color = _air._image.get_pixel(_air.lots[0].slot.x, _air.lots[0].slot.y)
	_check(is_equal_approx(texel.b, _air.lots[0].sent.z) or absf(texel.b - _air.lots[0].sent.z) < .01, "the table has what the model has")

	# A block loses its power.
	var victim: RefCounted
	for lot: RefCounted in _air.lots:
		if lot.kind == "house" and not lot.storm:
			victim = lot
			break
	var block: String = app.grid.block_of(victim.index)
	var before: float = victim.temp
	app.grid.set_power(block, false)
	_check(not app.grid.has_power(victim.index), "a block's breaker opens")
	_clock.advance(3.0 * 3600.0)
	print("TOWN AIR three hours without power in block %s: %s is at %.1f, was %.1f" % [block, victim.id, victim.temp, before])
	_check(victim.temp < before - 4.0 and victim.temp > sky.temp, "a home without power cools")
	app.grid.set_power(block, true)

	# Summer.
	weather.configure("clear", "summer")
	filmed = 0
	for lot: RefCounted in _air.lots:
		if lot.sent != Vector4.ZERO:
			filmed += 1
	_check(filmed == 0 and sky.settled(), "summer leaves the town's glass clear")
	await _cars()
	print("TOWN CLIMATE checks=%d failures=%d" % [_checks, _errors])
	get_tree().quit(1 if _errors else 0)


# The family cars, with their real doors and their real glass.
func _cars() -> void:
	var cars := []
	for b: Node in _app.house.behaviours:
		if b.get("cabin") != null:
			cars.append(b)
	_check(cars.size() == 2, "both family cars have a cabin with air: %d" % cars.size())
	_app.house.solar_hour = 20.0
	_app.house.daylight_changed.emit(20.0)
	_app.weather.configure("blizzard", "winter")
	for car: Node in cars:
		var cabin: RefCounted = car.cabin
		_check(cabin.hidden() == 0.0, "a car that has stood shut and empty has clear glass inside")
		var glass := 0
		var painted := 0
		for g: RefCounted in cabin._glass:
			glass += 1
			var coat: RefCounted = car.wash._coats.get(g.mesh)
			if coat and not coat.glass.is_empty():
				painted += 1
		# A shader that does not compile has no uniforms to list. The paint would be blank.
		var compiled := true
		for g: RefCounted in cabin._glass:
			var coat: RefCounted = car.wash._coats.get(g.mesh)
			for paint: ShaderMaterial in coat.glass:
				compiled = compiled and not paint.shader.get_shader_uniform_list().is_empty()
		_check(compiled, "and its paint compiles")
		print("TOWN AIR %s: %d panes of glass, %d on a washable part" % [car.name, glass, painted])
		await _car_view(car)
		_check(glass >= 6 and painted == glass, "every pane of it is glass that can show a film")


func _view(title: String) -> void:
	if _folder == "":
		return
	_film_camera()
	# The street in front of the house, looking along it, and then the shops.
	var home: Dictionary = _app.lots[_app.index.home]
	var c: Vector2 = home.rect.get_center()
	var spots := [[Vector3(c.x - 22.0, 1.7, home.street - 3.5), Vector3(c.x + 30.0, 2.6, home.street + 9.0)],
			[Vector3(c.x + 4.0, 1.7, home.street - 3.0), Vector3(c.x + 4.0, 2.4, home.street + 12.0)]]
	# A warehouse, a flat and a shop, each from its own street.
	var shop := ""
	for lot: Dictionary in _app.lots:
		if lot.kind == "shop" and shop == "":
			shop = lot.id
	for lot: Dictionary in _app.lots:
		if lot.id in ["F3-n1", "A1-s1", shop]:
			var mid: Vector2 = lot.rect.get_center()
			var road: float = lot.get("street", mid.y + 14.0)
			var out := signf(road - mid.y)
			spots.append([Vector3(mid.x + 5.0, 1.7, mid.y + out * (lot.rect.size.y * .5 + 9.0)), Vector3(mid.x, 2.6, mid.y)])
	for i in spots.size():
		_camera.global_position = spots[i][0]
		_camera.look_at(spots[i][1])
		await _frames(8)
		get_viewport().get_texture().get_image().save_png(_folder.path_join("town-%s-%d.png" % [title, i]))


func _film_camera() -> void:
	if _camera == null:
		_camera = Camera3D.new()
		add_child(_camera)
		_camera.make_current()
		_camera.far = 400.0


# A picture of a car's glass with a posed film on it, to see that the paint draws what the cabin
# sends. The film here is set by hand, so this shows the paint and not the weather.
func _car_view(car: Node) -> void:
	if _folder == "":
		return
	_film_camera()
	var cabin: RefCounted = car.cabin
	var screen: MeshInstance3D = cabin._glass[0].mesh
	for g: RefCounted in cabin._glass:
		for pane: RefCounted in [g.middle, g.rim, g.low]:
			if pane:
				pane.ice = .1
		cabin._show(g)
	# The glass is part of the body's mesh, so aim at the middle of its box, from the front and the back.
	var box := screen.get_aabb()
	var at := screen.global_transform * (box.get_center() + Vector3(0, box.size.y * .2, 0))
	var along := screen.global_basis.z.normalized()
	for i in 2:
		_camera.global_position = at + along * (2.3 if i == 0 else -2.3) + screen.global_basis.x.normalized() * .9 + Vector3(0, .35, 0)
		_camera.look_at(at)
		await _frames(8)
		get_viewport().get_texture().get_image().save_png(_folder.path_join("town-car-%s-%d.png" % [String(car.name).get_slice(" ", 0), i]))
	cabin.reset()
