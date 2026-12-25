# A piece of cloth: a curtain, a rag. It is real cloth physics (a soft body), so it hangs in folds,
# gives when a thrown thing goes through it, and can be taken by any spot and carried.
#
# Hands push it with three balls each, solid only to cloth (lib/pusher.gd): cloth is a net of
# points, and a hand's own thin shapes go between them. A curtain hangs a little off its wall or
# window, so a hand knocks it back. It is solid to hands just behind (its backing), so the hand
# rests on it and does not go on into the window. And it keeps a hand's balls from pinning it
# against what is behind it, which would squeeze it out past the hand (_keep_off).
#
# Two sorts:
#   "curtain"  hangs by its top edge for good, on rings that slide along its rail: push or pull it
#              aside and it gathers there in folds, one to the room and one to the wall in turn
#              (_hang_by_rings), and stays. It never goes further back than the back of its pattern:
#              what it hangs in front of (a wall, a window).
#   "rag"      is folded over a rail until a hand takes it or something knocks it; from then on it is
#              loose, and lies where it lands. The spec says where the rail is ("rail"), and the rag
#              lies on top of it, a flap behind and the rest in front.
#
# A room spec switches one on by giving a moving part "cloth" (docs/room-spec.md). The part itself is
# only the pattern: the cloth takes its place, size and colour, and the part is hidden.
class_name Cloth
extends Holdable

signal drawn   # a curtain's rings slid along its rail this step: a hand drew it or pushed it aside
signal rehung(sheet: SoftBody3D)

const WEAVE := 0.065         # metres between the points of small cloths/rags.
const WEAVE_CURTAIN := 0.068 # metres for large curtains (<= 1.4 * Hands.PUSH = 0.084 so balls never slip through)
                             # It must stay under 1.4 times the size of a hand's balls (Hands.PUSH = 0.06), or hands slip through
const PLEAT := 0.012         # how far alternate columns stand out, so a hanging cloth shows folds
const SWINGS := 1.5          # seconds a rag swings after the door it hangs on has stopped
const KNOCKED := 0.12        # a rag pushed this far out of place comes off its rail
const NEAR := 0.3            # hands further than this from where it hangs aren't measured point by point
const DRAWN := 400.0         # dots to the metre of the picture drawn on it
const INK := Color(0.08, 0.06, 0.08)
const LINE := 0.006          # metres: its drawn edge and fold lines
const DROPS := 0.3           # seconds a rag falls before it can catch on furniture again
const BEHIND := 0.45         # how much of a rag hangs behind its rail, as a share of what hangs in front
const CLEAR := 0.005         # metres: how far a folded rag stands off its rail, front and back
const LIFT := 0.008          # metres: a loose rag on the floor is drawn this far above its points, clear of what it lies on
const COLLAR_DROP := 0.036   # metres: how far a peg-hung coat's collar and shoulders curve down off the peg
const LIGHTEST := 0.1        # kilograms: a lighter cloth than this flutters about
const BRUSHES := 0.002       # metres a step: a hand moving along the wall faster than this draws the curtain it touches
const SLACK := 0.02          # metres: a curtain's ring slides once the cloth under it hangs this far to one side
const GATHERS := 0.02        # metres: how close together its rings bunch up
const RUBS := 5.0            # how quickly a curtain comes to rest with all its rings bunched up, as "settles" in Matter.KINDS: its
                             # folds rub on each other. Much more, and it falls asleep before its folds hang straight
const HELD := 8.0            # the same while a hand holds it still. Not while its rings slide: the hem would trail far behind the hand
const STANDS := 0.036        # metres a second: a ring slower than this stands still
const LEFT := 5.0            # seconds after the last hand has left a curtain that it is put to sleep (_doze)
const GIVES := 0.04          # metres: how far the bit of cloth in a hand slips there, to hang in its own fold (_in_its_fold)
const BACKSTOP := 0.4        # metres: how thick the block behind a curtain is. Thick, so no point swings through in one step
const HANGS_OFF := 0.05      # metres: how far a curtain hangs in front of what is behind it: its room to be knocked back
const GAP := 0.01            # metres: the room a hand's ball leaves the cloth, between itself and what is behind a curtain.
                             # With a ball's size it must come to more than HANGS_OFF + PLEAT, or a fast hand's ball gets behind the cloth
const CLEARS := 0.006        # metres: the room between what is behind a gathered curtain and the folds that its rings hold (_hang_by_rings)
const IN_WALL := 0.2         # metres: a ball this far behind a curtain is not a hand pressing on it: it is out of the window
const BACKING := 0.1         # metres: how thick the slab behind a curtain that stops hands is

var soft: SoftBody3D
var rag := false
var linen: Node
var loose := false           # a rag that has come off
var _corner: Vector3         # top corner of the sheet, in the world
var _across: Vector3         # along its top edge, the full width
var _down: Vector3           # down its side, the full drop
var _out: Vector3            # the way it faces
var _sash: Holdable
var _weather: Node
var _draft := false
var _air_time := 0.0
var _air_step := 0.0
var _columns := 2
var _rows := 2
var _paint: ShaderMaterial
var _burns := PackedVector4Array()   # centre on the pattern in metres, radius and heat
var _next_burn := 0
var _colour := Color.WHITE
var _pattern: MeshInstance3D
var _point := -1             # the point a hand holds
var _in_hand: Vector3        # where that point was taken, in the hand's own frame
var _hand_at: Vector3        # and where that is now, in the world
var _foot := 0               # a point on the bottom edge, to notice a rag being knocked
var _flap := 0               # rows of a rag that hang behind its rail
var _fold := 0.03            # metres: how far apart the two sides of a folded rag hang
var _total := 2              # all its rows: for a rag, the flap, the two on the rail, and the front
var _pins: Array[int] = []   # the points it hangs by
var _on: Node3D              # the moving part it hangs on, or null: the room
var _on_part := []           # where each pin is on that part, in the part's frame
var _on_was: Transform3D     # where that part was last step
var _swung := 0.0            # seconds since that part last moved: a rag swinging on an opening door has not been knocked
var _foot_rest: Vector3
var _wall: Vector3           # a point on the back of the pattern: a curtain goes no further back
var _pushed := {}            # a hand's ball near a curtain, by id -> where it was last step
var _rings: Array[float] = []   # how far along the rail each of a curtain's pins is, metres
var _slid := false           # a ring has moved this step
var _went := 0.0             # and how far a hand slid one, metres
var _settles := 0.0          # RUBS, HELD, or 0 while its rings slide: what its damping was last set for (_rub)
var _still := 0.0            # seconds since a hand or a draft last moved a curtain, or -INF: it was put to sleep since
var _foot_was: Vector3       # where its foot was when that was last looked at
var _spared: Array[Pusher] = []   # the balls of a hand that has a curtain, or has just let go of it: it does not feel them (_spare)
var _folds := PackedFloat32Array()   # metres: how far to the room (+) or to the wall (-) each ring's fold stands out
var _rehang := Vector3.INF    # a coat can be returned by putting its collar over the peg
var _shirt := false
var _garment := false
var _backing: CollisionShape3D   # what stops a hand behind a curtain: as wide as the curtain is drawn
var _dirty := false
var _loose_age := 0.0
var _settle_check := 0.0
var _settle_pts: Array[Vector3] = []
var _sleeping_loose := false
var _cached_pts := PackedVector3Array()
var _frame_pts := PackedVector3Array()
var _frame_pts_tick := -1
var _frame_pts_phys := -1
static var _pushers_tick := -1
static var _pushers_tree_id := 0
static var _pusher_pts := PackedVector3Array()
var _sheet_mid := Vector3.ZERO
var _sheet_half := 0.0
var _asleep_mid := Vector3.ZERO   # a loose rag asleep: the middle of its points,
var _asleep_reach := 0.0          # and how far the furthest of them is from it (far_from)
var _draw: Callable               # the soft body's own update of its mesh, called only when it may have moved (_draw_if_moved)
var _drawn_asleep := false        # it was asleep when its mesh was last updated


