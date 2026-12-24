extends Node3D
## Signs of life with nobody in the street: birds, insects, washing, smoke, leaves on the move.
##
## Nearly everything here is drawn once and moved by its shader, so it costs the script nothing. What
## lives on plants asks the planter where they stand, so a new garden gets its butterflies by itself.
## crowd() says who is out in which season, hour and weather. They come and go one by one.
## Washing is taken in or hung out only while nobody is looking at it.

const Shapes := preload("res://town/life/shapes.gd")
const Solids := preload("res://town/exteriors/solids.gd")
const Stock := preload("res://town/flora/stock.gd")
const Flora := preload("res://town/flora/flora.gd")
const Shore := preload("res://town/valley/shape.gd")
const Roses := preload("res://town/parks/roses.gd")
const RIVER_RISE := .40    # as in valley/river.gdshader
const INK := Color("#2b2230")
const FLOWERS: Array[StringName] = [&"tulip", &"daisy", &"lavender", &"rose", &"bloom_shrub", &"rose_bush", &"drift"]
const SHADE_TREES: Array[StringName] = [&"oak", &"maple", &"birch", &"poplar"]
const FAIR := ["clear", "cloudy"]
const WILD := ["storm", "hurricane", "blizzard", "snowed_in"]
const MOST := 320          # butterflies in the whole town, and as many bees
const CELL := 64.0
const THAWED := .25        # with more snow than this the pond is ice (parks/lively.gdshader)
const EASE := 6.0          # seconds in which everybody comes or goes
const LAWN_LPS := .1       # a sprinkler asks for half a litre every five seconds

var squirrel := preload("res://town/life/squirrel.gd").new()
var washing: Array[MeshInstance3D] = []
var paints: Array[ShaderMaterial] = []
var _out := {}             # who -> {node, paint, amount, shown, tween}
var _town: Node
var _land: RefCounted
var _rng := RandomNumberGenerator.new()
var _hands := Timer.new()          # changes the washing behind your back
var _tap := Timer.new()            # the water meters of the lawns being watered
var _taps: Array[int] = []         # the lots they belong to
var _watering := 0.0               # what the weather calls for, even when the taps run dry
var _supplied := false
var _delivery := PackedVector2Array()  # last and current share at each head
var _fade: Tween
var _dry := true
var _duck: Mesh
var _caught: Array[Node3D] = []    # they need leaves to hang in, so somebody fetches them down for the winter
var _sky := ["", ""]
var _hour := 0.0


func setup(town: Node) -> void:
	_town = town
	_land = town.terrain
	_rng.seed = 5150
	_insects()
	_air()
	_litter()
	_smoke()
	_sparrows()
	_flocks()
	_river()
	_washing(town.get_node("Gardens").laundry)
	_vanes()
	_treetops()
	_sprinklers(town.get_node("Gardens").lawns)
	add_child(squirrel)
	squirrel.name = "Squirrel"
	squirrel.setup(town, _paint("critter") as ShaderMaterial)
	_hands.wait_time = .5
	_hands.timeout.connect(_change_washing)
	add_child(_hands)
	_tap.wait_time = 5.0
	_tap.timeout.connect(_water)
	add_child(_tap)
	town.landscape.air.breezy = paints
	town.landscape.air.changed.connect(look_out)
	look_out()
	Stock.rooted.clear()      # only wanted while the town is built


# Who is out, from 0 for nobody to 1 for everybody.
static func crowd(season: String, mode: String, hour: float, wet: float, snow: float) -> Dictionary:
	var fair := mode in FAIR and wet < .5
	var warm := season in ["spring", "summer"]
	var wild := mode in WILD
	var early := hour >= 5.5 and hour < 9.5
	var evening := hour >= 17.0 and hour < 23.5
	var day := hour >= 6.0 and hour < 19.2
	var fires: Array = {"winter": [.62, .85, .85], "autumn": [.14, .45, .42], "spring": [.05, .30, .18], "summer": [0.0, .16, 0.0]}[season]
	return {
		butterflies = 1.0 if warm and fair and hour >= 8.0 and hour < 18.4 else 0.0,
		bees = 1.0 if warm and fair and hour >= 7.0 and hour < 18.8 else 0.0,
		motes = (1.0 if season == "spring" else .7) if warm and fair and hour >= 6.0 and hour < 18.7 else 0.0,
		fireflies = 0.0 if season != "summer" or mode not in FAIR or (hour >= 1.5 and hour < 18.4) else (.55 if hour >= 18.4 and hour < 19.6 else 1.0),
		petals = 1.0 if season == "spring" else 0.0,
		leaves = 1.0 if season == "autumn" else 0.0,
		smoke = fires[1] if early else fires[2] if evening else fires[0],
		steam = .9 if season == "winter" else .4 if season == "autumn" and not day else 0.0,
		sparrows = 0.0 if wild or not day else .5 if not mode in FAIR or season == "winter" else 1.0,
		flocks = 0.0 if wild or not day else .5 if not mode in FAIR else 1.0,
		ducks = 0.0 if season == "winter" or snow > THAWED else 1.0,      # water off a duck's back
		pigeons = 0.0 if wild or not day or mode == "snow" else 1.0,
		squirrel = 0.0 if wild or not day or mode == "rain" else 1.0,
		sprinklers = .7 if season == "summer" and mode == "clear" and wet == 0.0 and hour >= 6.2 and hour < 10.2 else 0.0,
		washing = 1.0 if season != "winter" and fair and wet < .02 and hour >= 8.0 and hour < 19.0 else 0.0,
	}


# The air tells us after every change of the hour or the ground (weather/air.gd).
func look_out() -> void:
	var scene: Node = _town.landscape
	var sky := [scene._season, scene._mode]
	if sky[0] == "":
		return
	# A scene or an hour picked from the menu arrives finished. A change of weather takes its time.
	var hour: float = _town.house.solar_hour
	var cut: bool = sky != _sky and scene.ground.settled() or absf(hour - _hour) > .3 and absf(hour - _hour) < 23.7
	_sky = sky
	_hour = hour
	var now := crowd(sky[0], sky[1], hour, scene.ground.wet, scene.ground.snow)
	_watering = now.sprinklers
	if _watering == 0.0:
		_tap.stop()
	elif _tap.is_stopped():
		_tap.start()
		_water(true)
	if not _supplied:
		now.sprinklers = 0.0
	for who: String in _out:
		_send(who, now[who], cut)
		_out[who].paint.set_shader_parameter("dull", scene.ground.wet)
	var low: float = House.time_weights(hour).y + House.time_weights(hour).z
	_out.motes.paint.set_shader_parameter("sunlit", Vector3(1.0, .97, .88).lerp(Vector3(1.0, .74, .42), clampf(low, 0.0, 1.0)))
	_out.motes.node.visible = _out.motes.shown > 0.0
	squirrel.come(now.squirrel > 0.0)
	_town.get_node("Pigeons").come(now.pigeons > 0.0, cut)
	get_node("Sprinklers").visible = sky[0] == "summer"
	for thing in _caught:
		thing.visible = sky[0] != "winter"
	_dry = now.washing > 0.0
	if cut:
		for line in washing:
			line.visible = _dry
	elif washing.any(func(line: Node3D) -> bool: return line.visible != _dry) and _hands.is_stopped():
		_hands.start()


func _send(who: String, amount: float, cut: bool) -> void:
	var group: Dictionary = _out[who]
	if group.amount == amount and not (cut and group.shown != amount):
		return
	group.amount = amount
	if group.tween:
		group.tween.kill()
		group.tween = null
	if cut:
		_show(amount, who)
		return
	group.tween = create_tween()
	group.tween.tween_method(_show.bind(who), group.shown, amount, maxf(.1, EASE * absf(amount - group.shown)))


func _show(amount: float, who: String) -> void:
	var group: Dictionary = _out[who]
	group.shown = amount
	group.paint.set_shader_parameter("present", amount)
	group.node.visible = amount > 0.0


