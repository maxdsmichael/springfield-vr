# What is seen and heard of everything that burns (lib/blaze.gd): the flames, their smoke, steam and
# sparks, their light on the walls, the crackle, and the black on what has burnt.
#
# The Blaze keeps the truth and this draws it, as well as it can with a fixed number of copies. Near the
# eye each burning patch has a flame of its own. Farther off, or when there are more flames than copies,
# those that stand close together are drawn as one, as tall and as broad as they are between them. So a big
# fire is never half drawn, and nothing that is or isn't drawn changes what burns.
#
# The shaders do the moving. A flame is written again only when it grows, shrinks or is carried along, and a
# puff or a spark once, as it is born. With nothing alight, hot or in the air this sleeps and hides.
extends Node3D

const Flame := preload("res://lib/flame.gd")
const BurnSkin := preload("res://lib/burn_skin.gd")

enum { TONGUE, BUNCH, PUFF, SPARK }
const POOL := [128, 48, 96, 128]       # copies of each on a Quest
const PC_POOL := [256, 128, 256, 512]
const LAMPS := 3                       # lights on a Quest. The last is kept for what has just caught
const PC_LAMPS := 10
const CROWD := 9.0                    # metres: lamps nearer than this share their light
const VOICES := 3
const WISPS := 4

const GROUP := 2.5                     # metres: the flames in a box of this size are one fire (as in the Blaze)
const FINEST := 0.05                   # metres: flames in a box of this size are drawn as one, or in one of 1.4, 2, 2.8 .. times that
const LEVELS := 14
const DETAIL := 0.05                   # that size, as a share of the way to the eye
const PC_DETAIL := 0.02                # a roof across the square burns in ten flames there, not in four
const EASE := 0.15                     # seconds in which a flame comes and goes
const ROUND := 12                      # frames in which every flame is looked at once, or fewer if they are few
const LOOKS := 60                      # flames looked at in a frame on a Quest: a huge fire has longer rounds
const PC_LOOKS := 240
const LIGHT := Color(1.0, 0.541, 0.161)
const GLOW := Color(0.46, 0.21, 0.05)  # what a room gets of it at most, with its lamps off
const LOUD := 3.0                      # kilowatts: a fire that is heard

# What the smoke of each fuel looks like: a tint, and in its alpha from 0 soot, .5 smoke to 1 steam.
const SMOKES := {
	"paper": Color(1.0, 1.0, 1.0, 0.72), "leaves": Color(1.0, 0.99, 0.94, 0.72), "cloth": Color(1.0, 1.0, 1.0, 0.55),
	"foliage": Color(0.98, 1.0, 0.94, 0.55), "wood": Color(1.0, 0.94, 0.88, 0.5), "picture_frame": Color(1.0, 0.94, 0.88, 0.5),
	"shingle": Color(1.0, 0.97, 0.95, 0.28), "carpet": Color(1.0, 1.0, 1.0, 0.35), "upholstery": Color(1.0, 1.0, 1.0, 0.3),
	"plastic": Color(1.0, 1.0, 1.0, 0.06), "rubber": Color(1.0, 1.0, 1.0, 0.0),
}

# A tongue of flame: half its width at each height. The shells inside it: how wide, from where, up to where.
const CURVE := [Vector2(0.0, 0.0), Vector2(0.22, 0.015), Vector2(0.37, 0.055), Vector2(0.47, 0.13), Vector2(0.50, 0.21), Vector2(0.485, 0.29),
		Vector2(0.43, 0.38), Vector2(0.34, 0.50), Vector2(0.235, 0.63), Vector2(0.14, 0.76), Vector2(0.06, 0.89), Vector2(0.0, 1.0)]
const ROWS := 23                       # of its mesh: one at each of these points, and one half way between
const SHELLS := [Vector3(0.46, 0.05, 0.54), Vector3(0.76, 0.02, 0.80), Vector3(1.0, 0.0, 1.0), Vector3(1.0, 0.0, 1.0)]
const BUNCHED := [Vector4(0.0, 0.0, 1.0, 0.70), Vector4(-0.31, 0.12, 0.60, 0.50), Vector4(0.32, -0.08, 0.72, 0.52)]
# A puff: its balls. Where the middle of each is, and its radius.
const LOBES := [Vector4(0.0, 0.0, 0.0, 0.66), Vector4(0.50, 0.08, 0.1, 0.46), Vector4(-0.47, -0.05, 0.12, 0.50), Vector4(0.16, 0.50, -0.05, 0.44), Vector4(-0.30, 0.42, 0.0, 0.40), Vector4(0.12, -0.42, 0.05, 0.48)]
const AWAY := Transform3D(Basis(Vector3(1e-4, 0, 0), Vector3(0, 1e-4, 0), Vector3(0, 0, 1e-4)), Vector3(0, -9999, 0))   # a copy nobody uses

var app: Node
var blaze: Node
var clock := 0.0
var most := PackedInt32Array(PC_POOL if Settings.pc_detail else POOL)   # copies it may use of each

var _copies: Array[MultiMesh] = []
var _nodes: Array[MultiMeshInstance3D] = []
var _paints: Array[ShaderMaterial] = []
var _used: Array[PackedByteArray] = []
var _dice := RandomNumberGenerator.new()   # its own: the Blaze's must not feel what is drawn
var _eye := Vector3.ZERO

var _licks := {}                # a flame, or a box of space and its size -> what is drawn for it
var _shown: Array[Lick] = []    # those that have copies
var _waits: Array[Lick] = []    # and those that are to get some, what matters most last
var _heaps := {}                # Vector3i -> the fire in that box of space
var _round := 0
var _frame := 0                 # of this round
var _next := 0                  # the flame that is looked at next
var _turn := 0
var _crowd := 1.0               # how much more is drawn as one because the copies run short

var _puffs: Array[Puff] = []
var _puffs_end := 0.0           # when the last puff and the last spark are over
var _thin := 1.0                # the share of its puffs a fire gets
var _wisps: Array[Wisp] = []
var _last_spark := 0
var _sparks_end := 0.0
var _lamps: Array[Lamp] = []
var _lamp_share := 1.0 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 0.5   # light adds up faster in linear colour
var _voices: Array[Voice] = []
var _glows := {}                # room -> how brightly it glows, in eighths
var _glow_due := 0.0
var _things := {}               # what burns or is hot (a BurnSkin) -> its Thing
var _next_cold := 0


# A thing that burns or is hot.
class Thing:
	var at := Vector3.ZERO
	var room := ""              # the room it is part of, drawn and hidden with it. "": it can be anywhere
	var seen := true            # that room is drawn
	var round := -1             # when that was asked
	var met := 0.0              # when a flame or a hot patch of it was last met
	var painted := -1.0


