# Everything that burns, in one place, and what it does to what is near it. A candle, a gas ring, a bed of
# coals and a patch of a burning door are all flames (flame.gd) in one list, and each takes its turn. In
# its turn a flame heats what it touches and what hangs over it, lights what waits to be lit and, if it is
# a burning patch, uses up its fuel and licks at the patches round it. A patch that gets hot enough, and
# is dry, and has something left to burn, is a flame too (burn_skin.gd). That is all there is to a fire
# spreading, over a page or down a street.
#
# So nothing here knows what a curtain is, or a festival. What a surface is made of is fuel.gd's
# business, and what is seen is blaze_view.gd's: it draws as many flames as it can, and the rest burn
# just the same, as they do in a room nobody is in.
#
# It costs what is alight. Each step a few flames get their turn (TURNS), told how long it has been, so
# many flames wait longer for theirs and nothing is lost. With nothing alight, hot or wet it sleeps.
#
# Fire (fire.gd) is the front door: Fire.light, Fire.put_out, Fire.wet and the rest. Units: metres,
# seconds, kilowatts, and kelvin above the air.
extends Node

const Fuel := preload("res://lib/fuel.gd")
const Flame := preload("res://lib/flame.gd")
const BurnSkin := preload("res://lib/burn_skin.gd")
const Weave := preload("res://lib/burn_weave.gd")
const Cell := BurnSkin.Cell

const MEETS := Layers.HAND_WORLD | Layers.ITEMS | Layers.MOVING | Layers.HINGED | Layers.CLOTH_SOUND | Layers.FUEL
const TURNS := 5           # flames a step on a Quest
const PC_TURNS := 40
const EVERY := 1.0 / 12.0  # a flame's turn comes no more often than this
const MOVING := 1.0 / 36.0 # one that is being moved, so a lighter leaves a stroke and not dots
const BORED := 0.5         # one that has met nothing for a while: a candle on a table

const GLOWS := 60.0        # kilowatts from a square metre of flame
const LICKS := 50.0        # and from the hot air just over it
const NEAREST := 0.035     # metres: the smallest flame still marks a wall this near
const FARTHEST := 1.2      # beyond this a fire's glow is counted for a whole group of flames (_shine)
const WARMS := 25.0        # what a burning patch gives itself: about 700 K
const BURNING := 750.0     # kelvin above the air, burning
const DIES := 0.75         # it goes out below this share of what lights it
const GROUP := 2.5         # metres: flames this near are one fire, for its light, its glow and its height
const BIG := 15.0          # kilowatts: a fire that glows across a room
const RAYS := 64           # ways a big fire's glow is looked along
const ROUND := 4.0         # seconds to look along them all
const SMOKES := 130.0      # a surface that can burn begins to smoke
const AIRBORNE := 2.4      # seconds an ember may fly, looked along in so many steps
const FLIGHT := 12
const WETTER := 6.0        # rain cools this much faster than it falls: a fire here burns an hour in a minute

var app: Node              # the player's hands, the weather
var now := 0.0             # seconds, counted only while something burns, cools or dries
var flames: Array[Flame] = []
var waiting: Array[Node] = []   # what a flame may light: a wick, soaked coals, leaves. Each has kindle(flame)
var skins := {}            # a body's id -> its skin, or for a body that is many things: shape -> skin
var cooling: Array[Cell] = []
var embers: Array[Ember] = []
var groups := {}           # Vector3i -> Group: the fires, for their light, glow and height
var view: Node
var hidden: Array[RID] = []   # bodies that no flame meets: what stands in for something else that burns

var _shelf := {}           # Vector3i, metres -> the flames whose root is in that box
var _next := 0
var _next_cooling := 0
var _next_group := 0
var _riding: Array[BurnSkin] = []   # skins that burn and can move
var _free: Array[Flame] = []    # flames of appliances that can move
var _shut := 0             # lit, but behind a shut door: they need no turns
var _mustering := {}
var _mustered := 0
var _muster_began := 0.0
var _pc := Settings.pc_detail
var _space: PhysicsDirectSpaceState3D
var _feel := PhysicsShapeQueryParameters3D.new()
var _ball := SphereShape3D.new()
var _ray := PhysicsRayQueryParameters3D.new()
var _dice := RandomNumberGenerator.new()


class Group:
	var place := Vector3.ZERO
	var power := 0.0
	var free := 0.0        # as much of it as burns outside any hearth or hob
	var gas := 0.0
	var count := 0
	var lead: Flame        # its strongest
	var ray := 0
	var round := ROUND
	var began := 0.0
	var due := 0.0


