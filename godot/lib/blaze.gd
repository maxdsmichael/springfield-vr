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
# It costs what is alight. Each second so many flames get their turn (TURNS), told how long it has been, so
# in a big fire each waits longer for its own and nothing is lost: it catches up on what it missed. What
# is held or flies goes first. With nothing alight, hot or wet it sleeps.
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
const TURNS := 360.0       # flames a second on a Quest
const PC_TURNS := 2880.0
const EVERY := 1.0 / 12.0  # a flame's turn comes no more often than this
const MOVING := 1.0 / 36.0 # one that is being moved, so a lighter leaves a stroke and not dots
const BORED := 0.5         # one that has met nothing for a while: a candle on a table
const RESTS := 2.0         # a patch in the middle of a fire, with nothing left round it to light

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
const THIN := ["cloth", "foliage", "leaves"]   # water goes through these, and leaves them wet
const SMOKES := 130.0      # a surface that can burn begins to smoke
const DOWNPOUR := 40000.0  # kilojoules a litre of rain takes from a fire at least, so that rain puts one out
const NOBODY: Array[RID] = []
const UNDER := [0.0, 0.25, 0.5, 1.0]   # how far behind a face its next one is looked for, in patches
const AIRBORNE := 2.4      # seconds an ember may fly, looked along in so many steps
const FLIGHT := 12

var app: Node              # the player's hands, the weather
var now := 0.0             # seconds, counted only while something burns, cools or dries
var flames: Array[Flame] = []
var waiting: Array[Node] = []   # what a flame may light: a wick, soaked coals, leaves. Each has kindle(flame)
var skins := {}            # a body's id -> its skin, or for a body that is many things: shape -> skin
var cooling: Array[Cell] = []
var embers: Array[Ember] = []
var groups := {}           # Vector3i -> Group: the fires, for their light, glow and height
var fed := {}              # an appliance -> its lit flames: who is asked about water, rain and snow
var view: Node
# The layers a fire feels. A town takes HAND_WORLD out, and puts FUEL on each body there that is what it looks
# like. The others have the meta `stands_in`: one body of boxes for a street that is drawn in one piece.
var meets := MEETS:
	set(on):
		meets = on
		_feel.collision_mask = on
		_ray.collision_mask = on
var near: Array[Callable] = []   # told where a fire begins or grows big (place, metres): the town cuts out there what it draws as one
var _told := Vector3.INF
var litter: Node           # loose leaves on the ground (lib/leaf_fire.gd), in autumn: what comes down on them is theirs

var _soaked: Array[Node] = []   # those that wait with lighter fluid on them: water washes it off
var _shelf := {}           # Vector3i, metres -> the flames whose root is in that box
var _credit := 0.0         # turns due
var _next := 0
var _next_free := 0
var _next_cooling := 0
var hot_till := 0.0        # by then the last hot patch without a flame will have been looked at again
var _next_group := 0
var _riding: Array[BurnSkin] = []   # skins that burn and can move
var _free: Array[Flame] = []    # flames of appliances that can move
var _jets: Array[Flame] = []    # flames that reach far from their root
var _pots := {}            # a body's id -> the Vessel in that thing, or null
var _shut := 0             # lit, but behind a shut door: they need no turns
var _mustering := {}
var _mustered := 0
var _muster_began := 0.0
var _pc := Settings.pc_detail
var _pours := false        # it rains: asked once a step, for all heat asks (_rain_on)
var _space: PhysicsDirectSpaceState3D
var _feel := PhysicsShapeQueryParameters3D.new()
var _balls := {}           # centimetres -> a ball of that size, kept: one that changes size is made anew in the physics
var _ray := PhysicsRayQueryParameters3D.new()
var _dice := RandomNumberGenerator.new()
var _cooled: Array[Cell] = []   # what a splash has just cooled


class Group:
	var place := Vector3.ZERO
	var power := 0.0
	var free := 0.0        # as much of it as burns outside any hearth or hob
	var gas := 0.0
	var count := 0
	var lead: Flame        # its strongest
	var facing := Vector3.ZERO   # the way it burns, 1 long if all of it faces one way: a wall glows into its street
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
	var on: int            # the body it is going to hit


func _init() -> void:
	name = "Blaze"
	_dice.seed = 1
	meets = MEETS
	_ray.hit_from_inside = true   # a flame between the legs of a chair starts inside the chair's hull
	Fuel.ready_up()


func _ready() -> void:
	process_physics_priority = 10   # after everything that moves a flame or turns a dial
	set_physics_process(not flames.is_empty())


# Nothing burns but what burns behind a shut door.
func only_shut() -> bool:
	return flames.size() == _shut


func _wake() -> void:
	if not is_physics_processing():
		set_physics_process(true)
	if view:
		view.wake()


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
	f.born = now
	f.steps = 0
	f.bored = 0
	f.rest = 0.0
	f.began = now
	f.round = 0.0
	f.met.clear()
	f.last.clear()
	f.touched_of = RID()
	f.bucket = Vector3i(f.spot.floor())
	_shelf.get_or_add(f.bucket, []).append(f)
	if f.cell:
		var skin: BurnSkin = f.cell.skin
		skin.burning += 1
		if skin.burning == 1 and not skin.fixed():
			skin.seen_at = skin.frame.global_transform
			_riding.append(skin)
	else:
		if f.on and _can_move(f.on):
			_free.append(f)
		if f.along != Vector3.ZERO:
			_jets.append(f)
		if f.feed:
			fed.get_or_add(f.feed, []).append(f)
	if f.shut:
		_shut += 1
		if view:   # it is seen all the same, through the furnace's little window
			view.wake()
	else:
		_wake()
		_look()
		_offer(f)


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
		return
	_free.erase(f)
	_jets.erase(f)
	if f.feed:
		var its: Array = fed[f.feed]
		its.erase(f)
		if its.is_empty():
			fed.erase(f.feed)


# Hands a flame to what waits to be lit. Returns whether anything was near enough. One that lights waits
# no more, and may light the next: the list can grow shorter under this.
func _offer(f: Flame) -> bool:
	var met := false
	for i in range(waiting.size() - 1, -1, -1):
		if i < waiting.size() and waiting[i] != f.feed:
			met = waiting[i].kindle(f) or met
	return met


# This waits to be lit, or waits no more. With fluid on it (`fluid_litres`, or a trail of it), water washes it.
func wait_for(thing: Node, yes: bool) -> void:
	if not yes:
		waiting.erase(thing)
		_soaked.erase(thing)
	elif not waiting.has(thing):
		waiting.append(thing)
		if "fluid_litres" in thing or thing.has_method(&"deposit"):
			_soaked.append(thing)


# It has just got something to burn, or come here: is there a flame that lights it now, and not at that
# flame's next turn?
func ask(thing: Node, at: Vector3, reach: float) -> bool:
	_look()
	for f in around(at, reach):
		if f.feed != thing and thing.kindle(f):
			return true
	return false


