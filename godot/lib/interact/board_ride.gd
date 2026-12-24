# The skateboard carries you. Stand on its deck in your real room for a moment, and the deck is pinned to
# that spot of your real floor: from then on you both go together. A fist swung back along the board is a
# push, leaning over its edge steers, both fists down brake, and a real step off gets you off. The left
# stick and the keys do the same.
#
# How: a movement provider like climbing (climb_movement.gd). The board is frozen and set in its place in
# the same step that moves you, so it is never away from your feet. The view only slides. It never turns
# or tips: the board turns under you, about the spot where you stand on it. Your height follows the ground on
# a soft spring, the board follows it exactly. Nothing here throws you off: before a wall, a stair or an edge
# it brakes by itself.
#
# Your lean is how far your neck is to the side of where you stand easy. Your eyes would not do: they swing
# to the side whenever you look there.
#
# Only the PC town makes one (town/main.gd). The house app does not, until somebody has measured it on a Quest.
extends XRToolsMovementProvider

const TOP := 4.5             # metres a second
const TOP_GENTLE := 2.5
const TOP_INDOORS := 3.0
const STROKE := .8           # one push, metres a second...
const STROKE_GENTLE := .5
const STROKE_TIME := .3      # ...in this time
const DRAG := .10            # metres a second, each second: so you push about every six seconds
const DRAG_SPEED := .02      # and this much more for each metre a second
const LEAN_DEAD := .04       # metres you lean to the side: this much does nothing,
const LEAN_FULL := .18       # and this much is a full turn
const TURN := .78            # radians a second
const TURN_GENTLE := .52
const SIDE := 3.0            # the most a bend pulls you to the side, metres a second squared
const BRAKE := 2.0           # metres a second squared
const GRASS := 4.4           # and what grass, gravel and earth take from you with both axles in them. The board alone stops harder,
const GRASS_GENTLE := 2.4    # but this is your own view that slows down. With the drag of the wheels it stays under the 2.6 of a gentle ride
const GRASS_IN := .25        # seconds until all of that has set in
const GRASS_STROKE := .25    # a push on it gives you so much of one on the street: step off and carry the board
const GRASS_TOP := .13       # and so much of its speed the stick gives you there
const OFF := .40             # this far to the side you stepped off
const ON_AFTER := .5         # seconds of standing still on it,
const ACROSS := .15          # your neck at most this far off the deck's long line
const NECK := Vector3(0, -.075, .08)   # from your eyes to the joint your head turns about
const SETTLE := 1.5          # how quickly it learns where you stand easy, each second
const KEEP := .12            # and how slowly it forgets where that was before,
const FORGET := .5           # but where else you leaned as it stood it forgets soon, once it rolls
const REACH_UP := .25        # how far the ground under a truck may rise at once,
const REACH_DOWN := .8       # and how far under it there still is some
const SPRING := 12.0         # your height follows the ground this quickly, each second
const TRUCK := .22           # from the middle of the deck to an axle

const STICK_TOP := 3.0       # the stick forward rolls you up to this,
const STICK_PULL := 1.5      # and speeds up by so much each second
const SWING := 1.0           # a fist this fast against your head, back along the board,
const SWING_WAY := .25       # for so many metres, is a push
const FISTS_LOW := .55       # both fists this far under your eyes and still brake
const SLOW := .3             # metres a second: slower than this you are as good as standing
const KEY_STROKE := .9       # seconds from push to push while W is held
const LANDING := 2.0         # metres a second: a truck drops down a low edge no faster than this
const CANTS := 3.0           # and so much steeper, each second, the deck comes to lie across a slope
const TILT := .09            # radians the deck gives to a full lean
const RUN_OUT := 5.0         # stepping off a rolling board you run on, slowing by this much each second
const KNOCK := .066          # so many seconds into its recording the tail hits the ground: the deck is down then, and your hands feel it,
const KNOCKS := .125         # and for so long nothing else, or the scrape would cut the knock short
const SCRAPES := Vector2(.15, .57)   # from here to there each recording of it scrapes evenly, in seconds. Then the next one takes over
const SCRAPE := -1.0         # decibels over the rule of the rolling wheels. Recorded at your ears the scrape is 4 dB louder than they are
const FALL := .14            # seconds until the front is down on its wheels again
const RAISED_MOST := .7      # radians: with no ground under its tail the deck tips no further than this
const MIX := .006            # seconds until the mixer takes up a sound that has started, on average,
const ATTACK := .008         # and so far into its recording a click or a knock of the wheels is loudest
const BEND := .17            # the ground at the foot of a ramp bends by this much at least, whichever way you cross it: a hill does not.
const BUMP := .25            # A wheel knocks there if it is pushed up by so many metres a second more than just before
const LEDGE := .04           # metres: over an upright edge as high as this the board hops (_over_edges), and knocks as its wheels land
const OFF_GROUND := .002     # metres: a wheel so high over the ground is in the air,
const HUSHES := .08          # and in so many seconds it is no longer heard rolling
const FALLS := 19.6          # what falls so far has the root of this many times its height, metres a second
const HOPS := .35            # metres of the way that an axle is off the ground for a kerb of KERB (longer for a higher one),
const KERB := .155           # metres,
const HOPS_TIME := .12       # or so many seconds, if that is more
const SETS_DOWN := .15       # this part of it is the landing on the stone, from
const CLEARS := .008         # so many metres over it
const LATE := 1.2            # over 1 the wheels leave the ground later and are up sooner. The drawn deck clears the edge by 9 mm with this
const WIDE := .11            # half the width of the deck and its axles: aslant its nearer side is so much earlier at the edge
const CAP := .10             # metres: a kerbstone is so wide, and stands 6 mm over the pavement.
const LEANS := .02           # A wheel still leans on its edge so far behind it
const SEES := 1.1            # metres before its middle the board looks for edges,
const BESIDE := Vector2(.35, .27)   # and so far before it and to a side: a kerb nearly along the way is never before it
const EDGES := 4             # and it knows so many at a time
const FINDS := [.1, .2, .4]  # metres to both sides of where an edge should be. The near ones first: a parking stop is only 22 cm long
const READY := .1            # seconds until the board has set to a hop,
const SETTLES := .15         # or given one up
const ALONG := .17           # a stone at a smaller angle to the way than this (the sine of 10 degrees) is not hopped: the wheels run along it,
const RUBS := .026           # so many metres beside it: the rain pipes stand 24 mm out of the kerb.
const PRESSES := 2.0         # It turns you with so many metres a second squared,
const SPINS := 2.0           # and the board by so many radians a second at most
const KEEPS := .5            # metres a second: rolling with an edge under it and a wheel in the air it does not come to stand
const PRESSED := .3          # so much of the brake puts the tail down,
const LET_GO := .2           # and only less than this lets it up again: a thumb trembles

const LOOK := .25            # looking ahead goes in steps of this many metres,
const LOOK_EVERY := .04      # so many seconds apart
const WINDOW := 3            # and over so many steps the ground may not rise or fall more than REACH_UP
const CLEAR := .05           # it stops this far before a thing,
const EDGE := .15            # and this far before a stair or an edge
const HARD := 8.0            # metres a second squared at most, when something is suddenly in the way
const HALF := .40            # the deck, from its middle to its nose
# A little smaller than the deck. A board that lies against a wall must not begin inside it.
const NOSE := Vector3(.79, .30, .19)
const LOW := .20             # what is lower than this the wheels climb, or it stops them as ground
const SOLID := Layers.WORLD | Layers.FURNITURE | Layers.DOORS
const Board := preload("res://behaviours/skateboard.gd")

const KERBS := 1 << 25       # a layer for the ride alone: the slope over each kerb, up to the kerbstone as it is drawn,
const KERB_LIFT := .012      # so many metres over the land's own. Your feet and eyes go up it, for a soft ride. The wheels do not
const BANKS := 1 << 26       # a layer for the loose board alone: the ploughed snow banks along the kerbs
const BANK_STOP := .08       # metres of snow above the ground or walk that stops a ride
const BANK_EDGE := .03       # metres where the toe of the snow bank begins
const BANK_BRAKE := 3.1      # metres a second squared: soft stop before a snow bank (< EASY.brake 3.6)
const BANK_BRAKE_GENTLE := 2.2   # (< CALM.brake 2.6)
const GROUND := Layers.WORLD | Layers.STEPS | Board.PAVED | KERBS

# What draws paving in the town: these nodes, and in them the meshes of these names.
const PAVERS := ["Roads", "Parks", "Town square", "Grounds", "Gardens", "Parking", "Storefronts"]
const PAVES := ["Street surface", "Walking paths", "Street corners", "Walk corners", "Gardens", "Grounds", "Pads", "Entrance", "Square gardens"]
const DRAINS := "Street drains"   # the storm drains (ironwork.gd). The edges of their hood are steeper than any paving
const BARS := -.012          # the top of their bars, in the frame of the drain
const Ironwork := preload("res://town/runoff/ironwork.gd")
const LIDS := [0xdca43d, 0xffca59, 0x49637a]   # brass and paint on the covers in the street. Their iron has an alpha of its own
const BED := 0x6b4636        # earth to plant in,
const LOOSE := [0xa89868, 0xc9b19c, 0xa7937f, 0xefd09f]   # worn grass, cinder and gravel, by their paint
const SINKS := .006          # metres the wheels sink into that
const EVEN := .06            # metres a second: so quickly your feet come from the paving you see down onto the land, or up again
const PIECE := 6000          # corners for one worker, so always whole triangles
const WORKERS := 8           # as terrain.gd has it, and for the same reason

const NEAR := 1.5            # metres: this near the waiting board a label tells you what to do, and E takes you onto it
const TIP_TIME := 6.0        # seconds the label stays
const TIP_SIZE := Vector3(.82, .26, .04)   # a box that its words fit into
const TIP_NEAR := .4         # it comes no nearer to your eyes than this part of its way
const LEARNED := 10.0        # metres ridden, and it does not come again
const HOP := .3              # seconds until E has you over the deck,
const HOP_FAR := .15         # and so many more for each metre
const HOP_UP := .45          # the board may lie this much higher or lower than you: you come down a step onto it

const TIP := "Step on and stand still.\nSwing a fist back: push.\nBoth fists down: brake."
const TIP_KEY := "E   Step on"
const HINT := "W  Push      A D  Lean      S  Brake      E  Step off"

# An upright edge of the ground: a kerb, a step, the rim of a slab.
class Edge:
	var on := false            # there is one. They are made once, and filled again
	var at := Vector3.ZERO     # a place on it, as high as the ground above it,
	var along := Vector3.RIGHT # the level way it runs from there,
	var rise := 0.0            # how much higher it gets with each metre of that,
	var up := Vector3.RIGHT    # and square to it the level way to its higher side
	var tries := 0             # so many more times it may be measured. 0: it is known how it lies
	var hops := 0.0            # 0 to 1: how ready the board is to hop it. Standing before it, or running along it, it is not
	var guides := false        # the board runs along it

# One arm that may push.
class Arm:
	var at := Vector3.INF    # from your head, in your real room
	var v := Vector3.ZERO
	var gone := 0.0          # metres of this swing so far
	var spent := false       # it has pushed, and must come forward first

var order := 6   # after climbing and turning, before walking: the stick does not walk you on the board
var riding := false
var speed := 0.0
var heading := 0.0       # the way you roll, radians counter-clockwise from north

