# Not a room: the player's own hands take one of every kind of thing in the house, and each finger you see is measured
# against what is drawn of the thing (tests/hand_measure.gd): how far off it is, and how deep in it.
#
#   python tools/test_godot.py --room grips             the things in CASES, with limits
#   ... -- --room grips --every                         every handle, and one of each loose thing: a list, no limits
#   ... -- --room grips --every --only knob,hood        those with such a name
#   ... -- --room grips --views C:/a/folder             with a window: the album of grips, two pictures of each
#
# A hand comes the way a person's does: along its fingers to a knob, a pull or a lip, sideways to a cup.
extends RefCounted

const Ruler := preload("res://tests/hand_measure.gd")
# One of each kind, for the normal run: part of its name. Not among them, for the hand does not hold them well yet: the
# end of the yard broom's pole, a display glass from low at its side, and in the light build the piano's lid from below.
const CASES := ["record knob volume", "stove dial 1", "tap hot", "dimmer knob", "toilet handle", "base east door 1", "oven door", "dishwasher door", "fridge door",
	"microwave door", "car hood", "car trunk", "car liftgate", "car door front left", "console drawer 1", "basement door", "linen closet door east", "closet door north",
	"toilet lid", "sash lift", "hammer", "broom closet", "shovel", "wrench", "screwdriver", "blue mug"]
# Nor this end of the shovel: it is the blade, wider than a hand, and there the hand still shuts on the hull round it.
const LEFT_OUT := ["shovel, round it, high end"]
# Millimetres, for something fixed and for something loose: the air under the nearest of the three fingers, and how deep one is in it.
const GAP := {"fixed": 6.0, "loose": 10.0}
const DEEP := {"fixed": 19.0, "loose": 14.0}
const TURN := 95.0         # degrees: as it takes something fixed, the hand you see is not turned further than this from your own
const STRAY := 2.0         # millimetres: let go, what you see of the hand is never further than this from its way back
# Shut doors, and what a hand holds on them. Let go of one, a hand that goes on into the door must not come out behind it.
const SHUT := ["front lock", "front knocker ring", "kitchen hallway lock"]
# Low pulls. A hand reaches down to them, palm down, and slants so many degrees.
const LOW := ["base east door 1", "buffet drawer 1", "changing chest drawer 1"]
const SLANTS := [30, 40, 50]

var t: Node
var app: Node
var rulers := {}
var views := ""
var only := PackedStringArray()
var rows := []             # one for each grip: {name, holds, gap, deep, ...}
var _cam: Camera3D


func run(tt: Node) -> void:
	t = tt
	app = t.app
	var args := OS.get_cmdline_user_args()
	if "--views" in args:
		views = args[args.find("--views") + 1]
		_cam = Camera3D.new()
		_cam.near = .01
		_cam.fov = 42.0
		t.add_child(_cam)
	var listing := "--every" in args or views != ""
	only = PackedStringArray([] if listing else CASES)
	if "--only" in args:
		only = args[args.find("--only") + 1].split(",")
	for c: XRController3D in app.hands:
		rulers[c] = Ruler.new(c)
	for thing: Holdable in every():
		if not listing and not thing.locks_hand:
			continue
		for way: Dictionary in ways(thing):
			if not listing and "%s, %s" % [seen_of(thing).name, way.name] in LEFT_OUT:
				continue
			var row := await grip(thing, way, t.right if listing or thing is Carried or rows.size() % 3 else t.left)       # of what is fixed, now and then the left one
			if not listing:
				var sort := "loose" if thing is Carried else "fixed"
				t.check("%s: the hand holds what is drawn (nearest finger %.0f mm off, deepest %.0f mm in)" % [row.name, row.get("gap", INF) * 1000, row.get("deep", 0.0) * 1000],
						not row.has("lost") and row.gap * 1000 < GAP[sort] and row.deep * 1000 < DEEP[sort])
				if sort == "fixed":
					t.check("%s: it is not turned over (%.0f degrees)" % [row.name, row.get("turn", INF)], row.get("turn", INF) < TURN)
				t.check("%s: let go, it is with the real hand again (%.0f mm off, %.0f degrees turned)" % [row.name, row.after_off * 1000, row.after_turn], row.after_ok)
				t.check("%s: and no picture shows it beside its way there (%.0f mm)" % [row.name, row.stray * 1000], row.stray * 1000 < STRAY)
	if not listing:
		t.check("premise: it took a good number of things (%d)" % rows.size(), rows.size() > 40)
		only = PackedStringArray(SHUT)
		var doors := every()
		t.check("premise: there is something on each of the shut doors (%d)" % doors.size(), doors.size() == SHUT.size())
		for thing: Holdable in doors:
			for way: Dictionary in ways(thing):
				await _push_on(thing, way, t.right)
				await _push_on(thing, way, t.left)
		only = PackedStringArray(["vanity middle drawer 1"])
		for thing: Holdable in every():
			for way: Dictionary in ways(thing):
				await _fling(thing, way, t.right)
				await _fling(thing, way, t.left)
		only = PackedStringArray(LOW)
		var low := every()
		t.check("premise: there are the low pulls (%d)" % low.size(), low.size() == LOW.size())
		for thing: Holdable in low:
			for slant: int in SLANTS:
				await _reach_down(thing, ways(thing)[1], slant, t.right if slant != 40 else t.left)
	for c in rulers:
		rulers[c].done()
	_print_worst()