func _change_washing() -> void:
	var camera := get_viewport().get_camera_3d()
	var waiting := false
	for line in washing:
		if line.visible == _dry:
			continue
		var way := line.global_position - camera.global_position
		if way.length() > 70.0 or way.length() > 4.0 and way.normalized().dot(-camera.global_basis.z) < .3:
			line.visible = _dry
		else:
			waiting = true
	if not waiting:
		_hands.stop()


# Prime the bar with one service window of water. Even at full pressure
# another tap can have used it all before this sprinkler opens.
# Keep checking while dry so a refilled tank can bring its own lawn back.
func _water(opening := false) -> void:
	var request: float = LAWN_LPS * (_town.grid.STEP if opening else _tap.wait_time)
	var changed := false
	_supplied = false
	for i in _taps.size():
		var lot := _taps[i]
		var share: float = _town.grid.water_lawn(lot, request)
		var before := _delivery[i].y
		_delivery[i] = Vector2(before, share)
		changed = changed or not is_equal_approx(before, share)
		_supplied = _supplied or share > 0.0
	if changed or opening:
		var paint: ShaderMaterial = _out.sprinklers.paint
		paint.set_shader_parameter("delivery", _delivery)
		if _fade:
			_fade.kill()
		# One short blend for all changed heads. Steady flow needs no tween.
		if opening or not _out.sprinklers.node.visible:
			paint.set_shader_parameter("blend", 1.0)
		else:
			paint.set_shader_parameter("blend", 0.0)
			_fade = create_tween()
			_fade.tween_property(paint, "shader_parameter/blend", 1.0, .8)
	if not opening:
		_send("sprinklers", _watering if _supplied else 0.0, false)


# --- shared parts ----------------------------------------------------------------------------------

func _paint(shader: String, flags := {}) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = load("res://town/life/" + shader + ".gdshader")
	for key: String in flags:
		paint.set_shader_parameter(key, flags[key])
	paints.append(paint)
	return paint


func _join(who: String, node: Node3D, paint: ShaderMaterial) -> void:
	node.name = who.capitalize()
	node.visible = false
	paint.set_shader_parameter("present", 0.0)
	_out[who] = {node = node, paint = paint, amount = 0.0, shown = 0.0, tween = null}


# `list` holds [transform, custom]. The shader moves the copies, so the box has to be given.
func _copies(mesh: Mesh, list: Array, room := AABB(Vector3(-900, -60, -900), Vector3(1800, 240, 1800))) -> MultiMeshInstance3D:
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.use_custom_data = true
	copies.mesh = mesh
	copies.instance_count = list.size()
	for i in list.size():
		copies.set_instance_transform(i, list[i][0])
		copies.set_instance_custom_data(i, list[i][1])
	copies.custom_aabb = room
	var node := MultiMeshInstance3D.new()
	node.set_meta(&"places", list.map(func(item: Array) -> Transform3D: return item[0]))     # tests/town/life.gd
	node.multimesh = copies
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.set_meta(&"no_ink", true)
	add_child(node)
	return node


# The same, cut into squares that are left out when you are far away.
func _patches(mesh: Mesh, list: Array, reach: float) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var cells := {}
	for item: Array in list:
		var at: Vector3 = item[0].origin
		cells.get_or_add(Vector2i((Vector2(at.x, at.z) / CELL).floor()), []).append(item)
	for cell: Vector2i in cells:
		var box := AABB(cells[cell][0][0].origin, Vector3.ZERO)
		for item: Array in cells[cell]:
			box = box.expand(item[0].origin)
		var node := _copies(mesh, cells[cell], box.grow(9.0))
		node.reparent(root)
		node.visibility_range_end = box.size.length() * .5 + reach
	return root


func _luck() -> Color:
	return Color(_rng.randf(), _rng.randf(), _rng.randf(), _rng.randf())


# --- insects ---------------------------------------------------------------------------------------

func _insects() -> void:
	var beds := {}
	for kind in FLOWERS:
		for plant: Array in Stock.rooted.get(kind, []):
			var at: Vector3 = plant[0]
			at.y += Flora.tree(kind, plant[2], plant[1]).height * .96
			beds.get_or_add(Vector2i((Vector2(at.x, at.z) / 7.0).floor()), []).append(at)
	var homes := beds.keys().filter(func(key: Vector2i) -> bool: return beds[key].size() >= 3)
	var flies := []
	var bees := []
	for key: Vector2i in homes:
		var bed: Array = beds[key]
		# The fuller the bed the more there are, but never a cloud of them.
		var share := MOST / float(homes.size()) * clampf(bed.size() / 12.0, .5, 1.6)
		for list: Array in [flies, bees]:
			for k in floori(share + _rng.randf()):
				var spots := []
				for n in 3:
					spots.append(bed[_rng.randi() % bed.size()])
				list.append([Transform3D(Basis(spots[1] - spots[0], spots[2] - spots[0], Vector3.ZERO), spots[0]), _luck()])
	var wings := _paint("flutter")
	_join("butterflies", _copies(_butterfly(wings), flies), wings)
	var stripes := _paint("flutter", {bee = true, reach = 9.0})
	_join("bees", _copies(_bee(stripes), bees), stripes)


func _butterfly(paint: Material) -> Mesh:
	var s := Shapes.new()
	s.tube([Vector3(0, 0, -.034), Vector3(0, 0, -.02), Vector3(0, .001, 0), Vector3(0, .002, .014), Vector3(0, .003, .022)],
			[0.0, .0042, .0050, .0052, .0], INK, 10)
	s.ball(Vector3(0, .003, .025), Vector3.ONE * .0052, INK, Basis.IDENTITY, Color.TRANSPARENT, 0.0, 10, 6)
	var fore := [Vector2(.004, .012), Vector2(.022, .030), Vector2(.046, .045), Vector2(.061, .045), Vector2(.064, .034), Vector2(.056, .016), Vector2(.042, .003), Vector2(.022, -.003), Vector2(.004, .0)]
	var hind := [Vector2(.004, .002), Vector2(.022, -.002), Vector2(.040, -.007), Vector2(.049, -.019), Vector2(.044, -.032), Vector2(.034, -.036), Vector2(.026, -.044), Vector2(.015, -.039), Vector2(.005, -.018)]
	for side: float in [-1.0, 1.0]:
		s.tube([Vector3(side * .002, .006, .028), Vector3(side * .010, .013, .044), Vector3(side * .015, .014, .051)], [.0008, .0007, .0016], INK, 4)
		# Closed 27-point smooth outlines so the forewing sweeps cleanly and the hindwing fan stays rounded.
		for wing_i in 2:
			var ctrl: Array = fore if wing_i == 0 else hind
			var count := ctrl.size()
			var line := []
			for idx in count:
				var p0: Vector2 = ctrl[(idx - 1 + count) % count]
				var p1: Vector2 = ctrl[idx]
				var p2: Vector2 = ctrl[(idx + 1) % count]
				var p3: Vector2 = ctrl[(idx + 2) % count]
				for step in 3:
					var q := p1.cubic_interpolate(p2, p0, p3, float(step) / 3.0)
					line.append(Vector3(q.x * side, 0, q.y))
			if side < 0.0:
				line.reverse()
			s.part(2)
			s.card(line, INK)
			s.part(1)
			var fill := []
			var heart := Vector3.ZERO
			for v: Vector3 in line:
				heart += v / line.size()
			for v: Vector3 in line:
				fill.append(heart + (v - heart) * .80)
			for face: float in [-1.0, 1.0]:
				s.frame.origin.y = face * .0004
				s.card(fill, Color.WHITE)
			# Place a smooth 14-point pale spot squarely inside the coloured field, flush against the wing membrane.
			var spot_at: Vector3 = heart.lerp(Vector3(side * .046, 0, .028), .35) if wing_i == 0 else heart.lerp(Vector3(side * .026, 0, -.020), .20)
			var spot_r := .0050 if wing_i == 0 else .0038
			s.part(2)
			for face: float in [-1.0, 1.0]:
				s.frame.origin.y = face * .0008
				var dot := []
				for k in 14:
					dot.append(spot_at + Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 14.0) * spot_r)
				s.card(dot, Color("#fff6da"))
			s.frame = Transform3D.IDENTITY
		s.part(0)
	return s.mesh(paint)