# A spark that carries heat. Its whole flight is worked out as it leaves.
class Ember:
	var place: Vector3
	var way: Vector3
	var born: float
	var lands: float
	var dose: float        # kilojoules a square metre, on the spot where it lands
	var across: float


func _init() -> void:
	name = "Blaze"
	_dice.seed = 1
	_feel.shape = _ball
	_feel.collision_mask = MEETS
	_ray.collision_mask = MEETS
	Fuel.ready_up()


func _ready() -> void:
	process_physics_priority = 10   # after everything that moves a flame or turns a dial
	set_physics_process(not flames.is_empty())


func _wake() -> void:
	if not is_physics_processing():
		set_physics_process(true)


# --- lighting and putting out ---

func light(f: Flame) -> void:
	if f.lit:
		return
	f.lit = true
	f.index = flames.size()
	flames.append(f)
	f.spot = f.where()
	f.was = f.spot
	f.rises = f.tall * f.strength
	f.turned = now
	f.steps = 0
	f.bored = 0
	f.began = now
	f.round = 0.0
	f.met.clear()
	f.bucket = Vector3i(f.spot.floor())
	_shelf.get_or_add(f.bucket, []).append(f)
	if f.cell:
		var skin: BurnSkin = f.cell.skin
		skin.burning += 1
		if skin.burning == 1 and not skin.fixed():
			skin.seen_at = skin.frame.global_transform
			_riding.append(skin)
	elif f.on and _can_move(f.on):
		_free.append(f)
	if f.shut:
		_shut += 1
	else:
		_wake()


func put_out(f: Flame) -> void:
	if not f.lit:
		return
	f.lit = false
	var last: Flame = flames.pop_back()
	if last != f:
		flames[f.index] = last
		last.index = f.index
	f.index = -1
	var box: Array = _shelf[f.bucket]
	box.erase(f)
	if box.is_empty():
		_shelf.erase(f.bucket)
	if f.shut:
		_shut -= 1
	if f.cell:
		var skin: BurnSkin = f.cell.skin
		f.cell.flame = null
		skin.repaint(f.cell)
		skin.burning -= 1
		if skin.burning == 0:
			_riding.erase(skin)
		_watch(f.cell)
	else:
		_free.erase(f)


# A door between a flame and the room: shut, it burns on and reaches nothing.
func shut(f: Flame, on: bool) -> void:
	if f.shut == on:
		return
	f.shut = on
	if f.lit:
		_shut += 1 if on else -1
		if not on:
			f.turned = now
			_wake()


static func _can_move(node: Node) -> bool:
	while node:
		if node is RigidBody3D or node is AnimatableBody3D or node is SoftBody3D or node.has_meta(&"holdable"):
			return true
		if node.has_meta(&"carried") or Holdable.of(node):
			return true
		node = node.get_parent()
	return false


# --- each step ---

func _physics_process(dt: float) -> void:
	now += dt
	if flames.size() > _shut:
		_space = get_viewport().find_world_3d().direct_space_state
		_follow()
		_singe(dt)
		_give_turns()
		_muster()
		_shine()
	if not embers.is_empty():
		_land()
	if not cooling.is_empty():
		_cool()
	if flames.size() == _shut and cooling.is_empty() and embers.is_empty():
		groups = {}
		_mustering = {}
		_mustered = 0
		set_physics_process(false)


# Flames go where the thing they burn on goes.
func _follow() -> void:
	for i in range(_riding.size() - 1, -1, -1):
		var skin := _riding[i]
		if not skin.stands():
			drop(skin)
			continue
		if skin.stir():
			for cell: Cell in skin.cells.values():
				if cell.flame:
					_place(cell.flame)
	for f in _free:
		if is_instance_valid(f.on):
			_place(f)


func _place(f: Flame) -> void:
	var spot := f.where()
	f.moves = spot.distance_squared_to(f.spot) > 1e-7
	if not f.moves:
		return
	f.bored = 0
	f.spot = spot
	var bucket := Vector3i(spot.floor())
	if bucket != f.bucket:
		var box: Array = _shelf[f.bucket]
		box.erase(f)
		if box.is_empty():
			_shelf.erase(f.bucket)
		_shelf.get_or_add(bucket, []).append(f)
		f.bucket = bucket


