# --headless --xr-mode off --script res://tests/town/vehicle/car_snow.gd
# What the weather leaves on the outside of a car (lib/climate/car_shell.gd), and the sheet of snow
# that is drawn there and cleared by hand (lib/car_snow.gd). Nothing here puts snow on the car. Each
# check is what a sky, an engine and a brush leave on it.
extends SceneTree

const Climate := preload("res://lib/climate/climate.gd")
const Shell := preload("res://lib/climate/car_shell.gd")
const MoistAir := preload("res://lib/climate/moist_air.gd")
const CarSnow := preload("res://lib/car_snow.gd")

# A car's top, front to back: metres along it, and metres up. A saloon.
const PROFILE := [[-2.24, .84], [-.98, .89], [-.80, 1.06], [-.47, 1.38], [.98, 1.38], [1.50, .92], [2.24, .90]]


# What the shell needs of a car (behaviours/marges_car.gd), and no more.
class Stand extends Node3D:
	var app := App.new()
	var shell: RefCounted
	var sedan := true
	var car: Node3D
	var prop := MeshInstance3D.new()
	var wash := Paint.new()
	var lids: Array = []
	var doors: Array = []
	var _gate: Node
	var wipers_on := false


# What it needs of the wash (lib/car_wash.gd). It keeps what the glass paint was told.
class Paint extends Node:
	const BLADES := Vector4(-.144, .480, .090, .590)
	const ARC := Vector2(.090, 1.745)
	var body: MeshInstance3D
	var told := {}
	var film := Vector2.ZERO

	func panels() -> Dictionary:
		return {body: Transform3D.IDENTITY}

	func inside(_mesh: MeshInstance3D, parameter: StringName, value: Variant) -> void:
		told[parameter] = value

	func screen_film(powder: float, water: float) -> void:
		film = Vector2(powder, water)


class Home extends Node3D:
	var behaviours: Array = []


class App extends Node3D:
	var house := Home.new()


class Lid extends Node:
	var part := MeshInstance3D.new()
	var lifted := 0.0

	func angle() -> float:
		return lifted


var checks := 0
var errors := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(what)


# The top of a car, as one mesh.
func _body() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in PROFILE.size() - 1:
		var a := Vector3(-.8, PROFILE[i][1], PROFILE[i][0])
		var b := Vector3(.8, PROFILE[i][1], PROFILE[i][0])
		var c := Vector3(.8, PROFILE[i + 1][1], PROFILE[i + 1][0])
		var d := Vector3(-.8, PROFILE[i + 1][1], PROFILE[i + 1][0])
		for point: Vector3 in [a, b, c, a, c, d]:
			tool.add_vertex(point)
	return tool.commit()


func _stand() -> Stand:
	var one := Stand.new()
	root.add_child(one)
	one.add_child(one.app)
	one.app.add_child(one.app.house)
	one.app.house.behaviours.append(one)
	one.prop.mesh = _body()
	one.add_child(one.prop)
	one.wash.body = one.prop
	one.add_child(one.wash)
	var hood := Lid.new()
	hood.part.name = "moving car hood"
	one.add_child(hood)
	one.add_child(hood.part)
	one.lids.append(hood)
	return one


# Parked under the sky with a cold engine, for this many simulated seconds.
func _park(shell: Shell, seconds: float, engine := NAN, speed := 0.0, wipers := false) -> bool:
	var busy := false
	var t := 0.0
	while t < seconds:
		shell.sky.advance(4.0)
		var warm: float = shell.sky.temp if is_nan(engine) else engine
		busy = shell.step(4.0, shell.sky.temp, shell.sky.ratio, true, speed, warm, shell.sky.temp, wipers)
		t += 4.0
	return busy


func _ledger(shell: Shell, what: String) -> void:
	var worst := 0.0
	for top in shell.tops:
		worst = maxf(worst, absf(top.counted() - top.fell))
	_check(worst < 1e-6, "Every gram is accounted for: " + what)