# What is drawn for one flame, or for a few that stand close enough to be one.
class Lick:
	var key: Variant
	var lead: Flame             # the flame it stands on
	var other: Flame            # the best one to stand on that was found since
	var heap: Heap
	var batch := TONGUE
	var slots := PackedInt32Array()
	var round := -1             # when a flame of it was last seen
	var rank := 0.0             # how good that one is: the least is the best
	var size := 0.0             # metres of the box it stands for. 0: one flame
	var top := 0.0              # how high they all reach
	var area := 0.0
	var middle := Vector3.ZERO  # of its flames, each as much as its area
	var strength := 0.0
	var amid := 0.0             # 0 alone .. 1 in the middle of a fire
	var out := Vector3.ZERO     # the way its patches face, all together
	var at := Vector3.ZERO      # its root now, and where that should be
	var to := Vector3.ZERO
	var off := Vector3.ZERO     # from the flame it stands on
	var tall := 0.0
	var wide := 0.0
	var to_tall := 0.0
	var to_wide := 0.0
	var grown := 0.0
	var dies := false
	var makes_room := false     # it dies for one that shows more
	var still := false          # nothing changes
	var rode := false           # it was carried in the last frame
	var x := Vector3.RIGHT
	var up := Vector3.UP
	var z := Vector3.BACK
	var face := Vector3.ZERO    # the way its surface faces, as long as it stands off it
	var said := Color(0, 0, 0, 0)
	var vary := 0.0


# The flames in one box of space: one fire, for its smoke, its light and its crackle.
class Heap:
	var place := Vector3.ZERO
	var top := 0.0              # how high its flames reach
	var faces := Vector3.UP
	var power := 0.0            # kilowatts that burn free: in no hearth and on no hob
	var loud := 0.0             # and those that are heard here. Leaves have a crackle of their own (lib/leaf_fire.gd)
	var fumes := 0.0            # and those whose smoke rises here: with all that burn below it
	var lead: Flame             # a strong one, and the same for as long as it burns: its smoke comes from there
	var rival: Flame            # the strongest that was found in this round
	var some: Array[Flame] = [null, null, null, null]   # a few of its flames, for sparks to come from
	var count := 0
	var have := 1
	var round := -1
	var level := 0              # how large its boxes are: 0 each flame alone, 1 the finest
	var lean := Vector3.ZERO
	var rooms := []
	var seen := false           # a room it is in is drawn
	var bright := 0.0           # kilowatts of those that are seen
	var roof := INF             # metres up
	var within: AABB            # the room under that roof
	var dark := 0.0             # 0 by day or by lamplight .. 1 in the dark
	var tone := Color(0, 0, 0, -1)   # of its smoke
	var smoke := 0.0            # puffs due
	var sparks := 0.0
	var sum := 0.0              # as they are counted in this round: all of them, those that are seen
	var shine := 0.0
	var noise := 0.0
	var middle := Vector3.ZERO
	var out := Vector3.ZERO     # the way its patches face, all together
	var best := 0.0
	var highest := 0.0
	var lamp: Lamp
	var voice: Voice


class Puff:
	var at: Vector3
	var go: Vector3
	var born := 0.0
	var life := 0.0
	var radius := 0.0
	var colour: Color


# A thread of smoke from something hot.
class Wisp:
	var cell: BurnSkin.Cell
	var till := 0.0
	var due := 0.0


class Lamp:
	var light := OmniLight3D.new()
	var heap: Heap
	var energy := 0.0
	var reach := 2.0
	var beat := 0.0


class Voice:
	var player := AudioStreamPlayer3D.new()
	var heap: Heap


func _init() -> void:
	name = "BlazeView"
	process_priority = 100   # after whatever carries a flame along
	_dice.seed = 7
	var made := [tongues([Vector4(0, 0, 1, 1)]), tongues(BUNCHED), puff_mesh(16 if Settings.pc_detail else 12), spark_mesh()]
	for i in 4:
		var paint := ShaderMaterial.new()
		paint.shader = [preload("res://shaders/flames.gdshader"), preload("res://shaders/flames.gdshader"),
				preload("res://shaders/smoke.gdshader"), preload("res://shaders/sparks.gdshader")][i]
		var copies := MultiMesh.new()
		copies.transform_format = MultiMesh.TRANSFORM_3D
		copies.use_colors = true
		copies.use_custom_data = i < PUFF
		copies.mesh = made[i]
		copies.instance_count = most[i]
		copies.visible_instance_count = 0
		for k in most[i]:
			copies.set_instance_transform(k, AWAY)
		copies.custom_aabb = AABB(Vector3.ONE * -4000.0, Vector3.ONE * 8000.0)   # their places are not in the transforms
		var node := MultiMeshInstance3D.new()
		node.name = ["Tongues", "Bunches", "Puffs", "Sparks"][i]
		node.multimesh = copies
		node.material_override = paint
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.set_meta(&"no_ink", true)
		node.visible = false
		add_child(node)
		var used := PackedByteArray()
		used.resize(most[i])
		_copies.append(copies)
		_nodes.append(node)
		_paints.append(paint)
		_used.append(used)
	for i in most[PUFF]:
		_puffs.append(Puff.new())
	for i in WISPS:
		_wisps.append(Wisp.new())
	for i in PC_LAMPS if Settings.pc_detail else LAMPS:
		var lamp := Lamp.new()
		lamp.light.light_color = LIGHT
		lamp.light.light_specular = 0.0
		lamp.light.omni_attenuation = 1.2
		lamp.light.visible = false
		lamp.beat = i * 1.7
		add_child(lamp.light)
		_lamps.append(lamp)
	for i in VOICES:
		var voice := Voice.new()
		voice.player.stream = Sounds.looping("fire_crackle")
		voice.player.volume_db = -50.0
		add_child(voice.player)
		_voices.append(voice)
	set_process(false)
	_wipe()


# Another room is seen: there may be a flame in it that burns behind a shut door.
func room_seen() -> void:
	if not blaze.flames.is_empty():
		wake()


# Something burns, or is hot, or a puff is in the air.
func wake() -> void:
	if is_processing():
		return
	set_process(true)
	var air := get_world_3d().environment if is_inside_tree() else null
	var pales := air != null and air.tonemap_mode >= Environment.TONE_MAPPER_ACES   # such a curve turns yellow into cream
	for i: int in [TONGUE, BUNCH]:
		_paints[i].set_shader_parameter(&"film", Vector3(1.25, 0.85, 0.0) if pales else Vector3.ONE)


func _sleep() -> void:
	set_process(false)
	_heaps.clear()
	_things.clear()
	_crowd = 1.0
	_wipe()


# No puff and no spark was ever born, and time begins again: it must not grow too large for a shader.
func _wipe() -> void:
	clock = 0.0
	_puffs_end = 0.0
	_sparks_end = 0.0
	_glow_due = 0.0
	for wisp in _wisps:
		wisp.cell = null
		wisp.till = 0.0
	for i: int in [PUFF, SPARK]:
		_nodes[i].visible = false
		for k in _copies[i].instance_count:
			_copies[i].set_instance_transform(k, AWAY)
	for p in _puffs:
		p.born = 0.0
		p.life = 0.0


# Tidy: everything is gone at once. The house has put its rooms' light back itself.
func clear() -> void:
	for lick in _shown:
		_let_go(lick)
	_shown.clear()
	_waits.clear()
	_licks.clear()
	_heaps.clear()
	_things.clear()
	_glows.clear()
	_next = 0   # a round begins anew: the furnace burns on, and is among the first
	_frame = 0
	for lamp in _lamps:
		lamp.heap = null
		lamp.energy = 0.0
		lamp.light.visible = false
	for voice in _voices:
		voice.heap = null
		voice.player.stop()
	_wipe()