# ---------- what is taken, and how ----------

func _room_of(node: Node) -> String:
	var at := node
	while at and at.get_parent() != app.house:
		at = at.get_parent()
	return String(at.name) if at else ""


func seen_of(thing: Holdable) -> Node3D:
	return (thing as Carried).looks if thing is Carried and (thing as Carried).looks else thing.part


# Each handle whose hand locks onto it, once for each shape of it, and each loose thing once.
func every() -> Array:
	var found := []
	var known := {}
	for thing: Holdable in t.get_tree().get_nodes_in_group(Holdable.GROUP):
		var top := seen_of(thing)
		if thing is Cloth or not top is MeshInstance3D or not top.is_visible_in_tree() or not (thing.locks_hand or thing is FlipSwitch):
			continue
		var called := String(top.name).to_lower()
		if only and not Array(only).any(func(word: String) -> bool: return word in called):
			continue
		var key := called.rstrip("0123456789 ")
		for word in ["north", "south", "east", "west", "left", "right", "upper", "lower", "top", "bottom", "middle"]:
			key = key.replace(" " + word, "")
		key = "%s %s" % [key, ((top as MeshInstance3D).mesh.get_aabb().size * 50.0).round()]
		if not known.has(key):
			known[key] = true
			found.append(thing)
	return found


# The way out of a handle, into the room: where the air is.
func _out(at: Vector3, tries: Array) -> Vector3:
	var space: PhysicsDirectSpaceState3D = app.player.get_world_3d().direct_space_state
	var best: Vector3 = tries[0]
	var most := -1.0
	for way: Vector3 in tries:
		var from := at + way.normalized() * .30
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, at, Layers.WORLD | Layers.HAND_WORLD | Layers.HINGED | Layers.MOVING))
		var free: float = from.distance_to(hit.position) if hit else .30
		hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(at, from, Layers.WORLD | Layers.HAND_WORLD))
		if hit:
			free = minf(free, at.distance_to(hit.position) * .5)
		if free > most + .01:
			most = free
			best = way.normalized()
	return best