func _give_turns() -> void:
	var left := PC_TURNS if _pc else TURNS
	var asked := flames.size()
	while left > 0 and asked > 0 and not flames.is_empty():
		asked -= 1
		_next = _next + 1 if _next + 1 < flames.size() else 0
		var f := flames[_next]
		if f.shut:
			continue
		var since := now - f.turned
		if since < MOVING or not (f.moves or (f.cell and f.cell.skin.moves)) and since < (EVERY if f.bored < 8 else BORED):
			continue
		left -= 1
		_turn(f, since)


func _turn(f: Flame, dt: float) -> void:
	f.turned = now
	f.steps += 1
	if f.cell and not _burn(f, dt):
		return
	if f.strength <= 0.01:
		return
	var tall := _height(f)
	var met := _above(f, dt, tall)
	met = _touch(f, dt, tall) or met
	if f.cell:
		_creep(f, dt)
	for i in range(waiting.size() - 1, -1, -1):   # one that lights is waiting no more
		met = waiting[i].kindle(f) or met
	f.was = f.spot
	f.bored = 0 if met or f.cell else f.bored + 1


# How tall it stands: flames that burn together stand taller than each would alone.
func _height(f: Flame) -> float:
	var tall := f.tall * f.strength
	if f.cell:
		var group: Group = groups.get(Vector3i((f.spot / GROUP).floor()))
		if group and group.free > f.power:
			tall *= minf(3.0, pow(group.free / f.power, 0.33))
	return tall


# A burning patch uses itself up. Returns whether it still burns.
func _burn(f: Flame, dt: float) -> bool:
	var cell: Cell = f.cell
	var skin: BurnSkin = cell.skin
	if not skin.stands():
		drop(skin)
		return false
	_rain_on(cell, dt)
	cell.settle(now)
	if skin.drenched():
		put_out(f)
		return false
	if cell.film > 0.0:
		cell.heat(WARMS, dt, skin.step, now, true)
	else:
		cell.hot = move_toward(cell.hot, BURNING, 500.0 * dt)
	if cell.hot < cell.stuff.catches * DIES:
		put_out(f)
		return false
	cell.grown = minf(1.0, cell.grown + dt / cell.stuff.crosses)
	cell.fuel -= dt * cell.grown / (cell.stuff.lasts * skin.lasts)
	cell.blacken(dt * cell.grown / minf(cell.stuff.lasts * 0.3, 8.0))
	if cell.fuel <= 0.0:
		put_out(f)
		if skin.used_up(cell):
			_burn_up(skin)
		elif skin.thing and skin.thing.holder and not skin.in_grip(skin.thing.holder) and app and app.get("grabber"):
			app.grabber.release(skin.thing.holder)   # what it held of it is gone
		return false
	f.strength = cell.grown * minf(1.0, cell.fuel * 5.0)
	skin.repaint(cell)
	if cell.stuff.name in ["wood", "shingle", "foliage", "leaves"] and _dice.randf() < dt * f.power * 0.004:
		_spit(f)
	return true


# --- what a flame reaches ---

# The nearest thing round it. Another one next turn, until each has had its share. The dose is the time
# it took to come round.
func _touch(f: Flame, dt: float, tall: float) -> bool:
	var area := tall * f.wide
	_ball.radius = clampf(1.44 * sqrt(area), NEAREST, FARTHEST)
	_feel.transform = Transform3D(Basis.IDENTITY, f.spot + Vector3.UP * f.rises * 0.4)
	_feel.exclude = hidden + f.own + f.met
	Fire.mark_looks += 1
	var hit := _space.get_rest_info(_feel)
	if hit.is_empty():
		f.round = now - f.began
		f.began = now
		f.met.clear()
		return false
	f.met.append(hit.rid)
	var body: Object = instance_from_id(hit.collider_id)
	if body == null or body.has_meta(&"burns_as"):   # the sheet in front of it gets a turn of its own
		return true
	var shape: int = hit.shape
	var at: Vector3 = hit.point
	var out: Vector3 = hit.normal
	var axis := f.spot + Vector3.UP * clampf(at.y - f.spot.y, 0.0, f.rises * 0.8)
	if _ball.radius > 0.05:   # a big flame could reach round what it cannot reach through
		_ray.from = axis
		_ray.to = at + (at - axis).normalized() * 0.01
		_ray.exclude = hidden + f.own
		var first := _space.intersect_ray(_ray)
		if not first.is_empty() and first.position.distance_squared_to(at) > 0.0009:
			if first.rid in f.met:
				return true
			f.met.append(first.rid)
			body = first.collider
			shape = first.shape
			at = first.position
			out = first.normal
	var off := axis.distance_to(at)
	var flux := GLOWS * area / (PI * off * off + area)
	heat_at(body, shape, at, out, flux, maxf(dt, f.round), maxf(f.wide * 0.5, off * 0.7), false, f)
	return true