# The shape of the sheet, on a plain body: a flat top, a slope of 45 degrees down its front as a
# screen has, and a shoulder of 60 degrees down each side as a wing has.
func _shape() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quads := [
		[Vector3(-.6, 1.4, -1), Vector3(.6, 1.4, -1), Vector3(.6, 1.4, 1), Vector3(-.6, 1.4, 1)],
		[Vector3(-.6, .9, -1.5), Vector3(.6, .9, -1.5), Vector3(.6, 1.4, -1), Vector3(-.6, 1.4, -1)],
		[Vector3(.6, 1.4, -1), Vector3(.9, .88, -1), Vector3(.9, .88, 1), Vector3(.6, 1.4, 1)],
		[Vector3(-.9, .88, -1), Vector3(-.6, 1.4, -1), Vector3(-.6, 1.4, 1), Vector3(-.9, .88, 1)]]
	for quad: Array in quads:
		for corner: int in [0, 1, 2, 0, 2, 3]:
			tool.add_vertex(quad[corner])
	var body := MeshInstance3D.new()
	body.mesh = tool.commit()
	var sheet := CarSnow.new()
	_check(sheet.fit({body: Transform3D.IDENTITY}), "A sheet is laid on a plain body")
	_check(sheet.depth_at(Vector3(0, 1.4, 0)) >= 0.0, "Snow lies on the flat top")
	_check(sheet.depth_at(Vector3(0, 1.15, -1.25)) >= 0.0, "and on a slope of 45 degrees that runs along the car, as a screen does")
	_check(sheet.depth_at(Vector3(.75, 1.14, 0)) < 0.0 and sheet.depth_at(Vector3(-.75, 1.14, 0)) < 0.0,
			"A shoulder of 60 degrees down the side holds none")
	var arrays := sheet.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var rims: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var seen := {}
	var inside := 0
	var edge := 0
	var off := 0
	var widest := 0.0
	for i in points.size():
		seen[Vector2i(roundi(points[i].x * 1000.0), roundi(points[i].z * 1000.0))] = true
		if rims[i].x > .999:
			inside += 1
		elif rims[i].x >= .5:
			edge += 1
			widest = maxf(widest, absf(points[i].x))
		else:
			off += 1
	_check(seen.size() == points.size(), "No two points of the sheet stand over one place: it has no walls")
	_check(inside > 400 and edge > 100 and off > 50, "It has level snow inside, a rim round that, and a ring of points off the snow: %d, %d, %d" % [inside, edge, off])
	_check(widest < .66, "The rim stops at the top of the shoulders, %.2f m out" % widest)
	# The line where the snow ends: no point of full snow is beside a point off the snow. Between them
	# the snow comes down over two cells or more, and that is what rounds its edge.
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var sudden := 0
	for i in range(0, index.size(), 3):
		var low := minf(rims[index[i]].x, minf(rims[index[i + 1]].x, rims[index[i + 2]].x))
		var high := maxf(rims[index[i]].x, maxf(rims[index[i + 1]].x, rims[index[i + 2]].x))
		if high > .999 and low < .5:
			sudden += 1
	_check(sudden == 0, "No face goes from full snow to none: the edge is a shoulder, not a step")
	print("CAR SNOW the sheet on a plain body: %d points, %d faces, the rim %.2f m out from the middle" % [points.size(), index.size() / 3, widest])
	sheet.free()
	body.free()