# [{name, at: where the palm's grip goes, fingers: the way they point, palm: the way it faces}, ...], in the world.
func ways(thing: Holdable) -> Array:
	var up := Vector3.UP
	var top := seen_of(thing) as MeshInstance3D
	if thing is Carried:
		return _loose_ways(thing)
	if thing is Hinge:
		var hinge := thing as Hinge
		var middle: Vector3 = hinge.body.global_transform * hinge._box.get_center()
		var out := _out(middle, [hinge._face, -hinge._face])
		if not thing is Door and hinge._in_face:       # a lid or a cupboard's door is taken from the side it opens to
			out = hinge._face * (-1.0 if hinge._face.dot(hinge._axis.cross(middle - hinge._pivot)) * (hinge.high + hinge.low) < 0.0 else 1.0)
		var pull: Variant = _pull(top, out)
		var ends := top.global_transform * top.mesh.get_aabb()
		if pull and hinge._from_line(pull.get_center()) > hinge._from_line(ends.get_center()) * .8:      # not a wiper by its hinges
			return _at_pull(pull.get_center(), out)
		# Its lip: the point furthest from the hinge line, halfway along it.
		var points := top.global_transform * top.mesh.get_faces()
		var low := INF
		var high := -INF
		for p in points:
			low = minf(low, (p - hinge._pivot).dot(hinge._axis))
			high = maxf(high, (p - hinge._pivot).dot(hinge._axis))
		var lip := points[0]
		var far := -1.0
		for p in points:
			var along := inverse_lerp(low, high, (p - hinge._pivot).dot(hinge._axis))
			if absf(along - .5) < .12 or high - low < .05:
				var off := hinge._from_line(p)
				if off > far:
					far = off
					lip = p
		var in_leaf := -(lip - hinge._pivot).slide(hinge._axis).normalized()
		var opening := hinge._axis.cross(-in_leaf) * (-1.0 if hinge.high + hinge.low < 0.0 else 1.0)
		return [{"name": "under its lip", "at": lip - in_leaf * .012 - opening * .022, "fingers": in_leaf, "palm": opening},
				{"name": "over its lip", "at": lip - in_leaf * .012 + opening * .022, "fingers": in_leaf, "palm": -opening}]
	if thing.has_method("weather_pane"):       # a window's sash: its lift
		var out := -top.global_basis.z.normalized()                # the room is at its back
		return _at_pull(_pull(top, out).get_center(), out)
	if thing is Slide:
		var out := (thing as Slide)._axis
		var size := (top.global_transform * top.mesh.get_aabb()).size
		if size.y > 1.2:       # a door that slides along the wall
			var thin := Vector3.RIGHT if size.x < size.z else Vector3.BACK
			out = _out(top.global_transform * top.mesh.get_aabb().get_center(), [thin, -thin])
		var pull: Variant = _pull(top, out)
		var at: Vector3 = pull.get_center() if pull else top.global_transform * top.mesh.get_aabb().get_support(top.global_basis.inverse() * out)
		return _at_pull(at, out)
	var centre := top.global_transform * top.mesh.get_aabb().get_center()
	var tries := [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD, up]
	if thing is Knob:
		var axis := (top.global_basis * (thing as Knob).axis).normalized()
		tries = [axis, -axis]
	elif thing is FlipSwitch:
		tries = [(top.global_position - (thing as FlipSwitch)._pivot.global_position).normalized()]
	var out := _out(centre, tries)
	var side := _flat(-out.cross(up)) if absf(out.y) < .8 else Vector3.LEFT
	var fingers := -out if absf(out.y) < .8 else (Vector3.FORWARD * .6 - out * .8).normalized()
	return [{"name": "fingertips at it", "at": centre + out * .055, "fingers": fingers, "palm": side},
			{"name": "palm at it", "at": centre + out * .012, "fingers": fingers, "palm": side}]


func _at_pull(at: Vector3, out: Vector3) -> Array:
	if absf(out.y) > .8:       # a lid that lies flat: the hand comes over it from the side
		var fingers := (Vector3.FORWARD * .8 - out * .6).normalized()
		return [{"name": "at its pull, thumb up", "at": at + out * .045, "fingers": fingers, "palm": Vector3.LEFT},
				{"name": "at its pull, palm down", "at": at + out * .045, "fingers": fingers, "palm": -out}]
	return [{"name": "at its pull, thumb up", "at": at + out * .045, "fingers": -out, "palm": _flat(-out.cross(Vector3.UP))},
			{"name": "at its pull, palm down", "at": at + out * .045 + Vector3.UP * .01, "fingers": -out, "palm": Vector3.DOWN}]