# What hangs over it, in the hot air. The air leans with the wind and wavers, so it finds a new spot each
# time. What hangs lower than the flame is tall cuts it short: it cannot reach round a lid or a shelf.
func _above(f: Flame, dt: float, tall: float) -> bool:
	f.rises = tall
	var up := Vector3(_dice.randfn(0.0, 0.1), 1.0, _dice.randfn(0.0, 0.1)) + lean(f.spot)
	_ray.from = f.spot + Vector3.UP * 0.004
	_ray.to = _ray.from + up * (tall * 3.4 + 0.1)
	_ray.exclude = hidden + f.own
	var hit := _space.intersect_ray(_ray)
	if not hit.is_empty() and _burnt_through(hit):
		_ray.exclude = _ray.exclude + [hit.rid]
		hit = _space.intersect_ray(_ray)
	if hit.is_empty():
		return false
	var off: float = f.spot.distance_to(hit.position)
	f.rises = minf(tall, maxf(hit.position.y - f.spot.y, 0.01))
	if hit.rid in f.met:   # it touches that already
		return true
	var flux := LICKS * minf(1.0, pow(tall / off, 1.67)) * (0.5 + 0.5 * absf(hit.normal.dot(up.normalized())))
	heat_at(hit.collider, hit.shape, hit.position, hit.normal, flux, dt, f.wide * 0.5 + off * 0.15, true, f)
	return true


# Whether what a ray met has a hole there.
func _burnt_through(hit: Dictionary) -> bool:
	var skin: Variant = skins.get(hit.collider_id)
	if not skin is BurnSkin or not skin.eaten:
		return false
	var cell: Cell = skin.cell_at(hit.position, hit.normal, false)
	return cell != null and cell.fuel <= 0.0


# How far the wind leans the hot air at a place, in metres sideways for a metre up.
func lean(at: Vector3) -> Vector3:
	var wind := wind_at(at)
	return (wind * 0.35).limit_length(1.2)


func wind_at(at: Vector3) -> Vector3:
	var weather: Node = app.get("weather") if app else null
	if weather == null or weather.wind == Vector2.ZERO or not weather.exposed(at):
		return Vector3.ZERO
	return Vector3(weather.wind.x, 0.0, weather.wind.y)


# A burning patch licks at the eight round it: fastest up, slowest down. Which they are is found once,
# by feeling over the surface: down onto it one patch away, or back round the edge if that misses.
func _creep(f: Flame, dt: float) -> void:
	var cell: Cell = f.cell
	var skin: BurnSkin = cell.skin
	if cell.beside.is_empty():
		cell.beside.resize(8)
	var out := cell.facing()
	var side := (skin.frame.global_basis * skin.side_of(cell)).normalized()
	var other := out.cross(side)
	var wind := lean(f.spot)
	var strong := clampf(f.strength * 2.0, 0.25, 1.0)
	var rays := 1
	for i in 8:
		var next: Variant = cell.beside[(i + f.steps) % 8]
		if next is bool:
			continue
		var turn := ((i + f.steps) % 8) * PI / 4.0
		var way := side * cos(turn) + other * sin(turn)
		if next == null:
			if rays == 0:
				continue
			rays -= 1
			next = skin.next_to(cell, (i + f.steps) % 8) if skin.woven else _feel_over(f, way, out)
			if next == null:
				cell.beside[(i + f.steps) % 8] = false
				continue
			if next.skin == skin or (skin.fixed() and next.skin.fixed()):
				cell.beside[(i + f.steps) % 8] = next
		if not next.ready():
			continue
		if skin.woven:
			way = (next.where() - f.spot).normalized()
		var flux := Fuel.SPREADS + 26.0 * maxf(way.y, 0.0) + 7.0 * minf(way.y, 0.0) + 20.0 * wind.dot(way)
		if (i + f.steps) % 2 == 1:
			flux *= 0.75   # the corners are farther
		_warm(next, flux * strong, dt, next.skin.step)