# The sheet over a gap and over a step. A flat top has a gap of 6 mm between two panels, 5 cm deep,
# and a panel that stands 3 cm over the rest.
func _fit() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quads := [
		[Vector3(-.6, 1.4, -1), Vector3(-.028, 1.4, -1), Vector3(-.028, 1.4, 1), Vector3(-.6, 1.4, 1)],
		[Vector3(-.022, 1.4, -1), Vector3(.6, 1.4, -1), Vector3(.6, 1.4, 1), Vector3(-.022, 1.4, 1)],
		[Vector3(-.028, 1.35, -1), Vector3(-.022, 1.35, -1), Vector3(-.022, 1.35, 1), Vector3(-.028, 1.35, 1)],
		[Vector3(.3, 1.43, -1), Vector3(.6, 1.43, -1), Vector3(.6, 1.43, 1), Vector3(.3, 1.43, 1)]]
	for quad: Array in quads:
		for corner: int in [0, 1, 2, 0, 2, 3]:
			tool.add_vertex(quad[corner])
	var body := MeshInstance3D.new()
	body.mesh = tool.commit()
	var sheet := CarSnow.new()
	_check(sheet.fit({body: Transform3D.IDENTITY}) and sheet.depth_at(Vector3(-.3, 1.4, 0)) >= 0.0, "A sheet is laid on a top with a gap in it")
	# The gap is under the middles of one row of cells.
	var over_gap := roundi((-.025 - sheet.origin.x) / CarSnow.CELL - .5)
	var lowest := INF
	for z in sheet.cells.y:
		var up := sheet.heights[z * sheet.cells.x + over_gap]
		if not is_nan(up):
			lowest = minf(lowest, up)
	_check(absf(sheet.origin.x + (over_gap + .5) * CarSnow.CELL + .025) < .003 and lowest > 1.395 and lowest < 1.41,
			"The cells over the gap take the height of its lips and not of its floor: %.3f m" % lowest)
	var points: PackedVector3Array = sheet.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var foot := INF
	var far := -INF
	for point in points:
		if absf(point.z) > .5:
			continue
		if absf(point.x - .275) < .01:
			foot = minf(foot, point.y)
		elif absf(point.x - .125) < .01:
			far = maxf(far, point.y)
	_check(foot > 1.425 and foot < 1.44, "At the foot of the step the sheet stands as high as the step, so the step does not show through: %.3f m" % foot)
	_check(far > 1.395 and far < 1.405, "Three cells from the step it lies on the lower panel: %.3f m" % far)
	sheet.free()
	body.free()