# The world the physics asks about. Set at each step, and by whoever asks between steps.
func _look() -> void:
	_space = get_viewport().find_world_3d().direct_space_state


# A door between a flame and the room: shut, it burns on and reaches nothing.
func shut(f: Flame, on: bool) -> void:
	if f.shut == on:
		return
	f.shut = on
	if f.lit:
		_shut += 1 if on else -1
		if not on:
			f.turned = now
			f.began = now
			f.round = 0.0
			f.last.clear()
			_wake()
			_look()
			_offer(f)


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
	var weather: Node = app.get("weather") if app else null
	_pours = weather != null and weather.runoff != null and weather.runoff._rate > 0.0
	if flames.size() > _shut:
		_look()
		_follow()
		_singe(dt)
		_give_turns(dt)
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
		hot_till = minf(hot_till, now)   # its clock stands still from here on, and nothing is hot
		set_physics_process(false)


# Flames go where the thing they burn on goes.
func _follow() -> void:
	for i in range(_riding.size() - 1, -1, -1):
		var skin := _riding[i]
		if not skin.stands():
			drop(skin)
			continue
		var went := skin.moves
		if skin.stir() or went:   # once more after it stops: its flames stand still now
			for cell: Cell in skin.cells.values():
				if cell.flame:
					_place(cell.flame)
	for i in range(_free.size() - 1, -1, -1):
		var f := _free[i]
		if is_instance_valid(f.on):
			_place(f)
		else:   # what it stood on is no more
			put_out(f)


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


func _give_turns(dt: float) -> void:
	_credit = minf(_credit + dt * (PC_TURNS if _pc else TURNS), 80.0 if _pc else 12.0)
	var left := int(_credit)
	_credit -= left
	var first := (left + 1) / 2   # a lighter in the hand does not queue behind a burning house
	for i in _free.size():
		if first == 0 or _free.is_empty():
			break
		_next_free = _next_free + 1 if _next_free + 1 < _free.size() else 0
		var f := _free[_next_free]
		if f.moves and not f.shut and now - f.turned >= MOVING:
			first -= 1
			left -= 1
			_turn(f, now - f.turned)
	var asked := mini(flames.size(), left * 12)
	while left > 0 and asked > 0 and not flames.is_empty():
		asked -= 1
		_next = _next + 1 if _next + 1 < flames.size() else 0
		var f := flames[_next]
		if f.shut:
			continue
		var since := now - f.turned
		if since < MOVING or since < (maxf(EVERY, f.rest) if f.cell else EVERY if f.bored < 8 else BORED) \
				and not (f.moves or f.cell and f.cell.skin.moves):
			continue
		left -= 1
		_turn(f, since)


func _turn(f: Flame, dt: float) -> void:
	f.turned = now
	f.lasts = dt
	f.steps += 1
	var lives := dt
	if f.cell:
		if not _stays_alight(f, dt):
			return
		# It may have burnt out while it waited for its turn. It gives the heat it still had.
		lives = minf(dt, f.cell.fuel * f.cell.stuff.lasts * f.cell.skin.lasts / maxf(f.cell.grown, 0.1))
	var met := false
	if f.strength > 0.01:
		if f.along == Vector3.ZERO:
			var tall := _height(f)
			met = _above(f, lives, tall)
			met = _touch(f, lives, tall) or met
		if f.cell:
			_creep(f, lives)
		met = _offer(f) or met
	f.was = f.spot
	f.bored = 0 if met or f.cell else f.bored + 1
	if f.cell and f.lit:
		_use_up(f, dt)


# How tall it stands: flames that burn together stand taller than each would alone.
func _height(f: Flame) -> float:
	var tall := f.tall * f.strength
	if f.cell:
		var group: Group = groups.get(Vector3i((f.spot / GROUP).floor()))
		if group and group.free > f.power:
			tall *= minf(3.0, pow(group.free / f.power, 0.33))
	return tall


# Whether a burning patch still burns: not drenched, not cooled, not taken out of the world.
func _stays_alight(f: Flame, dt: float) -> bool:
	var cell: Cell = f.cell
	var skin: BurnSkin = cell.skin
	if not skin.stands():
		drop(skin)
		return false
	_rain_on(cell)
	cell.settle(now)
	if skin.moves and Fire.on_water(get_tree(), f.spot):   # dipped in a bucket. The page takes up a gram or two
		_quench(f, 1.0, false)
		return f.lit
	if skin.drenched():
		put_out(f)
		return false
	cell.heat(WARMS, dt, skin.step, now, true)
	if cell.hot < cell.stuff.catches * DIES:
		put_out(f)
		return false
	return true


# It grows over its patch, and uses it up.
func _use_up(f: Flame, dt: float) -> void:
	var cell: Cell = f.cell
	var skin: BurnSkin = cell.skin
	cell.grown = minf(1.0, cell.grown + dt * cell.stuff.runs / skin.step)
	skin.burn(cell, dt)
	cell.blacken(dt * cell.grown / minf(cell.stuff.lasts * 0.3, 8.0))
	if cell.fuel <= 0.0:
		put_out(f)
		if skin.used_up(cell):
			_burn_up(skin)
		elif skin.thing and skin.thing.holder and not skin.in_grip(skin.thing.holder) and app and app.get("grabber"):
			app.grabber.release(skin.thing.holder)   # what it held of it is gone
		return
	f.strength = cell.grown * minf(1.0, cell.fuel * 5.0)
	if f.rest > 0.0:
		f.rest = minf(RESTS, cell.fuel * cell.stuff.lasts * skin.lasts * 0.5)
	skin.repaint(cell)
	if cell.stuff.name in ["wood", "shingle", "foliage", "leaves"] and _dice.randf() < dt * f.power * 0.004:
		_spit(f)


# --- what a flame reaches ---

# The first thing a line meets, as it is seen: a loose thing's body is one hull, so there the line is
# finished on what is drawn, and goes on where that is missed. It goes through the holes in burnt paper.
func _look_along(from: Vector3, to: Vector3, but: Array[RID]) -> Dictionary:
	_ray.from = from
	_ray.to = to
	_ray.exclude = but
	var hit := _space.intersect_ray(_ray)
	if hit.is_empty() or _seen(hit, from, to):
		return hit
	but = but.duplicate()
	for i in 6:
		but.append(hit.rid)
		_ray.exclude = but
		hit = _space.intersect_ray(_ray)
		if hit.is_empty() or _seen(hit, from, to):
			return hit
	return {}