func can_latch() -> bool:
	return rag   # loose rags, coats and towels latch on grip; curtains on a fixed rail let go when the hand opens


# `on` is the part it hangs on, when that part moves (a rag on an oven door's bar): its pins go along.
# `rail` is the bar a rag is folded over, in the world. None: it is folded where the pattern's top is.
# `look` "coat" draws a coat on a rag's front: a collar, a row of buttons, sleeves and pockets.
static func make(pattern: MeshInstance3D, sort: String, on: Node3D = null, rail := AABB(), look := "") -> Cloth:
	var cloth := Cloth.new()
	cloth._on = on
	cloth.rag = sort == "rag"
	cloth._shirt = look == "shirt"
	cloth._garment = cloth.rag and (look == "coat" or cloth._shirt)
	cloth._pattern = pattern
	# The pattern is a thin upright sheet: its thin side is the way it faces, its height is the drop.
	var box := pattern.global_transform * pattern.mesh.get_aabb()
	var thin := Vector3(box.size.x, INF, box.size.z).min_axis_index()
	var wide := 2 if thin == 0 else 0
	cloth._out[thin] = 1.0
	var prop := pattern.get_parent() as MeshInstance3D   # it faces away from what it hangs on
	# A curtain faces into its room, toward the middle of the floor: behind a deep pelmet (the living
	# room's bay) its middle is behind the prop's, so the prop alone can't say which way is out.
	var floor := prop.get_parent().find_child("floor*", false, false) as MeshInstance3D if prop and prop.get_parent() else null
	var away_from := prop.global_transform * prop.mesh.get_aabb().get_center() if prop else Vector3.ZERO
	if floor and not cloth.rag:
		away_from = 2.0 * box.get_center() - floor.global_transform * floor.mesh.get_aabb().get_center()
	if prop and (box.get_center() - away_from)[thin] < 0.0:
		cloth._out[thin] = -1.0
	cloth._across[wide] = box.size[wide]
	cloth._down = Vector3(0, -box.size.y, 0)
	cloth._corner = Vector3(box.position.x, box.end.y, box.position.z) + cloth._out * box.size[thin] / 2.0
	cloth._wall = box.get_center() - cloth._out * box.size[thin] / 2.0
	if not cloth.rag:
		cloth._corner[thin] = cloth._wall[thin] + cloth._out[thin] * HANGS_OFF
	if cloth.rag:   # folded over its rail: it lies on the rail's top and hangs just clear of its front and back
		var over := rail if rail.has_volume() else box
		var clear := 0.001 if cloth._garment else CLEAR
		cloth._fold = over.size[thin] + 2.0 * clear
		cloth._corner.y = over.end.y + (0.001 if cloth._garment else 0.0)
		cloth._corner[thin] = over.get_center()[thin] + cloth._out[thin] * cloth._fold / 2.0
		cloth._down.y = box.position.y - cloth._corner.y   # its hem stays where the pattern's is
	var weave := WEAVE_CURTAIN if (not cloth.rag and box.size[wide] * (-cloth._down.y) > 0.5) else WEAVE
	cloth._columns = maxi(2, roundi(box.size[wide] / weave)) + 1
	if cloth._garment and cloth._columns % 2 == 0:
		cloth._columns += 1   # a column dead-centre on the peg, so the collar hooks straight over it
	cloth._rows = maxi(2, roundi(-cloth._down.y / weave)) + 1
	cloth._paint = ShaderMaterial.new()
	cloth._paint.shader = load("res://shaders/cloth.gdshader")
	cloth._flap = (1 if cloth._garment else maxi(1, roundi((cloth._rows - 1) * BEHIND))) if cloth.rag else 0
	cloth._total = cloth._rows + (cloth._flap + 1 if cloth.rag else 0)
	var drop := -cloth._down.y * (cloth._total - 1.0) / (cloth._rows - 1.0)   # the whole sheet, both sides of the rail
	cloth._paint.set_shader_parameter("tint", Color.WHITE)
	cloth._paint.set_shader_parameter("lift", 0.0 if cloth.rag else LIFT)
	if look == "corn":
		# The print travels with the cloth UVs as the rings gather. Both
		# panels share one mipmapped picture, including its hem and folds.
		cloth._paint.set_shader_parameter("picture", preload("res://textures/corn.svg"))
	else:
		cloth._colour = Matter.colour_of(pattern)
		var picture := _drawing(cloth._colour, Vector2(box.size[wide], drop), 0 if cloth.rag else roundi(box.size[wide] / 0.08))   # no fold strokes on a rag: one would run over the rail and look like a slit
		if (look == "coat" or cloth._shirt) and cloth.rag:   # the front starts just past the rail
			_coat(picture, cloth._colour, (cloth._flap + 1.0) / (cloth._total - 1.0), cloth._shirt)
			if rail.has_volume():
				cloth._rehang = rail.get_center()
		picture.generate_mipmaps()
		cloth._paint.set_shader_parameter("picture", ImageTexture.create_from_image(picture))
	pattern.visible = false
	if not cloth.rag:   # a window has no wall in it, and a swinging cloth's points go through a thin one: a thick block, felt only by cloth
		var stop := StaticBody3D.new()
		stop.collision_layer = Layers.PUSHERS
		stop.collision_mask = 0
		var block := CollisionShape3D.new()
		block.shape = BoxShape3D.new()
		block.shape.size = (cloth._across.abs() + Vector3(0, box.size.y, 0) + cloth._out.abs() * BACKSTOP) + Vector3.ONE * 0.2 - cloth._out.abs() * 0.2
		stop.add_child(block)
		pattern.add_child(stop)
		stop.global_transform = Transform3D(Basis.IDENTITY, box.get_center() - cloth._out * (box.size[thin] + BACKSTOP) / 2.0)
		var back := StaticBody3D.new()   # and a slab that stops hands, or one would go on into the window and leave the cloth behind
		back.set_meta("prop", pattern)
		back.collision_layer = Layers.HAND_WORLD
		back.collision_mask = 0
		cloth._backing = CollisionShape3D.new()
		cloth._backing.shape = BoxShape3D.new()
		back.add_child(cloth._backing)
		pattern.add_child(back)
		back.global_transform = Transform3D.IDENTITY
	pattern.add_child(cloth)   # last: in the tree it hangs itself at once, and puts its backing in place
	return cloth