# The Outlines setting. Off takes the ink off flames and smoke too.
func show_ink(silhouette: bool, width: float) -> void:
	for i: int in [TONGUE, BUNCH, PUFF]:
		_paints[i].set_shader_parameter(&"ink", width if silhouette else 0.0)


func _process(dt: float) -> void:
	clock += dt
	var camera := get_viewport().get_camera_3d()
	if camera:
		_eye = camera.global_position
	_look_round()
	_move(dt)
	_smoke(dt)
	_shine(dt)
	_paint()
	for i in 4:
		if _nodes[i].visible:
			_paints[i].set_shader_parameter(&"clock", clock)
	_nodes[PUFF].visible = clock < _puffs_end
	_nodes[SPARK].visible = clock < _sparks_end
	# The furnace is never out. Behind its shut door it is only something to look at, for whoever is down there.
	# What is only wet dries for many minutes, and there is nothing to see of that.
	if blaze.only_shut() and blaze.now >= blaze.hot_till and _licks.is_empty() and _glows.is_empty() \
			and clock > maxf(_puffs_end, _sparks_end) and _dark_and_quiet() and _painted():
		_sleep()


func _painted() -> bool:
	for skin: BurnSkin in _things:
		if skin.stale() and skin.stands():
			return false
	return true


# A patch has changed its look with no fire about.
func notice(cell: BurnSkin.Cell) -> void:
	wake()
	_met(cell.skin, cell.where())


func _dark_and_quiet() -> bool:
	for lamp in _lamps:
		if lamp.energy > 0.0:
			return false
	for voice in _voices:
		if voice.player.playing:
			return false
	return true


# --- which flames are drawn ---

# Every flame is looked at once in a few frames. Then what is drawn is fitted to what was found.
func _look_round() -> void:
	var flames: Array[Flame] = blaze.flames
	_frame += 1
	var frames := clampi(flames.size() / 4, 4, maxi(ROUND, flames.size() / (PC_LOOKS if Settings.pc_detail else LOOKS)))
	var last := mini(flames.size(), ceili(float(flames.size() * _frame) / frames))
	while _next < last:
		_look(flames[_next])
		_next += 1
	if _frame >= frames:
		_round_up()
		_next = 0
		_frame = 0
		_round += 1
	for i in mini(_waits.size(), maxi(6, ceili(float(_waits.size()) / maxi(frames - _frame, 1)))):
		_take(_waits.pop_back())


func _look(f: Flame) -> void:
	var box := Vector3i((f.spot / GROUP).floor())
	var heap: Heap = _heaps.get(box)
	if heap == null:
		heap = Heap.new()
		_heaps[box] = heap
	if heap.round != _round:
		_begin(heap, box, f)
	var power := f.power * f.strength
	var cell: BurnSkin.Cell = f.cell
	var seen := heap.seen
	var out := Vector3.ZERO
	if cell:
		out = cell.facing()
		var thing := _met(cell.skin, f.spot)
		if thing.room != "":
			if thing.round != _round:
				thing.round = _round
				thing.seen = _is_drawn(thing.room)
			seen = thing.seen
		heap.sum += power
		if cell.skin.body:
			heap.noise += power
		heap.middle += f.spot * power
		if seen:
			heap.shine += power
			heap.out += out * power
			if power > heap.best:
				heap.best = power
				heap.rival = f
			heap.highest = maxf(heap.highest, f.spot.y + f.rises)
			heap.some[heap.count % 4] = f
			heap.count += 1
	if not f.shown or not seen or f.strength <= 0.01:
		return

	var size := FINEST * pow(2.0, (heap.level - 1) * 0.5) if heap.level > 0 else 0.0
	var key: Variant = f
	if size > f.wide and (_wild(f) or _crowd > 1.0):   # candles stay candles while there is room for them
		var b := Vector3i((f.spot / size).floor())
		key = Vector4i(b.x, b.y, b.z, heap.level)
	else:
		size = 0.0
	var lick: Lick = _licks.get(key)
	if lick == null:
		lick = Lick.new()
		lick.key = key
		lick.lead = f
		lick.other = f
		lick.size = size
		lick.vary = _dice.randf()
		_licks[key] = lick
	if lick.round != _round:
		if not lick.slots.is_empty():
			_aim(lick)   # by what the last round found
		lick.round = _round
		lick.heap = heap
		lick.other = null
		lick.rank = INF
		lick.top = -INF
		lick.area = 0.0
		lick.middle = Vector3.ZERO
		lick.strength = 0.0
		lick.amid = 0.0
		lick.out = Vector3.ZERO
	var beside := 0
	var rank := f.spot.y
	if cell:
		for other: Variant in cell.beside:
			if other and other.flame:
				beside += 1
		if out.dot(_eye - f.spot) > 0.0:
			lick.out += out
		else:
			rank += 1000.0   # it burns on the far side
	# The tallest stand in the middle of a fire. A shut one gets no turns from the Blaze, and its height is its own.
	var tall := f.tall * f.strength if f.shut else f.rises * maxf(1.0 - 0.2 * beside, 0.52 + 0.06 * beside)
	lick.top = maxf(lick.top, f.spot.y + tall)
	lick.amid = maxf(lick.amid, beside / 8.0)
	lick.area += f.wide * f.wide
	lick.middle += f.spot * f.wide * f.wide
	lick.strength = maxf(lick.strength, f.strength)
	if f == lick.lead:
		rank -= maxf(size * 0.4, 0.1)   # it stays the one until another is a good deal better
	if rank < lick.rank:
		lick.rank = rank
		lick.other = f


# Keeps in mind what burns or is hot: its room, and that it may need paint.
func _met(skin: BurnSkin, at: Vector3) -> Thing:
	var thing: Thing = _things.get(skin)
	if thing == null:
		thing = Thing.new()
		if skin.thing == null and not skin._meshes.is_empty():
			thing.room = skin._room_of(skin._meshes[0])
		_things[skin] = thing
	thing.at = at
	thing.met = clock
	return thing


# The first flame of a fire in this round.
func _begin(heap: Heap, box: Vector3i, f: Flame) -> void:
	if heap.round < 0:
		_place(heap, f.spot)
	heap.round = _round
	heap.count = 0
	heap.sum = 0.0
	heap.shine = 0.0
	heap.noise = 0.0
	heap.best = 0.0
	heap.highest = -INF
	heap.middle = Vector3.ZERO
	heap.out = Vector3.ZERO
	heap.lean = blaze.lean(f.spot)
	var far := maxf(_eye.distance_to((Vector3(box) + Vector3.ONE * 0.5) * GROUP) - 1.0, 0.3)
	var ideal := 1.0 + 2.0 * log(far * (PC_DETAIL if Settings.pc_detail else DETAIL) * (1.0 + far / 40.0) * _crowd / FINEST) / log(2.0)
	if absf(ideal - heap.level) > 0.9:   # not back and forth as a head moves
		heap.level = clampi(roundi(ideal), 0, LEVELS)
	heap.seen = heap.rooms.is_empty() or _drawn(heap.rooms)
	heap.dark = _dark(heap)