func _feel_over(f: Flame, way: Vector3, out: Vector3) -> Cell:
	var skin: BurnSkin = f.cell.skin
	var at: Vector3 = f.cell.where()
	var step := skin.step
	_ray.exclude = hidden
	_ray.from = at + out * step * 0.5
	_ray.to = at + way * step * 1.6 - out * step * 0.3
	var hit := _space.intersect_ray(_ray)
	if hit.is_empty():
		_ray.from = _ray.to
		_ray.to = at - out * 0.02
		hit = _space.intersect_ray(_ray)
	if hit.is_empty():
		return null
	var other := skin_of(hit.collider, hit.shape)
	if other == null:
		return null
	var cell := other.cell_at(hit.position, hit.normal)
	return null if cell == f.cell else cell


# --- heat ---

# Heat falls on a place, wherever it comes from: `flux` kilowatts a square metre for some seconds, on a
# spot `across` metres in radius. `spread`: it comes from a waver over a wider space than one patch, so
# the patch it finds this time gets what its neighbours missed. `by`: the flame it is from.
func heat_at(body: Object, shape: int, at: Vector3, out: Vector3, flux: float, seconds: float, across: float, spread := false, by: Flame = null) -> Cell:
	var skin := skin_of(body, shape)
	if skin == null:
		return null
	var cell := skin.cell_at(at, out)
	if cell == null:
		return null
	if by and by.cell == null and flux > 12.0:
		Fire.leave_mark(body, by.spot, at, out, minf(across, 0.12), seconds, flux / LICKS)
	if spread:
		seconds *= maxf(1.0, PI * across * across / skin.patch)
	if Fire._on_water(get_tree(), at):
		return cell
	skin.contact(cell, at, out, across)
	_rain_on(cell, seconds)
	_warm(cell, flux, seconds, across)
	return cell


func _warm(cell: Cell, flux: float, seconds: float, across: float, fierce := false) -> void:
	if cell.told == 0.0:
		cell.told = now
	if cell.heat(flux, seconds, across, now, fierce):
		_catch(cell)
	elif cell.hot > 0.0 or cell.film > 0.0:
		_watch(cell)


func _catch(cell: Cell) -> void:
	var skin: BurnSkin = cell.skin
	var f := Flame.new()
	f.cell = cell
	f.own = skin.own()
	f.wide = skin.step * 0.9
	f.power = cell.stuff.gives * skin.patch
	f.tall = maxf(0.06, 0.235 * pow(f.power, 0.4) - 1.02 * skin.step)
	var share := pow(minf(1.0, 2.0 * cell.spot / skin.step), 2.0)
	cell.grown = clampf(share * clampf((cell.hot / cell.stuff.catches - 1.0) * 2.0, 0.25, 1.0), 0.12, 1.0)
	f.strength = cell.grown
	cell.flame = f
	light(f)
	skin.repaint(cell)
	if view:
		view.caught(f)


# Something hot struck a place and lies there: all its heat goes in at once, spread over what it covers.
func strike(at: Vector3, out: Vector3, radius: float, flux: float, seconds: float, body: Object, shape := -1) -> void:
	var skin := skin_of(body, shape)
	if skin == null:
		return
	for cell in skin.cells_within(at, out, radius):
		_warm(cell, flux * (1.0 - 0.5 * cell.where().distance_to(at) / radius), seconds, skin.step, true)
	_wake()


# --- the skins ---

# What is remembered of a thing's surface. `shape` matters only on a body that stands for many things.
func skin_of(body: Object, shape := -1) -> BurnSkin:
	if not is_instance_valid(body) or not body is Node3D:
		return null
	var key := body.get_instance_id()
	var known: Variant = skins.get(key)
	if known is BurnSkin and (shape < 0 or not known.many):
		return known
	if known is Dictionary and known.has(shape):
		return known[shape]
	if body.has_meta(&"burns_as"):   # the slab that stops hands behind a curtain
		return _new_skin(body.get_meta(&"burns_as").soft, -1, key)
	return _new_skin(body, shape, key)


func _new_skin(body: Node3D, shape: int, key: int) -> BurnSkin:
	var thing := Holdable.of(body)
	if thing is Cloth:   # its sheet is made anew when it is hung again: remember the cloth
		var sheet: Weave = skins.get(thing.get_instance_id())
		if sheet == null:
			sheet = Weave.new()
			sheet.drape(thing)
			skins[thing.get_instance_id()] = sheet
		skins[key] = sheet
		return sheet
	var skin := BurnSkin.new()
	if body.has_meta(&"many") and shape >= 0:
		skin.wrap(body, shape, app)
		skins.get_or_add(key, {})[shape] = skin
	else:
		skin.wrap(body, -1, app)
		skins[key] = skin
	return skin