# The cartoon look, drawn on the cloth so it bends with it: an inked edge all round, and a few strokes
# down it for folds.
static func _drawing(colour: Color, size: Vector2, folds: int) -> Image:
	var picture := Image.create_empty(maxi(8, int(size.x * DRAWN)), maxi(8, int(size.y * DRAWN)), true, Image.FORMAT_RGB8)
	picture.fill(colour)
	var line := maxi(2, int(LINE * DRAWN))
	var w := picture.get_width()
	var h := picture.get_height()
	for edge: Rect2i in [Rect2i(0, 0, w, line), Rect2i(0, h - line, w, line), Rect2i(0, 0, line, h), Rect2i(w - line, 0, line, h)]:
		picture.fill_rect(edge, INK)
	for fold in folds:   # each a different length, the same every time
		var top := 0.05 + 0.12 * ((fold * 37) % 5) / 5.0
		var bottom := 0.45 + 0.45 * ((fold * 53) % 7) / 7.0
		picture.fill_rect(Rect2i(int(w * (fold + 0.5) / folds), int(h * top), line, int(h * (bottom - top))), INK)
	return picture


# A coat, drawn on the part of a rag that hangs in front of its rail (from `front`, a share of the
# picture's height, to its foot): a collar turned down over the rail, lapels in a V, a row of buttons
# down the middle, a sleeve hanging at each side and two pockets. Places are shares of the front.
static func _coat(picture: Image, colour: Color, front: float, shirt := false) -> void:
	var w := picture.get_width()
	var h := picture.get_height()
	var line := maxi(2, int(LINE * DRAWN))
	var at := func(u: float, t: float) -> Vector2i: return Vector2i(int(u * (w - line)), int((front + t * (1.0 - front)) * (h - line)))
	var stroke := func(from: Vector2, to: Vector2) -> void:
		var a: Vector2i = at.call(from.x, from.y)
		var b: Vector2i = at.call(to.x, to.y)
		var steps := maxi(1, maxi(absi(b.x - a.x), absi(b.y - a.y)))
		for s in steps + 1:
			var p := Vector2(a).lerp(Vector2(b), float(s) / steps)
			picture.fill_rect(Rect2i(int(p.x), int(p.y), line, line), INK)
	var shade := colour.darkened(0.3)
	var top: Vector2i = at.call(0.0, 0.0)
	var band: Vector2i = at.call(1.0, 0.1)
	picture.fill_rect(Rect2i(top.x, top.y, band.x - top.x + line, band.y - top.y), shade)   # the collar
	var v: Vector2i = at.call(0.5, 0.34)
	for y in range(band.y, v.y):   # the opening between the lapels, in the collar's shade
		var half := int((v.y - y) / float(v.y - top.y) * (at.call(0.72, 0.0).x - v.x))
		picture.fill_rect(Rect2i(v.x - half, y, 2 * half + line, 1), shade)
	var cuff := 0.29 if shirt else 0.9
	for edge: Array in [[Vector2(0, 0), Vector2(1, 0)], [Vector2(0, 0.1), Vector2(0.35, 0.1)], [Vector2(0.65, 0.1), Vector2(1, 0.1)],
			[Vector2(0.28, 0), Vector2(0.5, 0.34)], [Vector2(0.72, 0), Vector2(0.5, 0.34)],
			[Vector2(0.5, 0.34), Vector2(0.5, 1)], [Vector2(0.17, 0.14), Vector2(0.17, cuff)], [Vector2(0.83, 0.14), Vector2(0.83, cuff)],
			[Vector2(0, cuff), Vector2(0.17, cuff)], [Vector2(0.83, cuff), Vector2(1, cuff)],
			[Vector2(0.24, 0.66), Vector2(0.42, 0.66)], [Vector2(0.58, 0.66), Vector2(0.76, 0.66)]]:
		stroke.call(edge[0], edge[1])
	var button := maxi(4, int(0.022 * DRAWN))
	for t in [0.42, 0.6, 0.78]:
		var c: Vector2i = at.call(0.56, t)
		picture.fill_rect(Rect2i(c.x, c.y - button / 2, button, button), INK)


func dampness() -> float:
	return linen.dampness() if linen else 0.0


func dampen(litres: float) -> float:
	return linen.absorb(litres) if linen else 0.0


# A mark belongs to the woven pattern. Find where the hit lies between
# neighbouring points of the current fold so it follows a loose rag too.
func scorch(at: Vector3, radius: float, dose: float) -> void:
	if dampness() > 0.05 or dose <= 0.0:
		return
	var span := Vector2(_across.length(), _down.length() * (_total - 1) / (_rows - 1))
	var pts := _points()
	var i := _nearest(at)
	var column := i % _columns
	var row := i / _columns
	var across := 1 if column == 0 or (column < _columns - 1 and at.distance_squared_to(pts[i + 1]) < at.distance_squared_to(pts[i - 1])) else -1
	var down := _columns if row == 0 or (row < _total - 1 and at.distance_squared_to(pts[i + _columns]) < at.distance_squared_to(pts[i - _columns])) else -_columns
	var right := (pts[i + across] - pts[i]) * across
	var below := (pts[i + down] - pts[i]) * signi(down)
	var d := at - pts[i]
	var x := column + clampf(d.dot(right) / maxf(0.000001, right.length_squared()), -1.0, 1.0)
	var y := row + clampf(d.dot(below) / maxf(0.000001, below.length_squared()), -1.0, 1.0)
	var centre := Vector2(x / (_columns - 1), y / (_total - 1)).clamp(Vector2.ZERO, Vector2.ONE) * span
	if _burns.is_empty():
		_burns.resize(4)
		_paint.set_shader_parameter(&"cloth_size", span)
	var slot := -1
	for k in _burns.size():
		var b := _burns[k]
		if b.z > 0.0 and centre.distance_to(Vector2(b.x, b.y)) < maxf(0.014, minf(b.z, radius) * 0.55):
			slot = k
			break
	if slot < 0:
		slot = _next_burn
		_next_burn = (slot + 1) % _burns.size()
		_burns[slot] = Vector4(centre.x, centre.y, 0, 0)
	var mark := _burns[slot]
	if mark.w >= 1.0 and mark.z >= radius:
		return
	mark.z = maxf(mark.z, minf(radius, maxf(mark.z, radius * 0.38) + dose * radius))
	mark.w = minf(1.0, mark.w + dose)
	_burns[slot] = mark
	_paint.set_shader_parameter(&"burns", _burns)