var app: Node
var player: Player
var board: Node          # its behaviour (behaviours/skateboard.gd)
var _wheels: Node
var _land: RefCounted    # the town's ground (town/terrain/terrain.gd), if there is a town
var _winter: Node        # the town's ploughed snow banks (town/weather/winter.gd)
var _bank_snow := 0.0    # snow height above the ground found by the last _floor() call
var _bank_ahead := false # the stop ahead found by _room_ahead() is a snow bank
var _bank_body: StaticBody3D
var _bank_faces: ConcavePolygonShape3D
var _bank_at := Vector3.INF
var _bank_depth := -1.0
var _bank_grid := PackedFloat32Array()
var _bank_tris := PackedVector3Array()
var _bank_rest := 0

var _stood := 0.0        # seconds you have stood on it
var _left := true        # you were off the deck since the last ride
var _run := Vector3.ZERO # how fast you still run, having stepped off
var _hop := -1.0         # 0 to 1: E is taking you over the deck. -1: it is not
var _hop_time := 1.0

var _tip := Label3D.new()
var _tip_fade: Tween
var _tip_ahead := false  # it stands before the nose as you ride, not over the waiting board
var _tip_part := 1.0     # this part of the way there from your eyes, if something would hide it. Less than 0: not looked yet
var _told := false       # it was shown since the game began, or you know it all
var _ridden := 0.0       # metres, all rides together

var _at := Vector3.ZERO  # the ground under the middle of the deck
var _pin := Vector3.ZERO # that place in your real room
var _facing: Basis       # how your real room lay as the pin was set
var _even := Vector3.ZERO   # where your neck is when you stand easy, in your real room. Your feet are under it: the deck turns about that spot
# One who leans on the standing board looks just like one who has moved his feet there. So as it rolls away, wherever
# you were a moment ago is no lean: from so many metres left of _even (0 or less) to so many right of it.
var _left_of := 0.0
var _right_of := 0.0
var _before := 0.0       # so many right of it is where you stood easy before that
var _fore := 1.0         # the end of the board that goes first: 1 its nose, -1 its tail
var _top := TOP
var _gentle := false
var _inside := false     # in a room of the house

var _pull := 0.0         # how the speed changes now, metres a second squared
var _stroke := 1.0       # how much of a push is done, 0 to 1
var _next_key := 0.0
var _turning := 0.0      # radians a second
var _lean := 0.0         # -1 to 1, plus is right
var _aside := false      # the stick has been in the middle since you stand
var _arms := {}          # hand -> Arm
var _fists := 0.0        # seconds both fists have been down

var _height := 0.0       # of your feet
var _sunk := 0.0         # they stand on the land, so far under the wheels as you see them: under a paving, or over them in grass (_step_even)
var _sink := 0.0         # how far that would be right here
var _rise := 0.0
var _truck: Array[float] = [0.0, 0.0]    # how high the front and the back axle stand: on the ground as you see it, or over it at a kerb,
var _lift: Array[float] = [0.0, 0.0]     # by so many metres,
var _air: Array[float] = [0.0, 0.0]      # and how much of that is heard, 0 to 1: a wheel in the air does not roll
var _pitch := 0.0                        # how steeply the deck goes up on them toward the front, radians
var _eased: Array[float] = [0.0, 0.0]    # The ground under both with a slope over each kerb,
var _level := 0.0                        # and the mean of that: your height follows it
var _edges: Array[Edge] = []             # the upright edges near the board,
var _seen := Vector3.INF                 # the ground up to here has been looked at for them,
var _to_side := 1.0                      # and to this side last: 1 is right
var _top_at := Vector3.ZERO              # the last one that _upright found,
var _goes_up := false                    # and whether it goes up there
var _astride := false                    # one lies under the board
var _set_off := false                    # you have rolled since you got on
var _foothold := 0.0                     # the ground that _over_edges reckoned with last: the kerbstone, if one wheel is on it,
var _along_edge := Vector2.ZERO          # how steeply that edge goes up to the east and to the south,
var _rising := false                     # and whether the way goes up there
var _wish := 0.0                         # how the speed is to change, before that sets in softly
# And a moment ahead of each axle (_lead):
var _tilt: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]   # how steeply the ground goes up to the east and to the south,
var _ledge: Array[float] = [0.0, 0.0]    # how high over the ground it was in this hop,
var _climbs: Array[bool] = [false, false]   # and whether that hop goes up,
var _square: Array[int] = [-1, -1]       # and the concrete square
var _felt: Array[float] = [0.0, 0.0]     # seconds until your hands feel the kerb you hear
var _normal := Vector3.UP                # of the ground that _floor found
var _slope := Vector2.ZERO               # how steeply it goes up to the east and to the south, where the board stands
var _mire := 0.0                         # how much of the grass is felt by now, 0 to 1

var _gap := 0.0          # metres left to roll
var _look := 0.0
var _halted := false     # braking by itself
var _woken := 0.0        # seconds until the house hears again that the board is on its way
var _tail := false       # the brake has the tail on the ground as you roll
var _down := INF         # seconds since it began to go down
var _pressed := false    # it goes down, or is held there
var _from := 0.0         # and began this far down
var _raised := 0.0       # how far the deck is tipped onto its tail, 0 to 1,
var _up := 0.0           # and for how many seconds its front has been falling back
var _bent := Transform3D.IDENTITY   # how the deck lies over its flat place: tipped, and given to your lean
var _heel := NAN         # the ground under the tail
var _radius := .028      # of a wheel
var _corner := Vector2.INF   # the corner of the deck that touches the ground first as it tips, from the hub it tips about
var _scrape: AudioStreamPlayer3D
var _voices := []        # sounds that still play and come along

var _ray := PhysicsRayQueryParameters3D.new()
var _stone := PhysicsRayQueryParameters3D.new()   # the same without the slopes over the kerbs
var _slopes: StaticBody3D                # those slopes,
var _on_slope := false                   # and whether _floor found one of them
var _nose := PhysicsShapeQueryParameters3D.new()
var _you := PhysicsShapeQueryParameters3D.new()
var _sign := PhysicsShapeQueryParameters3D.new()
var _own: Array[RID] = []   # the board, you, and what each hand holds: none of it is in your way


func setup(the_app: Node, the_player: Player, the_board: Node) -> void:
	name = "Board ride"
	app = the_app
	player = the_player
	board = the_board
	_wheels = board.body.get_node_or_null("Wheels")
	if _wheels:
		_radius = _wheels.wheels[0].radius
	_find_corner()
	_land = app.get("terrain")
	_winter = app.landscape.winter if "landscape" in app and app.landscape else null
	if _land:
		_pave()
		_bank_body = StaticBody3D.new()
		_bank_body.name = "Snow bank"
		_bank_body.collision_layer = 0
		_bank_body.collision_mask = 0
		_bank_body.set_meta("surface", "grass")
		var soft_mat := PhysicsMaterial.new()
		soft_mat.bounce = 0.0
		soft_mat.friction = 1.0
		_bank_body.physics_material_override = soft_mat
		_bank_faces = ConcavePolygonShape3D.new()
		_bank_faces.backface_collision = true
		var bank_shape := CollisionShape3D.new()
		bank_shape.shape = _bank_faces
		_bank_body.add_child(bank_shape)
		add_child(_bank_body)
		board.body.collision_mask |= BANKS
		_bank_grid.resize(33 * 33)
	_ray.collision_mask = GROUND
	_stone.collision_mask = GROUND & ~KERBS
	_stone.exclude = _ray.exclude + [_land.solid[1]] if _land else _ray.exclude
	_nose.shape = BoxShape3D.new()
	_nose.shape.size = NOSE
	_you.shape = BoxShape3D.new()
	_sign.shape = BoxShape3D.new()
	_sign.shape.size = TIP_SIZE
	_own = [board.body.get_rid(), player.body.get_rid(), RID(), RID()]
	for query: PhysicsShapeQueryParameters3D in [_nose, _you, _sign]:
		query.collision_mask = SOLID
		query.exclude = _own
	for c in player.hands:
		_arms[c] = Arm.new()
	for i in EDGES:
		_edges.append(Edge.new())
	# Between the turner and the walker. The list is not sorted again: one of its members has no order.
	var all: Array = player.body._movement_providers
	all.insert(all.find(player.turner) + 1, self)
	player.placed.connect(step_off)
	board.carried.taken.connect(_on_taken)
	player.left.button_pressed.connect(func(button: String) -> void:
		if button == "primary_click":
			stroke(player.left))
	_tip.text = TIP if player.get_viewport().use_xr else TIP_KEY
	_tip.font = Menu.font()
	_tip.font_size = 72
	_tip.outline_size = 26
	_tip.pixel_size = .0008
	_tip.line_spacing = 6
	_tip.modulate = Menu.CREAM
	_tip.outline_modulate = Menu.INK
	_tip.double_sided = false
	_tip.render_priority = 3           # after the film of snow on the steps (landscape.gd has it at 1), or that strikes it through
	_tip.outline_render_priority = 2
	_tip.transparency = 1.0
	_tip.hide()
	add_child(_tip)
	_told = app.settings.boarded


# Both ends of the deck are alike, so one corner does for both.
func _find_corner() -> void:
	var looks: MeshInstance3D = board.carried.looks
	var to: Transform3D = Transform3D(Basis.IDENTITY, -_foot()) * board.body.global_transform.affine_inverse() * looks.global_transform
	var least := INF
	for i in looks.mesh.get_surface_count():
		for at: Vector3 in looks.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
			at = to * at
			var corner := Vector2(absf(at.x) - TRUCK, at.y - _radius)
			if corner.x > _radius * 2.0 and _turn_to(corner, _radius) < least:   # nearer in are the trucks
				least = _turn_to(corner, _radius)
				_corner = corner


# How far the deck turns about its hub until a corner of it is so far `under` the hub.
func _turn_to(corner: Vector2, under: float) -> float:
	return corner.angle() + asin(clampf(under / corner.length(), -1.0, 1.0))


# The film has a skateboard of its own. Ours is not in its pictures, wherever it lies, nor is its label.
func leave_picture(on: bool) -> void:
	board.carried.looks.visible = not on
	if on:
		if _tip_fade:
			_tip_fade.kill()
		_tip.hide()


# Puts the board down with its nose toward `yaw`, and there it waits. The house is told that it has left its
# room, as when a hand lets go of it. If that place is grass it lies on the nearest paving: no push gets you out of grass.
func lay(at: Vector3, yaw: float) -> void:
	var way := Vector3(-sin(yaw), 0, -cos(yaw))
	var body: RigidBody3D = board.body
	if board.paving:
		await get_tree().physics_frame   # the paving is there only now
		at = _firm(at, way)
	body.global_transform = Transform3D(Basis(way, Vector3.UP, way.cross(Vector3.UP)), at) * Transform3D(Basis.IDENTITY, -_foot())
	body.force_update_transform()
	body.sleeping_state_changed.emit()


# The nearest place with paving under the whole board, up to 1.2 metres away, or `at` itself.
func _firm(at: Vector3, way: Vector3) -> Vector3:
	var space := player.get_world_3d().direct_space_state
	var side := way.cross(Vector3.UP)
	for far in range(0, 13):
		for turn in (16 if far else 1):
			var there := at + Vector3.RIGHT.rotated(Vector3.UP, TAU * turn / 16.0) * far * .1
			var high := -INF
			for corner: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
				var over := there + way * HALF * corner.x + side * .12 * corner.y + Vector3.UP * .1
				var met := space.intersect_ray(PhysicsRayQueryParameters3D.create(over, over + Vector3.DOWN * .3, GROUND, _own.slice(0, 2)))
				if met.is_empty() or met.collider != board.paving:
					high = INF
					break
				high = maxf(high, met.position.y)
			if high < INF:
				return Vector3(there.x, high, there.z)
	return at