func _seen(hit: Dictionary, from: Vector3, to: Vector3) -> bool:
	var skin: BurnSkin = skin_of(hit.collider, hit.shape) if hit.collider is RigidBody3D else _known(hit.collider_id, hit.shape)
	if skin and skin.bridges:
		return skin.trace(from, to, hit)
	if hit.normal == Vector3.ZERO:   # it starts inside something solid
		return false
	if skin and skin.eaten:
		var cell := skin.cell_at(hit.position, hit.normal, false)
		return cell == null or cell.fuel > 0.0
	return true


func _ball(radius: float) -> SphereShape3D:
	var size := ceili(radius * 100.0) if radius < 0.2 else ceili(radius * 20.0) * 5
	if not _balls.has(size):
		_balls[size] = SphereShape3D.new()
		_balls[size].radius = size * 0.01
	return _balls[size]


# The nearest thing round it. Another one next turn, until each has had its share: the dose is the time it
# took to come round. What was not there the last time has been there a moment and no longer.
func _touch(f: Flame, dt: float, tall: float) -> bool:
	var area := tall * f.wide
	var reach := clampf(1.44 * sqrt(area), NEAREST, FARTHEST)
	_feel.shape = _ball(reach)
	_feel.transform = Transform3D(Basis.IDENTITY, f.spot + Vector3.UP * f.rises * 0.4)
	_feel.exclude = f.own + f.met
	Fire.mark_looks += 1
	var hit := _space.get_rest_info(_feel)
	if hit.is_empty():
		f.round = now - f.began
		f.began = now
		var spare := f.last
		f.last = f.met
		f.met = spare
		f.met.clear()
		return _touch_sheet(f, dt, area, reach)
	f.met.append(hit.rid)
	var body: Object = instance_from_id(hit.collider_id)
	if body == null:
		return true
	var rid: RID = hit.rid
	var seconds := maxf(dt, f.round) if f.last.has(hit.rid) else minf(dt, EVERY)
	var shape: int = hit.shape
	var at: Vector3 = hit.point
	var out: Vector3 = hit.normal
	var axis := _off(f) + Vector3.UP * clampf(at.y - f.spot.y, 0.0, f.rises * 0.8)
	if body.has_meta(&"burns_as"):   # the slab behind a curtain: the curtain hangs before it
		var sheet := _sheet_on(axis, at + axis.direction_to(at) * 0.05)
		if not sheet.is_empty() and not f.met.has(sheet.rid):
			f.met.append(sheet.rid)
			if _open_to(f, axis, sheet):
				_lick(f, sheet.collider, sheet.shape, sheet.position, sheet.normal, axis, area, seconds)
		return true
	var skin := skin_of(body, shape)
	if skin and skin.bridges:
		var face := _face_near(f, skin, axis, at, reach)
		if face.is_empty():
			return true
		at = face.position
		out = face.normal
	# The feeler goes past what it has felt before. The heat does not: a page behind a plate stays cool.
	var first := _look_along(axis, at + axis.direction_to(at) * 0.01, _through(f))
	if not first.is_empty() and (first.position.distance_squared_to(at) > 0.0009
			or first.rid != hit.rid and axis.distance_to(first.position) < axis.distance_to(at) - 0.002):
		if first.rid in f.met or first.rid in f.own:
			return true
		rid = first.rid
		f.met.append(rid)
		body = first.collider
		shape = first.shape
		at = first.position
		out = first.normal
	f.touched = at
	f.touched_of = rid
	_lick(f, body, shape, at, out, axis, area, seconds)
	return true


func _lick(f: Flame, body: Object, shape: int, at: Vector3, out: Vector3, axis: Vector3, area: float, seconds: float) -> void:
	var off := axis.distance_to(at)
	heat_at(body, shape, at, out, GLOWS * f.fierce * area / (PI * off * off + area), seconds, maxf(f.wide * 0.5, off * 0.7), false, f)


# The physics feels a sheet only from its front. So once a round a flame looks along a level line, another
# way each time, for a curtain or a coat beside it.
func _touch_sheet(f: Flame, dt: float, area: float, reach: float) -> bool:
	var axis := f.spot + Vector3.UP * f.rises * 0.4
	f.looks += 1
	var hit := _sheet_on(axis, axis + Vector3(cos(f.looks * PI / 4.0), 0.0, sin(f.looks * PI / 4.0)) * (reach + f.wide * 0.5))
	if hit.is_empty() or f.last.has(hit.rid) or f.own.has(hit.rid) or not _open_to(f, axis, hit):
		return false
	_lick(f, hit.collider, hit.shape, hit.position, hit.normal, axis, area, maxf(dt, f.round) * 2.67)   # three ways of eight meet it
	return true


# Whether nothing stands between a flame and a sheet it has found: no wall, no window, no shut door.
func _open_to(f: Flame, axis: Vector3, sheet: Dictionary) -> bool:
	var first := _look_along(axis, sheet.position, _through(f))
	return first.is_empty() or first.rid == sheet.rid or first.collider.has_meta(&"burns_as") \
			or first.position.distance_squared_to(sheet.position) < 0.0001


func _sheet_on(from: Vector3, to: Vector3, on := Layers.CLOTH_SOUND) -> Dictionary:
	_ray.from = from
	_ray.to = to
	_ray.exclude = NOBODY
	_ray.collision_mask = on
	var hit := _space.intersect_ray(_ray)
	_ray.collision_mask = meets
	return hit


# The nearest drawn face of a loose thing beside a flame, as far as a few looks can tell: toward its hull,
# toward the face found last time, and one more way. After a turn or two it has the right one.
func _face_near(f: Flame, skin: BurnSkin, axis: Vector3, toward: Vector3, reach: float) -> Dictionary:
	var best := {}
	var nearest := INF
	var to_world := skin.frame.global_transform
	var known := f.face_of == skin.get_instance_id()
	for i in 3:
		var aim := toward
		if i == 1:
			if not known:
				continue
			aim = to_world * f.face
		elif i == 2:
			var some := axis + Vector3(_dice.randfn(), _dice.randfn(), _dice.randfn()).normalized() * reach
			aim = to_world * (to_world.affine_inverse() * some).clamp(skin.box.position, skin.box.end)
		var hit := {}
		if skin.trace(axis, axis + axis.direction_to(aim) * (reach + f.wide * 0.5), hit):
			var off := axis.distance_squared_to(hit.position)
			if off < nearest:
				nearest = off
				best = hit
	f.face_of = 0 if best.is_empty() else skin.get_instance_id()
	if not best.is_empty():
		f.face = to_world.affine_inverse() * (best.position as Vector3)
	return best