func clear_scorch() -> void:
	if not _burns.is_empty():
		_burns.clear()
		_next_burn = 0
		_paint.set_shader_parameter(&"cloth_size", Vector2.ZERO)


func _ready() -> void:
	if rag:
		Water.register_wiper(self)
	part = _pattern
	within = 0.07
	locks_hand = false   # the cloth comes with the hand, not the hand with the cloth
	priority = 1         # a hand on a rag takes the rag, not the door it hangs on
	taken.connect(_on_taken)
	released.connect(_on_released)
	hit.connect(func(_by: Node3D, _at: Vector3, _speed: float): _wake_loose())
	_hang()


# Make the cloth afresh, hanging where the pattern was.
func _hang() -> void:
	if soft:
		soft.queue_free()
	_point = -1
	_spared.clear()
	loose = false
	_dirty = false
	_loose_age = 0.0
	_settle_check = 0.0
	_settle_pts.clear()
	_sleeping_loose = false
	_cached_pts.clear()
	_frame_pts_tick = -1
	_frame_pts_phys = -1
	_sheet_mid = _corner + (_across + _down) * 0.5
	_sheet_half = (_across.length() + _down.length()) * 0.5
	if rag:
		_paint.set_shader_parameter("lift", 0.0)
	# A curtain hangs from its top row. A rag is folded over its rail: a flap behind, the rest in front,
	# held by a row on each side of the rail's top (hung from one row, the two halves would hang as one
	# sheet). Rows run from the flap's hem up to the rail, across it, and down the front. A garment on a
	# narrow wall peg hooks its collar over the peg shaft behind the peg's knob, with its shoulders
	# sloping downward and back toward the wall on either side rather than hovering as a flat bar.
	var rows := _total
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in rows:
		var behind := rag and row <= _flap
		var below := float(_flap - row if behind else row - (_flap + 1 if rag else 0))   # rows below the rail
		var t := below / (_rows - 1.0)
		var width := lerpf(1.0, 0.66, smoothstep(0.27, 0.45, t)) if _shirt else 1.0
		if _garment:
			var shoulder_arc := sin(clampf(t / 0.26, 0.0, 1.0) * PI * 0.5)
			var shoulder_taper := 0.28 if behind else lerpf(0.28, 1.0, shoulder_arc)
			width = shoulder_taper * (width if not behind else 1.0)
		for column in _columns:
			var u := column / (_columns - 1.0)
			var d := absf(u - 0.5) * 2.0
			var pleat := _out * (PLEAT if column % 2 == 0 else -PLEAT) * minf(below, 1.0)
			if rag:   # a rag's folds stand out from its rail on both sides, never into it
				pleat = _out * (PLEAT if column % 2 == 0 else 0.0) * minf(below, 1.0) * (-1.0 if behind else 1.0)
			st.set_normal(_out)
			st.set_uv(Vector2(u, row / (rows - 1.0)))
			var across := _across * u
			if _shirt or _garment:
				across = _across * 0.5 + (across - _across * 0.5) * width
			var pos := _corner + across + _down * t + pleat - (_out * _fold if behind else Vector3.ZERO)
			if _garment:
				var span_ratio := absf(across.length() - _across.length() * 0.5) if false else (across - _across * 0.5).length() / maxf(_across.length() * 0.5, 0.001)
				var peg_clear := smoothstep(0.10, 0.28, maxf(span_ratio, (below - 1.4) * 0.22))
				var gar_pleat := Vector3.ZERO if behind else pleat * 0.65 * peg_clear
				var slope := COLLAR_DROP * (d * d if behind or t < 0.001 else lerpf(d * d, span_ratio * 0.35, minf(t * 3.0, 1.0)))
				var recess := -_out * (0.028 * smoothstep(0.12, 0.85, span_ratio))
				var drop_vec := _down * t
				if behind:
					var tab := (0.028 * (1.0 - smoothstep(0.15, 0.65, d)) + 0.004) * below
					drop_vec = Vector3(0.0, -tab, 0.0)
				var back_fold := _fold * lerpf(1.0, 0.20, smoothstep(0.20, 0.75, d)) if behind else 0.0
				pos = _corner + across + drop_vec + Vector3(0.0, -slope, 0.0) + recess + gar_pleat - _out * back_fold
			st.add_vertex(pos)
	for row in rows - 1:
		for column in _columns - 1:
			var i := row * _columns + column
			for corner in [i, i + 1, i + _columns, i + 1, i + _columns + 1, i + _columns]:
				st.add_index(corner)
	soft = SoftBody3D.new()
	soft.name = "Cloth " + _pattern.name
	soft.mesh = st.commit()
	soft.material_override = _paint
	# Mirrors cannot read the cloth shader's picture. Keep its base colour when rehanging it too.
	soft.set_meta("reflection_colour", _colour)
	soft.top_level = true   # its points live in the world, wherever the prop it belongs to stands
	soft.collision_layer = Layers.CLOTH_SOUND
	# A hand's balls and thrown things push it from either side, and it stops at the block behind it
	# (both PUSHERS). A curtain already has its own BoxShape3D backstop on PUSHERS, so it skips room
	# wall trimeshes (WORLD). A rag, once off its rail, lies on the floor/walls (WORLD) and furniture
	# boxes (FURNITURE), skipping dense double-sided HAND_WORLD trimeshes.
	soft.collision_mask = Layers.PUSHERS | Layers.ITEMS
	var kind: Dictionary = Matter.KINDS.cloth   # how all cloth hangs is one line there
	soft.total_mass = maxf(_across.length() * _down.length() * rows / _rows * kind.sheet, LIGHTEST)
	soft.linear_stiffness = kind.stiff
	soft.damping_coefficient = kind.settles
	soft.drag_coefficient = kind.drag
	soft.simulation_precision = 5
	soft.set_meta("holdable", self)
	_pattern.get_parent().add_child(soft)
	soft.global_transform = Transform3D.IDENTITY
	_take_draw()
	_pins.clear()
	var pin_rows: Array = [_flap, _flap + 1]   # a rag's on its rail, a curtain's top edge and the row that folds it (_hang_by_rings)
	if _garment:
		for extra in range(2, mini(5, _rows)):
			pin_rows.append(_flap + extra)
	for pinned_row in pin_rows:
		for column in _columns:
			if _garment and pinned_row > _flap + 1 and column > 1 and column < _columns - 2:
				continue   # only the outer shoulder curve stays shaped; the chest and body sway freely
			_pins.append(pinned_row * _columns + column)
			soft.set_point_pinned(_pins.back(), true)
	_rings.assign(range(_columns).map(func(column: int) -> float: return _across.length() * column / (_columns - 1.0)))
	_folds.resize(_columns)
	_back()
	_on_part = _pins.map(func(pin): return _on.global_transform.affine_inverse() * soft.get_point_transform(pin)) if _on else []
	_foot = (rows - 1) * _columns + _columns / 2
	_foot_rest = soft.get_point_transform(_foot) - soft.get_point_transform(_pins[0])   # measured from a pin: what it hangs on may move (an oven door)
	rehung.emit(soft)


