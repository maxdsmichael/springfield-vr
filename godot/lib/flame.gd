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
var shown := true               # false: it has a drawing of its own (the jet), or is only heat (the oven)
var shut := false               # behind a closed door: it burns, and reaches nothing (the furnace)
var tongues := PackedVector3Array()   # the roots it is drawn from, about `at`. None: one
var feed: Object                # the appliance it belongs to: asked about water by douse_at. null: a burning patch
var own: Array[RID] = []        # bodies it does not heat: the candlestick under its own flame
var sears := 1.0                # how fast it blackens a hand held in it (Player.singe_hand). 0: its owner sees to hands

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
var steps := 0                  # how many it has had
var bored := 0                  # turns in a row in which it met nothing
var met: Array[RID] = []        # what it has heated since it last began again
var began := 0.0                # when that was
var round := 0.0                # and how long the last time round took


func where() -> Vector3:
	if cell:
		return cell.where()
	return on.global_transform * at if on else at


# How far a point is from it: from the line it stands on, less its own width.
func gap(point: Vector3) -> float:
	var off := point - spot
	off.y -= clampf(off.y, 0.0, rises * 0.8)
	return maxf(off.length() - wide * 0.5, 0.0)


# Whether it is that near a point, or was as it flew past: a thrown lighter crosses a wick in one step.
func passes(point: Vector3, within: float) -> bool:
	if gap(point) <= within:
		return true
	if not moves or not was.is_finite() or was.distance_to(spot) > 0.7:
		return false
	return Geometry3D.get_closest_point_to_segment(point, was, spot).distance_to(point) - wide * 0.5 <= within


# The hand it is held in, if it is a lighter's or a candle's.
func holder() -> XRController3D:
	var thing: Variant = feed.get("carried") if feed else null
	return thing.holder if thing else null