# The town's solid land lies a little under what is drawn on it: 7 millimetres under the street, 12 under the walks, 16 under
# the paths of the parks. Its lawns are drawn 6 millimetres under it, but not our own, nor those of parks and gardens. Nobody
# sees that under a shoe, but it cut the board's small wheels flat. So the board has the paving as it is drawn, on a physics
# layer of its own (Layers.PAVING: what you drop lies on it too), and those lawns. What is neither is grass. Once, as the town is built.
func _pave() -> void:
	var work := []
	for label: String in PAVERS:
		var under := app.get_node_or_null(label)
		if under == null:
			continue
		for mesh: MeshInstance3D in under.find_children("*", "MeshInstance3D", true, false):
			var called := String(mesh.name)
			if not mesh.mesh is ArrayMesh or not (called in PAVES or called.begins_with("Meadow ") or called.begins_with(DRAINS) or called.ends_with(" ground")):
				continue
			for i in mesh.mesh.get_surface_count():
				var arrays := mesh.mesh.surface_get_arrays(i)
				if arrays[Mesh.ARRAY_COLOR] == null:
					continue
				var all: int = arrays[Mesh.ARRAY_INDEX].size() if arrays[Mesh.ARRAY_INDEX] else arrays[Mesh.ARRAY_VERTEX].size()
				for from in range(0, all, PIECE):
					work.append([arrays, from, mini(from + PIECE, all), mesh.global_transform, label == "Roads", .7 if called.begins_with(DRAINS) else .9])
	if work.is_empty():
		return
	var found := []
	found.resize(work.size())
	var one := func(n: int) -> void: found[n] = _sift(work[n])
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(one, work.size(), WORKERS, true))
	found.append([PackedVector3Array(), PackedVector3Array(), _grates(), PackedVector3Array()])
	board.on_ground(_paved(found, 0, "Paving", "concrete"), _paved(found, 1, "Gravel and worn earth", "grass"), _paved(found, 2, "Lids", "metal"), _paved(found, 3, "Lawns", "grass"), _land.solid[0])
	_slopes = StaticBody3D.new()
	_slopes.name = "Kerbs"
	_slopes.collision_layer = KERBS
	_slopes.collision_mask = 0
	add_child(_slopes)
	PhysicsServer3D.body_add_shape(_slopes.get_rid(), PhysicsServer3D.body_get_shape(_land.solid[1], 0), Transform3D(Basis.IDENTITY, Vector3.UP * KERB_LIFT))
	# Our own drive is drawn anew in the town, and at its foot lower than the slope of the house app.
	for solid: Node in app.house._solids.get_children():
		if solid is StaticBody3D and solid.has_meta("prop") and solid.get_meta("prop").name == "driveway slope":
			_ray.exclude += [solid.get_rid()]


# For a worker: the triangles of one piece that lie level and are paving, those of gravel and worn earth, the lids, and the
# lawns that are not where board.tread() reckons them, UNDER the land. Roads
# and walks count wherever they are, the rest only as far as it lies on the land: a step or a bench is no paving.
func _sift(piece: Array) -> Array:
	var points: PackedVector3Array = piece[0][Mesh.ARRAY_VERTEX]
	var tints: PackedColorArray = piece[0][Mesh.ARRAY_COLOR]
	var listed: bool = piece[0][Mesh.ARRAY_INDEX] != null
	var order: PackedInt32Array = piece[0][Mesh.ARRAY_INDEX] if listed else PackedInt32Array()
	var frame: Transform3D = piece[3]
	var anywhere: bool = piece[4]
	var land: RefCounted = _land.Reader.new(_land)
	var firm := PackedVector3Array()
	var loose := PackedVector3Array()
	var lids := PackedVector3Array()
	var turf := PackedVector3Array()
	for i in range(piece[1], piece[2], 3):
		var first := order[i] if listed else i
		var tint := tints[first]
		var lawn := tint.a > .8 and tint.a < .9   # (roads.gd, GRASS)
		var a := frame * points[first]
		var b := frame * points[order[i + 1] if listed else i + 1]
		var c := frame * points[order[i + 2] if listed else i + 2]
		var out := (c - a).cross(b - a)
		if out.y < piece[5] * out.length() or out.y < 1e-7:
			continue
		if piece[5] < .9 and maxf(a.distance_squared_to(b), maxf(b.distance_squared_to(c), c.distance_squared_to(a))) < .0025:
			continue   # the end of a rain pipe in the kerb. No wheel stands on that
		if lawn:
			var middle := (a + b + c) / 3.0
			var over: float = middle.y - _land.G - land.rise(middle.x, middle.z)
			if over > -Board.UNDER * .7 and over < .04:
				turf.append_array([a, b, c])
			continue
		var paint := tint.to_rgba32() >> 8
		if not anywhere:
			var middle := (a + b + c) / 3.0
			var over: float = middle.y - _land.G - land.rise(middle.x, middle.z)
			if over < .003 or over > .04 or paint == BED:
				continue
		elif absf(tint.a - .94) < .01 or paint in LIDS:
			lids.append_array([a, b, c])
			continue
		if paint in LOOSE:
			var deep := Vector3.DOWN * SINKS
			loose.append_array([a + deep, b + deep, c + deep])
		else:
			firm.append_array([a, b, c])
	return [firm, loose, lids, turf]


# A wheel is too big to fall between the bars of a storm drain: for the board each grate is one plate, as high as its bars.
func _grates() -> PackedVector3Array:
	var faces := PackedVector3Array()
	var plan: RefCounted = _land.get_meta(&"drains").get_ref() if _land.has_meta(&"drains") else null
	if plan == null:
		return faces
	for inlet: RefCounted in plan.inlets:
		var frame := Ironwork.frame(plan, inlet.at, inlet.out, true)
		var a := frame * Vector3(-plan.GRATE, BARS, Ironwork.NEAR)
		var b := frame * Vector3(plan.GRATE, BARS, Ironwork.NEAR)
		var c := frame * Vector3(plan.GRATE, BARS, Ironwork.FAR)
		var d := frame * Vector3(-plan.GRATE, BARS, Ironwork.FAR)
		faces.append_array([a, b, c, a, c, d])
	return faces


func _paved(found: Array, which: int, label: String, surface: String) -> StaticBody3D:
	var faces := PackedVector3Array()
	for one: Array in found:
		faces.append_array(one[which])
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var solid := CollisionShape3D.new()
	solid.shape = shape
	var body := StaticBody3D.new()
	body.name = label
	body.collision_layer = Board.PAVED
	body.collision_mask = 0
	body.set_meta("surface", surface)
	body.add_child(solid)
	add_child(body)
	return body


func _way() -> Vector3:
	return Vector3(-sin(heading), 0, -cos(heading))


# ---------- on and off ----------

# It lies still on its wheels, and nothing else has you: no car, no seat, no menu, no film.
func _waits() -> bool:
	var carried: Carried = board.carried
	return not (app.get_meta("town_driving", false) or player.seated or player._changing or player.pointer.enabled \
			or (app.has_meta("town_travel") and app.get_meta("town_travel")._busy()) \
			or carried.holder or carried.seat or carried.broken or board.body.global_basis.y.y < board.UPRIGHT \
			or board.body.linear_velocity.length() > .05)


func _may() -> bool:
	if not _waits():
		return false
	var deck: Transform3D = board.body.global_transform
	var under := deck * _foot()
	if _winter and _winter.visible and _winter.bank_at(Vector3(under.x, player.body.global_position.y, under.z)) > BANK_STOP:
		return false
	return absf(under.y - player.body.global_position.y) < .1 and _fits(under, deck.basis.x)


# The middle of its wheels' lower side, in the board's own frame.
func _foot() -> Vector3:
	var box: AABB = board.carried.box
	var middle := box.get_center()
	return Vector3(middle.x, box.position.y, middle.z)


# Not riding, this one distance is all it does.
func _wait(dt: float) -> void:
	_keep_off_bank(dt)
	var deck: Transform3D = board.body.global_transform
	var far := deck.origin.distance_squared_to(player.body.global_position)
	if _tip.visible:
		_turn_tip(dt)
	elif not _told and far < NEAR * NEAR and _in_view(deck.origin + Vector3.UP) and _waits():
		_tell_how()
	if far > 1.0:
		_left = true
		_stood = 0.0
		return
	var along := Vector3(deck.basis.x.x, 0, deck.basis.x.z).normalized()
	var under := deck * _foot()
	# One who stands beside it and looks down at it has his eyes over it, but not his neck.
	if absf((player.head.global_position - under).dot(along)) > .35 \
			or absf((player.global_transform * _neck() - under).dot(along.cross(Vector3.UP))) > ACROSS:
		_left = true
		_stood = 0.0
	elif not _left or player.stick.call().length() > .1 or not _tracked() or not _may():   # on a screen nobody just stands
		_stood = 0.0
	else:
		_stood += dt
		if _stood >= ON_AFTER:
			step_on()


func _tracked() -> bool:
	return player.left.get_has_tracking_data() or player.right.get_has_tracking_data()


# You wear a headset.
func _worn() -> bool:
	return player.get_viewport().use_xr or _tracked()


# Your neck, in your real room. On a screen your eyes have none: they turn on the spot.
func _neck() -> Vector3:
	return player.head.transform * (NECK if _worn() else Vector3.ZERO)


# On a screen E takes you onto the board, and off it. A car answers to E too: the nearer one is asked first. What
# we take here never gets to the car, for this node comes after it in the tree.
func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or event.keycode != KEY_E \
			or board == null or player.get_viewport().use_xr:
		return
	if riding:
		_jump_off()
	elif _hop < 0.0:
		var off := player.body.global_position.distance_to(board.body.global_position)
		if off > NEAR or not _waits():
			return
		_hop = 0.0
		_hop_time = HOP + HOP_FAR * off
		if _car_nearer():   # it gets the key too, and its step comes before ours. Does it not let you in there, you go onto the board
			return
	player.get_viewport().set_input_as_handled()


func _car_nearer() -> bool:
	var eye := player.head.global_position
	var car: Node3D = app.get_meta("town_driver").nearest_car(eye) if app.has_meta("town_driver") else app.get("car")
	if car == null:
		return false
	var box: AABB = board.carried.box
	return _beside(car.to_local(eye) - car.center, car.size) < _beside(board.body.to_local(eye) - box.get_center(), box.size)


# How far from a box you are, seen from above. `to`: from its middle, in its own frame.
func _beside(to: Vector3, size: Vector3) -> float:
	return Vector2(maxf(absf(to.x) - size.x * .5, 0.0), maxf(absf(to.z) - size.z * .5, 0.0)).length()


# E: over the deck in one soft move, and then you are on it. Not through a wall or a car.
func _hop_on(dt: float, body: XRToolsPlayerBody) -> bool:
	var to: Vector3 = board.body.global_transform * _foot() - player.head.global_position
	to.y += player.head.global_position.y - body.global_position.y
	if not _waits() or absf(to.y) > HOP_UP or (_hop == 0.0 and body.test_move(body.global_transform.translated(Vector3.UP * .2), to)):
		_hop = -1.0
		return false
	var was := smoothstep(0.0, 1.0, _hop)
	_hop += dt / _hop_time
	var now := smoothstep(0.0, 1.0, _hop)
	body.velocity = Vector3.ZERO
	body.global_position += to * (now - was) / (1.0 - was)
	if now == 1.0:   # not _hop: thirty steps of a thirtieth end a hair before 1, and this is 1 there already
		_hop = -1.0
		step_on()
	return true