# The thing has gone, or is whole again: forget what was burnt of it.
func drop(skin: BurnSkin) -> void:
	_forget(skin)
	for key: int in skins.keys():
		if skins[key] is Dictionary:
			var at: Variant = skins[key].find_key(skin)
			if at != null:
				skins[key].erase(at)
		elif skins[key] == skin:
			skins.erase(key)


func _forget(skin: BurnSkin) -> void:
	for cell: Cell in skin.cells.values():
		if cell.flame:
			put_out(cell.flame)
	_riding.erase(skin)
	skin.clear()   # its patches know no skin now: _cool lets go of them


# Nothing is left of it. What lay on it falls.
func _burn_up(skin: BurnSkin) -> void:
	for cell: Cell in skin.cells.values():
		if cell.flame:
			put_out(cell.flame)
	if view:
		view.gone(skin)
	if skin.thing is Carried or skin.thing is Cloth:
		skin.thing.burn_up()
	else:
		skin.vanish()


# --- cooling, drying, rain ---

func _watch(cell: Cell) -> void:
	if not cell.cools and cell.flame == null:
		cell.cools = true
		cooling.append(cell)
		_wake()


func _cool() -> void:
	var due := mini(cooling.size(), 24 if _pc else 4)
	for i in due:
		if cooling.is_empty():
			return
		_next_cooling = _next_cooling + 1 if _next_cooling + 1 < cooling.size() else 0
		var cell := cooling[_next_cooling]
		if cell.flame == null and now - cell.told < 0.25:
			continue
		if cell.flame == null and cell.skin and cell.skin.stands():
			var was := cell.hot
			cell.settle(now)
			if was > 330.0:
				cell.skin.repaint(cell)   # its embers fade
			if cell.hot > SMOKES and cell.stuff.burns and view:
				view.smoulder(cell)
			if cell.hot > 0.0 or cell.film > 0.0:
				continue
		cell.cools = false
		cooling[_next_cooling] = cooling.back()
		cooling.pop_back()


# Rain falls on what is hot and under the open sky. The rest of the house's rain is drawn, not counted.
func _rain_on(cell: Cell, dt: float) -> void:
	var weather: Node = app.get("weather") if app else null
	if weather == null or weather.runoff == null or weather.runoff._rate <= 0.0:
		return
	var skin: BurnSkin = cell.skin
	if not weather.exposed(cell.where() + cell.facing() * 0.05):
		return
	var fell: float = weather.runoff._rate / 3600.0 * dt * WETTER * skin.patch * maxf(0.2, cell.facing().dot(weather.cover.upstream.normalized()))
	WaterDrain.steam_rain_litres += cell.soak(fell, now)


# --- water ---

# `litres` land on a disc of a surface. What burns there, is hot or can hold water takes its share, each
# drop once, and the rest is still the caller's: returns how much was taken.
func wet(at: Vector3, out: Vector3, radius: float, litres: float, solid: Object = null, shape := -1) -> float:
	var left := litres
	var steam := 0.0
	var disc := PI * radius * radius
	var done := {}
	for f in around(at, radius + 0.03):
		if f.cell and left > 0.0:
			var cell: Cell = f.cell
			done[cell] = true
			var was := cell.hot
			left -= cell.soak(minf(left, litres * minf(1.0, cell.skin.patch / disc)), now)
			steam += was - cell.hot
			if cell.hot < cell.stuff.catches * DIES:
				put_out(f)
	if solid and left > 0.0:
		var skin := skin_of(solid, shape)
		if skin:
			for cell in skin.cells_within(at, out, radius, not skin.sheds):
				if left <= 0.0:
					break
				if done.has(cell):
					continue
				if cell.told == 0.0:
					cell.told = now
				var was := cell.hot
				left -= cell.soak(minf(left, litres * minf(1.0, skin.patch / disc)), now)
				steam += was - cell.hot
				if cell.film > 0.0:
					_watch(cell)
	if steam > 60.0:
		Fire.spawn_steam_burst(app if app else self, at + out * 0.03, clampf(steam / 900.0, 0.2, 1.0))
	return litres - left


# --- asking ---