func tidy() -> void:
	clear_scorch()
	if linen:
		linen.tidy()
	if _on:   # what it hangs on goes back first, or the rag would be hung where a shut door isn't
		for other: Holdable in _on.find_children("*", "Holdable", false, false):
			other.tidy()
	var carrier_stays := _on == null or _pins.is_empty() or not is_instance_valid(soft) or soft.get_point_transform(_pins[0]).distance_to(_on.global_transform * _on_part[0]) < 0.004
	if not _dirty and not loose and _point < 0 and is_instance_valid(soft) and carrier_stays and out_of_place() < 0.06:
		return
	_hang()


# Where its points are now: asked of the physics once a frame (and once a physics step), and shared by
# everything that measures to the cloth. A loose rag asleep keeps them (_sleep_loose).
func _points() -> PackedVector3Array:
	var n := _columns * _total
	if _sleeping_loose and _cached_pts.size() == n:
		return _cached_pts
	var proc_t := Engine.get_process_frames()
	var phys_t := Engine.get_physics_frames()
	if _frame_pts_tick != proc_t or _frame_pts_phys != phys_t or _frame_pts.size() != n:
		_frame_pts_tick = proc_t
		_frame_pts_phys = phys_t
		_frame_pts.resize(n)
		for k in n:
			_frame_pts[k] = soft.get_point_transform(k)
	return _frame_pts


func _pt(i: int) -> Vector3:
	return _points()[i]


func reach(point: Vector3) -> float:
	if not loose:
		var off := _off_sheet(point)
		if off > NEAR:   # cheap first
			return off
	return point.distance_to(_pt(_nearest(point)))


# What reach() gives for each of a hand's reach points, the least of them (Holdable.reach_from), but in
# one pass over the cloth's points for all the reach points near it, not one pass each: a shower curtain
# has 600 points. The same nearest point for each, the first of any tied, so the same answer.
func reach_from(points: Array) -> float:
	if measure.is_valid() or points.size() > 4:
		return super(points)
	var nearest := INF
	var near := []   # the reach points measured point by point: within NEAR of where it hangs, or all of them for a loose rag
	for p: Vector3 in points:
		if not loose:
			var off := _off_sheet(p)
			if off > NEAR:
				nearest = minf(nearest, off)
				continue
		near.append(p)
	if not near.is_empty():
		var pts := _points()
		var last := near.size() - 1   # fewer than four: the last stands in for the rest, which changes nothing
		var a: Vector3 = near[0]
		var b: Vector3 = near[mini(1, last)]
		var c: Vector3 = near[mini(2, last)]
		var e: Vector3 = near[mini(3, last)]
		var ia := _columns
		var ib := _columns
		var ic := _columns
		var ie := _columns
		var da := INF
		var db := INF
		var dc := INF
		var de := INF
		for i in range(0 if rag else _columns, pts.size()):   # as _nearest: a curtain's top edge stays on its rail
			var q := pts[i]
			var d := a.distance_squared_to(q)
			if d < da:
				da = d
				ia = i
			d = b.distance_squared_to(q)
			if d < db:
				db = d
				ib = i
			d = c.distance_squared_to(q)
			if d < dc:
				dc = d
				ic = i
			d = e.distance_squared_to(q)
			if d < de:
				de = d
				ie = i
		nearest = minf(nearest, minf(minf(a.distance_to(pts[ia]), b.distance_to(pts[ib])), minf(c.distance_to(pts[ic]), e.distance_to(pts[ie]))))
	return nearest


# A rag can be carried anywhere; a curtain stays on its rail (Holdable.roams).
func roams() -> bool:
	return rag


func seen() -> Node3D:   # made afresh when tidied: RoomView picks up the new one (it has this as its "holdable")
	return soft


# The middle of the cloth. Its points live in the world, so its node's place says nothing.
func where() -> Vector3:
	return _pt((_total / 2) * _columns + _columns / 2) if is_instance_valid(soft) else _corner


func can_take(_hand: XRController3D) -> bool:   # also out of the other hand
	return true


# The Grabber's quick first test (Holdable.far_from). A hanging cloth is measured to the sheet it
# hangs in while a point is further than NEAR from it, so a ball round that sheet will do. Off its
# rail, a rag could be anywhere: moving, it is always measured. Asleep on the floor its points stay
# where they are, so a ball round them will do (_sleep_loose): five coats lying about cost nothing.
func far_from(point: Vector3, spread: float) -> bool:
	if loose:
		return _sleeping_loose and point.distance_to(_asleep_mid) - _asleep_reach - spread > within
	var middle := _corner + (_across + _down) * 0.5
	return point.distance_to(middle) - (_across.length() + _down.length()) * 0.5 - spread > maxf(within, NEAR)


func _nearest(point: Vector3) -> int:
	var pts := _points()   # fetched once, not asked for each point
	var best := _columns
	var best_distance := INF
	for i in range(0 if rag else _columns, pts.size()):   # a curtain's top edge stays on its rail
		var d := point.distance_squared_to(pts[i])
		if d < best_distance:
			best_distance = d
			best = i
	return best


func _sleep_loose() -> void:
	if not loose or _sleeping_loose or not is_instance_valid(soft):
		return
	var total_pts := _columns * _total
	_cached_pts.resize(total_pts)
	for i in total_pts:
		_cached_pts[i] = soft.get_point_transform(i)
		soft.set_point_pinned(i, true)
	soft.collision_mask = 0
	_sleeping_loose = true
	var box := AABB(_cached_pts[0], Vector3.ZERO)   # a ball round where it lies, for far_from
	for p: Vector3 in _cached_pts:
		box = box.expand(p)
	_asleep_mid = box.get_center()
	_asleep_reach = 0.0
	for p: Vector3 in _cached_pts:
		_asleep_reach = maxf(_asleep_reach, p.distance_to(_asleep_mid))
	_asleep_reach += 0.001   # and a hair more, for rounding