func step_on() -> void:
	if riding or not _may():
		return
	riding = true
	is_active = true   # so a rung in a hand is still told to us
	_gentle = app.settings.gentle
	speed = 0.0
	_pull = 0.0
	_stroke = 1.0
	_turning = 0.0
	_lean = 0.0
	_rise = 0.0
	_run = Vector3.ZERO
	_aside = false
	_look = 0.0
	_gap = 0.0
	_fists = 0.0
	_down = INF
	_pressed = false
	_raised = 0.0
	_bent = Transform3D.IDENTITY
	_next_key = 0.0
	_voices.clear()
	for c in player.hands:
		_arms[c] = Arm.new()
	board.body.freeze = true
	board.body.linear_velocity = Vector3.ZERO
	board.body.angular_velocity = Vector3.ZERO
	board.ride(true)
	var deck: Transform3D = board.body.global_transform   # now that its body is where you see it
	heading = atan2(-deck.basis.x.x, -deck.basis.x.z)
	_fore = 1.0
	_face()
	_at = deck * _foot()
	_facing = player.global_basis
	_pin = player.global_transform.affine_inverse() * _at
	_even = _neck()   # you have just stood still here. But you may lean, and your feet are on the deck
	var line := (_at - player.global_transform * _even).dot(_way().cross(Vector3.UP))
	_left_of = minf(line, 0.0)
	_right_of = maxf(line, 0.0)
	_before = 0.0
	_height = player.body.global_position.y
	_sunk = clampf(_at.y - _height, -.03, .03)
	_sink = _sunk
	_mire = board.held
	_slope = Vector2.ZERO
	_level = _at.y
	var slopes := deck.basis.x.y * _fore   # it lies on a hill, or across the gutter, and does not come up level for a moment
	for i in 2:
		_truck[i] = _at.y + slopes * (TRUCK if i == 0 else -TRUCK)
		_eased[i] = _at.y
		_lift[i] = 0.0
		_air[i] = 0.0
		_tilt[i] = Vector2.ZERO
		_ledge[i] = 0.0
		_felt[i] = 0.0
		_square[i] = -1
	_pitch = asin(slopes)
	_set_off = false
	_seen = Vector3.INF
	_woken = 0.0
	if _wheels:
		_wheels.ride(true)
	_tell(true)
	_landing(0, -12.0)   # it takes your weight: heard, and felt in both hands
	for c in player.hands:
		Haptics.thud(c, .5)
	if _worn() and not app.settings.boarded:
		_tell_how()   # how to push and to brake, where you can read it now
	else:
		_hide_tip()   # on a screen the line at the bottom has the keys


# The board rolls on by itself with the speed it had, unless `roll_on` is false.
func step_off(roll_on := true) -> void:
	_run = Vector3.ZERO
	_hop = -1.0
	if not riding:
		return
	riding = false
	is_active = false
	_left = false
	var tidied: bool = not board.ridden   # it is back in its room, and stays there
	board.ride(false)
	if _wheels:
		_wheels.ride(false)
	if board.carried.holder == null and not tidied:
		board.carried.knock_free()
		board.body.linear_velocity = _way() * speed if roll_on else Vector3.ZERO
		board.body.angular_velocity = Vector3.ZERO
	_hush()
	_hide_tip()
	if _ridden >= LEARNED and not app.settings.boarded:
		app.settings.boarded = true
		app.settings.save()
	_tail = false
	_halted = false
	speed = 0.0
	if Player.carrier == null:   # else a car has you already, and its word counts
		_tell(false)


# You leave it by yourself: you run on for a step or two.
func _jump_off(roll_on := true) -> void:
	var fast := _way() * speed
	step_off(roll_on)
	_run = fast
	is_active = true   # so a rung is still told to us, as while you ride


func _on_taken(_hand: XRController3D) -> void:
	_hide_tip()   # it would hang beside your head
	if riding:
		_jump_off(false)


func _tell(on: bool) -> void:
	app.set_meta("town_driving", on)
	if app.has_meta("town_travel"):
		app.get_meta("town_travel").driving_changed(on, HINT if on else "")


# ---------- each step ----------

func physics_movement(dt: float, body: XRToolsPlayerBody, disabled: bool) -> bool:
	if not riding:
		if disabled:   # a rung in a hand has you: you run no further
			_run = Vector3.ZERO
		if _run != Vector3.ZERO:
			_run = _run.move_toward(Vector3.ZERO, RUN_OUT * dt) if body.on_ground else _run
			body.velocity = Vector3(_run.x, body.velocity.y, _run.z)
		is_active = _run != Vector3.ZERO
		if _hop >= 0.0 and not disabled:
			return _hop_on(dt, body)
		_hop = -1.0
		_wait(dt)
		return false
	if disabled or not board.ridden:   # a rung in a hand has you now, or the board was tidied away
		step_off()
		return false
	var room := player.global_transform
	if not room.basis.is_equal_approx(_facing):   # you were turned, not the deck
		_facing = room.basis
		_pin = room.affine_inverse() * _at
	var pinned := room * _pin
	_at = Vector3(pinned.x, _at.y, pinned.z)

	var menu := player.pointer.enabled
	var stick: Vector2 = Vector2.ZERO if menu else _pushed()
	var neck := _neck()
	var side := _way().cross(Vector3.UP)
	if speed >= SLOW:   # what you do between the places where you were as it stood is no lean
		_settle(side * clampf((room.basis * (neck - _even)).dot(side), _left_of, _right_of))
	var over := room * neck - _at             # how far you are from the middle of the deck,
	var off := room.basis * (neck - _even)    # and from where you stand easy
	# Rolling, a step aside counts from where you stand easy. Standing still that follows you: there it counts from the deck's line.
	if absf((over if speed < SLOW else off).dot(side)) > OFF or absf(over.dot(_way())) > OFF + HALF:
		_jump_off()
		return false
	if speed < SLOW:
		if menu and speed < .02:
			step_off()
			return false
		if absf(stick.x) < .3:
			_aside = true
		elif _aside and absf(stick.x) > .6 and absf(stick.x) > absf(stick.y) and not _keys():
			step_off()
			return false
		if speed < .05 and _raised == 0.0:   # on its tail it stays the way it is
			_face()
			side = _way().cross(Vector3.UP)
		if absf(over.dot(side)) < ACROSS:
			_settle(off * minf(dt * SETTLE, 1.0))
		_forget(dt, KEEP)
	else:
		_aside = false
		if absf(off.dot(side)) < LEAN_DEAD:   # going along the deck as it rolls is no lean
			_settle(_way() * off.dot(_way()) * minf(dt * SETTLE, 1.0))
			_forget(dt, FORGET)

	var brake := maxf(1.0 if menu else maxf(-stick.y, 0.0), _swing(dt, menu))
	_keyed(dt, menu)
	_roll(dt, stick.y, brake)
	_steer(dt, off.dot(side), stick.x)
	_run_along(dt)
	_look -= dt
	if _look <= 0.0:
		_look = LOOK_EVERY
		_inside = _indoors()
		var far := minf(speed + STROKE, maxf(speed, _top))   # as fast as you can be before the next look
		var stop_rate := (BANK_BRAKE_GENTLE if _gentle else BANK_BRAKE) if _winter and _winter.visible else 3.0
		_gap = _room_ahead(far * (far + 1.5) / (2.0 * stop_rate) + HALF + EDGE + LOOK * (WINDOW + 1))
		_step_even()
	_mind(dt)
	_raise_front(dt, brake)

	var step := minf(speed * dt, maxf(_gap + .35, 0.0)) if _bank_ahead else minf(speed * dt, _gap)
	_gap -= step
	_ridden += step
	var go := _way() * step
	if step > 0.0:
		go += _held_off(go, dt)
	_at += go
	if not _ground(dt):
		_jump_off()
		return false
	_sunk = move_toward(_sunk, _sink, EVEN * dt)
	var before := body.global_position
	_rise += ((_level - _sunk - _height) * SPRING * SPRING - _rise * 2.0 * SPRING) * dt
	_height += _rise * dt
	body.velocity = Vector3.ZERO
	body.global_position = Vector3(before.x, _height, before.z) + go
	var gone := body.global_position - before
	player.carry_held(Transform3D(Basis.IDENTITY, gone), gone / dt)
	_pose(step / dt)
	_woken -= dt
	if speed > SLOW and _woken <= 0.0:   # frozen it never wakes, and it would be hidden with the room it stood in (room_view.gd)
		_woken = .5
		board.body.sleeping = false
		board.body.sleeping_state_changed.emit()
	_sound()
	if _tip.visible:
		_turn_tip(dt)
	return true


# You stand easy `by` metres from where you did, and no lean is meant by it.
func _settle(by: Vector3) -> void:
	_even += player.global_basis.inverse() * by
	var right := by.dot(_way().cross(Vector3.UP))
	_left_of = minf(_left_of - right, 0.0)
	_right_of = maxf(_right_of - right, 0.0)
	_before -= right


# The places where you were as it stood fade: back to where you stand easy now, `rate` of the way each second. The
# one where you stood easy before that lasts longest: you may still straighten up to it.
func _forget(dt: float, rate: float) -> void:
	_before -= _before * minf(dt * KEEP, 1.0)
	_left_of += (minf(_before, 0.0) - _left_of) * minf(dt * rate, 1.0)
	_right_of += (maxf(_before, 0.0) - _right_of) * minf(dt * rate, 1.0)


# The left stick and the keys.
func _pushed() -> Vector2:
	var stick: Vector2 = player.stick.call()
	if stick.length() < .2:
		stick = Vector2.ZERO
	stick.x += float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	stick.y -= float(Input.is_physical_key_pressed(KEY_S))
	return stick.clampf(-1.0, 1.0)


func _keys() -> bool:
	return Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_D)


func _keyed(dt: float, menu: bool) -> void:
	_next_key -= dt
	if menu or not Input.is_physical_key_pressed(KEY_W):
		_next_key = 0.0
	elif _next_key <= 0.0:
		_next_key = KEY_STROKE
		stroke()


# Standing, forward is the end of the board your eyes look toward, also when they look down at it. The deck
# itself does not move.
func _face() -> void:
	if _way().dot(-player.head.global_basis.z + player.head.global_basis.y * .5) < -.2:
		heading = wrapf(heading + PI, -PI, PI)
		_fore = -_fore
		var was := _left_of
		_left_of = -_right_of
		_right_of = -was
		_before = -_before
		_look = 0.0
		_turning = 0.0
		_truck.reverse()
		_eased.reverse()
		_tilt.reverse()
		_lift.reverse()
		_air.reverse()
		_pitch = -_pitch
		_climbs.reverse()
		_ledge.reverse()
		_square.reverse()


# One push. `by`: the hand that swung, if one did.
func stroke(by: XRController3D = null) -> void:
	if not riding or _stroke < 1.0 or player.pointer.enabled:
		return
	_stroke = 0.0
	_say("skateboard_push", -15.0 if board.on_pile() else -5.0, 2.0, randf_range(.94, 1.06))   # as much softer as its wheels are
	Haptics.tap(by, .5)


# Looks for a fist swung back, and gives back 1 while both fists brake. Each hand is read against your
# head in your real room, so rolling, turning and walking about do not count.
func _swing(dt: float, menu: bool) -> float:
	var low := not menu
	for c in player.hands:
		var arm: Arm = _arms[c]
		var at := c.position - player.head.position
		if arm.at.is_finite():   # smoothed: with two steps to a picture, every second one sees no movement
			arm.v += ((at - arm.at) / dt - arm.v) * minf(dt / .03, 1.0)
		arm.at = at
		var back := -(player.global_basis * arm.v).dot(_way())
		if back < SWING * .2:
			arm.spent = false
		if menu or not c.get_has_tracking_data() or not player.grabber.closed_on_nothing(c):
			low = false
			arm.gone = 0.0
			continue
		low = low and at.y < -FISTS_LOW and arm.v.length() < .3
		arm.gone = arm.gone + back * dt if back > SWING and not arm.spent else 0.0
		if arm.gone > SWING_WAY:
			arm.spent = true
			arm.gone = 0.0
			stroke(c)
	_fists = _fists + dt if low else 0.0
	return 1.0 if _fists > .2 else 0.0