# The flames within `reach` of a point.
func around(at: Vector3, reach: float) -> Array[Flame]:
	var found: Array[Flame] = []
	if _shelf.is_empty():
		return found
	var lo := Vector3i((at - Vector3(reach + 0.3, reach + 1.0, reach + 0.3)).floor())
	var hi := Vector3i((at + Vector3.ONE * (reach + 0.3)).floor())
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			for z in range(lo.z, hi.z + 1):
				var box: Variant = _shelf.get(Vector3i(x, y, z))
				if box:
					for f: Flame in box:
						if f.gap(at) <= reach:
							found.append(f)
	return found


# Whether a flame is that near a point, or flew past it in this step. `ignore`: whose own flames do not
# count. `kind`: only flames of things in that group.
func any_near(at: Vector3, within: float, ignore: Object = null, kind := &"") -> bool:
	for f in around(at, within):
		if not f.shut and (f.feed == null or f.feed != ignore) and (kind == &"" or f.feed is Node and f.feed.is_in_group(kind)):
			return true
	for f in _free:
		if f.moves and (f.feed == null or f.feed != ignore) and (kind == &"" or f.feed is Node and f.feed.is_in_group(kind)) and f.passes(at, within):
			return true
	return false


# Whether a flame can get at a place: near enough, and nothing between.
func reaches(f: Flame, at: Vector3, within: float) -> bool:
	if f.shut or not f.passes(at, within):
		return false
	_ray.from = f.spot + Vector3.UP * minf(f.rises * 0.4, 0.05)
	_ray.to = at
	_ray.exclude = hidden + f.own
	var hit := _space.intersect_ray(_ray)
	return hit.is_empty() or hit.position.distance_squared_to(at) < 0.0025


# --- hands ---

func _singe(dt: float) -> void:
	var player: Node = app.get("player") if app else null
	if player == null:
		return
	for hand: XRController3D in player.hands:
		if hand == null:
			continue
		var palm := hand.global_transform * Hands.GRIP
		var sears := 0.0
		for f in around(palm, 0.045):
			if not f.shut and f.holder() != hand:
				sears = maxf(sears, f.sears * minf(1.0, f.strength + 0.3))
		if sears > 0.0:
			player.singe_hand(hand, dt, sears)


# --- a big fire's glow ---

# Adds up who burns where, a few flames a step, four times a second at most.
func _muster() -> void:
	if _mustered == 0 and now - _muster_began < 0.25:
		return
	if _mustered == 0:
		_muster_began = now
	var last := mini(flames.size(), _mustered + (80 if _pc else 12))
	while _mustered < last:
		var f := flames[_mustered]
		_mustered += 1
		if f.shut:
			continue
		var key := Vector3i((f.spot / GROUP).floor())
		var group: Group = _mustering.get(key)
		if group == null:
			group = Group.new()
			_mustering[key] = group
		var power := f.power * f.strength
		group.place += (f.spot + Vector3.UP * f.rises * 0.5) * power
		group.power += power
		group.gas += f.gas * power
		group.count += 1
		if f.cell:
			group.free += power
		if group.lead == null or power > group.lead.power * group.lead.strength:
			group.lead = f
	if _mustered < flames.size():
		return
	_mustered = 0
	for key: Vector3i in _mustering:
		var group: Group = _mustering[key]
		group.place /= maxf(group.power, 0.0001)
		group.gas /= maxf(group.power, 0.0001)
		var old: Group = groups.get(key)
		if old:
			group.ray = old.ray
			group.round = old.round
			group.began = old.began
			group.due = old.due
		else:
			group.began = now
	groups = _mustering
	_mustering = {}


# A big fire heats things across the room and across the street. It is looked along the same ways each
# time round, so the same patches there get all that is due to them, and catch when they should.
func _shine() -> void:
	if groups.is_empty():
		return
	var left := mini(groups.size(), 6 if _pc else 1)
	var keys := groups.keys()
	while left > 0:
		left -= 1
		_next_group = _next_group + 1 if _next_group + 1 < keys.size() else 0
		var group: Group = groups[keys[_next_group]]
		if group.power < BIG or now < group.due or group.lead == null or not group.lead.lit:
			continue
		group.due = now + ROUND / RAYS
		var y := 1.0 - 2.0 * (group.ray + 0.5) / RAYS
		var turn := group.ray * 2.39996
		var way := Vector3(cos(turn) * sqrt(1.0 - y * y), y, sin(turn) * sqrt(1.0 - y * y))
		group.ray += 1
		if group.ray == RAYS:
			group.ray = 0
			group.round = now - group.began
			group.began = now
		_ray.from = group.lead.spot + Vector3.UP * minf(group.lead.rises * 0.5, 0.5) + (group.lead.cell.facing() * 0.1 if group.lead.cell else Vector3.ZERO)
		_ray.to = _ray.from + way * 14.0
		_ray.exclude = hidden
		Fire.mark_looks += 1
		var hit := _space.intersect_ray(_ray)
		if hit.is_empty():
			continue
		var off := maxf(1.0, _ray.from.distance_to(hit.position))
		var flux: float = 0.3 * group.power * maxf(0.0, -way.dot(hit.normal)) / (4.0 * PI * off * off)
		if flux > 1.0:
			heat_at(hit.collider, hit.shape, hit.position, hit.normal, flux, group.round, 0.5)