func _wake_loose() -> void:
	_loose_age = 0.0
	_settle_check = 0.0
	_settle_pts.clear()
	if not _sleeping_loose or not is_instance_valid(soft):
		return
	_sleeping_loose = false
	_frame_pts_tick = -1
	var total_pts := _columns * _total
	if loose:
		for i in total_pts:
			soft.set_point_pinned(i, false)
		soft.collision_mask = Layers.PUSHERS | Layers.ITEMS | Layers.WORLD | Layers.FURNITURE
	else:
		var pin_set := {}
		for p in _pins:
			pin_set[p] = true
		for i in total_pts:
			if not pin_set.has(i):
				soft.set_point_pinned(i, false)
		soft.collision_mask = Layers.PUSHERS | Layers.ITEMS


func _on_taken(c: XRController3D) -> void:
	_dirty = true
	_wake_loose()
	_let_go()   # taken out of the other hand
	if rag:
		_come_off()
		if is_instance_valid(soft):
			soft.collision_mask &= ~Layers.PUSHERS
	else:
		_spare(Hands.collision_hand(c))
	_point = _nearest(c.global_position)
	if not rag and _point < 2 * _columns:   # the rings hold that row (_hang_by_rings): a hand gets the cloth under it
		_point += _columns
	_hand_at = _pt(_point)
	_in_hand = c.global_transform.affine_inverse() * _hand_at
	soft.set_point_pinned(_point, true)


func _on_released(_c: XRController3D) -> void:
	_loose_age = 0.0
	_settle_check = 0.0
	_settle_pts.clear()
	if loose and _point >= 0 and _rehang != Vector3.INF:
		var collar := (_flap + 1) * _columns + floori(_columns * 0.5)
		if _pt(collar).distance_to(_rehang) < 0.11:
			_hang()
			return
	_let_go()


func _let_go() -> void:
	if _point >= 0:
		soft.set_point_pinned(_point, false)
	_point = -1


# A rag leaves its rail, and from now on lies on the floor and the furniture.
func _come_off() -> void:
	if loose:
		return
	loose = true
	_dirty = true
	_loose_age = 0.0
	_settle_check = 0.0
	_settle_pts.clear()
	_paint.set_shader_parameter("lift", LIFT)
	soft.collision_mask |= Layers.WORLD   # the floor and the walls
	for pin in _pins:
		soft.set_point_pinned(pin, false)
	# It hung through its rail, and would catch on it: it drops clear first, then rests on furniture boxes.
	var falling_ref: WeakRef = weakref(soft) as WeakRef
	get_tree().create_timer(DROPS).timeout.connect(func():
		var f: SoftBody3D = falling_ref.get_ref() as SoftBody3D
		if f != null and is_instance_valid(f):
			f.collision_mask |= Layers.FURNITURE)


func _pusher_positions() -> PackedVector3Array:
	var tree := get_tree()
	var phys_t := Engine.get_physics_frames()
	var tid := tree.get_instance_id()
	if _pushers_tick != phys_t or _pushers_tree_id != tid or _pusher_pts.size() != tree.get_node_count_in_group(Hands.PUSHERS):
		_pushers_tick = phys_t
		_pushers_tree_id = tid
		var nodes := tree.get_nodes_in_group(Hands.PUSHERS)
		_pusher_pts.resize(nodes.size())
		for i in nodes.size():
			_pusher_pts[i] = (nodes[i] as Node3D).global_position
	return _pusher_pts


func _any_pusher_near(margin := 0.0) -> bool:
	var reach := _sheet_half + NEAR + margin
	var reach_sq := reach * reach
	for p: Vector3 in _pusher_positions():
		if _on == null and p.distance_squared_to(_sheet_mid) > reach_sq:
			continue
		if _off_sheet(p) <= NEAR + margin:
			return true
	return false


# Pair a curtain with the nearest opening on its wall once. A bay can
# have three lights, and the bedroom has curtains on two different walls.
func find_window(house: House, weather: Node) -> void:
	if "shower" in part.name:
		return
	var closest := INF
	for sash: Holdable in house.openable_windows:
		if not house.get_node(NodePath(sash.room)).is_ancestor_of(part):
			continue
		for pane: MeshInstance3D in sash.panes:
			var delta := _sheet_mid - pane.global_position
			if _out.dot(pane.global_basis.z) > -.55 or absf(_out.dot(delta)) > .85:
				continue
			if absf(delta.dot(pane.global_basis.x)) > (pane.mesh.size.x + _across.length())*.5 + .48:
				continue
			if delta.length_squared() < closest:
				closest = delta.length_squared()
				_sash = sash
	if _sash:
		_weather = weather
		_air_time = _sheet_mid.x * 2.9 + _sheet_mid.z * 1.7
		_sash.opening_changed.connect(_vent)
		_vent()


func _vent() -> void:
	_draft = _sash.vent_fraction() > 0.0
	_air_step = 0.0


func _billow(dt: float) -> void:
	_air_step += dt
	if _air_step < 1.0/30.0:
		return
	var step := minf(_air_step, .05)
	_air_step = 0.0
	_air_time += step
	var air := Vector3(_weather.wind.x, 0, _weather.wind.y)
	var incoming := clampf(air.dot(_out), 0.0, 10.0)
	var side := _across.normalized()
	var crosswind := clampf(air.dot(side), -4.0, 4.0)
	var open: float = _sash.vent_fraction()
	# Even a still day has a small draft at an open sash. In a storm the
	# windward hem rises further and the crosswind catches the leading fold.
	var flutter := .72 + .25*sin(3.6*_air_time) + .14*sin(6.1*_air_time)
	var pressure := (.86 + .45*incoming + .12*absf(crosswind)) * flutter
	var push := _out*pressure + side*(.22*crosswind + .15*sin(4.4*_air_time))
	var impulse := push * (open * soft.total_mass * step / 3.0)
	var row := (_total - maxi(1, _total/5)) * _columns
	var rid := soft.get_physics_rid()
	for j in 3:
		var vertex := row + j*(_columns-1)/2
		if vertex != _point:
			PhysicsServer3D.soft_body_apply_point_impulse(rid, vertex, impulse * (1.0 + .32*sin(5.0*_air_time+j*2.1)))