func _bee(paint: Material) -> Mesh:
	var s := Shapes.new()
	var gold := Color("#f5b62c")
	var from := -.013
	for k in 5:     # bands along a fat little body
		var a := from + k * .0052
		s.tube([Vector3(0, 0, a), Vector3(0, 0, a + .0052)], [_girth(k / 5.0), _girth((k + 1) / 5.0)], INK if k % 2 else gold, 9)
	s.ball(Vector3(0, .001, .0150), Vector3(.0055, .0055, .0050), INK, Basis.IDENTITY, Color.TRANSPARENT, 0.0, 8, 5)
	s.part(1)
	for side: float in [-1.0, 1.0]:
		var wing := []
		for k in 8:
			var turn := TAU * k / 8.0 * -side
			wing.append(Vector3(side * (.012 + .010 * cos(turn)), .006, -.002 + .0062 * sin(turn)))
		s.card(wing, Color("#e4f1fa"))
	return s.mesh(paint)


static func _girth(t: float) -> float:
	return .0085 * sqrt(maxf(0.0, sin(PI * clampf(t * .92 + .04, 0.0, 1.0))))


# --- the air round you -------------------------------------------------------------------------------

func _air() -> void:
	var card := QuadMesh.new()
	card.size = Vector2(2, 2)
	for who: String in ["motes", "fireflies"]:
		var paint := _paint("motes", {fireflies = who == "fireflies"})
		for key: String in ["streets", "street_count", "heights", "field"]:
			paint.set_shader_parameter(key, _town.landscape.outdoors.get_shader_parameter(key))
		var list := []
		for i in (54 if who == "motes" else 110):
			list.append([Transform3D.IDENTITY, _luck()])
		var node := _copies(card, list)
		node.material_override = paint
		_join(who, node, paint)


# --- petals and leaves -------------------------------------------------------------------------------

func _litter() -> void:
	var paint := _paint("litter", {petals = true})
	var node := Node3D.new()
	add_child(node)
	var fall := []
	var rows := []
	for tree: Array in Stock.rooted.get(&"blossom", []):
		var shape := Flora.tree(&"blossom", tree[2], tree[1])
		fall.append([Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), tree[0]), Color(_rng.randf(), shape.height * .72, shape.canopy * .85, 0)])
		_to_kerb(tree[0], rows, _rng.randf())
	_patches(_fallen(paint, true, false), fall, 40.0).reparent(node)
	_patches(_fallen(paint, true, true), rows, 40.0).reparent(node)
	_join("petals", node, paint)
	paint = _paint("litter")
	rows = []
	for kind in SHADE_TREES:
		for tree: Array in Stock.rooted.get(kind, []):
			_to_kerb(tree[0], rows, posmod(tree[2], 61) / 60.0)     # the colour of the tree above
	_join("leaves", _patches(_fallen(paint, false, true), rows, 40.0), paint)


# Where the wind leaves things: along the gutter, on the side of the street the tree stands on.
func _to_kerb(tree: Vector3, rows: Array, swatch: float) -> void:
	for axis in 2:
		var lines: PackedFloat32Array = _land.xs if axis == 0 else _land.zs
		var others: PackedFloat32Array = _land.zs if axis == 0 else _land.xs
		for line in lines:
			var off := tree[axis * 2] - line
			if absf(off) > 15.0:
				continue
			for k in 3:
				var along := tree[2 - axis * 2] + _rng.randf_range(-.8, .8) + k * 2.6 - 1.6
				var at := Vector3.ZERO
				at[axis * 2] = line + signf(off) * 3.27
				at[2 - axis * 2] = along
				var ahead := Vector3(0, 0, 1.2) if axis == 0 else Vector3(1.2, 0, 0)
				if Array(others).any(func(o: float) -> bool: return absf(o - along) < 8.5) or _kept_clear(at):
					continue
				var a := _on_street(at - ahead)
				var b := _on_street(at + ahead)
				var run := (b - a).normalized()
				var across := run.cross(Vector3.UP).normalized() * (1.0 if axis == 0 else -1.0)
				# Local +z is the kerb, where the row is thickest.
				if across[axis * 2] * signf(off) < 0.0:
					across = -across
				var up := across.cross(run)
				if up.y < 0.0:
					run = -run
					up = -up
				rows.append([Transform3D(Basis(run, up, across), (a + b) * .5 + Vector3.UP * .006), Color(_rng.randf(), 0, 0, swatch)])


func _on_street(at: Vector3) -> Vector3:
	return Vector3(at.x, _land.G + _land.ground(at.x, at.z), at.z)


# Not over a grate, where the water goes down.
func _kept_clear(at: Vector3) -> bool:
	if _town.get_node("Roads")._plan.inlets.any(func(inlet: RefCounted) -> bool: return inlet.at.distance_squared_to(Vector2(at.x, at.z)) < 7.5):
		return true
	return _town.lots.any(func(lot: Dictionary) -> bool: return lot.grate.distance_squared_to(Vector3(at.x, lot.grate.y, at.z)) < 6.0)


func _fallen(paint: Material, petals: bool, row: bool) -> Mesh:
	var s := Shapes.new()
	var leaf: Array[Vector2] = [Vector2(0, .5), Vector2(.17, .30), Vector2(.40, .26), Vector2(.27, .02), Vector2(.36, -.20), Vector2(0, -.36)]
	if petals:
		leaf = [Vector2(.0, .42), Vector2(.17, .50), Vector2(.36, .30), Vector2(.36, .0), Vector2(.18, -.34), Vector2(0, -.44)]
	var count := (34 if row else 74) if petals else 34
	var loose := (3 if row else 11) if petals else 5
	for i in count + loose:
		var lying := i < count
		var at := Vector3.ZERO
		if not lying:
			pass
		elif row:
			# Thick against the kerb, thinning towards both ends.
			at = Vector3(_rng.randfn(0.0, .62), 0, .20 - absf(_rng.randfn(0.0, .13)))
		else:
			at = Vector3.RIGHT.rotated(Vector3.UP, i * 2.4) * (.35 + 1.75 * sqrt(float(i) / count))
		at.y = .003 + .0022 * (i % 9)
		s.part(0 if lying else 2 if row else 1)
		var tint := Color(_rng.randf(), _rng.randf(), _rng.randf())
		var turn := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, _rng.randf_range(-.18, .18))
		var size := _rng.randf_range(.062, .095) if petals else _rng.randf_range(.10, .17)
		var middle := s.point(at, turn.y, tint, Vector2(at.x, at.z))
		var first := middle + 1
		for side: float in [1.0, -1.0]:
			for k in (leaf.size() if side > 0.0 else leaf.size() - 2):
				var v: Vector2 = leaf[k if side > 0.0 else leaf.size() - 2 - k]
				# Each half tilts up from the middle vein.
				s.point(at + turn * Vector3(v.x * side, absf(v.x) * .22, v.y) * size, turn * Vector3(-side * .3, 1, 0), tint, Vector2(at.x, at.z))
		var ring := leaf.size() * 2 - 2
		for k in ring:
			s.face(middle, first + (k + 1) % ring, first + k)
	return s.mesh(paint)


# --- smoke and steam ---------------------------------------------------------------------------------