# The speed: a push and the stick, the drag of the wheels, and the brake. All of it comes and goes softly.
func _roll(dt: float, forward: float, brake: float) -> void:
	_top = TOP_GENTLE if _gentle else TOP
	if _inside:
		_top = minf(_top, TOP_INDOORS)
	_mire = move_toward(_mire, board.held, dt / GRASS_IN)
	var ends := clampf(speed / .4, .15, 1.0)   # the last bit runs out: no jerk as it stands
	var soft_drag := (GRASS_GENTLE if _gentle else (GRASS if board._blades else BANK_BRAKE)) * _mire
	var slows: float = maxf(soft_drag, board.snow_drag(_at) * .5) * ends
	var want := -(DRAG + DRAG_SPEED * speed + slows)
	var goal := minf(STICK_TOP, _top) * forward * lerpf(1.0, GRASS_TOP, _mire)
	if speed > _top:
		want = -maxf(minf((speed - _top) * 4.0 + .1, BRAKE), slows)
	elif forward > 0.0 and speed < goal:
		want = STICK_PULL * minf((goal - speed) / .4, 1.0)
	if brake > 0.0:
		want = -maxf(BRAKE * brake * ends, slows)
		_stroke = 1.0
	_wish = want
	if _set_off and _astride and maxf(_lift[0], _lift[1]) > .002:   # half over a kerb nobody comes to stand: on, until its wheels are down
		want = maxf(want, minf((KEEPS - speed) * 8.0, BRAKE))
	_pull += (want - _pull) * minf(dt / .12, 1.0)
	speed += _pull * dt
	if speed <= 0.0:
		speed = 0.0
		_pull = maxf(_pull, 0.0)
	if _stroke < 1.0:
		var was := smoothstep(0.0, 1.0, _stroke)
		_stroke = minf(_stroke + dt / STROKE_TIME, 1.0)
		var more := (STROKE_GENTLE if _gentle else STROKE) * (smoothstep(0.0, 1.0, _stroke) - was) * lerpf(1.0, GRASS_STROKE, _mire)
		speed = maxf(speed, minf(speed + more, _top))


# `off`: how far your head is to the right of where it is when you stand easy.
func _steer(dt: float, off: float, stick: float) -> void:
	var lean := signf(off) * clampf((absf(off) - LEAN_DEAD) / (LEAN_FULL - LEAN_DEAD), 0.0, 1.0)
	lean = clampf(lean + stick, -1.0, 1.0)
	_lean += (lean - _lean) * minf(dt * 8.0, 1.0)
	var most := TURN_GENTLE if _gentle else TURN
	most = minf(most * minf(speed, 1.0), SIDE / maxf(speed, .1))   # standing it does not spin, and fast it bends gently
	_turning = -_lean * most
	if absf(_turning) < .001:
		return
	_turn(_turning * dt)


# It turns about the spot where you stand. About its middle it would leave you beside it after a corner,
# if you stand near an end.
func _turn(by: float) -> void:
	var pin := _even + (_pin - _even).rotated(Vector3.UP, by)
	var at := player.global_transform * pin
	at.y = _at.y
	if not _fits(at, _way().rotated(Vector3.UP, by)) and _fits(_at, _way()):
		_turning = 0.0   # an end would swing into a wall
		return
	heading = wrapf(heading + by, -PI, PI)
	_at = at
	_pin = pin


# A kerbstone met nearly along the way is no thing to hop over: it turns small wheels, and they run along it. So the board comes
# softly to lie along it, and however you lean it does not turn into it. Steer away and come back less flat, and it hops.
func _run_along(dt: float) -> void:
	for edge in _edges:
		if not edge.on or edge.tries:
			continue
		var climbs := _way().dot(edge.up)
		var gap := _beside_edge(edge)
		var reach := maxf(HOPS * ALONG, pow(speed * ALONG, 2.0) / (2.0 * PRESSES)) + RUBS
		edge.guides = gap > -.01 and gap < (reach + .04 if edge.guides else reach) and (edge.guides or absf(climbs) < ALONG)
		if not edge.guides or climbs <= 0.0:
			continue
		var room := maxf(gap - RUBS, 0.0)
		var most := minf(ALONG, minf(room / .12, sqrt(2.0 * PRESSES * room) / maxf(speed, .1)))
		if climbs > most:
			var to := edge.along * signf(_way().dot(edge.along)) * sqrt(1.0 - most * most) + edge.up * most
			var spin := SPINS * minf(speed, 1.0) * dt
			_turning = 0.0
			_turn(clampf(wrapf(atan2(-to.x, -to.z) - heading, -PI, PI), -spin, spin))


# How many metres are between the nearer wheels and an edge that the board runs along on its lower side.
func _beside_edge(edge: Edge) -> float:
	var climbs := _way().dot(edge.up)
	return (edge.at - _at).dot(edge.up) - (TRUCK + .08) * absf(climbs) - WIDE * sqrt(1.0 - minf(climbs * climbs, 1.0))


# As it turns away from a stone its other end comes nearer to it. The wheels stand against it there, so the whole board gives way,
# as fast as the turn moves its end and no faster.
# `go`: its way in this step.
func _held_off(go: Vector3, dt: float) -> Vector3:
	for edge in _edges:
		if edge.on and edge.guides:
			var into := go.dot(edge.up) - _beside_edge(edge)
			if into > 0.0:
				return -edge.up * minf(into * minf(dt * 45.0, 1.0), HALF * absf(_turning) * dt)
	return Vector3.ZERO


# ---------- the ground, and what is in the way ----------

# Reads the ground under both axles. False when there is none.
func _ground(dt: float) -> bool:
	_look_out(dt)
	var found := false
	var slope := Vector2.ZERO
	var firm := 0.0
	for i in 2:
		var end := _at + _way() * (TRUCK if i == 0 else -TRUCK)
		var level := _floor(Vector3(end.x, _eased[i], end.z), REACH_UP, true)
		if not is_nan(level):
			_eased[i] = move_toward(_eased[i], level, LANDING * dt)
			if _on_slope:
				level = _floor(Vector3(end.x, _eased[i], end.z), REACH_UP, true, _stone)
		if is_nan(level):
			level = _truck[i]
			_lift[i] = 0.0
		else:
			found = true
			var tilt := Vector2(-_normal.x, -_normal.z) / maxf(_normal.y, .1)
			var high := _over_edges(end, level, _truck[i])
			_lift[i] = high - _foothold
			# On the stone it lies as the stone does, not as the gutter beside it. And the axle on the ground says how, not the one in the air.
			var counts := 1.0 if _lift[i] < OFF_GROUND else .01
			slope += (tilt if high - level < OFF_GROUND else _along_edge) * counts
			firm += counts
			if not (i == 0 and _raised > 0.0):
				board.step_onto(i if _fore > 0.0 else 1 - i, 0.0 if _in_air(i) else board.soft, speed, speed / (GRASS_GENTLE if _gentle else GRASS) + GRASS_IN)
			level = high
		_air[i] = move_toward(_air[i], float(_in_air(i)), dt / HUSHES)
		_truck[i] = _come_down(_truck[i], level, dt)
		_come_to(i, end + _way() * speed * _lead(dt), dt)
	_level = (_eased[0] + _eased[1]) * .5
	if firm > 0.0:
		_slope = _slope.move_toward(slope / firm, CANTS * dt)
	# The deck is as long however steep it lies, and each wheel stands on its lowest point: on a slope that is so by itself, at a step
	# the deck lies a little steeper and higher than the line from wheel to wheel.
	var grade := _slope.dot(Vector2(_way().x, _way().z))
	var steep := atan(grade)
	_pitch = steep + asin(clampf(((_truck[0] - _truck[1]) / (TRUCK * 2.0) - grade) * cos(steep), -1.0, 1.0))
	_at.y = (_truck[0] + _truck[1]) * .5 + _radius * (1.0 - cos(_pitch - steep)) / cos(steep)
	if _raised > 0.0:
		var under := _floor(_at - _way() * (HALF + .01), REACH_UP, true, _stone)
		if not is_nan(under):
			under = maxf(under, _edge_behind())
			if _lift[1] > 0.0:   # it hops with the back wheels
				under = maxf(under, _truck[1])
			_heel = under if is_nan(_heel) else _come_down(_heel, under, dt)
	return found


# Up it goes at once. Down it falls.
func _come_down(from: float, to: float, dt: float) -> float:
	return maxf(to, from - LANDING * dt)


# The one rule for kerbs: near an upright edge, on its lower side, an axle is between the ground and the edge, the higher the
# nearer it is. So before a kerb it is lifted and comes down on the stone, and behind one it falls no faster than the deck clears the
# edge. Nose, belly and tail then clear it too, whichever way and with whichever end the board goes. It hangs on nothing but the
# place: turned away or rolled back the wheels come down by themselves. And nothing lifts a wheel on the way down: whoever sets
# off from a stone behind him rolls away.
# `at`: where the axle is, or will be. `level`: the ground there. `now`: how high it is now. Gives back how high its wheels are.
func _over_edges(at: Vector3, level: float, now: float) -> float:
	var high := level
	var way := _way()
	_foothold = level
	for edge in _edges:
		if not edge.on:
			continue
		var off := (edge.at - at).dot(edge.up)   # square to it. Less than 0: the axle is above it
		if absf(off) > 1.0:
			continue
		var climbs := way.dot(edge.up)
		var slant := maxf(absf(climbs), .05)
		var aside := WIDE * sqrt(1.0 - minf(climbs * climbs, 1.0))
		var far := (off - aside) / slant   # along the way, from the wheel that is nearer to it
		var there := at + way * (off / slant if climbs > 0.0 else -off / slant)   # where the axle crosses it
		var top := edge.at.y + edge.rise * clampf((there - edge.at).dot(edge.along), -.5, .5)
		var long := maxf(HOPS * maxf((top - level) / KERB, 1.0), HOPS_TIME * speed)
		var lands := long * SETS_DOWN if climbs > 0.0 else 0.0
		long *= 1.0 - SETS_DOWN
		if far >= long or off <= -CAP - LEANS * slant - aside * .9:
			continue
		if edge.guides and off > 0.0:   # it runs beside it, and stays down there
			lands = INF
		_along_edge = Vector2(edge.along.x, edge.along.z) * edge.rise
		var foot := level
		if off <= 0.0 or far <= -lands:   # at least one of its wheels stands on the edge
			foot = maxf(level, top)
			_foothold = maxf(_foothold, foot)
		if far <= -lands:
			continue
		var over := CLEARS * minf(speed, 1.0) if climbs > 0.0 else 0.0
		var lifted := 0.0
		if far >= 0.0:
			lifted = lerpf(top + over, level, smoothstep(0.0, 1.0, pow(far / long, LATE)))
		else:
			lifted = top + over * (1.0 - far * far / (lands * lands))
		if climbs <= 0.0:
			lifted = minf(lifted, maxf(now, foot))
		high = maxf(high, lerpf(foot, lifted, smoothstep(0.0, 1.0, edge.hops)))
		_rising = climbs > 0.0
	return maxf(high, _foothold)