func _dark(heap: Heap) -> float:
	var house: Node = app.get("house") if app else null
	if house == null:
		return 0.0
	var w := House.time_weights(house.solar_hour)
	var night := w.w / maxf(w.x + w.y + w.z + w.w, 0.001)
	if heap.roof == INF:
		return night
	var room := house.get_node_or_null(NodePath(heap.rooms[0])) as Node3D
	return lerpf(0.3, 1.0, night) * (house.glow_share(room) - 0.15) / 0.85 if room else 0.0


# Which rooms a fire is in, as far as the house knows, and how high the ceiling is.
func _place(heap: Heap, at: Vector3) -> void:
	var house: Node = app.get("house") if app else null
	if house == null or house.get("view") == null:
		return
	heap.rooms = house.view.rooms_at(at)
	var yards: Dictionary = house.layout.get("yards", {})
	for room: String in heap.rooms:
		var box: AABB = house.view.rooms[room]
		if not yards.has(room) and box.end.y > at.y + 0.3 and box.end.y < heap.roof:   # not that of the room below
			heap.within = box
			heap.roof = box.end.y


func _drawn(rooms: Array) -> bool:
	for room: String in rooms:
		if _is_drawn(room):
			return true
	return false


func _is_drawn(room: String) -> bool:
	return not app.house.view.on or app.house.view.drawn.has("room " + room)


# Everything has been looked at.
func _round_up() -> void:
	var smoking := 0
	for box: Vector3i in _heaps.keys():
		var heap: Heap = _heaps[box]
		var lead := heap.lead
		if lead == null or not lead.lit or heap.best > 3.0 * lead.power * lead.strength or lead.spot.distance_to(heap.place) > GROUP * 2.0:
			heap.lead = heap.rival
		heap.power = heap.sum if heap.round == _round else 0.0
		heap.bright = heap.shine if heap.round == _round else 0.0
		heap.loud = heap.noise if heap.round == _round else 0.0
		heap.have = clampi(heap.count, 1, 4)
		heap.fumes = 0.0
		if heap.power > 0.0:
			heap.place = heap.middle / heap.sum
			heap.faces = heap.out.normalized()
			heap.top = heap.highest
		if heap.round != _round:
			_heaps.erase(box)
	for box: Vector3i in _heaps:
		var over := box
		while _heaps.has(over + Vector3i.UP) and _heaps[over + Vector3i.UP].bright > 0.0:
			over.y += 1
		smoking += 1 if over == box and _heaps[box].bright > 0.0 else 0
		_heaps[over].fumes += _heaps[box].bright
	_thin = minf(1.0, most[PUFF] * 0.055 / maxf(smoking, 1))

	var wanted := 0
	_waits.clear()
	for lick: Lick in _licks.values():
		if lick.round == _round:
			wanted += _roots(lick)
			lick.dies = lick.makes_room
		elif not lick.lead.lit or _round - lick.round > 1:   # out, or drawn as part of another now
			lick.dies = true
		if not lick.slots.is_empty():
			continue
		if lick.dies:
			_licks.erase(lick.key)
		else:
			_waits.append(lick)

	# More than there are copies: draw more of them as one. Fewer again only when that is sure to fit.
	var room := most[TONGUE] + most[BUNCH]
	if wanted > room:
		_crowd = minf(_crowd * 1.3, 1e4)
	elif _crowd > 1.0 and wanted < room * 0.35:
		_crowd = maxf(1.0, _crowd / 1.3)

	# Till then those that matter most to the eye come first, and one that shows less makes room.
	var spare := maxi(0, room - _used[TONGUE].count(1) - _used[BUNCH].count(1))
	if _waits.size() > spare:
		_waits.sort_custom(func(a: Lick, b: Lick) -> bool: return _matters(a) < _matters(b))
		var least: Lick = null
		for lick in _shown:
			if not lick.dies and (least == null or _matters(lick) < _matters(least)):
				least = lick
		if least and _matters(least) * 1.5 < _matters(_waits[-1 - spare]):
			least.dies = true
			least.makes_room = true

	_choose_lamps()
	_choose_voices()
	_glow()
	for skin: BurnSkin in _things.keys():
		if skin.cells.is_empty() or not skin.stale() and clock - _things[skin].met > 1.0:
			_things.erase(skin)


# A burning patch, or a spot of burning fluid: not a candle, a lighter, a gas ring or a bed of coals.
static func _wild(f: Flame) -> bool:
	return f.cell != null or f.power > 1.0 and f.tongues.is_empty()


static func _roots(lick: Lick) -> int:
	return maxi(1, lick.lead.tongues.size()) if lick.size == 0.0 else 1


# How much burns there, for how far off it is.
func _matters(lick: Lick) -> float:
	return lick.area / maxf(_eye.distance_squared_to(lick.lead.spot), 0.01)


# Gives a flame its copies: of the batch it wants, or of the other if that is full.
func _take(lick: Lick) -> void:
	if not lick.other.lit:
		return
	_aim(lick)
	for batch: int in [lick.batch, BUNCH - lick.batch]:
		var used := _used[batch]
		for k in _roots(lick):
			var slot := used.find(0)
			if slot < 0 or slot >= most[batch]:
				break
			used[slot] = 1
			lick.slots.append(slot)
		if lick.slots.is_empty():
			continue
		lick.batch = batch
		_used[batch] = used
		_copies[batch].visible_instance_count = used.rfind(1) + 1
		_nodes[batch].visible = true
		_shown.append(lick)
		lick.at = lick.to
		lick.tall = lick.to_tall
		lick.wide = lick.to_wide
		_tell(lick)
		return


func _let_go(lick: Lick) -> void:
	var used := _used[lick.batch]
	for slot in lick.slots:
		used[slot] = 0
		_copies[lick.batch].set_instance_transform(slot, AWAY)
	lick.slots.clear()
	_used[lick.batch] = used
	_copies[lick.batch].visible_instance_count = used.rfind(1) + 1
	_nodes[lick.batch].visible = used.has(1)