# What hangs over it, in the hot air. The air leans with the wind and wavers, so it finds a new spot each
# time, and a bed or a ring burns from another of its tongues. What hangs lower than the flame is tall
# cuts it short: it cannot reach round a lid or a shelf.
func _above(f: Flame, dt: float, tall: float) -> bool:
	var bed := not f.tongues.is_empty()
	f.rises = lerpf(f.rises, tall, 0.4) if bed else tall
	var from := f.on.global_transform * (f.at + f.tongues[_dice.randi() % f.tongues.size()]) if bed and f.on else _off(f)
	var up := Vector3(_dice.randfn(0.0, 0.1), 1.0, _dice.randfn(0.0, 0.1)) + lean(f.spot)
	var out: Vector3 = f.cell.facing() if f.cell else Vector3.ZERO
	if f.cell and absf(out.y) < 0.7:   # it burns on a wall: past its top, not into it
		up += out * 0.15
	from.y += 0.004
	var hit := _look_along(from, from + up * (tall * 3.4 + 0.1), _through(f))
	if hit.is_empty():
		return false
	if hit.rid in f.own:
		if f.cell == null:   # the chimney breast over a hearth: the heat stays there
			return false
		if absf((hit.position - f.spot).dot(out)) < 0.03 and hit.normal.dot(out) > 0.7:   # the face it burns on: _creep
			if out.y < -0.3:
				f.rises = 0.02
			return false
	var off := maxf(from.distance_to(hit.position), 0.005)
	f.rises = minf(f.rises, maxf(hit.position.y - from.y, 0.01))
	var licks := minf(1.0, pow(tall / off, 1.67))
	if f.boils:
		_warm_pot(hit.collider, 0.26 * f.power * f.strength * licks * dt)
	if hit.rid == f.touched_of and f.touched.distance_to(hit.position) < 0.06 + f.wide:   # it licks at that already
		return true
	var flux := LICKS * f.fierce * licks * (0.5 + 0.5 * absf(hit.normal.dot(up.normalized())))
	heat_at(hit.collider, hit.shape, hit.position, hit.normal, flux, dt, f.wide * 0.5 + off * 0.15, true, f)
	return true


# The root of a flame, clear of the wall or the ceiling it burns on.
func _off(f: Flame) -> Vector3:
	return f.spot + f.cell.facing() * 0.02 if f.cell else f.spot


# What a flame's looks go through: paper and cloth burn on both sides, and a small flame stands on a wick.
# Anything else a fire stands on or in is in its way: a grill's bowl, a hearth, a table top.
func _through(f: Flame) -> Array[RID]:
	if f.own.is_empty() or f.wide >= 0.05 and not (f.cell and (f.cell.skin.eaten or f.cell.skin.woven)):
		return NOBODY
	return f.own


# Water in a pot over a flame warms, as it does on the hob.
func _warm_pot(body: Object, by: float) -> void:
	var key := body.get_instance_id()
	if not _pots.has(key):
		var thing := Holdable.of(body)
		var inside := thing.seen().find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is Vessel) if thing is Carried else []
		_pots[key] = null if inside.is_empty() else inside[0]
	var pot: Variant = _pots[key]
	if is_instance_valid(pot) and pot.water > 0.01:
		pot.warm(by, Time.get_ticks_msec())


# How far the wind leans the hot air at a place, in metres sideways for a metre up.
func lean(at: Vector3) -> Vector3:
	var wind := wind_at(at)
	return (wind * 0.35).limit_length(1.2)


func wind_at(at: Vector3) -> Vector3:
	var weather: Node = app.get("weather") if app else null
	if weather == null or weather.wind == Vector2.ZERO or not weather.exposed(at):
		return Vector3.ZERO
	return Vector3(weather.wind.x, 0.0, weather.wind.y)


# A burning patch licks at the eight round it: fastest up, slowest down. Which they are is found once, by
# feeling over the surface: down onto it one patch away, or back round the edge if that misses. In a big
# patch the flame has some way to go before it is at the next one, and a small one is soon crossed, so
# fire runs as fast over a page as over a poster.
func _creep(f: Flame, dt: float) -> void:
	var cell: Cell = f.cell
	var skin: BurnSkin = cell.skin
	if cell.beside.is_empty():
		cell.beside.resize(8)
	var out := cell.facing()
	var side := (skin.frame.global_basis * skin.side_of(cell)).normalized()
	var other := out.cross(side)
	var wind := lean(f.spot)
	var strong := clampf(f.strength * f.cover * 2.0, 0.25, 1.0)
	var looks := 8 if skin.shifts else clampi(roundi(dt * 12.0), 1, 8)   # as many as it has missed
	var open := false
	for i in 8:
		var k := (i + f.steps) % 8
		var next: Variant = cell.beside[k]
		if next is bool:
			continue
		if next is Cell and next.skin == null:   # that thing is gone, or as new
			next = null
		var way := side * cos(k * PI / 4.0) + other * sin(k * PI / 4.0)
		if next == null:
			open = true
			if looks == 0:
				continue
			looks -= 1
			next = skin.next_to(cell, k) if skin.woven else _feel_over(f, way, out)
			if next == null:
				if not skin.shifts:
					cell.beside[k] = false
				continue
			if not skin.shifts and (next.skin == skin or (skin.fixed() and next.skin.fixed())):
				cell.beside[k] = next
		if not next.ready():
			continue
		open = true
		if skin.woven:
			way = f.spot.direction_to(next.where())
		var flux := Fuel.SPREADS + 26.0 * maxf(way.y, 0.0) + 7.0 * minf(way.y, 0.0) + 20.0 * wind.dot(way)
		if flux < 1.0:
			continue
		var takes: float = next.skin.step * (1.41 if k % 2 == 1 else 1.0) / next.stuff.runs
		var quick: float = next.stuff.crosses / takes
		if quick < 1.0 and now - f.born < (takes - next.stuff.crosses) * Fuel.SPREADS / flux:
			continue
		_meet(next)
		_rain_on(next)
		if next.film > 0.0:   # it does not creep on to what is wet, until the air or a flame has dried that
			next.settle(now)
			_watch(next)
			continue
		warm(next, flux * strong, dt, next.skin.step, false, maxf(quick, 1.0))
	f.rest = 0.0 if open else maxf(f.rest, EVERY)


func _feel_over(f: Flame, way: Vector3, out: Vector3) -> Cell:
	var step: float = f.cell.skin.step
	var at: Vector3 = f.cell.where()
	var past := at + way * step * 1.6
	var from := at + out * step * 0.5
	var over := _look_along(at + out * 0.004, from, NOBODY)
	if not over.is_empty():   # something stands close before it: look from this side of that
		from = at.lerp(over.position, 0.9)
	var hit := _look_along(from, past - out * step * 0.3, NOBODY)
	if not hit.is_empty():
		return _next_patch(f, hit)
	# Over the edge: back under it, close to the face first, for a board is thin.
	for i in 4 if f.cell.skin.leafy else 3:   # a crown is a ball of a few patches, and bends away fast
		var deep := maxf(step * UNDER[i], 0.004)
		var next := _next_patch(f, _look_along(past - out * deep, at - out * deep, NOBODY))
		if next:
			return next
	return null