# Keeps _edges: looks at the ground SEES before the board, one place in a step, and measures what it finds there.
func _look_out(dt: float) -> void:
	var way := _way()
	var to := _at + way * SEES
	var gone := Vector2(to.x - _seen.x, to.z - _seen.z).length() if _seen.is_finite() else INF
	var looks := gone > .05
	var fresh := gone > .5
	if fresh:   # you have just got on, or go the other way: all of it, from behind the board
		for edge in _edges:
			edge.on = false
		_seen = _at - way * SEES
		_seen.y = _height_at(_seen, _at.y)
		gone = SEES * 2.0
	while gone > .05:
		var next := Vector3(to.x, _seen.y, to.z)
		if gone > .1:
			next = _seen.move_toward(next, .08)
		next.y = _height_at(next, _seen.y)
		if absf(next.y - _seen.y) > LEDGE * .75 and absf(next.y - _seen.y) < REACH_UP + .02 and _upright(_seen, next):
			_note_edge(next - _seen)
		_seen = next
		gone = Vector2(to.x - _seen.x, to.z - _seen.z).length()
	if looks:
		_look_beside(way)
	if fresh:
		_look_beside(way)
	_astride = false
	var sets_off := speed > SLOW or _stroke < 1.0 or _wish > 0.0
	_set_off = _set_off or sets_off
	for edge in _edges:
		if not edge.on:
			continue
		var off := (edge.at - _at).dot(edge.up)
		var climbs := way.dot(edge.up)
		if edge.at.distance_squared_to(_at) > (SEES + .5) * (SEES + .5):
			edge.on = false
			continue
		if fresh and absf(off) < TRUCK * absf(climbs):   # you got onto a board that lies on it
			edge.hops = 1.0
		var under := absf(off) < HALF * absf(climbs) + WIDE * .45 * sqrt(1.0 - minf(climbs * climbs, 1.0))   # its ends are round
		_astride = _astride or under
		var hops := not edge.guides and ((sets_off and (not edge.tries or absf(climbs) > ALONG)) or (under and edge.hops > 0.0))
		edge.hops = move_toward(edge.hops, float(hops), dt / (READY if hops else SETTLES))
		if edge.tries:
			_measure(edge)
		elif not edge.guides and absf(off) > TRUCK * absf(climbs) and off * climbs > 0.0 and absf(off) < SEES * absf(climbs):
			# In a bend you come to another place of it. There a kerb may turn, or go down to a crossing.
			var there := _at + way * off / climbs
			if absf((there - edge.at).dot(edge.along)) > WIDE * 1.5:
				if _step_near(there, way, .15, edge.at.y):
					edge.at = _top_at
					edge.tries = 4
				else:
					edge.on = false


# The same beside its front wheels, to the left and to the right by turns.
func _look_beside(way: Vector3) -> void:
	_to_side = -_to_side
	var out := way.cross(Vector3.UP) * _to_side
	var at := _at + way * BESIDE.x
	var guide: Edge = null
	for edge in _edges:   # one that is known is there, or it has come to an end
		var across := out.dot(edge.up)
		if not edge.on or edge.tries or absf(across) < .1:
			continue
		var far := (edge.at - at).dot(edge.up) / across
		if far < .01 or far > BESIDE.y:
			continue
		var there := at + out * far
		var low := there - edge.up * .006
		var high := there + edge.up * .006
		low.y = _height_at(low, edge.at.y)
		high.y = _height_at(high, edge.at.y)
		if high.y - low.y > LEDGE:
			if there.distance_squared_to(edge.at) > .1 and _upright(low, high):
				_lies(edge)
			return
		guide = edge if edge.guides else guide
	at.y = _height_at(at, _at.y)
	var to := at + out * BESIDE.y
	to.y = _height_at(to, at.y)
	if absf(to.y - at.y) > LEDGE * .75 and absf(to.y - at.y) < REACH_UP + .02 and _upright(at, to):
		if guide == null:
			_note_edge(to - at)
			return
		if absf((_top_at - guide.at).dot(guide.up)) < .06:   # the kerb turns, and the board with it
			_lies(guide)
			return
	if guide:
		guide.on = false


func _height_at(at: Vector3, near: float) -> float:
	var high := _floor(Vector3(at.x, near, at.z), .5, false, _stone)
	return near if is_nan(high) else high


# Whether the ground between two places goes up or down by an upright edge, not by a slope: _top_at, to a millimetre.
func _upright(a: Vector3, b: Vector3) -> bool:
	for i in 9:
		if Vector2(b.x - a.x, b.z - a.z).length_squared() < .000002:
			break
		var middle := a.lerp(b, .5)
		middle.y = _height_at(middle, maxf(a.y, b.y))
		if absf(middle.y - a.y) > absf(middle.y - b.y):
			b = middle
		else:
			a = middle
	_goes_up = b.y > a.y
	_top_at = b if _goes_up else a
	return absf(b.y - a.y) > LEDGE


# The same for so many metres before and behind a place.
func _step_near(at: Vector3, way: Vector3, far: float, near: float) -> bool:
	var a := at - way * far
	var b := at + way * far
	a.y = _height_at(a, near)
	b.y = _height_at(b, near)
	return absf(a.y - b.y) > LEDGE * .5 and _upright(a, b)


# A new one, unless it is known. `by`: the way from the one place to the other that it was found between. It is taken to lie square to
# that until it is measured.
func _note_edge(by: Vector3) -> void:
	var free: Edge = null
	for edge in _edges:
		var along := (_top_at - edge.at).dot(edge.along)
		if edge.on and absf((_top_at - edge.at).dot(edge.up)) < .04 and absf(edge.at.y + edge.rise * along - _top_at.y) < .03:
			return
		if not edge.on:
			free = edge
	if free == null:
		return
	free.on = true
	free.at = _top_at
	free.up = Vector3(by.x, 0, by.z).normalized() * (1.0 if _goes_up else -1.0)
	free.along = free.up.cross(Vector3.UP)
	free.rise = 0.0
	free.tries = 4
	free.hops = 0.0
	free.guides = false


# Finds where it is a little to one side, or in the next step to the other, and so how it lies. If it is on neither side, it
# was met nearly along it: then a little before and behind. Is it nowhere, it is too small a thing to hop over.
func _measure(edge: Edge) -> void:
	var by := edge.up if edge.tries > 2 else edge.along
	var side := by.cross(Vector3.UP) * (WIDE if edge.tries % 2 else -WIDE)
	var square := edge.tries > 2
	edge.tries -= 1
	edge.on = edge.tries > 0
	var there := false
	for far: float in FINDS:
		there = _step_near(edge.at + side, by, far, edge.at.y) and (_goes_up or not square)   # the other side of a stop goes down
		if there:
			break
	if not there:
		return
	var to := _top_at - edge.at
	var long := Vector2(to.x, to.z).length()
	if long < .05 or absf(to.y) > LEDGE:
		return
	edge.on = true
	edge.tries = 0
	var at := edge.at
	edge.up = by if _goes_up else -by
	_lies(edge)
	edge.at = at


# It has been found at _top_at too: so it lies like this, and is known from there on.
func _lies(edge: Edge) -> void:
	var to := _top_at - edge.at
	var long := Vector2(to.x, to.z).length()
	if long > .05:
		edge.along = Vector3(to.x, 0, to.z) / long
		edge.rise = to.y / long
		var up := edge.along.cross(Vector3.UP)
		edge.up = up if up.dot(edge.up) > 0.0 else -up
	edge.at = _top_at


# How high an edge is that lies between the back wheels and the end of the tail: the tail goes over it, not through it.
func _edge_behind() -> float:
	var high := -INF
	var way := _way()
	for edge in _edges:
		if not edge.on:
			continue
		var climbs := way.dot(edge.up)
		var off := (_at - edge.at).dot(edge.up) * signf(climbs)   # square to it, from the edge on to the middle of the board
		if off > TRUCK * absf(climbs) and off < (HALF + .03) * absf(climbs) + WIDE * sqrt(1.0 - minf(climbs * climbs, 1.0)):
			high = maxf(high, edge.at.y)
	return high


# The wheels stand on what you see, up to 16 mm over the solid land on a paving and 9 mm under it in a lawn. You do not go up and
# down with that, for off the board you stand on the land: so stepping on and off lifts nobody, wherever it is.
func _step_even() -> void:
	var under := 0.0
	for i in 2:
		var at := _at + _way() * (TRUCK if i == 0 else -TRUCK)
		_ray.collision_mask = GROUND & ~(Board.PAVED | KERBS)
		var level := _floor(Vector3(at.x, _level, at.z), REACH_UP)
		_ray.collision_mask = GROUND
		if is_nan(level):
			return
		under += (_level - level) * .5
	if absf(under) < .03:   # more is an edge between the axles
		_sink = under


# So long before a click or a knock of the wheels should be heard it is begun. It starts with the next step, and the
# half step more is for the moment it is due, which lies between two steps.
func _lead(dt: float) -> float:
	return dt * 1.5 + MIX + ATTACK


# What an axle comes to in a moment, at `at`: the next square of concrete, the foot of a ramp, or the ground after a hop. Up a kerb
# or down one, its wheels knock as they land.
func _come_to(axle: int, at: Vector3, dt: float) -> void:
	var level := _floor(Vector3(at.x, _truck[axle], at.z), REACH_UP, false, _stone)
	var tilt := Vector2(-_normal.x, -_normal.z) / maxf(_normal.y, .1)
	var lift := 0.0 if is_nan(level) else _over_edges(at, level, _truck[axle]) - _foothold
	var square := _square_at(at)
	if square != _square[axle] and square >= 0 and _square[axle] >= 0 and speed > .4 and lift < OFF_GROUND and not (axle == 0 and _raised > 0.0):
		_say("skateboard_joint", linear_to_db(clampf(speed / TOP, .15, 1.0)) - 2.0, 2.0)
	_square[axle] = square
	if not is_nan(level):
		var bend := tilt - _tilt[axle]
		_tilt[axle] = tilt
		var way := _way()
		if lift >= OFF_GROUND:
			_ledge[axle] = maxf(_ledge[axle], lift)
			_climbs[axle] = _rising
		elif _ledge[axle] > 0.0:
			if _ledge[axle] > CLEARS:
				_knock(axle, speed if _climbs[axle] else maxf(speed, sqrt(FALLS * _ledge[axle])), dt)
			_ledge[axle] = 0.0
		elif bend.length() > BEND and bend.dot(Vector2(way.x, way.z)) * speed > BUMP:
			_knock(axle, speed, dt)
	if _felt[axle] > 0.0:
		_felt[axle] -= dt
		if _felt[axle] <= 0.0:
			for c in player.hands:
				Haptics.thud(c, clampf(speed / TOP, .2, .7) * (1.0 if axle == 0 else .7))


# On its tail the board has its front wheels off the ground, and in a hop each axle for a moment.
func _in_air(axle: int) -> bool:
	return _lift[axle] >= OFF_GROUND or (axle == 0 and _raised > 0.0)


# A wheel is about to meet something, `hard` metres a second: heard now, and felt when it is there. Once for one thing.
func _knock(axle: int, hard: float, dt: float) -> void:
	if speed < SLOW and _ledge[axle] <= 0.0 or (axle == 0 and _raised > 0.0) or _felt[axle] > 0.0:
		return
	_landing(int(hard / 1.5), linear_to_db(clampf(hard / TOP, .1, 1.0)) - 4.0)
	_felt[axle] = _lead(dt)