# Where a flame should stand now, how tall, how broad and which way.
func _aim(lick: Lick) -> void:
	if not lick.other.lit:
		return
	lick.lead = lick.other   # the lowest that is seen: on a wall they climb from there
	var f := lick.lead
	var cell: BurnSkin.Cell = f.cell
	lick.to_tall = maxf(lick.top - f.spot.y, 0.004)
	if _wild(f):
		var broad := f.wide * (1.35 + 0.6 * lick.vary if cell else 1.0)
		if lick.size > 0.0:
			lick.to_wide = clampf(sqrt(lick.area) * 1.5, broad, maxf(lick.size * 1.35, broad))
		else:
			lick.to_wide = broad
			lick.to_tall *= 0.6 + 0.5 * fmod(lick.vary * 7.3, 1.0)
	else:
		lick.to_wide = f.wide
		for k in range(1, f.tongues.size()):   # as broad as they stand apart
			lick.to_wide = minf(lick.to_wide, maxf(f.tongues[0].distance_to(f.tongues[k]) * 1.3, 0.01))
	if lick.slots.is_empty():
		lick.batch = BUNCH if minf(lick.to_wide, lick.to_tall * 1.2) > 0.12 else TONGUE
	if _wild(f):   # a small flame on a large patch is a small flame, and no tongue is broader than it is tall
		lick.to_wide = clampf(lick.to_wide, lick.to_tall * 0.26, lick.to_tall * (1.2 if lick.batch == BUNCH else 0.85) + 0.005)

	var out := lick.out.normalized() if lick.out != Vector3.ZERO else (cell.facing() if cell else Vector3.ZERO)
	var stands := clampf(lick.to_wide * 0.2, 0.004, 0.06)   # off a wall
	if cell and cell.skin.eaten:
		var here := _eye - f.spot
		if out.y < -0.7:   # round the lower edge of a sheet, on the side that is seen
			out = Vector3(here.x, 0.0, here.z).normalized()
		if out.y < 0.5 and out.dot(here) > 0.0 and cell.skin.thing and cell.skin.thing.holder:
			out = -out   # in the hand, behind it: the sheet is seen to go brown and curl, and the fire through its holes
			stands = 0.045
	var flat := Vector3(out.x, 0.0, out.z)
	var aside := lick.middle / maxf(lick.area, 1e-6) - f.spot   # over the middle of what it stands for
	lick.off = Vector3.ZERO
	lick.face = Vector3.ZERO
	lick.up = Vector3.UP + lick.heap.lean
	lick.z = Vector3(sin(lick.vary * TAU), 0.0, cos(lick.vary * TAU))
	var deep := 1.0
	if out.y > 0.5:
		lick.face = out * 0.003
		lick.off = lick.face + Vector3(aside.x, 0.0, aside.z)
	elif cell and out.y > -0.7:   # on a wall it stands off a little, from as low as its patch goes
		lick.face = out * stands
		lick.off = lick.face - Vector3.UP * f.wide * 0.45
		lick.z = flat.normalized()
		lick.up += lick.z * 0.12
		deep = 0.4
	elif cell:   # under a ceiling it stands below, and its tip touches
		lick.to_tall = minf(f.tall * lick.strength, 0.45)
		lick.to_wide = minf(lick.to_wide, lick.to_tall * 0.9)
		lick.face = out * lick.to_tall
		lick.off = lick.face
	lick.x = Vector3.UP.cross(lick.z)
	lick.z *= deep
	if cell and lick.size == 0.0:   # patches lie in rows, flames don't
		lick.off += lick.x * (lick.vary - 0.5) * f.wide * 0.8
	elif deep < 1.0:
		lick.off += lick.x * aside.dot(lick.x)
	lick.to = f.spot + lick.off
	lick.still = false
	if not lick.slots.is_empty():
		_tell(lick)


# What a copy is told besides its place: how hot, how blue, how lively, and what it stands before.
func _tell(lick: Lick) -> void:
	var f := lick.lead
	var wild := _wild(f)
	var heat := clampf(0.3 + 0.8 * lick.strength, 0.0, 1.0) * (0.75 + 0.25 * fmod(lick.vary * 13.7, 1.0)) + lick.amid if wild else 1.0
	var said := Color(lick.face.x + heat, lick.face.y + f.gas, lick.face.z, 1.0)
	if absf(said.r - lick.said.r) + absf(said.g - lick.said.g) + absf(said.b - lick.said.b) < 0.02 and lick.said.a > 0.0:
		return
	if lick.said.a == 0.0:   # how fast it flickers stays as it began: its beat would leap
		lick.said.a = 4.0 + 5.0 * exp(-2.5 * lick.to_tall)
	lick.said = Color(said.r, said.g, said.b, lick.said.a)
	for k in lick.slots.size():
		_copies[lick.batch].set_instance_custom_data(lick.slots[k], Color(fmod(lick.vary + k * 0.618, 1.0), heat, f.gas, 1.0 if wild else 0.55))
		_copies[lick.batch].set_instance_color(lick.slots[k], Color(lick.face.x, lick.face.y, lick.face.z, lick.said.a))


# Flames come, go, grow and are carried, a little each frame. Of many some move in one frame and some in the
# next: what is seen to flicker is the shader's. One that does none of it costs a glance.
func _move(dt: float) -> void:
	var turns := 1 + _shown.size() / 64
	_turn = (_turn + 1) % turns
	dt *= turns
	for i in range(_shown.size() - 1, -1, -1):
		var lick := _shown[i]
		var f := lick.lead
		var rides: bool = f.lit and (f.cell.skin.moves if f.cell else f.moves)
		if not rides and not lick.rode and (i % turns != _turn or lick.still and not lick.dies):
			continue
		lick.grown = move_toward(lick.grown, 0.0 if lick.dies else 1.0, dt / EASE)
		if lick.grown == 0.0:
			_let_go(lick)
			_licks.erase(lick.key)
			_shown[i] = _shown[-1]
			_shown.pop_back()
			continue
		# What hangs over it cuts it short at once. It grows back slowly: one ray that misses is no proof.
		lick.tall = lerpf(lick.tall, lick.to_tall, 1.0 - exp(-dt * (14.0 if lick.to_tall < lick.tall else 4.0)))
		lick.wide = lerpf(lick.wide, lick.to_wide, 1.0 - exp(-dt * 5.0))
		if rides or lick.rode:
			lick.at = f.where() + lick.off
			lick.to = lick.at
		else:
			lick.at = lick.at.lerp(lick.to, 1.0 - exp(-dt * 9.0))
		lick.still = lick.grown == 1.0 and absf(lick.tall - lick.to_tall) < 0.02 * lick.to_tall and lick.at.distance_squared_to(lick.to) < 1e-6
		lick.rode = rides
		_write(lick)


func _write(lick: Lick) -> void:
	var copies := _copies[lick.batch]
	var wide := lick.wide * sqrt(lick.grown)
	var frame := Basis(lick.x * wide, lick.up * lick.tall * lick.grown, lick.z * wide)
	var roots := lick.lead.tongues
	if roots.is_empty() or lick.size > 0.0:
		copies.set_instance_transform(lick.slots[0], Transform3D(frame, lick.at))
		return
	var turned := lick.lead.on.global_basis if lick.lead.on else Basis.IDENTITY
	var skip := float(roots.size()) / lick.slots.size()
	for k in lick.slots.size():
		var tall := frame.y * (0.85 + 0.3 * fmod(k * 0.618 + lick.vary, 1.0))
		copies.set_instance_transform(lick.slots[k], Transform3D(Basis(frame.x, tall, frame.z), lick.at + turned * roots[int(k * skip)]))


# --- smoke, steam and sparks ---