# The patch where a look ended, unless it is the flame's own.
func _next_patch(f: Flame, hit: Dictionary) -> Cell:
	var skin := skin_of(hit.collider, hit.shape) if not hit.is_empty() else null
	var cell := skin.cell_at(hit.position, hit.normal) if skin else null
	return null if cell == f.cell else cell


# --- heat ---

# Heat falls on a place, wherever it comes from: `flux` kilowatts a square metre for some seconds, on a
# spot `across` metres in radius. `spread`: it comes from a waver over a wider space than one patch, so
# the patch it finds this time gets what its neighbours missed. `by`: the flame it is from. `fierce`: it
# is all there at once, and does not count toward what a patch can take in.
func heat_at(body: Object, shape: int, at: Vector3, out: Vector3, flux: float, seconds: float, across: float, spread := false, by: Flame = null, fierce := false) -> Cell:
	var cell: Cell = null
	if litter:
		cell = litter.struck(body, at, out)
	var skin := cell.skin as BurnSkin if cell else skin_of(body, shape)
	if skin == null:
		return null
	if cell == null:
		cell = skin.cell_at(at, out)
		if cell == null:
			return null
		if by and by.cell == null and flux > 12.0:
			Fire.leave_mark(body, by.spot, at, out, minf(across, 0.12), seconds, flux / LICKS)
	if Fire.on_water(get_tree(), at):
		return cell
	skin.contact(cell, at, out, across)
	var share := maxf(1.0, PI * across * across / skin.patch) if spread else 1.0
	if share > 3.0 and not skin.shifts:   # a page over a grill browns round the place, and most in the middle of it
		var round_it := skin.cells_within(at, out, skin.step * 2.0)
		share /= 0.6 * round_it.size()
		for other in round_it:
			if other != cell:
				warm(other, flux, seconds * share * (1.0 - 0.3 * minf(other.where().distance_to(at) / skin.step, 2.0)), across, fierce)
	warm(cell, flux, seconds * share, across, fierce)
	return cell


func warm(cell: Cell, flux: float, seconds: float, across: float, fierce := false, quick := 1.0) -> void:
	_meet(cell)
	_rain_on(cell)
	if cell.heat(flux, seconds, across, now, fierce, quick):
		_catch(cell)
	else:
		_watch(cell)


# It burns from now on: lighter fluid does not wait until it is warm, or dry.
func start(cell: Cell) -> bool:
	cell.settle(now)
	if not cell.ready():
		return false
	if cell.film > 0.0:
		cell._dry(cell.film)
	cell.hot = cell.stuff.catches * 1.2
	cell.spot = cell.skin.step * 0.5
	_catch(cell)
	return true


func _catch(cell: Cell) -> void:
	var skin: BurnSkin = cell.skin
	var f := Flame.new()
	f.cell = cell
	f.own = skin.own(cell)
	skin.size(f)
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
	var cells: Array[Cell] = []
	if litter and out.y > 0.5:
		cells = litter.within(at, radius, body)
	var skin := skin_of(body, shape)
	if skin:
		cells.append_array(skin.cells_within(at, out, radius))
	for cell in cells:
		warm(cell, flux * (1.0 - 0.5 * minf(cell.where().distance_to(at) / radius, 1.0)), seconds, cell.skin.step, true)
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


# The same, if there is one yet.
func _known(id: int, shape := -1) -> BurnSkin:
	var known: Variant = skins.get(id)
	return known.get(shape) if known is Dictionary else known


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
		cell.fuel = 0.0   # the last scraps too: a neighbour that still burns could light them, and there is nothing there
		if cell.film > 0.0:
			cell._dry(cell.film)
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
		_hot(cell)
		_wake()


func _hot(cell: Cell) -> void:
	if cell.hot > 60.0:
		hot_till = maxf(hot_till, now + 1.0 + cooling.size() * 0.004)


func _cool() -> void:
	var due := mini(cooling.size(), 24 if _pc else 4)
	for i in due:
		if cooling.is_empty():
			return
		_next_cooling = _next_cooling + 1 if _next_cooling + 1 < cooling.size() else 0
		var cell := cooling[_next_cooling]
		if cell.flame == null and cell.skin and now - cell.told < 0.25:   # it is being heated still
			if cell.hot > SMOKES and cell.stuff.burns and view:
				_hot(cell)
				view.smoulder(cell)
			continue
		if cell.flame == null and cell.skin and cell.skin.stands():
			var was := cell.hot
			_hot(cell)
			if cell.hot > 0.0:   # what is only wet dries: the rain will be there again when fire comes back
				_rain_on(cell)
			cell.settle(now)
			if was > 330.0:
				cell.skin.repaint(cell)   # its embers fade
			if cell.hot > SMOKES and cell.stuff.burns and view:
				view.smoulder(cell)
			if cell.hot > 0.0 or cell.film > 0.0:
				continue
			cell.told = 0.0   # as if nothing had come near it: only the black stays
			cell.rained = Time.get_ticks_msec()   # the rain until now is over and done with
			if view and cell.skin.stale():   # it has dried: nobody may have been looking
				view.notice(cell)
		elif cell.skin and not cell.skin.stands():   # a cup in pieces, or a tissue thrown away wet
			for wet: Cell in cell.skin.cells.values():
				if wet.film > 0.0:
					wet._dry(wet.film)
			if not is_instance_valid(cell.skin.frame):
				drop(cell.skin)
		cell.cools = false
		cooling[_next_cooling] = cooling.back()
		cooling.pop_back()


# Fire or water comes to a patch that nothing had come near. It finds what a thing remembers of the water it was
# in, and under the open sky the rain that falls or fell a while ago, once from each shower.
func _meet(cell: Cell) -> void:
	if cell.told != 0.0:
		return
	cell.told = now
	var damp: float = cell.skin.damp(cell)
	var weather: Node = app.get("weather") if app else null
	if weather and weather.runoff and (weather.runoff._rate > 0.0 or cell.rained < weather.runoff.stopped):
		var lies: float = weather.runoff.lies()
		if lies > damp and weather.exposed(cell.where() + cell.facing() * 0.05):
			damp = lies
			cell.rained = Time.get_ticks_msec()
	damp = damp * cell.stuff.holds - cell.film
	if damp > 0.0:
		cell.film += damp
		cell.free += damp
		cell.skin.repaint(cell)