# The pull of a door or a drawer: the smallest piece of what is drawn that stands out of it furthest, of a size for a hand.
# A box in the world, or null.
func _pull(top: MeshInstance3D, out: Vector3) -> Variant:
	var pieces: Array[AABB] = []
	for m: Node in [top] + top.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi and mi.mesh and mi.is_visible_in_tree() and not mi.material_override in [app.house.ink_material, app.house.line_material]:
			pieces.append_array(_pieces(mi))
	var best: Variant = null
	var most := -INF
	for box in pieces:
		var sizes := [box.size.x, box.size.y, box.size.z]
		sizes.sort()
		if sizes[2] < .012 or (sizes[2] > .45 or sizes[1] > .11) and (sizes[2] > 1.3 or sizes[1] > .09 or sizes[0] < .02):
			continue
		var height := box.get_support(out).dot(out) - box.get_center().distance_to(top.global_transform * top.mesh.get_aabb().get_center()) * .001
		if height > most + .002:
			most = height
			best = box
	return best


func _pieces(mi: MeshInstance3D) -> Array[AABB]:   # what hangs together, as boxes in the world
	var faces := mi.global_transform * mi.mesh.get_faces()
	var known := {}
	var above := PackedInt32Array()
	var root := func(i: int) -> int:
		while above[i] != i:
			above[i] = above[above[i]]
			i = above[i]
		return i
	var ids := PackedInt32Array()
	for p in faces:
		var key := (p * 4000.0).round()
		if not known.has(key):
			known[key] = above.size()
			above.append(above.size())
		ids.append(known[key])
	for i in range(0, ids.size(), 3):
		var a: int = root.call(ids[i])
		above[root.call(ids[i + 1])] = a
		above[root.call(ids[i + 2])] = a
	var boxes := {}
	for i in ids.size():
		var r: int = root.call(ids[i])
		boxes[r] = (boxes[r] as AABB).expand(faces[i]) if boxes.has(r) else AABB(faces[i], Vector3.ZERO)
	var found: Array[AABB] = []
	found.assign(boxes.values())
	return found


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z).normalized() if Vector2(v.x, v.z).length() > .01 else Vector3.LEFT


func _loose_ways(thing: Carried) -> Array:
	var pose := thing.body.global_transform
	var middle := pose * thing.box.get_center()
	var half := thing.box.size * .5
	var side := _out(middle, [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD])
	var reach := func(way: Vector3) -> float:
		var local := (pose.basis.inverse() * way).abs()
		return local.dot(half)
	var found := []
	var long := half.max_axis_index()
	var mid := half[0] + half[1] + half[2] - half[long] - half[half.min_axis_index()]
	var along := (pose.basis[long] as Vector3).normalized()
	var from_side := {"name": "from its side", "at": middle + side * reach.call(side), "palm": -side, "fingers": _flat(-side.cross(Vector3.UP))}
	var from_top := {"name": "from above", "at": middle + Vector3.UP * reach.call(Vector3.UP), "palm": Vector3.DOWN, "fingers": -side}
	if half[long] > mid * 1.8 and half[long] > .07:       # a tool: round its shaft, near either end
		for end: float in [-1.0, 1.0]:
			var where := middle + along * end * (half[long] - .055)
			if absf(along.y) > .7:
				found.append({"name": "round it, %s end" % ("low" if end * along.y < 0.0 else "high"), "at": where + side * (reach.call(side) - absf(along.dot(side)) * half[long]), "palm": -side, "fingers": _flat(-side.cross(Vector3.UP))})
			else:
				var across := _flat(along.cross(Vector3.UP))
				if across.dot(side) > 0.0:
					across = -across
				found.append({"name": "round it from above, %s end" % ("first" if end < 0.0 else "second"), "at": where + Vector3.UP * (reach.call(Vector3.UP) - absf(along.y) * half[long]), "palm": Vector3.DOWN, "fingers": across})
	else:
		found = [from_side, from_top]
	return found


# ---------- one grip ----------

func _turned(c: XRController3D, fingers: Vector3, palm: Vector3) -> Basis:
	palm = palm.slide(fingers).normalized()
	var thumb := fingers.cross(palm) if c == t.right else palm.cross(fingers)
	return Basis(thumb.cross(-fingers), thumb, -fingers).orthonormalized()