# A fire smokes from the tips of its flames, thicker the more of it burns free. Its puffs follow each other
# so close that they are one trail, or one column: about ten of them, whatever the size of the fire. Small
# fires that stand apart smoke by turns.
func _smoke(dt: float) -> void:
	for box: Vector3i in _heaps:
		var heap: Heap = _heaps[box]
		if heap.fumes > 0.0:
			var indoors := heap.roof < INF
			var radius := clampf(0.05 * pow(heap.fumes, 0.42), 0.03, 0.1 if indoors else 1.1)
			var rise := clampf(0.6 * pow(heap.fumes, 0.2), 0.45, 1.0 if indoors else 3.0)
			heap.smoke += dt * rise / radius * _thin
			if heap.smoke >= 1.0:
				heap.smoke = fmod(heap.smoke, 1.0)
				if heap.lead.lit:
					_puff_from(heap.lead, heap, radius * pow(_thin, -0.5) * (0.85 + 0.3 * _dice.randf()), rise, clampf(13.0 * radius / rise, 0.7, 5.0))
		if heap.bright > 8.0:
			heap.sparks += dt * 0.5 * sqrt(minf(heap.bright, 400.0))
			if heap.sparks >= 1.0:
				heap.sparks -= 1.0
				var f: Flame = heap.some[_dice.randi() % heap.have]
				var way := Vector3(_dice.randfn(0.0, 0.4), 1.4 + _dice.randf() * 1.6 + minf(f.rises, 1.5), _dice.randfn(0.0, 0.4))
				ember(f.spot + Vector3.UP * f.rises * 0.7, way, heap.lean * 2.8, 0.8 + 0.8 * _dice.randf(), 0.01)
	for wisp in _wisps:
		if wisp.till > clock and clock >= wisp.due and wisp.cell.skin and wisp.cell.skin.stands():
			wisp.due = clock + 0.07
			var look: Color = SMOKES.get(wisp.cell.stuff.name, SMOKES.wood)
			var at := wisp.cell.where() + wisp.cell.facing() * 0.012
			_puff(at, Vector3(0.05 * sin(clock * 2.3), 0.34, 0.05 * cos(clock * 1.9)) + blaze.wind_at(at) * 0.3, 1.1,
					0.014 + 0.012 * sin(clock * 5.0) ** 2, lerpf(look.a, 0.75, 0.6), Color(look.r, look.g, look.b), 0.7, true, false)


func _puff_from(f: Flame, heap: Heap, radius: float, rise: float, life: float) -> void:
	var tone: Color = SMOKES.get(f.cell.stuff.name, SMOKES.wood)
	tone.a = lerpf(tone.a, 1.0, clampf(f.cell.film * 8.0, 0.0, 0.9))
	heap.tone = heap.tone.lerp(tone, 0.2 if heap.tone.a >= 0.0 else 1.0)   # one column, not light and dark by turns
	var whole := minf(heap.count / 30.0, 1.0)   # a great fire has one tip
	var at := f.spot.lerp(heap.place, 0.5 * whole)
	at += (Vector3.UP + heap.lean) * (lerpf(f.spot.y + f.rises, heap.top, whole) - at.y) * (0.55 + 0.15 * _dice.randf())
	life = minf(life, (heap.roof - at.y - radius) / rise)
	if life < 0.25:
		return
	var go := Vector3(_dice.randfn(0.0, 0.07), 1.0, _dice.randfn(0.0, 0.07)) * rise + heap.lean * rise * 0.9
	var tint := Color(heap.tone.r, heap.tone.g, heap.tone.b) * Color.WHITE.lerp(Color(0.62, 0.64, 0.78), heap.dark)   # it is flat colour, and no light falls on it
	_puff(at, go, life, radius, heap.tone.a, tint, 0.45, true, false)


# One puff that an appliance asks for (Fire.spawn_puff). The fan over the stove pulls at what is born near it.
func puff(at: Vector3, colour: Color, radius: float, rise: float, life: float, outlined := true) -> void:
	var go: Vector3 = Vector3(_dice.randf_range(-0.08, 0.08), rise, _dice.randf_range(-0.08, 0.08)) + blaze.wind_at(at) * 0.3
	life = maxf(life, 0.15)
	var to_hood := Fire.hood_suction_at - at
	if Fire.hood_suction_at != Vector3.INF and to_hood.length() < 0.85 and to_hood.y > -0.05:
		go = go.lerp(to_hood.normalized() * 0.95, 0.65)
		life = minf(life, to_hood.length() / maxf(go.length(), 0.1) * 1.4)
	_puff(at, go, life, radius, 2.0, colour, 0.25, outlined, true)
	wake()


# shade: 0 soot, .5 smoke, 1 steam, each times the colour. 2: the colour itself. peak: at which part of its
# life it is largest. must: it takes the place of the oldest if there is no room.
func _puff(at: Vector3, go: Vector3, life: float, radius: float, shade: float, colour: Color, peak: float, outlined: bool, must: bool) -> void:
	var slot := 0   # the first that is free, so that a little smoke is a short batch
	var oldest := 0
	while slot < most[PUFF] and _puffs[slot].born + _puffs[slot].life > clock:
		oldest = slot if _puffs[slot].born < _puffs[oldest].born else oldest
		slot += 1
	if slot == most[PUFF]:
		if not must:
			return
		slot = oldest
	var p := _puffs[slot]
	p.at = at
	p.go = go
	p.born = clock
	p.life = life
	p.radius = radius
	p.colour = colour
	var copies := _copies[PUFF]
	copies.set_instance_transform(slot, Transform3D(Basis(Vector3(clock, life, radius), go, Vector3(_dice.randf(), shade, 1.0 if outlined else 0.0)), at))
	copies.set_instance_color(slot, Color(colour.r, colour.g, colour.b, peak))
	var last := maxi(slot, copies.visible_instance_count - 1)
	while last > slot and _puffs[last].born + _puffs[last].life <= clock:
		last -= 1
	copies.visible_instance_count = last + 1
	_puffs_end = maxf(_puffs_end, clock + life)


# The puffs in the air within reach of a point, for the tests: each has a colour and a radius.
func puffs_near(at: Vector3, within: float) -> Array[Puff]:
	var found: Array[Puff] = []
	for p in _puffs:
		var age := clock - p.born
		if age < p.life and at.distance_to(p.at + p.go * age * (1.0 - 0.175 * age / p.life)) < within:
			found.append(p)
	return found


# A glowing bit in the air. Its path is Blaze.flight.
func ember(at: Vector3, speed: Vector3, wind: Vector3, life: float, across: float) -> void:
	_last_spark = _last_spark + 1 if _last_spark + 1 < most[SPARK] else 0
	_copies[SPARK].set_instance_transform(_last_spark, Transform3D(Basis(Vector3(clock, life, across * 0.5), speed, wind), at))
	_copies[SPARK].visible_instance_count = most[SPARK]
	_sparks_end = maxf(_sparks_end, clock + life)
	wake()


# A patch has just lit. The first of a fire lights the room before that fire has a lamp of its own.
func caught(f: Flame) -> void:
	wake()
	var lamp: Lamp = _lamps.back()
	if lamp.energy < 0.1 and not _heaps.has(Vector3i((f.spot / GROUP).floor())):
		lamp.light.position = f.spot + f.cell.facing() * 0.15 + Vector3.UP * 0.1
		lamp.light.omni_range = 2.6
		lamp.energy = clampf(0.35 * pow(f.power, 0.3), 0.3, 1.5) * _lamp_share