# Rain falls on what fire or water has come to and is under the open sky, for the time since anyone last saw to
# it: many flames round one patch bring it no more rain. The rest of the house's rain is drawn, not counted.
func _rain_on(cell: Cell) -> void:
	var dt := now - cell.told
	if not _pours or dt <= 0.0:
		return
	var weather: Node = app.weather
	var skin: BurnSkin = cell.skin
	if not weather.exposed(cell.where() + cell.facing() * 0.05):
		return
	var fell: float = weather.runoff._rate / 3600.0 * dt * skin.patch * maxf(0.2, cell.facing().dot(weather.cover.upstream.normalized())) * maxf(1.0, DOWNPOUR / cell.stuff.boils)
	cell.settle(now)
	var was := cell.film
	var took := cell.soak(fell, now, false, cell.stuff.burns)
	var steam := took - (cell.film - was) * skin.patch
	if steam > 0.0:   # the rest is on it, as on everything out there
		WaterDrain.steam_rain_litres += steam
		WaterDrain.record_evaporation(steam)


# --- water ---

# Whether water has nothing to do here at all: most of it falls where nothing burns.
func idle() -> bool:
	return flames.size() == _shut and cooling.is_empty() and _soaked.is_empty()


# `litres` land on a disc of a surface. The appliances there take what puts them out, and what burns
# there, is hot or can hold water takes its share, each drop once. The rest is still the caller's:
# returns how much was taken. `film`: false where the water stays and lies there as a puddle, which keeps
# the place wet better than a film would.
func wet(at: Vector3, out: Vector3, radius: float, litres: float, solid: Object = null, shape := -1, film := true) -> float:
	if solid and solid.has_meta(&"stands_in"):
		var hit := real({"collider": solid, "position": at, "normal": out})
		solid = hit.get("collider")
		shape = hit.get("shape", -1)
	if litres <= 0.0 or idle() and (solid == null or not (film and _burns(solid, shape, at)) and not (litter and litter.struck(solid, at, out))):
		return 0.0
	var left := litres - _cool_beds(at, radius, litres)
	left -= _cool_flames(at, radius, left)
	if solid:
		left -= _soak(solid, shape, at, out, radius, left, film)
	_cooled.clear()
	return litres - left


# Whether a surface can burn at all. If not, water on it matters only where it is hot.
func _burns(solid: Object, shape: int, at: Vector3) -> bool:
	return _known(solid.get_instance_id(), shape) != null or Fuel.on(solid, shape, at).burns


# The burning patches that a disc of water covers, each its share.
func _cool_flames(at: Vector3, radius: float, litres: float) -> float:
	var taken := 0.0
	var steam := 0.0
	for f in around(at, radius + 0.03):
		if f.cell and f.lit and taken < litres:
			var cell: Cell = f.cell
			var was := cell.hot
			_cooled.append(cell)
			taken += _quench(f, minf(litres - taken, litres * minf(1.0, cell.skin.patch / (PI * radius * radius))))
			steam += was - cell.hot
	_hiss(at, steam)
	return taken


# What a surface takes of the water on it, and first what lies on it.
func _soak(solid: Object, shape: int, at: Vector3, out: Vector3, radius: float, litres: float, film: bool) -> float:
	if litres <= 0.0:
		return 0.0
	var taken := _share(litter.within(at + out * 0.03, radius, solid), at, radius, litres, true) if litter and (out.y > 0.5 or solid == litter.field.can) else 0.0
	var skin := skin_of(solid, shape) if film and _burns(solid, shape, at) else _known(solid.get_instance_id(), shape)
	if skin:
		taken += _share(skin.cells_within(at, out, radius, film and not skin.sheds), at + out * 0.03, radius, litres - taken, film)
	return taken


# Each patch its share: a hot one boils some off, and holds a film of the rest.
func _share(cells: Array[Cell], at: Vector3, radius: float, litres: float, film: bool) -> float:
	var taken := 0.0
	var steam := 0.0
	for cell in cells:
		if taken >= litres or _cooled.has(cell):
			continue
		_meet(cell)
		var was := cell.hot
		taken += cell.soak(minf(litres - taken, litres * minf(1.0, cell.skin.patch / (PI * radius * radius))), now, true, film)
		steam += was - cell.hot
		_watch(cell)
	_hiss(at, steam)
	return taken


# A stream runs through the air from `a` to `b`. What burns beside it takes what puts it out, a curtain or a
# hedge it goes through gets wet, and the rest runs on: returns what was taken.
func wet_along(a: Vector3, b: Vector3, radius: float, litres: float) -> float:
	var left := litres
	var steam := 0.0
	var asked: Array[Object] = []
	for f in beside(a, b, radius + 0.06):
		if left <= 0.0:
			break
		if not f.lit:
			continue
		if f.cell:
			var was: float = f.cell.hot
			left -= _quench(f, left)
			steam += was - f.cell.hot
		elif f.feed and not asked.has(f.feed) and f.feed.has_method(&"douse_at"):
			asked.append(f.feed)
			left -= _ask(f.feed, Geometry3D.get_closest_point_to_segment(f.spot + Vector3.UP * minf(f.rises * 0.4, 0.1), a, b), radius, left)
	if left > 0.0 and a.distance_squared_to(b) > 1e-6:
		_look()
		var hit := _sheet_on(a, b, Layers.CLOTH_SOUND | Layers.FUEL)
		if not hit.is_empty() and (Holdable.of(hit.collider) is Cloth or Fuel.name_on(hit.collider, hit.shape, hit.position) in THIN):
			left -= wet(hit.position, hit.normal, maxf(radius, 0.09), left, hit.collider, hit.shape)
	_hiss((a + b) * 0.5, steam)
	return litres - left


# Water thrown over a place comes down on a disc as wide as there is water for. Each part of it wets the
# first thing it meets, and what that does not take falls on to the floor.
func splash(at: Vector3, litres: float, ignore: Array[RID]) -> float:
	var radius := clampf(sqrt(litres / 0.003 / PI), 0.12, 0.6)
	var left := litres - _cool_beds(at, 0.18, litres)
	left -= _cool_flames(at, radius, left)
	_look()
	var parts := 7 if litres > 0.02 else 1
	for i in parts:
		if left <= 0.0:
			break
		var off := Vector3(cos(i * TAU / 6.0), 0.0, sin(i * TAU / 6.0)) * radius * 0.67 if i > 0 else Vector3.ZERO
		var hit := _look_along(at + off + Vector3.UP * 0.2, at + off + Vector3.DOWN * 3.0, ignore)
		if hit.is_empty():
			continue
		var lies: bool = hit.normal.y > 0.65 and Holdable.of(hit.collider) == null   # as a puddle
		left -= _soak(hit.collider, hit.shape, hit.position, hit.normal, radius * 0.4 if parts > 1 else radius, minf(left, litres / parts), not lies)
	_cooled.clear()
	return litres - left