# One of the three landings, 0 the softest.
func _landing(hard: int, loud: float) -> void:
	var one: AudioStreamPlayer3D = board.land(hard, loud, _at)
	if one:
		_voices.append(one)


# How high the ground is there. `to_the_mm`: as a wheel finds it, with a rug on it, or sunk into grass (board.tread).
func _floor(at: Vector3, over: float, to_the_mm := false, ray := _ray) -> float:
	ray.from = at + Vector3.UP * over
	ray.to = at + Vector3.DOWN * REACH_DOWN
	var space := player.get_world_3d().direct_space_state
	var hit := space.intersect_ray(ray)
	if hit.is_empty():   # it may have gone just between two pieces of street: once more beside it
		ray.from += Vector3(.013, 0, .017)
		ray.to += Vector3(.013, 0, .017)
		hit = space.intersect_ray(ray)
	if hit.is_empty():
		return NAN
	_normal = hit.normal
	_on_slope = _slopes != null and hit.collider == _slopes
	var base: float = board.tread(hit) if to_the_mm else hit.position.y
	_bank_snow = 0.0
	if _winter and _winter.visible and (ray.collision_mask & Board.PAVED) != 0:
		_bank_snow = _winter.bank_at(Vector3(hit.position.x, base, hit.position.z))
		if to_the_mm and _bank_snow > .02:
			board.soft = maxf(board.soft, clampf(_bank_snow / .08, 0.0, 1.0))
			board._blades = false
	return base + _bank_snow


# Gives the loose board (rolling or thrown alone) a small patch of the ploughed snow bank under it.
# Does nothing when snow is shallow, or when the board sleeps in the same snow.
func _keep_off_bank(dt: float) -> void:
	if _bank_body == null:
		return
	if _winter == null or not _winter.visible:
		_bank_rest = 0
		if _bank_depth >= 0.0:
			_bank_tris.clear()
			_bank_faces.set_faces(_bank_tris)
			_bank_body.collision_layer = 0
			_bank_depth = -1.0
			_bank_at = Vector3.INF
			if board.body.sleeping:
				board.body.sleeping = false
		return
	var level: float = _winter.snow_level()
	if board.body.sleeping and board.carried.holder == null:
		_bank_rest = 0
		if _bank_depth >= 0.0 and absf(level - _bank_depth) > .02:
			_build_bank_patch(_bank_at, level)
			board.body.sleeping = false
		return
	var pos: Vector3 = board.body.global_position
	if not _winter.near_bank(pos):
		_bank_rest = 0
		return
	if Vector2(pos.x - _bank_at.x, pos.z - _bank_at.z).length_squared() > .25 or absf(level - _bank_depth) > .02:
		_build_bank_patch(pos, level)
	if board.carried.holder == null and not board.body.freeze:
		var foot_y: float = (board.body.global_transform * _foot()).y
		var v: Vector3 = board.body.linear_velocity
		var w: Vector3 = board.body.angular_velocity
		var flat_v := Vector3(v.x, 0, v.z)
		var spd := flat_v.length()
		var stopped_wall := false
		# Stop a fast-rolling board one step before its thin nose tunnels under the steep front face.
		if board.on_wheels() and spd > .01:
			var way := flat_v / spd
			var tip_ahead := pos + way * (HALF + spd * dt + .02)
			var axle_ahead := pos + way * (TRUCK + spd * dt + .02)
			var top_tip: float = _winter.bank_top_at(tip_ahead.x, tip_ahead.z)
			var top_axle: float = _winter.bank_top_at(axle_ahead.x, axle_ahead.z)
			if (is_finite(top_tip) and top_tip > foot_y + .06) or (is_finite(top_axle) and top_axle > foot_y + .05):
				board._went = Vector3.INF
				v = Vector3(0, minf(v.y, 0.0), 0)
				w = w.move_toward(Vector3.ZERO, 20.0 * dt)
				board.body.linear_velocity = v
				board.body.angular_velocity = w
				spd = 0.0
				stopped_wall = true
		var bx: Vector3 = board.body.global_basis.x
		var bz: Vector3 = board.body.global_basis.z
		var touching := stopped_wall
		var lift := 0.0
		for spot: Vector3 in [
			pos,
			pos + bx * .39 + bz * .09,
			pos + bx * .39 - bz * .09,
			pos - bx * .39 + bz * .09,
			pos - bx * .39 - bz * .09,
			pos + bx * .22,
			pos - bx * .22,
		]:
			var top: float = _winter.bank_top_at(spot.x, spot.z)
			if not is_finite(top):
				continue
			var ground_y: float = _land.G + _land.ground(spot.x, spot.z)
			if top <= ground_y + .015:
				continue
			if spot.y - top < .10:
				touching = true
			if pos.y > top - .06 and spot.y < top + .012:
				lift = maxf(lift, top + .012 - spot.y)
		if lift > 0.0:
			board.body.global_position.y += lift
			if v.y < 0.0:
				v.y = 0.0
				board.body.linear_velocity = v
		if touching:
			board._went = Vector3.INF
			var damped := Vector3(v.x, 0, v.z).move_toward(Vector3.ZERO, 30.0 * dt)
			var vy := move_toward(v.y, 0.0, 20.0 * dt) if lift > 0.0 or not board.body.get_colliding_bodies().is_empty() else (minf(v.y, .2) if board.on_wheels() else v.y)
			v = Vector3(damped.x, vy, damped.z)
			w = w.move_toward(Vector3.ZERO, 16.0 * dt)
			board.body.linear_velocity = v
			board.body.angular_velocity = w
			if v.length() < .06 and w.length() < .15 and (lift > 0.0 or not board.body.get_colliding_bodies().is_empty() or spd <= .01):
				_bank_rest += 1
				if _bank_rest >= 6:
					board._rumbling(0.0, dt)
					board.body.linear_velocity = Vector3.ZERO
					board.body.angular_velocity = Vector3.ZERO
					board.body.physics_material_override = board._wood
					board.body.sleeping = true
					board._landed = INF
					board.set_physics_process(false)
					_bank_rest = 0
			else:
				_bank_rest = 0
		else:
			_bank_rest = 0
	else:
		_bank_rest = 0


func _build_bank_patch(at: Vector3, level: float) -> void:
	const N := 32
	const STEP := .075
	var cx := snappedf(at.x, STEP)
	var cz := snappedf(at.z, STEP)
	var x0_base := cx - N * .5 * STEP
	var z0_base := cz - N * .5 * STEP
	var stride := N + 1
	for gz in stride:
		var z := z0_base + gz * STEP
		var row := gz * stride
		for gx in stride:
			_bank_grid[row + gx] = _winter.bank_top_at(x0_base + gx * STEP, z)
	_bank_tris.clear()
	for gz in N:
		var z0 := z0_base + gz * STEP
		var z1 := z0 + STEP
		var row0 := gz * stride
		var row1 := row0 + stride
		for gx in N:
			var h00 := _bank_grid[row0 + gx]
			var h10 := _bank_grid[row0 + gx + 1]
			var h01 := _bank_grid[row1 + gx]
			var h11 := _bank_grid[row1 + gx + 1]
			if not (is_finite(h00) or is_finite(h10) or is_finite(h01) or is_finite(h11)):
				continue
			var x0 := x0_base + gx * STEP
			var x1 := x0 + STEP
			if not is_finite(h00):
				h00 = _land.G + _land.ground(x0, z0) - .02
			if not is_finite(h10):
				h10 = _land.G + _land.ground(x1, z0) - .02
			if not is_finite(h01):
				h01 = _land.G + _land.ground(x0, z1) - .02
			if not is_finite(h11):
				h11 = _land.G + _land.ground(x1, z1) - .02
			var p00 := Vector3(x0, h00, z0)
			var p10 := Vector3(x1, h10, z0)
			var p01 := Vector3(x0, h01, z1)
			var p11 := Vector3(x1, h11, z1)
			_bank_tris.append(p00)
			_bank_tris.append(p10)
			_bank_tris.append(p01)
			_bank_tris.append(p10)
			_bank_tris.append(p11)
			_bank_tris.append(p01)
	_bank_faces.set_faces(_bank_tris)
	_bank_body.collision_layer = BANKS if not _bank_tris.is_empty() else 0
	_bank_at = Vector3(cx, 0, cz)
	_bank_depth = level


func _fits(at: Vector3, along: Vector3) -> bool:
	_nose.transform = _box_at(at, along)
	_nose.motion = Vector3.ZERO
	return player.get_world_3d().direct_space_state.intersect_shape(_nose, 1).is_empty()


func _box_at(at: Vector3, along: Vector3) -> Transform3D:
	along = Vector3(along.x, 0, along.z).normalized()
	return Transform3D(Basis(along, Vector3.UP, along.cross(Vector3.UP)), at + Vector3.UP * (LOW + NOSE.y * .5))


# What you hold is not in your way. Told anew only when that has changed.
func _look_past() -> void:
	var changed := false
	for i in 2:
		var thing := player.grabber.held(player.hands[i]) as Carried
		var rid := thing.body.get_rid() if thing else RID()
		if rid != _own[i + 2]:
			_own[i + 2] = rid
			changed = true
	if changed:
		_nose.exclude = _own
		_you.exclude = _own
		_sign.exclude = _own


# How far the board can roll in the bend it is in: up to a wall, a piece of furniture, a shut door, a stair
# or an edge, looking `far` metres. It goes along the ground in short steps: a box as big as the deck,
# and you standing on it.
func _room_ahead(far: float) -> float:
	_bank_ahead = false
	var space := player.get_world_3d().direct_space_state
	_look_past()
	var you := player.body.global_position - _at
	var rod := _at - player.global_transform * _even   # from where you stand to its middle: in a bend this swings round
	rod.y = 0.0
	var tall := maxf(player.head.global_position.y - _height + .05, LOW + NOSE.y + .2) - LOW - NOSE.y
	_you.shape.size = Vector3(.24, tall, .24)
	you.y = LOW + NOSE.y + tall * .5
	var at := Vector3(_at.x, _level, _at.z)
	var way := _way()
	var bend := _turning / maxf(speed, .5) * LOOK
	var gone := 0.0
	var before := at     # the spot before `at`,
	var first := at      # and the one before that: WINDOW steps back from the next
	var free := INF
	while gone < far:
		var swung := rod.rotated(Vector3.UP, bend)
		var next := at + way * LOOK + swung - rod
		var level := _floor(next, .5)
		var in_bank := _bank_snow > BANK_STOP
		next.y = at.y if is_nan(level) else level
		# Up or down more than the wheels take, or into a ploughed snow bank: find where that begins.
		if is_nan(level) or absf(level - first.y) > REACH_UP or in_bank:
			var back := Vector2(at.x - first.x, at.z - first.z).length()
			var long := back + LOOK
			var begin := 0.0
			var pace := .05
			while begin < long and pace > .001:
				var h := _floor(first.lerp(next, (begin + pace) / long), .5)
				if is_nan(h) or absf(h - first.y) > .06 or (in_bank and _bank_snow > BANK_EDGE):
					pace *= .5   # there it is: closer
				else:
					begin += pace
			var stop_at := clampf(gone - back + begin - HALF - (.04 if in_bank else EDGE), 0.0, free)
			_bank_ahead = in_bank and stop_at < free
			return stop_at
		_nose.transform = _box_at(at, way)
		_you.transform = Transform3D(Basis.IDENTITY, at + you)
		if free == INF:
			_nose.motion = next - at
			_you.motion = next - at
			var part := minf(space.cast_motion(_nose)[0], space.cast_motion(_you)[0])
			if part < 1.0:
				free = maxf(gone + part * LOOK - CLEAR, 0.0)
				far = minf(far, free + HALF + EDGE + LOOK * WINDOW)   # the ground is looked at under its middle: on, up to its nose
		first = before
		before = at
		you -= swung - rod
		rod = swung
		at = next
		gone += LOOK
		way = way.rotated(Vector3.UP, bend)
	return free