# Hot, and not burning: a thread of smoke for a while, the sooner the nearer it is to catching. A thing that
# burns has its smoke.
func smoulder(cell: BurnSkin.Cell) -> void:
	wake()
	if cell.skin.burning > 0 or _dice.randf() > 0.4 * cell.hot / cell.stuff.catches:
		return
	for wisp in _wisps:
		if wisp.till > clock and wisp.cell.skin == cell.skin:
			return
	for wisp in _wisps:
		if wisp.till <= clock:
			wisp.cell = cell
			wisp.till = clock + 1.0 + 2.0 * _dice.randf()
			wisp.due = clock
			return


# It has burnt up: a last puff, and flakes of ash.
func gone(skin: BurnSkin) -> void:
	wake()
	var cells := skin.cells.values()
	for i in mini(cells.size(), 9):
		var at: Vector3 = (cells[_dice.randi() % cells.size()] as BurnSkin.Cell).where()
		if i < 3:
			_puff(at, Vector3(_dice.randfn(0.0, 0.1), 0.5, _dice.randfn(0.0, 0.1)), 1.2, clampf(skin.step * 1.2, 0.04, 0.14), 0.62, Color.WHITE, 0.3, true, false)
		else:
			_puff(at, Vector3(_dice.randfn(0.0, 0.25), 0.5 + 0.5 * _dice.randf(), _dice.randfn(0.0, 0.25)), 1.6, 0.007, 0.0, Color.WHITE, 0.3, false, false)


# --- light, glow and crackle ---

# The few lamps go to the fires that light the most of what is seen, and stay with them.
func _choose_lamps() -> void:
	var least: Lamp = null
	var idle: Lamp = null
	for i in _lamps.size() - 1:
		var lamp := _lamps[i]
		if lamp.heap and lamp.heap.bright <= 0.0:
			lamp.heap.lamp = null
			lamp.heap = _heir(lamp.heap.place, &"lamp")   # it was carried into the next box
			if lamp.heap:
				lamp.heap.lamp = lamp
		if lamp.heap == null:
			idle = lamp if lamp.energy < 0.05 else idle
		elif least == null or _lights(lamp.heap) < _lights(least.heap):
			least = lamp
	var best: Heap = null
	for heap: Heap in _heaps.values():
		if heap.bright > 0.15 and heap.lamp == null and (best == null or _lights(heap) > _lights(best)):
			best = heap
	if best and idle:
		idle.heap = best
		best.lamp = idle
		idle.light.position = _shines_from(best)
	elif best and least and _lights(best) > _lights(least.heap) * 1.6:
		least.heap.lamp = null
		least.heap = null


# The nearest fire that has none yet.
func _heir(at: Vector3, of: StringName) -> Heap:
	var next: Heap = null
	for heap: Heap in _heaps.values():
		if heap.bright > 0.15 and heap.get(of) == null and at.distance_to(heap.place) < (at.distance_to(next.place) if next else GROUP * 1.5):
			next = heap
	return next


func _lights(heap: Heap) -> float:
	return sqrt(heap.bright) / (4.0 + _eye.distance_to(heap.place))


# Well off what burns and off the walls: close to one it would light a spot of it, and in it nothing.
static func _shines_from(heap: Heap) -> Vector3:
	var at := heap.place + heap.faces * (0.35 + 0.4 * heap.lead.rises) + Vector3.UP * (0.25 + 0.4 * heap.lead.rises)
	if heap.roof == INF:
		return at
	var inside := heap.within.grow(-minf(0.7, heap.within.get_shortest_axis_size() * 0.4))
	return at.clamp(inside.position, inside.end)


func _shine(dt: float) -> void:
	for i in _lamps.size():
		var lamp := _lamps[i]
		if lamp.heap == null and lamp.energy == 0.0:
			continue
		var energy := 0.0
		if lamp.heap and lamp.heap.bright > 0.0:
			var power := lamp.heap.bright
			# The house is painted darker by night, and a lamp only adds its share of that paint.
			energy = clampf(0.6 * pow(power, 0.25), 0.4, 3.6) \
					* (lerpf(0.6 * _lamp_share, 3.0, lamp.heap.dark) if lamp.heap.roof == INF else (1.0 + lamp.heap.dark) * _lamp_share)
			if lamp.heap.roof == INF:   # several beside each other light the same wall: together they must not bleach it
				var beside := 1.0
				for other in _lamps:
					if other != lamp and other.energy > 0.0:
						beside += maxf(0.0, 1.0 - other.light.position.distance_to(lamp.light.position) / CROWD)
				energy /= beside
			lamp.reach = lerpf(lamp.reach, clampf(2.4 * pow(power, 0.28), 2.2, 5.5 if lamp.heap.roof < INF else 26.0), 1.0 - exp(-dt * 3.0))
			if absf(lamp.reach - lamp.light.omni_range) > 0.1:
				lamp.light.omni_range = lamp.reach
				lamp.light.omni_attenuation = lerpf(1.2, 0.7, lamp.reach / 26.0)   # a great fire carries farther
			lamp.light.position = lamp.light.position.lerp(_shines_from(lamp.heap), 1.0 - exp(-dt * 4.0))
		lamp.energy = lerpf(lamp.energy, energy, 1.0 - exp(-dt * (5.0 if i < _lamps.size() - 1 else 9.0)))
		if lamp.energy < 0.01 and energy == 0.0:
			lamp.energy = 0.0
		lamp.light.light_energy = lamp.energy * (1.0 + 0.11 * sin(clock * 11.0 + lamp.beat) + 0.07 * sin(clock * 17.3 + lamp.beat * 3.0))
		lamp.light.visible = lamp.energy > 0.0


# A room is painted in the light of its fire, in steps: each one paints the whole room again.
func _glow() -> void:
	var house: Node = app.get("house") if app else null
	if clock < _glow_due or house == null or house.get("view") == null:
		return
	_glow_due = clock + 0.25
	var burns := {}
	for room: String in _glows:
		burns[room] = 0.0
	for heap: Heap in _heaps.values():
		if heap.roof < INF:
			for room: String in heap.rooms:
				burns[room] = burns.get(room, 0.0) + heap.bright
	for room: String in burns:
		var eighths := roundi(8.0 * burns[room] / (burns[room] + 25.0))
		var change := eighths - int(_glows.get(room, 0))
		var place := house.get_node_or_null(NodePath(room)) as Node3D
		if change == 0 or place == null:
			continue
		if eighths > 0 and (not house.view.drawn.has("room " + room) or absf(change) / 8.0 * GLOW.r * house.glow_share(place) < 0.02):
			continue
		house.set_glow(place, "fire", GLOW * (eighths / 8.0))
		if eighths == 0:
			_glows.erase(room)
		else:
			_glows[room] = eighths
		return