func _run() -> void:
	_shape()
	_fit()
	var clock := Climate.new()
	var sky: RefCounted = clock.sky
	var one := _stand()
	var shell := Shell.new()
	sky.aim("winter", "cloudy", 14.0, .9)
	sky.settle()
	shell.fit(one, sky)
	var look := shell.look
	_check(look != null and look.counts[Shell.ROOF] > 200, "The sheet finds the roof of the car")
	shell.reset(sky.temp)
	_park(shell, 7200.0)
	_check(not _park(shell, 600.0) and not look.visible, "A dry car on a dry day comes to rest")

	# An hour of steady snow on a parked, cold car.
	sky.aim("winter", "snow", 15.0, .9)
	sky.settle()
	_park(shell, 3600.0)
	var roof := shell.tops[Shell.ROOF]
	var screen := shell.tops[Shell.SCREEN]
	print("CAR SNOW an hour of snow at %.1f degrees (%s, %.0f kg/m3): roof %.1f cm, bonnet %.1f cm, screen %.1f cm, back glass %.1f cm, door glass %.2f kg/m2" % [
			sky.temp, sky.kind, sky.fresh, roof.bulk * 100.0, shell.tops[Shell.BONNET].bulk * 100.0, screen.bulk * 100.0,
			shell.tops[Shell.BACK].bulk * 100.0, shell.tops[Shell.SIDES].snow])
	_check(roof.bulk > .008 and roof.bulk < .03 and roof.water == 0.0, "Dry snow lies on the cold roof, a centimetre or two in an hour")
	_check(screen.bulk < roof.bulk and screen.bulk > .3 * roof.bulk, "Less of it on the sloping screen")
	_check(shell.tops[Shell.SIDES].snow < .1 * roof.snow, "and next to none on glass that stands upright")
	_check(look.visible and is_equal_approx(look.depth_at(Vector3(0, 1.38, .2)), roof.bulk), "The sheet stands as deep as the snow on the roof")
	_check(one.wash.film.x > .5, "The glass paint is told of the snow on the screen")
	_ledger(shell, "snow on a cold car")

	# A brush.
	var swept := 0.0
	for i in 30:
		swept += look.clear_at(Vector3(-.7 + i * .045, 1.39, .2), .09)
	_check(swept > .0005 and look.depth_at(Vector3(0, 1.38, .2)) == 0.0, "A brush drawn across the roof clears a stripe")
	_check(is_equal_approx(look.depth_at(Vector3(0, 1.38, .7)), roof.bulk) and look.cleared(Shell.ROOF) < .3, "and leaves the rest")
	_check(look.clear_at(Vector3(0, 1.9, .7), .09) == 0.0, "A brush held in the air above it sweeps nothing")
	_park(shell, 900.0)
	var again := look.depth_at(Vector3(0, 1.38, .2))
	_check(again > .001 and again < roof.bulk - .005, "New snow covers the stripe again, from nothing")
	for z in 40:
		for x in 20:
			look.clear_at(Vector3(-.76 + x * .08, 1.39, -.45 + z * .037), .09)
	_check(look.cleared(Shell.ROOF) > .9, "The whole roof brushed")
	_park(shell, 4.0)
	_check(roof.snow < .01 and roof.taken > .5, "A roof brushed clean is clean: the weather starts again on bare paint")
	_ledger(shell, "a brushed roof")

	# The wipers.
	_check(screen.snow < Shell.BLADES_PUSH, "An hour's snow on the screen is light enough for the blades")
	_check(one.wash.told.get(&"blade_passes") != null and one.wash.told[&"blade_passes"] == look.material_override.get_shader_parameter("blade_passes"),
			"Loose powder on the glass and the thick blanket read the same passes")
	var early := Vector3(-.50, 1.0, -.88)
	var late := Vector3(-.30, 1.2, -.62)
	var other := Vector3(.12, 1.0, -.88)
	var loose := look.depth_at(late)
	one.wipers_on = true
	shell.advance(.2)
	_check(look.depth_at(early) > .003 and look.depth_at(late) >= loose * .99, "A switch alone cannot clear snow ahead of the rubber")
	one.wipers_on = false
	shell.wipe(0.0, .65)
	_check(look.depth_at(early) < .0005 and look.depth_at(other) < .0005, "Both blades clear the lower screen on the way up")
	_check(look.depth_at(late) > .003, "The far end of a stroke is untouched until the rubber reaches it")
	var ahead := Vector3(-.144 - .45 * cos(.76), 1.05, -1.009 + .45 * sin(.76) * .754)
	_check(look.depth_at(ahead) > loose * 1.2, "Powder builds up just in front of the moving rubber")
	var partial := shell.keep()
	shell.wipe(.65, Paint.ARC.y)
	var tip := Vector3(-.144, 1.23, -1.009 + .590 * .754)
	_check(look.depth_at(tip - Vector3(0, 0, .004)) < .0005 and look.depth_at(tip + Vector3(0, 0, .004)) > .003,
			"Only the inside of a blade tip clears, even within one brush cell")
	_check(look.depth_at(tip + Vector3(0, 0, .004)) > loose * 1.2, "Powder stays at the outer edge")
	_check(look.depth_at(ahead) < .0005, "The moving roll leaves clear glass behind")
	_park(shell, 480.0)
	var filled := look.depth_at(early)
	_check(filled > .0005 and filled < loose, "Fresh snow refills the path from zero")
	shell.wipe(Paint.ARC.y, .65)
	_check(look.depth_at(late) < .0005 and is_equal_approx(look.depth_at(early), filled), "Return stroke catches only snow it has crossed")
	shell.wipe(.65, 0.0)
	_check(look.depth_at(early) < .0005, "The rubber clears all the way to park")
	shell.restore(partial)
	_check(look.depth_at(early) < .0005 and look.depth_at(late) > .003, "Restoring the car brings back a partial sweep")
	_park(shell, 8.0, NAN, 0.0, true)
	_check(look.cleared(Shell.SCREEN) > .3 and look.depth_at(Vector3(-.3, 1.2, -.62)) < .0005, "The blades clear the patch they sweep")
	_check(look.depth_at(Vector3(.74, 1.2, -.62)) > .003, "and not the corner they cannot reach")

	sky.aim("summer", "clear", 14.0, .1)
	sky.settle()
	_park(shell, 1800.0)
	_check(screen.snow == 0.0 and look.cleared(Shell.SCREEN) == 0.0, "A thaw leaves no old pass on the pane")
	sky.aim("winter", "snow", 15.0, .9)
	sky.settle()
	_park(shell, 5400.0)
	_check(look.depth_at(late) > .003 and is_equal_approx(look.depth_at(tip + Vector3(0, 0, .004)), screen.bulk),
			"Snow after a thaw has no ridge from yesterday's wipers")

	# A night of it: the scene begins under what the days before left.
	sky.aim("winter", "snowed_in", 7.0, .9)
	sky.settle()
	shell.settle(true)
	print("CAR SNOW found snowed in: roof %.0f cm (%.0f kg/m2), screen %.0f cm" % [roof.bulk * 100.0, roof.snow, screen.bulk * 100.0])
	_check(roof.bulk > .3 and screen.snow > Shell.BLADES_PUSH, "Snowed in: the car stands under a deep cover")
	_park(shell, 8.0, NAN, 0.0, true)
	_check(look.cleared(Shell.SCREEN) == 0.0, "The blades cannot move a night's snow. That is the brush's work")
	one.lids[0].lifted = .6
	_park(shell, 4.0)
	_check(shell.tops[Shell.BONNET].snow == 0.0 and look.depth_at(Vector3(0, .87, -1.6)) == 0.0, "Lift the bonnet and its snow slides off")
	one.lids[0].lifted = 0.0

	# A warm engine under a bonnet with an hour's snow on it.
	sky.aim("winter", "snow", 15.0, .9)
	sky.settle()
	shell.reset(sky.temp)
	_park(shell, 3600.0)
	var bonnet := shell.tops[Shell.BONNET]
	var lay := bonnet.snow
	var bare := -1.0
	var t := 0.0
	while t < 3600.0 and bare < 0.0:
		_park(shell, 20.0, 88.0)
		t += 20.0
		if bonnet.white() < .1:
			bare = t
	print("CAR SNOW a hot engine under %.1f kg/m2 of snow on the bonnet: bare after %.0f minutes (%.0f s at the wall clock). The roof still has %.1f cm" % [
			lay, bare / 60.0, bare / clock.PACE, roof.bulk * 100.0])
	_check(bare > 120.0 and bare < 2400.0, "The engine's heat melts the bonnet clear in minutes, not at once")
	_check(roof.bulk > .01 and bonnet.ran_off > .5 * lay, "The roof keeps its snow. The bonnet's ran off as water")
	# Key off. The wet bonnet goes cold.
	sky.aim("winter", "cloudy", 22.0, .9)
	_park(shell, 3.0 * 3600.0)
	print("CAR SNOW then three hours parked at %.1f degrees: bonnet at %.1f, %.0f g/m2 of ice on it" % [sky.temp, bonnet.temp, bonnet.ice * 1000.0])
	_check(bonnet.ice > .01 and bonnet.water < .001 and bonnet.temp < 0.0, "What stayed wet on it freezes on when the engine is cold")
	_ledger(shell, "melting and freezing")

	# Rain, then the cold comes: wet glass ices over.
	shell.reset(4.0)
	sky.aim("winter", "rain", 15.0, .9)
	sky.settle()
	_park(shell, 900.0)
	_check(screen.water > .02 and screen.ice == 0.0 and one.wash.film.y > .2, "Rain leaves the glass wet")
	sky.aim("winter", "cloudy", 3.0, .9)
	var iced := -1.0
	t = 0.0
	while t < 6.0 * 3600.0 and iced < 0.0:
		_park(shell, 60.0)
		t += 60.0
		if screen.ice > 0.0 and screen.water == 0.0:
			iced = t
	print("CAR SNOW wet glass, then a night at %.1f degrees: all of it ice after %.0f minutes (%.0f s at the wall clock), %.0f g/m2" % [
			sky.temp, iced / 60.0, iced / clock.PACE, screen.ice * 1000.0])
	_check(iced > 0.0 and screen.icy() > .1, "It freezes on when the glass falls below zero")
	_check((one.wash.told.get(&"outside_ice", Vector4.ZERO) as Vector4).y > .1, "The glass paint is told of the ice")
	_park(shell, 8.0, NAN, 0.0, true)
	_check(screen.ice > 0.0 and look.scraped_share(Shell.SCREEN) == 0.0, "The blades do not move ice")
	# A scraper.
	look.clear_at(Vector3(-.3, 1.2, -.62), .08, true)
	_check(look.scraped_share(Shell.SCREEN) > 0.0 and look.scraped_share(Shell.SCREEN) < .5 and screen.ice > 0.0, "A scraper clears the patch it is drawn over")
	for z in 12:
		for x in 22:
			look.clear_at(Vector3(-.78 + x * .074, 1.06 + z * .028, -.80 + z * .029), .08, true)
	_park(shell, 4.0)
	_check(screen.ice == 0.0 and screen.frost == 0.0, "Scraped all over, the screen is clear")
	_ledger(shell, "a scraped screen")

	# A clear, still night: the roof and the glass look at a cold sky.
	shell.reset(-8.0)
	sky.aim("winter", "clear", 23.0, 0.0)
	sky.settle()
	sky.wind = .5
	_park(shell, 5.0 * 3600.0)
	print("CAR SNOW a clear, still night at %.1f degrees: roof at %.1f, %.0f g/m2 of hoar frost on the roof, %.0f on the screen, %.0f on the door glass" % [
			sky.temp, roof.temp, roof.frost * 1000.0, screen.frost * 1000.0, shell.tops[Shell.SIDES].frost * 1000.0])
	_check(roof.frost > .01 and screen.frost > .005 and roof.temp < sky.temp - 1.0, "Hoar frost grows on a car under a clear night sky, with nothing falling")
	_check(shell.tops[Shell.SIDES].frost < screen.frost, "Less of it on glass that stands upright and sees half the sky")

	# The wind of the road.
	shell.reset(sky.temp)
	sky.aim("winter", "blizzard", 3.0, .9)
	sky.settle()
	shell.settle(true)
	var parked := roof.snow
	_park(shell, 120.0, NAN, 22.0)
	print("CAR SNOW powder at %.1f degrees, two minutes at 80 km/h: the roof keeps %.0f%% of its snow" % [sky.temp, 100.0 * roof.snow / parked])
	_check(roof.snow < .5 * parked, "At speed the wind takes dry powder off the roof")
	shell.settle(true)
	_park(shell, 120.0, NAN, 5.0)
	_check(roof.snow >= parked, "At a slow pace it stays")

	# The snow brush, as a hand moves it.
	sky.aim("winter", "snow", 15.0, .9)
	sky.settle()
	shell.settle(true)
	one.shell = shell
	var brush: Node = load("res://lib/snow_brush.gd").new()
	one.add_child(brush)
	brush.fit(one)
	_check(brush.tool != null and not brush.is_physics_processing(), "A snow brush lies in the car, and does nothing while it lies there")
	brush._taken(null)
	var before := look.depth_at(Vector3(.3, 1.38, .3))
	# Bristles down on the roof, drawn across it from one side to the other.
	for i in 60:
		brush.tool.body.global_transform = Transform3D(Basis.IDENTITY, Vector3(-.75 + i * .025, 1.38 + .062, .11))
		brush._physics_process(1.0 / 72.0)
	_check(before > .03 and look.depth_at(Vector3(.3, 1.38, .3)) == 0.0, "Drawn across the roof, its bristles clear a stripe of snow")
	_check(is_equal_approx(look.depth_at(Vector3(.3, 1.38, .75)), before), "and only that stripe")
	# The blade on the glass of a door, after freezing rain.
	shell.reset(-4.0)
	shell.tops[Shell.SIDES].water = .05
	shell.tops[Shell.SIDES].fell += .05
	sky.aim("winter", "cloudy", 3.0, .9)
	sky.settle()
	_park(shell, 1800.0)
	var glass_ice := shell.tops[Shell.SIDES].ice
	var door := Lid.new()
	door.part.position = Vector3(-.85, 1.0, -.2)
	one.add_child(door)
	one.add_child(door.part)
	one.doors.append(door)
	shell._show()
	_check(glass_ice > .01, "Wet door glass ices over in the cold")
	for stroke in 6:
		for i in 20:
			# The blade's edge is a third of a metre behind the middle of the tool.
			brush.tool.body.global_transform = Transform3D(Basis.IDENTITY, Vector3(-.85, .95 + i * .015, -.2 + .335))
			brush._physics_process(1.0 / 72.0)
	_check(shell.tops[Shell.SIDES].ice == 0.0, "A few strokes of the blade take the ice off the glass of a door")
	brush._let_go(null)
	_check(not brush.is_physics_processing(), "Let go, it stops")

	# What it costs.
	var started := Time.get_ticks_usec()
	_park(shell, 4000.0)
	var each := (Time.get_ticks_usec() - started) / 1000.0
	print("CAR SNOW a thousand steps of a snowed car took %.1f ms: %.3f ms a step, five steps a second" % [each, each / 1000.0])
	_check(each < 400.0, "One car's weather costs next to nothing")

	one.free()
	clock.free()
	print("CAR SNOW checks=%d failures=%d" % [checks, errors])
	quit(1 if errors else 0)