# --- embers ---

func _spit(f: Flame) -> void:
	var up := 1.2 + _dice.randf() * 1.6 + minf(f.rises, 2.0)
	var way := Vector3(_dice.randfn(0.0, 0.5), up, _dice.randfn(0.0, 0.5)) + wind_at(f.spot) * 0.5
	if f.cell.facing().y < 0.7 and _dice.randf() < 0.5:   # a bit of burning timber drops
		way = f.cell.facing() * 0.4 + Vector3(_dice.randfn(0.0, 0.2), 0.0, _dice.randfn(0.0, 0.2))
	throw(f.spot + f.cell.facing() * 0.05 + Vector3.UP * 0.05, way, 40.0, 0.012)


# A glowing bit flies off and lands somewhere with `dose` kilojoules for a square metre of the spot it
# lies on: enough for paper or dry leaves, not for a plank. A light one drifts on the wind and is drawn
# here. A `heavy` one falls as a stone does, and whoever threw it draws it.
func throw(at: Vector3, speed: Vector3, dose: float, across: float, heavy := false) -> void:
	if embers.size() >= (64 if _pc else 12):
		return
	var e := Ember.new()
	e.born = now
	e.dose = dose
	e.across = across
	e.lands = INF
	_space = get_viewport().find_world_3d().direct_space_state
	var wind := wind_at(at)
	var from := at
	var life := AIRBORNE
	_ray.exclude = hidden
	for i in range(1, FLIGHT + 1):
		var to := at + speed * (AIRBORNE * i / FLIGHT) - Vector3.UP * 4.9 * pow(AIRBORNE * i / FLIGHT, 2.0) if heavy else flight(at, speed, wind, AIRBORNE * i / FLIGHT)
		_ray.from = from
		_ray.to = to
		var hit := _space.intersect_ray(_ray)
		if not hit.is_empty():
			life = AIRBORNE * (i - 1 + from.distance_to(hit.position) / maxf(from.distance_to(to), 0.001)) / FLIGHT
			e.place = hit.position
			e.way = from.direction_to(to)
			e.lands = now + life
			embers.append(e)
			break
		from = to
	if view and not heavy:
		view.ember(at, speed, wind, life, across)
	_wake()


# Where a light ember is, `t` seconds after it left. shaders/sparks.gdshader draws it by the same rule.
static func flight(from: Vector3, go: Vector3, wind: Vector3, t: float) -> Vector3:
	var slip := (1.0 - exp(-0.6 * t)) / 0.6
	return from + go * slip + wind * (t - slip) - Vector3.UP * 1.7 * t * t


func _land() -> void:
	for i in range(embers.size() - 1, -1, -1):
		var e := embers[i]
		if now < e.lands:
			continue
		embers.remove_at(i)
		_space = get_viewport().find_world_3d().direct_space_state
		_ray.from = e.place - e.way * 0.1   # what it found may have moved
		_ray.to = e.place + e.way * 0.2
		_ray.exclude = hidden
		var hit := _space.intersect_ray(_ray)
		if not hit.is_empty():
			heat_at(hit.collider, hit.shape, hit.position, hit.normal, e.dose, 1.0, e.across)


# --- everything as it was ---

func clear() -> void:
	embers.clear()
	for skin in all_skins():
		_forget(skin)
	skins.clear()
	cooling.clear()
	if view:
		view.clear()


func all_skins() -> Array[BurnSkin]:
	var all: Array[BurnSkin] = []
	for known: Variant in skins.values():
		for skin: BurnSkin in known.values() if known is Dictionary else [known]:
			if not all.has(skin):
				all.append(skin)
	return all