func _smoke() -> void:
	var stacks: Array[Vector3] = _town.shells.chimneys.duplicate()
	var flue := _town.house.get_node_or_null("front-porch/chimney flue") as MeshInstance3D
	if flue:
		var box := flue.global_transform * flue.get_aabb()
		stacks.push_front(box.get_center() + Vector3.UP * box.size.y * .5)
	_plumes("smoke", stacks)
	var covers: Array[Vector3] = []
	for spot: Vector2 in _town.get_node("Roads").manholes:
		covers.append(_on_street(Vector3(spot.x, 0, spot.y)))
	_plumes("steam", covers)


func _plumes(who: String, pots: Array[Vector3]) -> void:
	var list := []
	for k in pots.size():
		list.append([Transform3D(Basis.IDENTITY, pots[k]), Color(fposmod(k * .618 + .31, 1.0), 0, 0, 0)])
	var paint := _paint("plume", {steam = who == "steam"})
	var node := _copies(QuadMesh.new(), list)
	node.material_override = paint
	_join(who, node, paint)


# --- birds -------------------------------------------------------------------------------------------

func _sparrows() -> void:
	var list := []
	var wires: Array[PackedVector3Array] = _town.streets.wires
	for n in wires.size():
		if _rng.randf() > (.34 if n % 3 == 1 else .20):
			continue
		var a := wires[n][0]
		var run := wires[n][1] - a
		var span := run.length()
		var seat := _rng.randf_range(.2, .7)
		for k in 2 + _rng.randi() % 5:
			seat += _rng.randf_range(.36, .85) / span
			if seat > .93:
				break
			# The sag add_wire_span gives this span, and the thickness of the wire, ride along.
			var sag := clampf(span * .0155, .20, .58)
			var own := _luck()
			list.append([Transform3D(Basis(run, Vector3(sag, .017, 0), Vector3.ZERO), a), Color(own.r, seat, own.b, own.a)])
	var paint := _paint("perch")
	_join("sparrows", _copies(_sparrow(paint), list), paint)


# Feet at y 0 and beak towards +z, like every bird here. Part 1 wings, 2 head, 3 tail, 4 feet.
func _sparrow(paint: Material) -> Mesh:
	var s := Shapes.new()
	var brown := Color("#8d5f3f")
	var dark := Color("#57392c")
	var cream := Color("#e6d5bd")
	s.ball(Vector3(0, .052, 0), Vector3(.036, .036, .050), brown, Basis(Vector3.RIGHT, -.35), cream, .05, 10, 7)
	s.part(1)
	for side: float in [-1.0, 1.0]:
		s.ball(Vector3(side * .033, .056, -.010), Vector3(.010, .023, .040), dark, Basis(Vector3.RIGHT, -.35), Color.TRANSPARENT, 0.0, 8, 5)
		s.ball(Vector3(side * .038, .062, -.002), Vector3(.009, .006, .026), cream, Basis(Vector3.RIGHT, -.35), Color.TRANSPARENT, 0.0, 6, 4)
	s.part(2)
	s.ball(Vector3(0, .097, .032), Vector3(.027, .025, .027), brown, Basis.IDENTITY, cream, -.25, 10, 7)
	s.ball(Vector3(0, .108, .029), Vector3(.023, .017, .025), Color("#7c4630"), Basis.IDENTITY, Color.TRANSPARENT, 0.0, 9, 5)
	s.ball(Vector3(0, .083, .050), Vector3(.013, .012, .012), INK, Basis.IDENTITY, Color.TRANSPARENT, 0.0, 7, 4)
	s.tube([Vector3(0, .094, .054), Vector3(0, .092, .074)], [.0085, .0], Color("#4c4650"), 6)
	for side: float in [-1.0, 1.0]:
		s.ball(Vector3(side * .0225, .101, .044), Vector3.ONE * .0048, INK, Basis.IDENTITY, Color.TRANSPARENT, 0.0, 6, 4)
	s.part(3)
	s.tube([Vector3(0, .046, -.036), Vector3(0, .034, -.068), Vector3(0, .026, -.092), Vector3(0, .025, -.094)], [.013, .015, .019, .0], dark, 6, .32)
	s.part(4)
	for side: float in [-1.0, 1.0]:
		s.tube([Vector3(side * .013, .024, .004), Vector3(side * .013, .002, .006)], [.0028, .0028], Color("#c98a6a"), 4)
	return s.mesh(paint)


# Small dark wings high over the town, for the sky above every street.
func _flocks() -> void:
	var paint := _paint("flock")
	var s := Shapes.new()
	var ink := Color("#39344f")
	s.tube([Vector3(0, 0, .22), Vector3(0, 0, .15), Vector3(0, 0, .03), Vector3(0, 0, -.14), Vector3(0, 0, -.17)], [0.0, .036, .048, .026, .0], ink, 6)
	s.card([Vector3(-.02, 0, -.10), Vector3(.02, 0, -.10), Vector3(.05, 0, -.24), Vector3(-.05, 0, -.24)], ink)
	for side: float in [-1.0, 1.0]:
		for k in 4:     # across the wing, so that it can bend
			var a := k / 4.0
			var b := (k + 1) / 4.0
			var first := s.point(Vector3(side * .72 * a, 0, .10 + .16 * a - .30 * a * a), Vector3.UP, ink)
			s.point(Vector3(side * .72 * b, 0, .10 + .16 * b - .30 * b * b), Vector3.UP, ink)
			s.point(Vector3(side * .72 * b, 0, -.09 + .11 * b - .07 * b * b), Vector3.UP, ink)
			s.point(Vector3(side * .72 * a, 0, -.09 + .11 * a - .07 * a * a), Vector3.UP, ink)
			s.face(first, first + 1, first + 2)
			s.face(first, first + 2, first + 3)
	var list := []
	var rounds: Array[Vector4] = [Vector4(-60, 34, 20, 52), Vector4(75, 41, -50, 66), Vector4(-165, 38, 215, 60), Vector4(120, 36, 250, 58)]
	for n in rounds.size():
		var here := rounds[n]
		for k in 7:
			list.append([Transform3D(Basis.from_scale(Vector3(here.w, 1, 1)), Vector3(here.x, here.y + _land.height(here.x, here.z), here.z)),
					Color((n + .5) / rounds.size(), (k + _rng.randf() * .6) / 7.0, _rng.randf(), _rng.randf())])
	_join("flocks", _copies(s.mesh(paint), list), paint)


## For whoever builds a pond: `count` ducks on open water round `middle`, which is at its surface.
## `rise` is how much higher that surface stands in a storm.
func ducks(middle: Vector3, radius: float, count := 5, rise := 0.0) -> void:
	var list := []
	for k in count:
		# Its place in the round, how far out it swims, its size and when it comes. Every second one is a
		# hen, which is the smaller half of the sizes.
		list.append([Transform3D(Basis(Vector3.RIGHT * radius, Vector3.UP * rise, Vector3.ZERO), middle),
				Color((k + _rng.randf() * .4) / count, float(k) / maxi(count - 1, 1), _rng.randf() * .5 + (0.0 if k % 2 else .5), _rng.randf())])
	var flock := _copies(_duck, list, AABB(middle - Vector3.ONE * (radius + 1.0), Vector3.ONE * (radius + 1.0) * 2.0))
	flock.visibility_range_end = 120.0
	flock.reparent(_out.ducks.node)


func _river() -> void:
	var paint := _paint("perch", {ducks = true, reach = 110.0})
	_duck = _drake(paint)
	var node := Node3D.new()
	add_child(node)
	_join("ducks", node, paint)
	_town.landscape.painted.append(paint)     # it has to hear how high the river stands
	# Below the bridge, where the south overlook looks down, off the walk at the end of Evergreen Terrace, and
	# on the lily pond, inside its lilies.
	var water: float = _land.G + Shore.WATER
	ducks(Vector3(333, water, 186), 4.5, 5, RIVER_RISE)
	ducks(Vector3(-27, water, 389), 4.0, 4, RIVER_RISE)
	ducks(Vector3(-276, water, 24), 4.0, 4, RIVER_RISE)
	var pond: Vector2 = _town.get_node("Parks").ways["Rose Gardens"][0] + Roses.POND
	ducks(Vector3(pond.x, _land.G + _land.height(pond.x, pond.y) + .235, pond.y), 1.7, 3)