func _physics_process(_dt: float) -> void:
	if _sleeping_loose:
		return
	if _draft and soft.can_process():
		_billow(_dt)
		_still = 0.0
	if _point >= 0 and holder:   # the held point goes where the hand goes; the rest of the cloth follows it
		_hand_at = holder.global_transform * _in_hand
		PhysicsServer3D.soft_body_move_point(soft.get_physics_rid(), _point, _hand_at if rag else _in_its_fold(_hand_at))
	elif loose and is_instance_valid(soft) and _point < 0:
		_loose_age += _dt
		if rag and _loose_age >= DROPS and (soft.collision_mask & Layers.PUSHERS) == 0:
			soft.collision_mask |= Layers.PUSHERS
		_settle_check += _dt
		if _settle_check >= 0.22:
			_settle_check = 0.0
			var total_pts := _columns * _total
			var now_pts: Array[Vector3] = [
				soft.get_point_transform(0),
				soft.get_point_transform(total_pts / 2),
				soft.get_point_transform(maxi(0, total_pts - 1)),
			]
			if _loose_age >= 1.6 and _settle_pts.size() == 3:
				var max_move := maxf(now_pts[0].distance_to(_settle_pts[0]), maxf(now_pts[1].distance_to(_settle_pts[1]), now_pts[2].distance_to(_settle_pts[2])))
				if max_move < 0.004 or _loose_age >= 3.2:
					_sleep_loose()
					return
			_settle_pts = now_pts
	if _on and not loose:   # its pins go with what it hangs on
		var same_xform := _on.global_transform.is_equal_approx(_on_was)
		if same_xform:
			if _swung <= SWINGS + 0.5:
				_swung += _dt
		else:
			_swung = 0.0
			_on_was = _on.global_transform
		# Only while that moves, and one step after it stops. Moving the pins wakes the cloth, so moving
		# them every step kept a rag on a shut oven door simulating for ever. Left alone, it falls asleep
		# like every other cloth and costs nothing.
		if _swung < _dt * 1.5:
			for i in _pins.size():
				PhysicsServer3D.soft_body_move_point(soft.get_physics_rid(), _pins[i], _on.global_transform * _on_part[i])
	if not rag:
		_keep_off()
		_doze(_dt)
	if _point >= 0 and not rag and _on == null:
		_follow()
	if _slid:
		_slid = false
		_dirty = true
		drawn.emit()
		_back()
		_hang_by_rings()
		_rub(_dt)
	elif not rag and _settles != (HELD if _point >= 0 else RUBS):   # its rings stand now, or a hand took it or let go
		_rub(_dt)
	if rag and not loose and (_on == null or _swung > SWINGS):
		var active_check := _point >= 0 or (_on != null and _swung <= SWINGS + 0.5) or _any_pusher_near(0.08)
		if (active_check or ((Engine.get_physics_frames() + get_instance_id()) & 15) == 0) and out_of_place() > KNOCKED:
			_come_off()


# A hand's balls (lib/pusher.gd) near a curtain. They are solid to cloth, and one that pinned cloth
# against the block behind the curtain would squeeze it out past the hand. So a ball is kept far
# enough in front of that block for the cloth to lie between them, however far into the wall or the
# window the hand you see has gone. And a ball that touches the curtain while it moves along the
# wall shoves the rings ahead of it along the rail: a hand run along the wall draws the curtain.
func _keep_off() -> void:
	if holder == null and _point < 0 and not _any_pusher_near(0.08):
		if not _pushed.is_empty():
			_pushed.clear()
		if not _spared.is_empty():
			_feel(_spared.duplicate())
		return
	_still = 0.0
	var holding: Node3D = Hands.collision_hand(holder) if holder else null
	var along := _across.normalized()
	for ball: Pusher in get_tree().get_nodes_in_group(Hands.PUSHERS):
		var id := ball.get_instance_id()
		var now := ball.global_position
		var holds := holding != null and holding.is_ancestor_of(ball.spot)
		if not holds and ball in _spared:   # it let go: is it out of the folds, as they hang now?
			var at := (now - _corner).dot(along)
			var clear := Hands.PUSH + 0.03
			if _off_sheet(now) > NEAR or (now - _corner).dot(_out) > clear or at < _rings[0] - clear or at > _rings[-1] + clear:
				_feel([ball])
		if _off_sheet(now) > NEAR:
			_pushed.erase(id)
			continue
		var depth := (now - _wall).dot(_out)
		if depth > -IN_WALL and depth < Hands.PUSH + GAP:
			now += _out * (Hands.PUSH + GAP - depth)
			ball.global_position = now
		var from: Vector3 = _pushed.get(id, now)
		_pushed[id] = now
		var moved := (now - from).dot(along)
		if _on or holds or (now - _corner).dot(_out) > Hands.PUSH + 0.03:   # the hand that holds it draws it by _follow
			continue
		if absf(moved) > BRUSHES and absf(moved) < NEAR and absf(moved) > absf((now - from).dot(_out)):
			var middle := (now - _corner).dot(along)
			for column in _columns:
				var ahead := (_rings[column] - middle) * signf(moved)
				if ahead > 0.0 and ahead < Hands.PUSH:
					_shove(column, middle + Hands.PUSH * signf(moved))


# A curtain's pins go where its rings went. Where two rings come close, the cloth between them is wider than their gap and has
# to fold. Pinned by its top edge alone, in one line, it found no shape that fits: it pulled at its pins for ever, twitched
# and cut through itself. So the row under the edge is pinned too, and steps out of that line, to the room and to the wall in
# turn, by as much as the cloth between needs. Below it the folds hang straight by their own weight. That row cannot give way
# to a hand, so it goes back toward the wall as far as there is room, and stands out no further than the middle of a hand's
# ball that is pressed on it (_keep_off): any further, and the folds would lie in front of the hand.
func _hang_by_rings() -> void:
	var rid := soft.get_physics_rid()
	var along := _across.normalized()
	var spread := _across.length() / (_columns - 1.0)
	var before := 0.0
	for column in _columns:
		var pair := mini(column, _columns - 2)
		var gap := _rings[pair + 1] - _rings[pair]
		var after := maxf(2.0 * PLEAT, sqrt(maxf(0.0, spread * spread - gap * gap)))   # how far the pair must stand apart, from the room to the wall
		if column == 0:
			before = after
		var deep := (before + after) / 2.0   # evened out between its two pairs
		before = after
		var back := minf(deep - PLEAT, HANGS_OFF - CLEARS)
		_folds[column] = minf(deep - back, Hands.PUSH + GAP - HANGS_OFF) if column % 2 == 0 else -back
		var at := _corner + along * _rings[column]
		PhysicsServer3D.soft_body_move_point(rid, _pins[column], at)
		PhysicsServer3D.soft_body_move_point(rid, _pins[_columns + column], at + _down / (_rows - 1.0) + _out * _folds[column])


# How soon a curtain comes to rest. While its rings slide it swings as freely as ever. Bunched up and standing still, its folds
# rub on each other, and a hand that holds it stops the folds round it sooner still.
func _rub(dt: float) -> void:
	_settles = 0.0 if _went > STANDS * dt else HELD if _point >= 0 else RUBS
	_went = 0.0
	var full := _across.length()
	var bunched := clampf((full - _rings[-1] + _rings[0]) / (full - GATHERS * (_columns - 1)), 0.0, 1.0)
	soft.damping_coefficient = lerpf(Matter.KINDS.cloth.settles, _settles, bunched) if _settles else Matter.KINDS.cloth.settles