# Water that is in nobody's book: a mist, snow that melts on a flame, rain on one appliance (`only`), whose
# litres the caller writes down. Returns how many flames went out.
func douse(at: Vector3, radius: float, litres: float, only: Object = null) -> int:
	var were := flames.size()
	if only:
		only.douse_at(at, radius, litres)
		return maxi(were - flames.size(), 0)
	var left := litres
	var asked: Array[Object] = []
	for f in around(at, radius + 0.3):
		if left <= 0.0:
			break
		if not f.lit:
			continue
		if f.feed and not asked.has(f.feed) and f.feed.has_method(&"douse_at"):
			asked.append(f.feed)
			left -= f.feed.douse_at(at, radius, left)
		elif f.cell and f.gap(at) <= radius + 0.03:
			left -= _quench(f, left, false)
	for thing: Node in _soaked.duplicate():
		if left > 0.0 and not asked.has(thing):
			left -= thing.douse_at(at, radius, left)
	return maxi(were - flames.size(), 0)


# A burning patch takes the water that puts it out, or all there is.
func _quench(f: Flame, most: float, counted := true) -> float:
	var cell: Cell = f.cell
	var took := cell.soak(most, now, counted)
	if cell.hot < cell.stuff.catches * DIES:
		put_out(f)
	return took


# Appliances whose flames the water reaches, and beds soaked in lighter fluid that it washes. What they
# take goes up as steam.
func _cool_beds(at: Vector3, radius: float, litres: float) -> float:
	var left := litres
	var asked: Array[Object] = []
	for f in around(at, radius + 0.3):
		if f.lit and f.feed and left > 0.0 and not asked.has(f.feed) and f.feed.has_method(&"douse_at"):
			asked.append(f.feed)
			left -= _ask(f.feed, at, radius, left)
	for thing: Node in _soaked.duplicate() if left > 0.0 else []:
		if not asked.has(thing):
			left -= _ask(thing, at, radius, left)
	return litres - left


func _ask(source: Object, at: Vector3, radius: float, litres: float) -> float:
	var took: float = source.douse_at(at, radius, litres)
	if took > 0.0:
		WaterDrain.record_evaporation(took)
	return took


func _hiss(at: Vector3, steam: float) -> void:
	if steam > 60.0:
		Fire.spawn_steam_burst(app if app else self, at, clampf(steam / 900.0, 0.2, 1.0))


# --- asking ---

# The flames whose root is in a box of the world, and the jets.
func _in(box: AABB) -> Array[Flame]:
	var found: Array[Flame] = []
	var lo := Vector3i(box.position.floor())
	var span := Vector3i(box.end.floor()) - lo + Vector3i.ONE
	if flames.size() <= span.x * span.y * span.z:
		for f in flames:
			if box.has_point(f.spot):
				found.append(f)
	else:
		for x in span.x:
			for y in span.y:
				for z in span.z:
					var shelf: Variant = _shelf.get(lo + Vector3i(x, y, z))
					if shelf:
						for f: Flame in shelf:
							if box.has_point(f.spot):
								found.append(f)
	for f in _jets:
		if not found.has(f):
			found.append(f)
	return found


# The flames within `reach` of a point. A tall one's root may be a metre under it.
func around(at: Vector3, reach: float) -> Array[Flame]:
	var near: Array[Flame] = []
	if flames.size() == _shut:
		return near
	for f in _in(AABB(at - Vector3(reach + 0.3, reach + 1.0, reach + 0.3), Vector3(reach * 2.0 + 0.6, reach * 2.0 + 1.3, reach * 2.0 + 0.6))):
		if not f.shut and f.gap(at) <= reach:
			near.append(f)
	return near


# And those that near a line.
func beside(a: Vector3, b: Vector3, reach: float) -> Array[Flame]:
	var near: Array[Flame] = []
	if flames.size() == _shut:
		return near
	var box := AABB(a, Vector3.ZERO).expand(b).grow(reach + 0.3)
	box.position.y -= 0.7
	box.size.y += 0.7
	for f in _in(box):
		if not f.shut and f.misses(a, b) <= reach:
			near.append(f)
	return near


func in_water(box: AABB, cell: float) -> PackedVector3Array:
	var found := PackedVector3Array()
	if flames.size() > _shut:
		for f in _in(box.grow(0.4)):
			var reach := cell + (0.4 if f.feed and f.feed.has_method(&"coals_world") else 0.08)
			if not f.shut and f.along == Vector3.ZERO and box.grow(reach).has_point(f.spot):
				found.append(Vector3(f.spot.x, reach, f.spot.z))
	for thing: Node in _soaked:
		if thing.has_method(&"coals_world") and box.grow(0.4).has_point(thing.coals_world()):
			found.append(Vector3(thing.coals_world().x, cell + 0.4, thing.coals_world().z))
		elif thing.has_method(&"deposit"):   # a trail of lighter fluid that nobody has lit
			for spot: Dictionary in thing.nodes:
				if not spot.burning and box.grow(cell + 0.14).has_point(spot.pos):
					found.append(Vector3(spot.pos.x, cell + 0.14, spot.pos.z))
	return found


# Whether a flame is that near a point, or flew past it in this step. A jet reaches through nothing: a shut
# door stops it. `ignore`: whose own flames do not count. `kind`: only flames of things in that group.
func any_near(at: Vector3, within: float, ignore: Object = null, kind := &"") -> bool:
	for f in around(at, within):
		if _counts(f, ignore, kind) and (f.along == Vector3.ZERO or reaches(f, at, within)):
			return true
	for f in _free:
		if f.along == Vector3.ZERO and is_instance_valid(f.on) and _counts(f, ignore, kind) and f.passes(at, within):
			return true
	return false


static func _counts(f: Flame, ignore: Object, kind: StringName) -> bool:
	return (f.feed == null or f.feed != ignore) and (kind == &"" or f.feed is Node and f.feed.is_in_group(kind))


# Whether a flame can get at a place: near enough, and nothing between. `but`: the bodies of what asks,
# which are not in its own way (the bowl round the coals).
func reaches(f: Flame, at: Vector3, within: float, but: Array[RID] = []) -> bool:
	return not f.shut and f.passes(at, within) and open_way(f, at, but)


# Whether nothing stands between a flame and a place, however far off it is.
func open_way(f: Flame, at: Vector3, but: Array[RID] = []) -> bool:
	_look()
	var from := Geometry3D.get_closest_point_to_segment(at, f.spot, f.spot + f.along) if f.along != Vector3.ZERO else _off(f) + Vector3.UP * minf(f.rises * 0.4, 0.05)
	var hit := _look_along(from, at, _through(f) + but)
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
		var near := around(palm, 0.45)
		if near.is_empty():
			continue
		var tip := Hands.fingertip(hand)
		var held := Hands.collision_hand(hand)   # the hand you see, where a table has stopped it
		var sears := 0.0
		for f in near:
			f.bored = 0   # what the hand holds may pass through it
			if f.sears > 0.0 and not (f.spares and f.holder() == hand) and (f.singes(palm) or f.singes(tip) or held and f.singes(held.global_position)):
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
			group.facing += f.cell.facing() * power
		if group.lead == null or power > group.lead.power * group.lead.strength:
			group.lead = f
	if _mustered < flames.size():
		return
	_mustered = 0
	for key: Vector3i in _mustering:
		var group: Group = _mustering[key]
		group.place /= maxf(group.power, 0.0001)
		group.gas /= maxf(group.power, 0.0001)
		group.facing /= maxf(group.power, 0.0001)
		var old: Group = groups.get(key)
		if old:
			group.ray = old.ray
			group.round = old.round
			group.began = old.began
			group.due = old.due
		else:
			group.began = now
		if old == null or old.power < BIG and group.power >= BIG:
			tell(group.place, 16.0 if group.power >= BIG else 4.0)
	groups = _mustering
	_mustering = {}