# A duck is one skin from the tip of its tail over the breast and up the neck to the crown. Each row is a place on
# its back (x, y), the place on its belly across from that, and half its width between them.
const DUCK_LINE := [
	[-0.250, 0.172, -0.250, 0.172, 0.0], [-0.222, 0.162, -0.232, 0.124, 0.028], [-0.184, 0.145, -0.205, 0.068, 0.060],
	[-0.136, 0.136, -0.168, 0.012, 0.089], [-0.080, 0.141, -0.112, -0.030, 0.108], [-0.022, 0.150, -0.045, -0.046, 0.118],
	[0.030, 0.154, 0.032, -0.045, 0.118], [0.066, 0.154, 0.104, -0.032, 0.110], [0.086, 0.155, 0.158, -0.002, 0.098],
	[0.095, 0.160, 0.187, 0.042, 0.084], [0.098, 0.169, 0.195, 0.084, 0.069], [0.098, 0.181, 0.191, 0.122, 0.056],
	[0.096, 0.196, 0.182, 0.154, 0.046], [0.093, 0.213, 0.175, 0.182, 0.041], [0.089, 0.232, 0.176, 0.204, 0.042],
	[0.085, 0.252, 0.188, 0.219, 0.049], [0.084, 0.272, 0.204, 0.232, 0.056], [0.089, 0.291, 0.214, 0.249, 0.058],
	[0.101, 0.307, 0.217, 0.269, 0.055], [0.119, 0.318, 0.212, 0.289, 0.046], [0.139, 0.323, 0.200, 0.306, 0.033],
	[0.158, 0.323, 0.185, 0.317, 0.017], [0.171, 0.321, 0.173, 0.3205, 0.0]]
const BILL := [
	[0.186, 0.291, 0.186, 0.250, 0.025], [0.206, 0.283, 0.205, 0.2490, 0.0265], [0.224, 0.2705, 0.224, 0.2460, 0.0250],
	[0.241, 0.2615, 0.241, 0.2440, 0.0262], [0.257, 0.2570, 0.257, 0.2430, 0.0288], [0.270, 0.2560, 0.270, 0.2430, 0.0272],
	[0.2785, 0.2545, 0.2785, 0.2435, 0.0185], [0.2835, 0.2490, 0.2835, 0.2490, 0.0]]
const JAW := [
	[0.186, 0.250, 0.186, 0.231, 0.022], [0.216, 0.2460, 0.216, 0.2330, 0.0215], [0.242, 0.2435, 0.242, 0.2340, 0.0232],
	[0.260, 0.2430, 0.260, 0.2350, 0.0225], [0.271, 0.2430, 0.271, 0.2375, 0.0130], [0.275, 0.2415, 0.275, 0.2415, 0.0]]


# Parts as on the sparrow, and 5 its wake. The water line is at y 0. It is drawn with its beak towards +x and turned to
# +z at the end. Body, neck and head are one skin, so UV.y says how much of the nod reaches a point.
func _drake(paint: Material) -> Mesh:
	const BROWN := Color("#a98362")
	const GREEN := Color("#2f7a56")
	const ORANGE := Color("#f0a03c")
	const LIGHT := Color("#cfeaf2")
	var shape := Solids.new()
	var skin := _between(DUCK_LINE, 2)
	var tints := PackedColorArray()
	for j in skin.size():
		tints.push_back(Color("#fff4dc") if j in [25, 26] else GREEN if j > 26 else BROWN)
	var rings := _rings(skin, 24)
	for j: int in [25, 26]:      # its collar stands out a little
		var middle := (rings[j][0] + rings[j][12]) * 0.5
		for i in 24:
			rings[j][i] = middle + (rings[j][i] - middle) * 1.03
	shape.skin(rings, tints)
	# Paler towards the water, darker along the back, and a dark breast.
	for i in shape._points.size():
		if shape._colors[i] != BROWN:
			continue
		var p := shape._points[i]
		var tint := BROWN.lerp(BROWN.lightened(0.26), smoothstep(0.095, 0.02, p.y) * (1.0 - smoothstep(0.08, 0.13, p.x)))
		tint = tint.lerp(BROWN.darkened(0.10), smoothstep(0.11, 0.15, p.y) * (1.0 - smoothstep(0.08, 0.10, p.x)))
		shape._colors[i] = tint.lerp(BROWN.darkened(0.28), smoothstep(0.075, 0.130, p.x))
	for way: float in [-1.0, 1.0]:
		# A folded wing: two long feathers over the tail, a broad one, and the shoulder on top.
		_feather(shape, skin, Vector2(0.000, 0.080), Vector2(-0.252, 0.100), 0.026, 0.0015, 0.006, BROWN.darkened(0.40), way)
		_feather(shape, skin, Vector2(0.020, 0.050), Vector2(-0.226, 0.052), 0.027, 0.0045, 0.005, BROWN.darkened(0.32), way)
		_feather(shape, skin, Vector2(0.066, 0.058), Vector2(-0.172, 0.058), 0.052, 0.0075, 0.004, BROWN.darkened(0.24), way)
		_feather(shape, skin, Vector2(0.098, 0.062), Vector2(-0.082, 0.072), 0.056, 0.0115, 0.0, BROWN.darkened(0.13), way)
		var place := _on(skin, 36, way * 2.09)
		var out := place.basis.z
		var right := Vector3.UP.cross(out).normalized()
		shape.frame = Transform3D(Basis(right, out.cross(right), out), place.origin - out * 0.0018)
		shape.ball(Vector3.ZERO, Vector3(0.0115, 0.0138, 0.0060), INK, 16, 8)
		shape.ball(Vector3(way * 0.0030, 0.0050, 0.0046), Vector3(0.0036, 0.0040, 0.0018), Color.WHITE, 8, 4)
		shape.frame = Transform3D.IDENTITY
		shape.ball(Vector3(0.2285, 0.2672, way * 0.0088), Vector3(0.0050, 0.0016, 0.0022), ORANGE.darkened(0.45), 8, 4)
	for part: Array in [[BILL, ORANGE], [JAW, ORANGE.darkened(0.22)]]:
		rings = _rings(_between(part[0], 2), 16)
		tints = PackedColorArray()
		tints.resize(rings.size())
		tints.fill(part[1])
		shape.skin(rings, tints)
	for k: int in [-2, 2, -1, 1, 0]:      # the tail is a fan of round feathers
		var rise := 0.52 - 0.05 * absi(k)
		var long := Vector3(-cos(0.26 * k) * cos(rise), sin(rise), sin(0.26 * k) * cos(rise))
		var side := long.cross(Vector3.UP).normalized()
		shape.frame = Transform3D(Basis(long, side.cross(long), side),
				Vector3(-0.190, 0.1340 + 0.0024 * (2 - absi(k)), 0) + long * (0.046 - 0.004 * absi(k)))
		shape.ball(Vector3.ZERO, Vector3(0.052, 0.0065, 0.0215), BROWN.lightened(0.42 - 0.08 * (k & 1)), 16, 6)
	shape.frame = Transform3D.IDENTITY
	var curl := PackedVector3Array([Vector3(-0.200, 0.135, 0)])
	for i in 14:
		var a := -0.1 + 4.4 * i / 13.0
		curl.push_back(Vector3(-0.220 - 0.021 * sin(a), 0.186 - 0.021 * cos(a), 0))
	shape.pipe(curl, 0.008, 0.002, GREEN.darkened(0.45), 8)

	var s := Shapes.new()
	var turn := Basis(Vector3.UP, -PI / 2)
	for i in shape._points.size():
		var p := shape._points[i]
		s.point(turn * p, turn * shape._normals[i], shape._colors[i], Vector2(0, smoothstep(0.14, 0.24, p.y) * smoothstep(0.05, 0.10, p.x)))
	s._i.append_array(shape._indices)
	# The water shines along its sides.
	s.part(5)
	for i in 41:
		var a := TAU * i / 40
		var wide := 0.010 + 0.006 * sin(3.0 * a + 0.6)
		var rim := s.point(Vector3(sin(a) * (0.116 + wide), .016, cos(a) * (0.176 + wide) - 0.006), Vector3.UP, LIGHT)
		s.point(Vector3(sin(a) * 0.085, .016, cos(a) * 0.140 - 0.006), Vector3.UP, LIGHT)
		if i:
			s.face(rim - 2, rim - 1, rim + 1)
			s.face(rim - 2, rim + 1, rim)
	# Two lines on the water spread out behind it, thick at the breast and thin at the end.
	for side: float in [-1.0, 1.0]:
		for wave in 2:
			var first := s._p.size()
			for k in 9:
				var u := k / 8.0
				var middle := Vector3(side * (.115 + .05 * wave + .24 * sqrt(u)), .016, .20 - .16 * wave - .62 * u)
				var nib := .014 * (1.0 - .35 * wave) * sin(PI * clampf(u * .92 + .06, 0.0, 1.0)) + .003
				s.point(middle - Vector3(nib, 0, 0), Vector3.UP, Color("#c9ecf5"))
				s.point(middle + Vector3(nib, 0, 0), Vector3.UP, Color("#c9ecf5"))
				if k:
					s.face(first + k * 2 - 2, first + k * 2 - 1, first + k * 2 + 1)
					s.face(first + k * 2 - 2, first + k * 2 + 1, first + k * 2)
	return s.mesh(paint)