# A curtain falls asleep by itself soon after a hand has left it. But at the step rates of PC VR a wide one can go on for ever by a
# millimetre a step. So once its foot hangs still, it is put to sleep.
func _doze(dt: float) -> void:
	_still += dt
	if _still < LEFT:
		return
	var foot := soft.get_point_transform(_foot)
	if foot.distance_to(_foot_was) < 0.005:
		PhysicsServer3D.soft_body_set_state(soft.get_physics_rid(), PhysicsServer3D.BODY_STATE_SLEEPING, true)
		_still = -INF
	else:
		_still = LEFT - 0.5   # it still swings: look again in half a second
	_foot_was = foot


# The hand that holds a curtain has one point of it, and the hand's balls squeezed the cloth between that point and the rings:
# it jumped to and fro there for as long as the hand stayed. So a curtain does not feel the balls of the hand that has it.
func _spare(hand: Node3D) -> void:
	if hand:
		for ball: Pusher in get_tree().get_nodes_in_group(Hands.PUSHERS):
			if hand.is_ancestor_of(ball.spot) and not ball in _spared:
				soft.add_collision_exception_with(ball)
				_spared.append(ball)


# And feels them again, once they are out of its folds: sooner, and they would knock it away as the hand opens.
func _feel(balls: Array) -> void:
	for ball in balls:
		_spared.erase(ball)
		if is_instance_valid(ball):
			soft.remove_collision_exception_with(ball)


# Where the bit of cloth that a hand holds goes: where the hand has it, or, as the rings beside it come close, up to GIVES from
# there toward the place where its own fold hangs, under its ring. The hand leads its ring by SLACK and has the cloth at any
# depth; kept there, it pushed the folds beside the hand out of turn, and they cut through each other for as long as it held on.
func _in_its_fold(at: Vector3) -> Vector3:
	var column := _point % _columns
	var one := maxi(column - 1, 0)
	var other := mini(column + 1, _columns - 1)
	var spread := _across.length() / (_columns - 1.0)
	var share := clampf(inverse_lerp(spread, GATHERS, (_rings[other] - _rings[one]) / (other - one)), 0.0, 1.0)
	var off := _corner + _across.normalized() * _rings[column] + _out * _folds[column] - at
	off.y = 0.0
	return at + off.limit_length(GIVES) * share


# What stops a hand behind a curtain reaches as far along the rail as the curtain's rings do.
func _back() -> void:
	if _backing:
		var along := _across.normalized()
		var from: float = _rings.min()
		var to: float = _rings.max()
		_backing.shape.size = (along * maxf(to - from, 0.01) + _down + _out * BACKING).abs()
		_backing.global_position = _corner + along * (from + to) / 2.0 + _down / 2.0 - _out * (HANGS_OFF + BACKING / 2.0)


# Held by a hand, a curtain's ring slides along the rail to above where the cloth is taken, and
# shoves or draws the others as it goes.
func _follow() -> void:
	var column := _point % _columns
	var hangs := (_hand_at - _corner).dot(_across.normalized()) - _rings[column]
	if absf(hangs) > SLACK:
		_shove(column, _rings[column] + (hangs - signf(hangs) * SLACK) * 0.5)


# One ring goes to a place on the rail. The rings ahead of it are pushed along, no closer together
# than GATHERS, and the end of the rail stops them. Those behind are drawn after it, when the cloth
# between them is at full stretch.
func _shove(column: int, to: float) -> void:
	var way := 1 if to > _rings[column] else -1
	var spread := _across.length() / (_columns - 1.0)
	var last := _columns - 1 if way > 0 else 0
	var stop := (_across.length() if way > 0 else 0.0) - GATHERS * (last - column)   # with every ring ahead bunched at the end
	var was := _rings[column]
	_rings[column] = minf(to, stop) if way > 0 else maxf(to, stop)
	_went = maxf(_went, absf(_rings[column] - was))
	_slid = true
	_dirty = true
	for ahead in range(column + way, last + way, way):
		if (_rings[ahead] - _rings[ahead - way]) * way < GATHERS:
			_rings[ahead] = _rings[ahead - way] + GATHERS * way
	for behind in range(column - way, _columns - 1 - last - way, -way):
		if (_rings[behind + way] - _rings[behind]) * way > spread:
			_rings[behind] = _rings[behind + way] - spread * way


# A soft body updates its mesh from the physics every frame, just before drawing, whether it has moved
# or not: every normal worked out again and every point sent to the graphics. Most cloth hangs asleep
# almost all the time, in rooms nobody is looking at. So the cloth takes that update over from the
# engine and does it only while its soft body is awake, and once more as it falls asleep: asleep, its
# points don't move (anything that moves one wakes it first), so the mesh drawn is the same.
func _take_draw() -> void:
	_drawn_asleep = false
	_draw = Callable()
	for c: Dictionary in RenderingServer.get_signal_connection_list("frame_pre_draw"):
		var call: Callable = c.callable
		if call.get_object() == soft:
			_draw = call
			RenderingServer.disconnect("frame_pre_draw", call)
			break
	if _draw.is_valid() and not RenderingServer.frame_pre_draw.is_connected(_draw_if_moved):
		RenderingServer.frame_pre_draw.connect(_draw_if_moved)


func _draw_if_moved() -> void:
	if not is_instance_valid(soft) or not _draw.is_valid():
		return
	if RenderingServer.frame_pre_draw.is_connected(_draw):   # the engine hooked it up again itself: leave it to it
		_draw = Callable()
		return
	var asleep: bool = PhysicsServer3D.soft_body_get_state(soft.get_physics_rid(), PhysicsServer3D.BODY_STATE_SLEEPING)
	if not (asleep and _drawn_asleep):
		_draw.call()
	_drawn_asleep = asleep


func _exit_tree() -> void:   # the soft body stays behind: hand its mesh back to the engine
	if RenderingServer.frame_pre_draw.is_connected(_draw_if_moved):
		RenderingServer.frame_pre_draw.disconnect(_draw_if_moved)
	if _draw.is_valid() and is_instance_valid(soft) and not RenderingServer.frame_pre_draw.is_connected(_draw):
		RenderingServer.frame_pre_draw.connect(_draw)
	_draw = Callable()


# How far a point is from the sheet as it hangs.
func _off_sheet(point: Vector3) -> float:
	var from_corner := point - _corner
	return point.distance_to(_corner + _across * clampf(from_corner.dot(_across) / _across.length_squared(), 0.0, 1.0) + _down * clampf(from_corner.dot(_down) / _down.length_squared(), 0.0, 1.0))


# How far its hem is from where it hangs at rest, metres.
func out_of_place() -> float:
	if _sleeping_loose or not is_instance_valid(soft) or not soft.is_inside_tree() or soft.process_mode == Node.PROCESS_MODE_DISABLED:
		return 0.0
	return (soft.get_point_transform(_foot) - soft.get_point_transform(_pins[0])).distance_to(_foot_rest)