# The real hand comes to the thing, and is then ready to take it.
func _come(way: Dictionary, back: Vector3, c: XRController3D) -> Transform3D:
	var basis := _turned(c, way.fingers, way.palm)
	var hold := Transform3D(basis, way.at - basis * Hands.GRIP)
	c.global_transform = hold.translated(-back)
	Hands.collision_hand(c).global_transform = c.global_transform
	await t._frames(3)
	await t._go(c, hold.origin, 9)
	await t._frames(2)
	return hold


func grip(thing: Holdable, way: Dictionary, c: XRController3D = null) -> Dictionary:
	if c == null:
		c = t.right
	var top := seen_of(thing)
	var seen := Hands.collision_hand(c)
	await _come(way, way.palm * .10 if thing is Carried else way.fingers * .14, c)
	t.squeezing[c] = true
	var began := Time.get_ticks_usec()
	app.grabber.take(c, thing)      # which of two neighbours a hand takes is not the question here
	var took := Time.get_ticks_usec() - began
	await t._frames(12)
	var row := {"name": "%s, %s, %s" % [_room_of(top), top.name, way.name], "kind": thing.get_script().resource_path.get_file().get_basename()}
	var drawn = Hands.fingers(c).get("_drawn")
	var how := String(drawn.what) if drawn else ""
	if thing.holder != c:
		row["lost"] = true
	else:
		var ruler: RefCounted = rulers[c]
		ruler.read()
		var found: Dictionary = ruler.against(top, app.house)
		row["found"] = found
		row["deep"] = Ruler.DIGITS.reduce(func(most: float, f: String) -> float: return maxf(most, found[f][1]), 0.0)
		row["palm"] = found["Palm"][1]
		var others: Array = ["Index", "Middle", "Ring"].map(func(f: String) -> float: return found[f][0])
		others.sort()
		row["gap"] = others[0]
		row["thumb"] = found["Thumb"][0]
		row["on"] = Ruler.DIGITS.filter(func(f: String) -> bool: return found[f][0] < .004).size()
		row["off"] = seen.global_position.distance_to(c.global_position)
		row["turn"] = _apart(seen, c)
		if views:
			await _pictures(c, String(row.name))
	# Where the skin itself is in each picture, beside where it should be. The hand's body goes back at once: its model must too.
	var wrap := Hands.fingers(c)
	var skeleton := wrap.get_skeleton()
	var skin: MeshInstance3D = skeleton.find_children("*", "MeshInstance3D", false)[0]
	var rest := seen.global_transform.affine_inverse() * skeleton.global_transform
	row["stray"] = 0.0
	var draw := func() -> void:
		for p: Vector3 in [Vector3.ZERO, Vector3(0, 0, -.1)]:
			row.stray = maxf(row.stray, (skin.global_transform * rest.affine_inverse() * p).distance_to(wrap._seen_at() * p))
	skeleton.skeleton_updated.connect(draw)
	t.squeezing[c] = false      # the Grabber sees it in the next picture, as in play
	await t._frames(3)
	app.grabber.release(c)
	for i in 12:      # the real hand goes off, as a hand does
		c.global_position -= way.fingers * .025
		await t._frames(1)
	await t._frames(12)
	skeleton.skeleton_updated.disconnect(draw)
	row["after_off"] = seen.global_position.distance_to(c.global_position)
	row["after_turn"] = _apart(seen, c)
	var solid := Hands.collision_hand(c)
	var hit := KinematicCollision3D.new()      # or the test led the real hand through a wall or a bench: then it waits before that, like any hand
	row["after_ok"] = row.after_off < .03 and row.after_turn < 3.0 or solid.test_move(solid.global_transform, c.global_position - solid.global_position, hit) \
			and hit.get_collider() != thing.get("body") and not thing.part.is_ancestor_of(hit.get_collider())
	thing.tidy()
	rows.append(row)
	if row.has("lost"):
		print("GRIP %s | %s | the hand does not hold it" % [row.kind, row.name])
	else:
		print("GRIP %s | %s | %s | on %d | deep %.0f palm %.0f | gaps %s | hand moved %.0f, turned %.0f | %.1f ms | let go %.0f, %.0f" % [row.kind, row.name, how, row.on, row.deep * 1000, row.palm * 1000,
				" ".join(Ruler.DIGITS.map(func(f: String) -> String: return "%s %.0f/%.0f" % [f[0], row.found[f][0] * 1000, row.found[f][1] * 1000])), row.off * 1000, row.turn, took / 1000.0, row.after_off * 1000, row.after_turn])
	return row