# One layer of a folded wing: a round leaf from `front` to `tip` (x along the duck, metres up round its side) that lies
# on its skin, `lift` metres off it and `loose` metres more at the tip.
static func _feather(shape: Solids, skin: Array[PackedFloat32Array], front: Vector2, tip: Vector2, half: float, lift: float,
		loose: float, tint: Color, way: float) -> void:
	const COUNT := 30
	const LAYERS := [Vector2(0.03, -1.0), Vector2(0.0, 0.0012), Vector2(0.05, 0.0034), Vector2(0.18, 0.0054), Vector2(0.45, 0.0068),
			Vector2(1.0, 0.0072)]      # how far in from the rim, how high
	var run := tip - front
	var up := Vector2(run.y, -run.x).normalized()
	var rings: Array[PackedVector3Array] = []
	var crest := PackedVector3Array()
	var tints := PackedColorArray()
	for layer: Vector2 in LAYERS:
		var ring := PackedVector3Array()
		crest.clear()
		for i in COUNT:
			var a := TAU * (i if way > 0.0 else COUNT - 1 - i) / COUNT
			var along := 0.5 - 0.5 * cos(a)
			var wide := half * signf(sin(a)) * pow(absf(sin(a)), 0.8) * (1.12 - 0.34 * along)
			var t := lerpf(along, clampf(along, 0.2, 0.8), layer.x)
			var p := front + run * t + up * wide * (1.0 - layer.x)
			# The place on the skin with this x, on the line `p.y` metres up from the widest one.
			var turn := way * (PI / 2 - p.y / 0.105)
			var k := 1      # the first row is a point and has no sides
			while k < 20 and _round(skin[k + 1], turn).x < p.x:
				k += 1
			var low := _on(skin, k, turn)
			var high := _on(skin, k + 1, turn)
			var part := clampf((p.x - low.origin.x) / (high.origin.x - low.origin.x), -1.5, 1.2)
			var out := low.basis.z.lerp(high.basis.z, part).normalized()
			ring.push_back(low.origin.lerp(high.origin, part) + out * (-0.004 if layer.y < 0.0 else lift + layer.y + loose * t * t))
			crest.push_back(out)
		rings.push_back(ring)
		tints.push_back(tint)
	shape.skin(rings, tints)
	for i in COUNT:      # the ridge is as round as the body under it
		shape._normals[shape._normals.size() - COUNT + i] = crest[i]


# Smooth rows between the rows of numbers that a duck is made of.
static func _between(rows: Array, steps: int) -> Array[PackedFloat32Array]:
	var line: Array[PackedFloat32Array] = []
	for i in (rows.size() - 1) * steps + 1:
		var k := mini(i / steps, rows.size() - 2)
		var row := PackedFloat32Array()
		for n in 5:
			row.push_back(cubic_interpolate(rows[k][n], rows[k + 1][n], rows[maxi(k - 1, 0)][n], rows[mini(k + 2, rows.size() - 1)][n],
					float(i - k * steps) / steps))
		line.push_back(row)
	return line


static func _rings(rows: Array[PackedFloat32Array], sides: int) -> Array[PackedVector3Array]:
	var rings: Array[PackedVector3Array] = []
	for row in rows:
		var ring := PackedVector3Array()
		for i in sides:
			ring.push_back(_round(row, TAU * i / sides))
		rings.push_back(ring)
	return rings


# A point on the ring of a row, by its angle from the back.
static func _round(row: PackedFloat32Array, a: float) -> Vector3:
	var back := Vector3(row[0], row[1], 0)
	var belly := Vector3(row[2], row[3], 0)
	return (back + belly) * 0.5 + (back - belly) * 0.5 * cos(a) + Vector3(0, 0, row[4] * sin(a))


# The same point, with the way out of the skin as its Z.
static func _on(rows: Array[PackedFloat32Array], k: int, a: float) -> Transform3D:
	var at := _round(rows[k], a)
	var along := (_round(rows[k + 1], a) - _round(rows[k - 1], a)).normalized()
	var out := (_round(rows[k], a + 0.01) - at).cross(along).normalized()
	return Transform3D(Basis(along, out.cross(along), out), at)


# --- in the wind -------------------------------------------------------------------------------------

# One mesh for each line of washing.
func _washing(list: Array) -> void:
	var paint := _paint("sway")
	var lines := {}
	for item: Array in list:
		lines.get_or_add(item[0].basis.get_euler().y + snappedf(item[0].origin.x, 6.0) * 7.0 + snappedf(item[0].origin.z, 6.0), []).append(item)
	for key: float in lines:
		var first: Transform3D = lines[key][0][0]
		var s := Shapes.new()
		s.part(1)
		for k in lines[key].size():
			var item: Array = lines[key][k]
			s.frame = Transform3D(Basis.IDENTITY, first.affine_inverse() * (item[0] as Transform3D).origin)
			_garment(s, item[1], item[2], item[3], k * 10.0)
		var node := MeshInstance3D.new()
		node.name = "Washing %d" % washing.size()
		node.mesh = s.mesh(paint)
		node.transform = first
		node.position.y += _land.height(first.origin.x, first.origin.z)
		node.visibility_range_end = 90.0
		node.extra_cull_margin = .8
		node.set_meta(&"no_ink", true)
		add_child(node)
		washing.append(node)