func _choose_voices() -> void:
	var best: Heap = null
	for voice in _voices:
		if voice.heap and voice.heap.loud < LOUD * 0.6:
			voice.heap.voice = null
			voice.heap = _heir(voice.heap.place, &"voice") if voice.heap.loud <= 0.0 else null
			if voice.heap:
				voice.heap.voice = voice
	for heap: Heap in _heaps.values():
		if heap.loud >= LOUD and heap.voice == null and (best == null or _heard(heap) > _heard(best)):
			best = heap
	for voice in _voices:
		if best and voice.heap == null and not voice.player.playing:
			voice.heap = best
			best.voice = voice
			best = null
			voice.player.position = voice.heap.place
			voice.player.volume_db = -50.0
			voice.player.play(_dice.randf() * 3.0)
		if voice.player.playing:
			_crackle(voice)


func _heard(heap: Heap) -> float:
	return sqrt(heap.loud) / (1.0 + _eye.distance_to(heap.place))


# Louder and deeper the more burns there.
func _crackle(voice: Voice) -> void:
	var loud := -50.0
	if voice.heap:
		var size := log(maxf(voice.heap.loud, 1.0) / LOUD)
		loud = clampf(-12.0 + 2.6 * size, -14.0, 4.0)
		voice.player.pitch_scale = clampf(1.12 - 0.07 * size, 0.68, 1.15)
		voice.player.unit_size = 1.4 + 0.35 * maxf(size, 0.0)
		voice.player.max_distance = clampf(10.0 + sqrt(voice.heap.loud), 10.0, 45.0)
		if voice.player.position.distance_to(voice.heap.place) > 0.3:
			voice.player.position = voice.heap.place
	voice.player.volume_db = move_toward(voice.player.volume_db, loud, 4.0)
	if voice.player.volume_db <= -48.0 and voice.heap == null:
		voice.player.stop()


# --- what has burnt ---

# The char of what is nearest comes first. No thing is painted more than twelve times a second.
func _paint() -> void:
	var cooling: Array = blaze.cooling
	for i in mini(cooling.size(), 4):
		_next_cold = _next_cold + 1 if _next_cold + 1 < cooling.size() else 0
		var cell: BurnSkin.Cell = cooling[_next_cold]
		if cell.skin and cell.skin.stands() and cell.skin.stale():
			_met(cell.skin, cell.where())
	for i in 4 if Settings.pc_detail else 2:
		var first: BurnSkin = null
		var near := INF
		for skin: BurnSkin in _things:
			var thing: Thing = _things[skin]
			if clock - thing.painted > 1.0 / 12.0 and skin.stands() and skin.stale() and _eye.distance_squared_to(thing.at) < near:
				near = _eye.distance_squared_to(thing.at)
				first = skin
		if first == null:
			return
		_things[first].painted = clock
		_put_on(first)


# What a room draws in one big mesh lies on no layer itself, and nothing does in a room that is not drawn just
# now. The burnt copy takes that over (BurnSkin._dress) and would never be seen, so such a mesh gets a layer for
# the moment in which its copy is made.
func _put_on(skin: BurnSkin) -> void:
	if skin._map:   # it wears its picture already
		skin.paint()
		return
	var parked := skin._meshes.filter(func(m: MeshInstance3D) -> bool: return m.layers & 0x7ffff == 0)
	var layers := parked.map(func(m: MeshInstance3D) -> int: return m.layers)
	var fresh := parked.map(func(m: MeshInstance3D) -> bool: return not m.has_meta(&"taken_out"))
	for m: MeshInstance3D in parked:
		m.layers = 1
	skin.paint()
	for i in parked.size():
		if not (fresh[i] and parked[i].has_meta(&"taken_out")):   # that one its room draws from now on
			parked[i].layers = layers[i]


# --- what they are made of ---

# Tongues of flame in one mesh, flat as paper: their shader always turns them to the eye. Each is where its
# root is (x, z), how tall and how broad. UV: which shell, and how far up. UV2: the root.
static func tongues(of: Array) -> ArrayMesh:
	var place := PackedVector3Array()
	var normal := PackedVector3Array()
	var uv := PackedVector2Array()
	var root := PackedVector2Array()
	var index := PackedInt32Array()
	for shell in SHELLS.size():
		var s: Vector3 = SHELLS[shell]
		for t: Vector4 in of:
			var first := place.size()
			for k in ROWS:
				var slope := (_outline(mini(k + 1, ROWS - 1)) - _outline(maxi(k - 1, 0))) * Vector2(t.w, t.z)
				slope = Vector2(slope.y, -slope.x).normalized()
				if k == 0 or k == ROWS - 1:
					slope = Vector2(0, -1 if k == 0 else 1)
				var h := lerpf(s.y, s.z, _outline(k).y)
				for way: float in [1.0, -1.0]:
					place.append(Vector3(way * _outline(k).x * s.x * t.w, h * t.z, 0.0))
					normal.append(Vector3(way * slope.x, slope.y, 0.0))
					uv.append(Vector2(shell, h))
					root.append(Vector2(t.x, t.y))
			for k in ROWS - 1:
				var a := first + k * 2
				if k > 0:
					index.append_array([a, a + 1, a + 2])
				if k < ROWS - 2:
					index.append_array([a + 1, a + 3, a + 2])
	return _mesh(place, normal, uv, root, index)


# The drawn curve at one row, smooth between its points.
static func _outline(row: int) -> Vector2:
	var k := row / 2
	var last := CURVE.size() - 1
	var here: Vector2 = CURVE[k]
	return here.cubic_interpolate(CURVE[mini(k + 1, last)], CURVE[maxi(k - 1, 0)], CURVE[mini(k + 2, last)], (row % 2) * 0.5)


# A puff: a few balls, each a dome that its shader turns to the eye, and a disc of ink behind it. UV: 1 for
# the ink, and with UV2 the middle of its ball.
static func puff_mesh(sides: int) -> ArrayMesh:
	var place := PackedVector3Array()
	var normal := PackedVector3Array()
	var uv := PackedVector2Array()
	var middle := PackedVector2Array()
	var index := PackedInt32Array()
	for shell in 2:
		for lobe: Vector4 in LOBES:
			var rings := [0.0, 0.62, 1.0] if shell == 0 else [0.0, 1.0]
			var first := place.size()
			for ring: float in rings:
				for i in sides:
					var way := Vector3(cos(TAU * i / sides) * ring, sin(TAU * i / sides) * ring, sqrt(1.0 - ring * ring) if shell == 0 else 0.0)
					place.append(way * lobe.w)
					normal.append(way if way.length() > 0.5 else Vector3.BACK)
					uv.append(Vector2(shell, lobe.z))
					middle.append(Vector2(lobe.x, lobe.y))
			for ring in rings.size() - 1:
				for i in sides:
					var a := first + ring * sides + i
					var b := first + ring * sides + (i + 1) % sides
					index.append_array([a, a + sides, b + sides])
					if ring > 0:
						index.append_array([a, b + sides, b])
	return _mesh(place, normal, uv, middle, index)


static func spark_mesh() -> ArrayMesh:
	var uv := PackedVector2Array([Vector2(-1, 0), Vector2(1, 0), Vector2(0, 1)])
	return _mesh(PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP]), PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP]), uv, uv, PackedInt32Array([0, 1, 2]))


static func _mesh(place: PackedVector3Array, normal: PackedVector3Array, uv: PackedVector2Array, uv2: PackedVector2Array, index: PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = place
	arrays[Mesh.ARRAY_NORMAL] = normal
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