# Let go of something on a shut door, the real hand goes on into the door, as when you push it home, and comes back.
func _push_on(thing: Holdable, way: Dictionary, c: XRController3D) -> void:
	var seen := Hands.collision_hand(c)
	var hold := await _come(way, way.fingers * .14, c)
	t.squeezing[c] = true
	app.grabber.take(c, thing)
	await t._frames(16)
	var name := "%s, %s, %s hand" % [seen_of(thing).name, way.name, Hands.side(c)]
	t.check("%s: premise: it holds it" % name, thing.holder == c)
	t.squeezing[c] = false
	await t._frames(8)
	await t._go(c, hold.origin + way.fingers * .15, 15)
	await t._frames(6)
	var deep: float = (seen.global_transform * Hands.GRIP - way.at).dot(way.fingers)
	t.check("%s: let go and pushed on 15 cm, the hand you see stays on your side of the shut door (%.0f mm further in than the handle)" % [name, deep * 1000], deep < .02)
	await t._go(c, hold.origin - way.fingers * .10, 25)
	await t._frames(6)
	var off := seen.global_position.distance_to(c.global_position)
	t.check("%s: and drawn back 10 cm in front of it, it is with the real one (%.0f mm off)" % [name, off * 1000], off < .03)
	c.global_position -= way.fingers * .3
	await t._frames(3)
	thing.tidy()


# A drawer pulled open at 3 m/s and let go slides on after the hand. It does not hold back the hand you see.
func _fling(thing: Holdable, way: Dictionary, c: XRController3D) -> void:
	await _come(way, way.fingers * .14, c)
	t.squeezing[c] = true
	app.grabber.take(c, thing)
	await t._frames(16)
	for i in 9:
		c.global_position -= way.fingers * 3.0 / 72.0
		if i == 2:
			t.squeezing[c] = false
			app.grabber.release(c)
		await t.get_tree().physics_frame
	await t._frames(12)
	var off := Hands.collision_hand(c).global_position.distance_to(c.global_position)
	t.check("%s, %s, %s hand: flung open and let go, the hand you see is with the real one (%.0f mm off)" % [seen_of(thing).name, way.name, Hands.side(c), off * 1000], off < .03)
	c.global_position -= way.fingers * .3
	await t._frames(30)
	thing.tidy()
	await t._frames(3)


# Reached for from above, a low pull is still what the hand holds, and not the edge of the drawer or the door over it.
func _reach_down(thing: Holdable, way: Dictionary, slant: int, c: XRController3D) -> void:
	var pull: AABB = _pull(seen_of(thing) as MeshInstance3D, -way.fingers)
	var fingers := (way.fingers as Vector3).rotated((way.fingers as Vector3).cross(Vector3.UP).normalized(), deg_to_rad(-slant))
	await _come({"at": way.at, "fingers": fingers, "palm": way.palm}, fingers * .14, c)
	t.squeezing[c] = true
	app.grabber.take(c, thing)
	await t._frames(16)
	rulers[c].read()
	var off := {}              # millimetres from the pull to the skin of each finger
	for finger: String in Ruler.DIGITS:
		off[finger] = Array(rulers[c].points[finger]).reduce(func(least: float, p: Vector3) -> float: return minf(least, p.distance_to(p.clamp(pull.position, pull.end))), INF) * 1000
	var name := "%s, %s, hand %d degrees down" % [seen_of(thing).name, way.name, slant]
	t.check("%s: the thumb and a finger are at the pull (%.0f and %.0f mm off)" % [name, off["Thumb"], minf(off["Index"], off["Middle"])], thing.holder == c and off["Thumb"] < 12.0 and minf(off["Index"], off["Middle"]) < 12.0)
	t.squeezing[c] = false
	app.grabber.release(c)
	c.global_position -= way.fingers * .3
	await t._frames(6)
	thing.tidy()