# Rows from the pegs down: [depth, left, right, colour]. The cloth is woven fine enough to bend.
func _garment(s: Shapes, kind: int, tint: Color, trim: Color, own: float) -> void:
	var pegs := [.15, .15]
	match kind:
		0:
			var neck := .070
			_cloth(s, [[0.0, -.19, -neck, trim], [.05, -.20, -.035, tint], [.10, -.20, .0, tint]], own, 3)
			_cloth(s, [[0.0, neck, .19, trim], [.05, .035, .20, tint], [.10, .0, .20, tint]], own, 3)
			_cloth(s, [[.10, -.20, .20, tint], [.22, -.195, .195, tint], [.34, -.20, .20, tint], [.46, -.21, .21, tint], [.51, -.212, .212, trim], [.54, -.214, .214, trim]], own, 6)
			for side: float in [-1.0, 1.0]:
				var a := .19 * side
				var b := .355 * side
				_cloth(s, [[.0, minf(a, a + .01 * side), maxf(a, a + .01 * side), tint], [.10, minf(a, b), maxf(a, b), tint],
						[.17, minf(a * 1.02, b * .97), maxf(a * 1.02, b * .97), tint], [.20, minf(a * 1.25, b * .93), maxf(a * 1.25, b * .93), trim]], own, 3)
		1:
			_cloth(s, [[0.0, -.17, .17, tint.darkened(.22)], [.045, -.17, .17, tint], [.12, -.175, .175, tint], [.21, -.18, .18, tint]], own, 6)
			for side: float in [-1.0, 1.0]:
				_cloth(s, [[.21, minf(0.0, .18 * side), maxf(0.0, .18 * side), tint], [.40, minf(.022 * side, .172 * side), maxf(.022 * side, .172 * side), tint],
						[.60, minf(.032 * side, .165 * side), maxf(.032 * side, .165 * side), tint], [.76, minf(.036 * side, .165 * side), maxf(.036 * side, .165 * side), tint.lightened(.22)],
						[.80, minf(.036 * side, .165 * side), maxf(.036 * side, .165 * side), tint.lightened(.22)]], own, 3)
		_:
			pegs = [.29, .29]
			_cloth(s, [[0.0, -.33, .33, tint], [.14, -.33, .33, tint], [.28, -.33, .33, tint], [.44, -.33, .33, tint], [.60, -.33, .33, trim],
					[.67, -.33, .33, trim], [.671, -.33, .33, tint], [.76, -.33, .33, tint], [.78, -.33, .33, tint.darkened(.12)]], own, 8)
	s.part(0)
	for k in 2:
		s.box(Vector3(pegs[k] * (1.0 if k else -1.0), .006, 0), Vector3(.018, .062, .026), Color("#c9a06a"))
	s.part(1)


func _cloth(s: Shapes, rows: Array, own: float, across: int) -> void:
	for r in rows.size() - 1:
		var first := -1
		for j in 2:
			var row: Array = rows[r + j]
			for k in across + 1:
				var u := float(k) / across
				var x := lerpf(row[1], row[2], u)
				# Folds fan out from the pegs and fade towards the hem.
				var fold: float = .012 * sin(x * 38.0) * (1.0 - .5 * row[0])
				var at := s.point(Vector3(x, -row[0] - (.018 * sin(PI * u) if row[0] == 0.0 else 0.0), fold), Vector3(-.45 * cos(x * 38.0), .25, 1.0),
						rows[r][3], Vector2(own + x, row[0]))
				if first < 0:
					first = at
		for k in across:
			s.face(first + k, first + across + 1 + k, first + across + 2 + k)
			s.face(first + k, first + across + 2 + k, first + k + 1)


func _vanes() -> void:
	var paint := _paint("sway")
	var ridges: Array[Vector3] = _town.shells.ridges
	var bird: Array[Vector2] = [Vector2(.30, .30), Vector2(.36, .25), Vector2(.30, .23), Vector2(.27, .10), Vector2(.17, -.02), Vector2(.06, -.07),
			Vector2(.05, -.15), Vector2(.01, -.15), Vector2(.0, -.07), Vector2(-.12, -.02), Vector2(-.20, .10), Vector2(-.33, .06), Vector2(-.39, .17), Vector2(-.36, .30),
			Vector2(-.26, .37), Vector2(-.16, .30), Vector2(-.10, .17), Vector2(.03, .14), Vector2(.11, .22), Vector2(.13, .36), Vector2(.19, .41), Vector2(.27, .38)]
	var fish: Array[Vector2] = [Vector2(.38, .10), Vector2(.27, .20), Vector2(.10, .25), Vector2(.02, .34), Vector2(-.08, .24), Vector2(-.22, .15), Vector2(-.38, .27),
			Vector2(-.33, .09), Vector2(-.40, -.07), Vector2(-.22, .03), Vector2(-.05, -.04), Vector2(.14, -.05), Vector2(.29, .01)]
	for shape in 2:
		var s := Shapes.new()
		var copper := Color("#5a9c8b") if shape else Color("#c98f3c")
		s.tube([Vector3(0, -.12, 0), Vector3(0, .62, 0)], [.022, .016], INK, 6)
		s.ball(Vector3(0, .16, 0), Vector3.ONE * .055, copper)
		for turn in 2:
			s.tube([Vector3(-.24, .34, 0).rotated(Vector3.UP, turn * PI * .5), Vector3(.24, .34, 0).rotated(Vector3.UP, turn * PI * .5)], [.011, .011], INK, 4)
			for end: float in [-1.0, 1.0]:
				s.ball(Vector3(end * .24, .34, 0).rotated(Vector3.UP, turn * PI * .5), Vector3.ONE * .026, copper, Basis.IDENTITY, Color.TRANSPARENT, 0.0, 6, 4)
		s.part(2)
		s.tube([Vector3(-.40, .66, 0), Vector3(.44, .66, 0)], [.014, .014], INK, 5)
		s.tube([Vector3(.42, .66, 0), Vector3(.56, .66, 0)], [.055, 0.0], copper, 8)
		_cut_out(s, fish if shape else bird, Vector3(0, .84 if not shape else .74, 0), copper, .028)
		if not shape:
			s.ball(Vector3(.22, 1.25, 0), Vector3(.055, .040, .022), Color("#c4473a"), Basis.IDENTITY, Color.TRANSPARENT, 0.0, 8, 5)
			s.ball(Vector3(.30, 1.055, 0), Vector3(.024, .045, .020), Color("#c4473a"), Basis.IDENTITY, Color.TRANSPARENT, 0.0, 8, 5)
		var list := []
		for k in ridges.size():
			if k % 9 == 2 + shape * 4:
				list.append([Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.15), ridges[k]), Color()])
		var node := _patches(s.mesh(paint), list, 150.0)
		node.name = "Vanes %d" % shape


# A shape sawn from sheet copper: two faces and an ink edge.
func _cut_out(s: Shapes, outline: Array[Vector2], at: Vector3, tint: Color, thick: float) -> void:
	var flat := PackedVector2Array(outline)
	var cut := Geometry2D.triangulate_polygon(flat)
	for side: float in [-1.0, 1.0]:
		var first := -1
		for v in flat:
			var k := s.point(at + Vector3(v.x, v.y, side * thick * .5), Vector3(0, .15, side), tint)
			first = k if first < 0 else first
		for k in range(0, cut.size(), 3):
			s.face(first + cut[k], first + cut[k + 1], first + cut[k + 2])
	for k in flat.size():
		var a := flat[k]
		var b := flat[(k + 1) % flat.size()]
		var out := Vector3((b - a).y, -(b - a).x, 0)
		var q := []
		for v: Vector3 in [Vector3(a.x, a.y, -.5), Vector3(b.x, b.y, -.5), Vector3(b.x, b.y, .5), Vector3(a.x, a.y, .5)]:
			q.append(s.point(at + Vector3(v.x, v.y, v.z * thick), out, INK))
		s.face(q[0], q[1], q[2])
		s.face(q[0], q[2], q[3])