# Something hot or wet is at a place, and may soon reach what is this near to it.
func tell(at: Vector3, reach: float) -> void:
	for who in near:
		who.call(at, reach)


# What a ray from elsewhere has met, or what is drawn there if it met something that only stands in for it:
# a street of houses is one body of boxes. Empty if nothing is drawn there.
func real(hit: Dictionary) -> Dictionary:
	if not hit.collider or not hit.collider.has_meta(&"stands_in"):
		return hit
	if hit.position.distance_squared_to(_told) > 0.25:
		_told = hit.position
		tell(_told, 1.0)
	_look()
	return _look_along(hit.position + hit.normal * 0.25, hit.position - hit.normal * 0.15, NOBODY)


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
		var out: Vector3 = group.lead.cell.facing() if group.lead.cell else Vector3.ZERO
		if way.dot(out) < 0.0:   # that way it sees only what it burns on
			continue
		var from := group.lead.spot + Vector3.UP * minf(group.lead.rises * 0.5, 0.5) + out * 0.1
		Fire.mark_looks += 1
		var hit := _look_along(from, from + way * 14.0, NOBODY)
		if not hit.is_empty():
			_glow(hit, group)


# What falls on a place from all the fires it sees. One burning room is not enough to light the house
# across the drive, but a whole wall of them is.
func _glow(hit: Dictionary, found_by: Group) -> void:
	var at: Vector3 = hit.position + hit.normal * 0.02
	var flux := 0.0
	var looks := 5
	for group: Group in groups.values():
		if group.power < BIG:
			continue
		var way := group.place.direction_to(at)
		var gap := maxf(1.0, group.place.distance_squared_to(at))
		var falls := 0.3 * group.power * (1.0 + group.facing.dot(way)) * maxf(0.0, -way.dot(hit.normal)) / (4.0 * PI * gap)
		if falls < 0.3:
			continue
		if group != found_by:
			if looks == 0:
				continue
			looks -= 1
			var between := _look_along(at, group.place - way * 0.1, NOBODY)
			if not between.is_empty():
				continue
		flux += falls
	if flux < 1.0:
		return
	if litter and hit.normal.y > 0.5 and litter.lies_at(hit.position, hit.collider):
		heat_at(hit.collider, hit.shape, hit.position, hit.normal, flux, found_by.round, 0.5)
		return
	var skin := skin_of(hit.collider, hit.shape)
	if skin == null:
		return
	# One look stands for all the ways round it, as far as the next. No two patches are quite alike, so a
	# wall across the street catches in one place first and not all at once.
	for cell in skin.cells_within(hit.position, hit.normal, minf(found_by.place.distance_to(at) * 0.25, skin.step * (2.3 if _pc else 1.3))):
		var seconds := minf(found_by.round, now - cell.shone)   # another look may have found it just now
		cell.shone = now
		warm(cell, flux * (0.75 + 0.25 * (hash(cell.key) & 255) / 255.0), seconds, skin.step)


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
	_look()
	var wind := wind_at(at)
	var from := at
	var life := AIRBORNE
	for i in range(1, FLIGHT + 1):
		var to := at + speed * (AIRBORNE * i / FLIGHT) - Vector3.UP * 4.9 * pow(AIRBORNE * i / FLIGHT, 2.0) if heavy else flight(at, speed, wind, AIRBORNE * i / FLIGHT)
		var hit := _look_along(from, to, NOBODY)
		if not hit.is_empty():
			life = AIRBORNE * (i - 1 + from.distance_to(hit.position) / maxf(from.distance_to(to), 0.001)) / FLIGHT
			e.place = hit.position
			e.way = from.direction_to(to)
			e.on = hit.collider.get_instance_id()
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
		_look()
		var hit := _look_along(e.place - e.way * 0.1, e.place + e.way * 0.2, NOBODY)   # what it found may have moved
		if not hit.is_empty():
			heat_at(hit.collider, hit.shape, hit.position, hit.normal, e.dose, 1.0, e.across, false, null, true)


# --- everything as it was ---

# A wash takes the soot and the scorch off a thing. What has burnt stays burnt.
func clean(thing: Node3D) -> void:
	for skin in all_skins():
		if skin.thing is Carried and skin.thing.seen() == thing and not skin.thing.broken:
			for cell: Cell in skin.cells.values():
				if cell.char > 0.0 and (not cell.stuff.burns or cell.fuel > 0.98):
					cell.char = 0.0
					skin.repaint(cell)


# Whether a fire has left anything on a body: flames, soot or a hole.
func marked(body: Node3D) -> bool:
	var skin := _known(body.get_instance_id())
	return skin != null and skin.cells.values().any(func(cell: Cell) -> bool:
		return cell.flame != null or cell.char > 0.0 or cell.fuel < 1.0)


# One thing is whole again: a stage set, put back for its next show. The water in it stays there, and no
# spark of the last fire reaches it.
func mend(body: Node3D) -> void:
	embers = embers.filter(func(e: Ember) -> bool: return e.on != body.get_instance_id())
	var skin := _known(body.get_instance_id())
	if skin == null:
		return
	var wet := []
	for cell: Cell in skin.cells.values():
		cell.settle(now)
		if cell.film > 0.0:
			wet.append([cell.where(), cell.facing(), cell.film, cell.free])
			cell.film = 0.0
	drop(skin)
	for spot: Array in wet:
		var cell := skin_of(body).cell_at(spot[0], spot[1])
		cell.told = now   # it does not have to dry for all the time before it was made
		cell.film += spot[2]
		cell.free += spot[3]
		cell.skin.repaint(cell)
		_watch(cell)


func clear() -> void:
	embers.clear()
	for skin in all_skins():
		_forget(skin)
	skins.clear()
	cooling.clear()
	hot_till = 0.0
	_pots.clear()
	if view:
		view.clear()


func all_skins() -> Array[BurnSkin]:
	var all: Array[BurnSkin] = []
	for known: Variant in skins.values():
		for skin: BurnSkin in known.values() if known is Dictionary else [known]:
			if not all.has(skin):
				all.append(skin)
	return all
