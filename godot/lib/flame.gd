# One live flame of any kind: a candle's, a gas ring's, a bed of coals, a spot of lighter fluid, a patch of
# a burning door. It says where the flame is, how big and how strong. What it heats, lights and singes is
# the same for all of them (lib/blaze.gd), and so is how it is drawn (lib/blaze_view.gd).
#
# An appliance makes its flames once, sets what makes them its own, and calls Fire.light and Fire.put_out.
extends RefCounted

var on: Node3D                  # it goes where this goes. null: it stands in the world
var at := Vector3.ZERO          # its root, in that node's frame
var tall := 0.1                 # metres, at full strength
var wide := 0.03
var gas := 0.0                  # 0 a yellow flame .. 1 a blue one
var power := 1.0                # kilowatts at full strength
var strength := 1.0             # a dial, a bed cooled by rain, a patch still catching
var fierce := 1.0               # how hot its touch is: a candle licks softer than a lighter, a jet harder
var cover := 1.0                # how much of the patch it burns on has fuel on it: thin leaves light no others
var shown := true               # false: its owner draws it (the jet)
var along := Vector3.ZERO       # a jet does not rise: it reaches this far, this way, in the world. Its owner says what it strikes
var boils := true               # false: its owner sees to the pots over it (the hob)
var shut := false               # behind a closed door: it burns, and reaches nothing (the furnace)
var tongues := PackedVector3Array()   # the roots it is drawn from, about `at`. None: one
var feed: Object                # the appliance it belongs to: asked about water by douse_at. null: a burning patch
var own: Array[RID] = []        # bodies it does not heat: the candlestick under its own flame
var sears := 1.0                # how fast it blackens a hand held in it (Player.singe_hand). 0: its owner sees to hands
var spares := true              # not the hand that holds it. false: a candle does, when a finger of that hand is in it
var fluid := false              # burning lighter fluid: coals and logs with any of it on them catch as it licks in

# The rest is the Blaze's own.
var lit := false
var cell: RefCounted            # the burning patch it stands on (burn_skin.gd), or null
var spot := Vector3.ZERO        # its root in the world, this step
var was := Vector3.INF          # and at its last turn. INF: it was put here, and swept over nothing on the way
var rises := 0.1                # metres it reaches now: a flame in a big fire stands taller than one alone
var index := -1                 # its place in the Blaze's list
var bucket := Vector3i.ZERO
var moves := false
var turned := 0.0               # when it last had its turn
var lasts := 0.0                # and how many seconds that turn stood for
var steps := 0                  # how many it has had
var born := 0.0                 # when it was lit
var bored := 0                  # turns in a row in which it met nothing
var rest := 0.0                 # a burning patch with nothing left to light round it can wait this long for its turn
var met: Array[RID] = []        # what it has heated since it last began again
var last: Array[RID] = []       # and the time before that
var began := 0.0                # when it began again
var round := 0.0                # and how long the last time round took
var looks := 0                  # how often it has looked for a sheet beside it
var touched := Vector3.INF      # where it last licked at something, and at what
var touched_of := RID()
var face := Vector3.ZERO        # the nearest face it has found of a chair or the like, in the chair's frame
var face_of := 0


func where() -> Vector3:
	if cell:
		return cell.where()
	return on.global_transform * at if on else at


# Where on it is nearest to a point: a jet is long.
func nearest(point: Vector3) -> Vector3:
	return Geometry3D.get_closest_point_to_segment(point, spot, spot + along) if along != Vector3.ZERO else where()


# The space it fills.
func box() -> AABB:
	var root := where()
	return AABB(root, Vector3.ZERO).expand(root + (along if along != Vector3.ZERO else Vector3.UP * tall)).grow(wide * 0.5)


# How far a point is from it: from the line it stands on, less its own width.
func gap(point: Vector3) -> float:
	if along != Vector3.ZERO:
		return maxf(Geometry3D.get_closest_point_to_segment(point, spot, spot + along).distance_to(point) - wide * 0.5, 0.0)
	var off := point - spot
	off.y -= clampf(off.y, 0.0, rises * 0.8)
	return maxf(off.length() - wide * 0.5, 0.0)


# How far a line from `a` to `b`, a stream of water, passes from it. From a burning patch: from the patch.
func misses(a: Vector3, b: Vector3) -> float:
	if cell:
		return Geometry3D.get_closest_point_to_segment(spot, a, b).distance_to(spot) - wide * 0.5
	var near := Geometry3D.get_closest_points_between_segments(a, b, spot, spot + (along if along != Vector3.ZERO else Vector3.UP * rises * 0.8))
	return near[0].distance_to(near[1]) - wide * 0.5


# Whether a hand there is in it, or in the hot air over it. How high that is goes by its heat: 6 cm over
# a candle, a quarter of a metre over a gas ring, a third over the coals of a grill.
func singes(point: Vector3) -> bool:
	if along != Vector3.ZERO:
		return gap(point) <= 0.045
	var off := point - spot
	return Vector2(off.x, off.z).length() <= wide * 0.5 + 0.045 and off.y > -0.04 \
			and off.y < maxf(rises * 0.8 + 0.045, 0.19 * pow(power * strength, 0.4))


# Whether it is that near a point, or was as it flew past: a thrown lighter crosses a wick in one step.
func passes(point: Vector3, within: float) -> bool:
	if gap(point) <= within:
		return true
	var to := where()   # it may have gone on since the last step
	var went := was.distance_squared_to(to) if was.is_finite() else 0.0
	if went < 1e-7 or went > 0.49:
		return false
	return Geometry3D.get_closest_point_to_segment(point, was, to).distance_to(point) - wide * 0.5 <= within


# The hand it is held in, if it is a lighter's or a candle's.
func holder() -> XRController3D:
	var thing: Variant = feed.get("carried") if feed else null
	return thing.holder if thing else null