# Somebody's kite, and a balloon that got away, in the trees nearest these corners.
func _treetops() -> void:
	var paint := _paint("sway")
	var oaks: Array = Stock.rooted.get(&"oak", [])
	var n := 0
	for corner: Vector3 in [Vector3(34, 0, 10), Vector3(-34, 0, 88), Vector3(120, 0, 24), Vector3(-90, 0, 170)]:
		var best := []
		for tree: Array in oaks:
			if best.is_empty() or corner.distance_squared_to(tree[0]) < corner.distance_squared_to(best[0]):
				best = tree
		if best.is_empty():
			return
		var shape := Stock.plant(&"oak", best[4])
		var foot: Vector3 = best[0]
		# On the side you see from the nearest street.
		var out := Vector3.ZERO
		var near := INF
		for axis in 2:
			for line: float in (_land.xs if axis == 0 else _land.zs):
				if absf(line - foot[axis * 2]) < near:
					near = absf(line - foot[axis * 2])
					out = Vector3.ZERO
					out[axis * 2] = signf(line - foot[axis * 2])
		out = out.rotated(Vector3.UP, .5)
		var node := MeshInstance3D.new()
		node.name = "Caught %d" % n
		node.mesh = _kite(paint, n) if n % 2 == 0 else _balloon(paint, Color("#e2483d") if n == 1 else Color("#3f8fd9"))
		node.basis = Basis(Vector3.UP, atan2(out.x, out.z)) * (Basis(Vector3.BACK, .5) * Basis(Vector3.RIGHT, -.35) if n % 2 == 0 else Basis.IDENTITY)
		# The widest branch is rarely on the street side. Catch the paper or
		# the side of the balloon on a real lobe of this particular crown.
		var frame: Basis = best[3]
		var target: Vector3 = (frame.inverse() * out).normalized() * shape.canopy + Vector3.UP * shape.height * .60
		var leaves: PackedVector3Array = shape.plain[0]
		var snag := leaves[0]
		for p in leaves:
			if p.distance_squared_to(target) < snag.distance_squared_to(target):
				snag = p
		node.position = foot + frame * snag
		if n % 2 == 1:
			node.position += out * .09 - Vector3.UP * .20
		node.visibility_range_end = 130.0
		node.extra_cull_margin = 1.0
		node.set_meta(&"no_ink", true)
		add_child(node)
		_caught.append(node)
		n += 1


func _kite(paint: Material, n: int) -> Mesh:
	var s := Shapes.new()
	var tints := [Color("#e8503a"), Color("#f7c93f")] if n == 0 else [Color("#8a4fc0"), Color("#ffa53c")]
	var tips := [Vector3(0, .48, 0), Vector3(.36, .10, -.05), Vector3(0, -.62, 0), Vector3(-.36, .10, -.05)]
	var heart := Vector3(0, .10, .03)
	for k in 4:
		var a: Vector3 = tips[k]
		var b: Vector3 = tips[(k + 1) % 4]
		var normal := (a - heart).cross(b - heart).normalized() * -1.0
		var i := s.point(heart, normal, tints[k % 2])
		s.point(a, normal, tints[k % 2])
		s.point(b, normal, tints[k % 2])
		s.face(i, i + 2, i + 1)
		s.tube([a, b], [.010, .010], INK, 5)
		s.tube([heart - Vector3(0, 0, .02), a - Vector3(0, 0, .012)], [.010, .008], Color("#c79a5c"), 5)
	s.part(3)
	var last := Vector3(0, -.62, 0)
	for k in 9:
		var next := last + Vector3(.07 * sin(k * 1.4), -.20, .05 * cos(k * 1.1))
		var first := s._p.size()
		s.tube([last, next], [.007, .007], INK, 4)
		for v in range(first, s._p.size()):
			s._uv[v] = Vector2(0, -.62 - s._p[v].y)
		if k % 2:
			for side: float in [-1.0, 1.0]:
				first = s._p.size()
				s.ball(next + Vector3(side * .055, .012, 0), Vector3(.058, .036, .014), tints[(k / 2) % 2], Basis(Vector3.BACK, side * .45), Color.TRANSPARENT, 0.0, 8, 4)
				for v in range(first, s._p.size()):
					s._uv[v] = Vector2(0, -.62 - s._p[v].y)
		last = next
	return s.mesh(paint)


func _balloon(paint: Material, tint: Color) -> Mesh:
	var s := Shapes.new()
	s.ball(Vector3(0, .20, 0), Vector3(.17, .205, .17), tint, Basis.IDENTITY, Color.TRANSPARENT, 0.0, 18, 12)
	s.tube([Vector3(0, .005, 0), Vector3(0, -.03, 0)], [.012, .030], tint.darkened(.2), 8)
	s.ball(Vector3(.06, .29, .125), Vector3(.030, .045, .014), tint.lerp(Color.WHITE, .75), Basis(Vector3.UP, .4) * Basis(Vector3.BACK, .5), Color.TRANSPARENT, 0.0, 8, 5)
	s.part(3)
	for k in 8:
		var a := Vector3(.03 * sin(k * 1.1), -.03 - k * .14, 0)
		var b := Vector3(.03 * sin((k + 1) * 1.1), -.03 - (k + 1) * .14, 0)
		var first := s._p.size()
		s.tube([a, b], [.004, .004], Color("#f3ead6"), 4)
		for v in range(first, s._p.size()):
			s._uv[v] = Vector2(0, -.03 - s._p[v].y)
	return s.mesh(paint)


# --- water on the lawns ------------------------------------------------------------------------------

func _sprinklers(lawns: Array[Transform3D]) -> void:
	var body := Shapes.new()
	var brass := Color("#d9a63c")
	for side: float in [-1.0, 1.0]:
		body.tube([Vector3(-.20, .015, side * .11), Vector3(.20, .015, side * .11)], [.012, .012], Color("#e0523f"), 6)
		body.tube([Vector3(side * .20, .015, -.11), Vector3(side * .20, .015, .11)], [.012, .012], Color("#e0523f"), 6)
		body.tube([Vector3(side * .18, .015, 0), Vector3(side * .17, .10, 0)], [.014, .012], Color("#e0523f"), 6)
	body.tube([Vector3(-.18, .10, 0), Vector3(.18, .10, 0)], [.019, .019], brass, 8)
	body.ball(Vector3(-.19, .095, 0), Vector3(.035, .035, .028), brass)
	var hose := []
	var thick := []
	for k in 22:       # back towards the tap by the wall, in no hurry
		var u := k / 21.0
		hose.append(Vector3(-.20 - 1.1 * u + .22 * sin(u * 9.0), .016 + .05 * (1.0 - smoothstep(0.0, .08, u)), -.05 + .42 * sin(u * 7.0) - .5 * u))
		thick.append(.013)
	body.tube(hose, thick, Color("#3c9a56"), 6)
	var paint := _paint("sway")
	var water := _paint("spray")
	var list := []
	var wetted := []
	_delivery.resize(60)  # same limit as spray.gdshader and tests/town/life.gd
	for k in range(1, lawns.size(), 3):
		var at := lawns[k]
		at.origin.y += _land.height(at.origin.x, at.origin.z) + .025
		var slope: Vector3 = _land.normal(at.origin.x, at.origin.z)
		var upright := Basis(Quaternion(Vector3.UP, slope)) * at.basis
		var own := _luck()
		list.append([Transform3D(upright.orthonormalized(), at.origin), own])
		# Patches reorder the fans. Keep the original tap number on each instance.
		wetted.append([Transform3D(upright, at.origin), Color(own.r, _taps.size(), 0.0)])
		_taps.append(_town.nearest_site(at.origin))
	var things := _patches(body.mesh(paint), list, 45.0)
	things.name = "Sprinklers"
	things.hide()
	var fan := SurfaceTool.new()
	fan.begin(Mesh.PRIMITIVE_TRIANGLES)
	for string in 9:
		for k in 16:
			for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				fan.set_uv(Vector2(c.x, (k + c.y) / 16.0))
				fan.set_uv2(Vector2(string, 0))
				fan.add_vertex(Vector3.ZERO)
	for k in 30:
		for c: Vector2 in [Vector2(0, 0), Vector2(k, 1), Vector2(k + 1, 1)]:
			fan.set_uv(Vector2(c.x / 30.0, c.y))
			fan.set_uv2(Vector2(99, 0))
			fan.add_vertex(Vector3(cos(TAU * c.x / 30.0) * 1.15, .0, sin(TAU * c.x / 30.0) * 2.0) * c.y)
	var node := _patches(fan.commit(), wetted, 45.0)
	for patch: MultiMeshInstance3D in node.get_children():
		patch.material_override = water
	_join("sprinklers", node, water)