# Brakes in time for what is ahead, 3 metres a second squared and soft at the end.
# A ploughed snow bank stops more softly, like a lawn, without tipping onto the tail.
func _mind(dt: float) -> void:
	if _bank_ahead:
		var rate := BANK_BRAKE_GENTLE if _gentle else BANK_BRAKE
		var snow_way := maxf(_free_way(), 0.0)
		var snow_most := sqrt(.09 + 2.0 * rate * snow_way) - .3 if snow_way < 100.0 else INF
		if speed <= snow_most:
			return
		speed = maxf(snow_most, speed - rate * dt)
		_stroke = 1.0
		_pull = 0.0
		return
	var most := _most(_free_way())
	if speed <= most:
		if speed < .05 or most - speed > .5:
			_halted = false
		return
	if speed > .15:
		_halted = true
	speed = maxf(most, speed - HARD * dt)
	_stroke = 1.0
	_pull = 0.0


# As fast as it may be to stand after `way` metres.
func _most(way: float) -> float:
	return sqrt(.5625 + 6.0 * way) - .75 if way < 100.0 else INF


# A kerb is taken whole or not at all. If you brake, or roll out, and would come to stand in the middle of the hop, the board
# stands before it. So it does if there is no room behind the kerb. Is it too late for that, it goes over.
func _free_way() -> float:
	var free := _gap
	if _stroke < 1.0 or _wish > 0.0:
		return free
	var way := _way()
	for edge in _edges:
		if not edge.on or edge.guides:
			continue
		var climbs := way.dot(edge.up)
		var slant := maxf(absf(climbs), .05)
		var aside := WIDE * sqrt(1.0 - minf(climbs * climbs, 1.0)) / slant
		for i in 2:
			var off := (edge.at - _at).dot(edge.up) - climbs * (TRUCK if i == 0 else -TRUCK)
			if off * climbs <= 0.0:   # behind this axle
				continue
			var to := absf(off) / slant - aside - (HOPS * (1.0 - SETS_DOWN) + .01 if climbs > 0.0 else .03)
			var over := to + HOPS + .1 + aside * 2.0 + (TRUCK * 2.0 if i == 0 else 0.0)
			if to > -.03 and to < free and (speed * speed < -2.0 * _wish * over or _gap < over) and speed < _most(maxf(to, 0.0)) + .1:
				free = maxf(to, 0.0)
	return free


# In a room of the house, not in its yard.
func _indoors() -> bool:
	var house: Node = app.get("house")
	if house == null or house.get("view") == null:
		return false
	for room: String in house.view.rooms:
		if not house.view._yards.has(room) and house.view.depth_in(room, _at + Vector3.UP * .5) >= 0.0:
			return true
	return false


# Which square of concrete a wheel is on, or -1: the public walks as town/roads.gd lays them
# (_sidewalk_run), and our own drive and front walk (town/home/home.gd, _drive and _path).
func _square_at(at: Vector3) -> int:
	if _land == null:
		return -1
	if at.x > 11.47 and at.x < 16.37 and at.z > 3.98 and at.z < 11.08:
		return int((at.z - 3.98) / 1.775)
	if at.x > 5.04 and at.x < 6.24 and at.z > 7.58 and at.z < 11.08:
		return 10 + int((at.z - 7.58) / 1.75)
	for k in 2:
		var east := k == 0
		var lines: PackedFloat32Array = _land.zs if east else _land.xs
		var posts: PackedFloat32Array = _land.xs if east else _land.zs
		var along := at.x if east else at.z
		var across := at.z if east else at.x
		var line: int = _land._nearest(lines, across)
		var post := posts.bsearch(along)
		if absf(absf(across - lines[line]) - 4.75) > 1.15 or post == 0 or post == posts.size():
			continue
		var from := posts[post - 1] + 6.2
		var long := posts[post] - 6.2 - from
		if along > from and along < from + long:
			return 1000 * (line + 10 * post + 100 * int(east) + 1) + int((along - from) / long * roundi(long / 1.96))
	return -1


# ---------- what you see and hear ----------

# The label, for TIP_TIME: over the waiting board, and as you ride before its nose. It comes and goes softly.
func _tell_how() -> void:
	_told = true
	_tip.text = TIP if _worn() else TIP_KEY
	_fade_tip(1.0, .15)   # if it is still over the board
	_tip_fade.tween_callback(func() -> void:
		_tip_ahead = riding
		_tip_part = -1.0
		_tip.show())
	_tip_fade.tween_property(_tip, "transparency", 0.0, .3)
	_tip_fade.tween_interval(TIP_TIME)
	_tip_fade.tween_property(_tip, "transparency", 1.0, .4)
	_tip_fade.tween_callback(_tip.hide)


# It may also be about to come: then it does not.
func _hide_tip() -> void:
	_fade_tip(1.0, .15)
	_tip_fade.tween_callback(_tip.hide)


func _fade_tip(to: float, time: float) -> void:
	if _tip_fade:
		_tip_fade.kill()
	_tip_fade = create_tween()
	_tip_fade.tween_property(_tip, "transparency", to, time)


# It stands upright and faces you. As you ride it comes nearer when a post or a wall would hide it.
func _turn_tip(dt: float) -> void:
	# Before the nose it keeps to the board's place on the ground, not to the deck: a tail stop would toss it up.
	var at: Vector3 = Vector3(_at.x, _level + 1.17, _at.z) + _way() * 1.4 if _tip_ahead else board.body.global_position + Vector3.UP * .8
	var eye := player.head.global_position
	var from := Vector3(at.x - eye.x, 0, at.z - eye.z)
	if from.length_squared() < .01:
		return
	var facing := Basis.looking_at(from)
	if _tip_ahead:
		_sign.transform = Transform3D(facing, eye.lerp(at, TIP_NEAR))
		_sign.motion = (at - eye) * (1.0 - TIP_NEAR)
		var part := lerpf(TIP_NEAR, 1.0, player.get_world_3d().direct_space_state.cast_motion(_sign)[0])
		_tip_part = part if _tip_part < 0.0 else move_toward(_tip_part, part, dt * 3.0)   # as quick as the board at its fastest, or a post would catch it up
		at = eye.lerp(at, _tip_part)
	_tip.global_transform = Transform3D(facing, at)


func _in_view(at: Vector3) -> bool:
	return -player.head.global_basis.z.dot((at - player.head.global_position).normalized()) > .5


# The deck on both axles' ground, level or across a slope, tipped a little to the side you lean to, and in a tail stop up
# about its back axle. Your lean does not tip the wheels.
func _pose(pace: float) -> void:
	var along := (_way() * cos(_pitch) + Vector3.UP * sin(_pitch)) * _fore
	var side := along.cross(Vector3.UP).normalized()
	var up := (side + Vector3.UP * _slope.dot(Vector2(side.x, side.z))).cross(along).normalized()
	var foot := Transform3D(Basis.IDENTITY, _foot())
	var tilt := Transform3D(Basis(Vector3.RIGHT, _lean * _fore * TILT), Vector3.ZERO)
	var deck := Transform3D(Basis(along, up, along.cross(up)), _at)
	_bent = tilt
	if _raised > 0.0:
		var hub := Vector3(-TRUCK * _fore, _radius, 0)
		_bent = Transform3D(Basis(Vector3.BACK, _raised * _tail_angle() * _fore), hub) * Transform3D(Basis.IDENTITY, -hub) * tilt
	board.body.global_transform = deck * _bent * foot.affine_inverse()
	board.pace = pace
	board.lifted = maxf(_raised, _air[0]) + _air[1]
	if _wheels:
		_wheels.level = foot * tilt.affine_inverse() * foot.affine_inverse()


# From lying on both axles until the tail is on the ground behind it, be that a slope or the street below a kerb.
func _tail_angle() -> float:
	var under := _radius + (0.0 if is_nan(_heel) else _truck[1] - _heel)
	return maxf(minf(_turn_to(_corner, under), RAISED_MOST) - _pitch, 0.0)


func _say(sound: String, loud: float, reach: float, pitch := randf_range(.96, 1.04)) -> AudioStreamPlayer3D:
	var one := Sounds.play(sound, _at, loud, pitch)
	if one:
		one.unit_size = reach
		_voices.append(one)
	return one


# The tail goes down, from wherever it is. The recording begins with a touch, and then comes the knock: the softer the
# less it had come up. If it had hardly left the ground there is none.
func _tail_down() -> void:
	_from = _raised
	_down = 0.0
	_pressed = true
	if _from == 0.0:
		_heel = NAN
	if _from < .9:
		_say("land_soft" if board.held > .5 else "skateboard_tail", linear_to_db(clampf(speed / 3.0, .15, 1.0) * (1.0 - _from)) - 3.0, 3.0)


# The brake presses the tail down. The deck turns faster and faster, and is there as the knock is heard. Let go, its
# front falls back onto its wheels, and they knock too. Your eyes and your feet take no part in it.
func _raise_front(dt: float, brake: float) -> void:
	var held := brake > (LET_GO if _pressed else PRESSED) or _halted
	var knocks := FALL - _lead(dt)   # so long after it was let go the knock of its front wheels begins: then they come down first
	_down += dt
	if held and speed > SLOW and not _pressed and (_raised == 0.0 or _up < knocks):
		_tail_down()
	_tail = held and speed > SLOW
	if _pressed:
		var was := _raised
		_raised = lerpf(_from, 1.0, pow(minf(_down / (KNOCK + MIX + dt * .5), 1.0), 2.0))   # the recording starts a step after _down
		if _raised == 1.0 and was < 1.0 and _from < .9:
			for c in player.hands:
				Haptics.thud(c, clampf(speed / 3.0, .35, .8) * (1.0 - _from))
		_pressed = held or _raised < 1.0
		_up = 0.0
	elif _raised > 0.0:
		if _up < knocks and _up + dt >= knocks:
			_landing(0, -10.0)
		_up += dt
		_raised = maxf(1.0 - pow(_up / FALL, 2.0), 0.0)


# While it brakes the tail scrapes over the ground: one recording after another, gone as the brake lets go. It follows the
# rule of the rolling wheels, so it stands as far over them at the end of a stop as at its start.
func _sound() -> void:
	for i in range(_voices.size() - 1, -1, -1):
		if is_instance_valid(_voices[i]):
			_voices[i].global_position = _at
		else:
			_voices.remove_at(i)
	if _tail and _raised == 1.0 and board.held < .5 and _lift[1] < OFF_GROUND:   # over grass or in a hop it does not scrape
		if not is_instance_valid(_scrape) or _scrape.get_playback_position() > SCRAPES.y:
			_hush()
			_scrape = _say("skateboard_scrape", -60.0, Sounds.REACH)
			if _scrape:
				_scrape.stop()   # a seek() in the step of the start is lost
				_scrape.play(SCRAPES.x)
		if _scrape:
			_scrape.volume_db = linear_to_db(maxf(Board.loud_at(speed), .001)) + SCRAPE
		if _down > KNOCK + KNOCKS:
			for c in player.hands:
				Haptics.rub(c, speed, TOP, .22)
	else:
		_hush()


func _hush() -> void:
	if is_instance_valid(_scrape):
		var fade := create_tween()
		fade.tween_property(_scrape, "volume_db", -60.0, .1)
		fade.tween_callback(_scrape.queue_free)
	_scrape = null