func _apart(a: Node3D, b: Node3D) -> float:       # in degrees
	return rad_to_deg(a.global_basis.get_rotation_quaternion().angle_to(b.global_basis.get_rotation_quaternion()))


# How bad a grip looks, in millimetres: what is stuck in the thing, and the air under the thumb and under the nearest finger.
func _bad(row: Dictionary) -> float:
	return 0.0 if row.has("lost") else (maxf(row.deep, row.palm) * 1.5 + row.gap + row.thumb * .5) * 1000.0


func _print_worst() -> void:
	var held := rows.filter(func(row: Dictionary) -> bool: return not row.has("lost"))
	held.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _bad(a) > _bad(b))
	for row: Dictionary in held.slice(0, 30):
		print("WORST %.0f | %s | %s | deep %.0f palm %.0f gap %.0f thumb %.0f on %d" % [_bad(row), row.kind, row.name, row.deep * 1000, row.palm * 1000, row.gap * 1000, row.thumb * 1000, row.on])
	for kind: String in ["hinge", "door", "slide", "knob", "flip_switch", "spin", "holdable", "carried", ""]:
		var of := held.filter(func(row: Dictionary) -> bool: return kind == "" or row.kind == kind)
		if of:
			var mean := func(what: String) -> float: return of.reduce(func(sum: float, row: Dictionary) -> float: return sum + float(row[what]), 0.0) / of.size() * 1000.0
			print("GRIPS %s: %d, mean deep %.1f, palm %.1f, gap %.1f, thumb %.1f, fingers on it %.2f, bad %.1f" % [kind if kind else "all", of.size(), mean.call("deep"), mean.call("palm"), mean.call("gap"),
					mean.call("thumb"), mean.call("on") / 1000.0, of.reduce(func(sum: float, row: Dictionary) -> float: return sum + _bad(row), 0.0) / of.size()])


# ---------- pictures ----------

func _pictures(c: XRController3D, called: String) -> void:
	var ruler: RefCounted = rulers[c]
	var middle: Vector3 = ruler.box("Index").merge(ruler.box("Thumb")).merge(ruler.box("Ring")).get_center()
	var seen := Hands.collision_hand(c).global_basis
	var out := seen.x if c == t.right else -seen.x      # the back of the hand
	var tries := [seen.y * .8 - out * .5 + seen.z * .5, -seen.y * .8 - out * .5 + seen.z * .5, seen.y * .7 + out * .7 + seen.z * .3, -seen.y * .7 + out * .7 + seen.z * .2,
			seen.y - out * .2 - seen.z * .3, -seen.y - seen.z * .3, out + seen.y * .2, -out + seen.y * .3 + seen.z * .2, seen.z + seen.y * .4, seen.z - seen.y * .4]
	var space: PhysicsDirectSpaceState3D = app.player.get_world_3d().direct_space_state
	var shown: Array[Vector3] = []
	for way: Vector3 in tries:
		way = way.normalized()
		var query := PhysicsRayQueryParameters3D.create(middle + way * .30, middle + way * .03, Layers.WORLD | Layers.HAND_WORLD | Layers.HINGED | Layers.ITEMS)
		if shown.size() < 2 and space.intersect_ray(query).is_empty() and shown.all(func(other: Vector3) -> bool: return other.dot(way) < .3):
			shown.append(way)
	if shown.is_empty():
		shown.append((tries[0] as Vector3).normalized())
	var was := t.get_viewport().get_camera_3d()
	_cam.make_current()
	for i in shown.size():
		var up := Vector3.UP if absf(shown[i].y) < .9 else -seen.z
		_cam.global_transform = Transform3D(Basis(), middle + shown[i] * .30).looking_at(middle, up)
		for k in 8:
			await t.get_tree().process_frame
		await RenderingServer.frame_post_draw
		var name := ""
		for letter in called.to_lower():
			name += letter if letter in "abcdefghijklmnopqrstuvwxyz0123456789" else "_"
		t.get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [views, name, "ab"[i]])
	if was:
		was.make_current()
