# The hand you see on something fixed: a drawer, a lid, a knob, a lever. It is fitted to what is drawn of the thing.
# The box or the hull round it, which its physics uses, is mostly air: fingers shut on that stop in front of nothing.
#
# It is worked out once, as the hand takes hold, in one to two milliseconds on a PC:
# 1. What is there to hold? A knob or a lever is known. Of a drawer, a door or a lid, a small net of rays round the hand
#    finds the pull that stands out of its face, or its lip where the face ends, or only a flat face.
# 2. A small pull is pinched, a long one is wrapped, a lip is taken between the thumb and the fingers. On a flat face the
#    palm or the fingertips lie on it. Of all the ways to do that, the hand turns the least from how it is held.
# 3. Each finger then shuts until its own skin meets the drawing. What is behind the pull (the drawer's front) stops none.
#
# The triangles are the engine's own copy of each mesh. It is made as the house loads (prepare), never as a hand takes hold.
# These copies stay in memory: about 30 MB for the light house, and about 380 MB for the PC's fine one.
extends RefCounted

const GripFit := preload("res://lib/grip_fit.gd")
const Patch := preload("res://lib/scorch_patch.gd")
const INKS := [preload("res://shaders/ink.gdshader"), preload("res://shaders/line.gdshader")]
const STEPS := 16         # a finger is followed from open to shut in so many steps (as many as grip_fit.gd has in a pinch, its NIPS),
const SKIN := 0.0015      # metres: and stops this far off the drawing
const PICKS := 0.011      # metres: how far apart the places are that are watched on the skin of a finger,
const NIP_PICKS := 0.007  # in a pinch,
const PALM := 0.017       # and on the palm
const FAR := 0.07         # metres: the hand is seated from no further off than this
const NET := 7            # the net of rays: so many to each side of the middle,
const MESH := 0.012       # so far apart in metres,
const ABOVE := 0.10       # from so far out of the face
const UNDER := 0.10       # to so far in
const OUT := 0.007        # metres: a pull stands out of the face by more than this
const LOW := 0.003        # metres: what is no higher than this over the face is the face
const SMALL := 0.068      # metres: a pull no longer than this is pinched, a longer one wrapped
const WIDEST := 0.105     # metres: the widest thing a hand can pinch
const LONGEST := 0.30     # metres: something longer is not all handle. It has one on it (a window's sash)
const GRASP := 0.045      # metres: a hand gets round an edge no thicker than this
const NEAREST := 0.15     # metres: a pull this near the grip may be the one it takes, one further off is not
const LEAN := 0.34        # radians: the thumb and the fingers of a pinch may stand so far out of level with the face,
const STEEP := 0.80       # and the hand lean so far from straight in
const EASY := 1.0         # radians: a pinch may turn the hand so far. What it would turn more, up to
const SLANT := 0.60       # so much, the hand stays aslant instead, if there is room for its fingertips
const BESIDE := 0.02      # metres: no finger nearer to the pull than this, and the hand does not hold it
const SUNK := 0.3         # a hold that puts so much more of the hand behind something else (a counter, a wall) than it was is the last choice
const TOO_FAR := 0.20     # metres: the hand you see never goes further than this to its hold,
const MOST := 1.65        # radians: nor is it turned further than this from how you hold yours, about a quarter
const ACROSS := 1.2       # radians: a bar that lies so far across the hand is taken between the thumb and the fingers
const ROOM := 1.5         # behind a bar there must be so many times its own thickness, or no finger gets round it
const THICK := 0.075      # metres: the thickest shaft of a loose tool that is held by its drawing,
const AIR := 0.006        # if its hull stands this far off that shaft
const NEAR := 0.025       # metres: the skin of a finger goes no further than this in one go

var normal := Vector3.ZERO       # of what the last ray() met
var what := ""                   # the hold it chose last: "pinch", "wrap", "lip", "palm" or "tips". For the tests
var _fit: GripFit
var _picks := {}                 # finger -> which of its samples of skin are watched: the side that shuts on things,
var _backs := {}                 # and for each the one on the other side of the finger
var _nips := {}                  # the same for a pinch, in which a finger comes from its side,
var _nip_backs := {}             # with more of them at the fingertips
var _rows := {}                  # "round", "flat", "pinch" -> finger -> its skin at each step from open to shut, in the hand's frame
var _palm := PackedVector3Array()
var _spread := PackedVector3Array()   # the palm and the inside of the straight fingers,
var _straight := PackedVector3Array() # and only those fingers
var _bulk := PackedVector3Array()     # a few places just under the skin of the hand itself, without its fingers
var _pads := []                       # for each step of a pinch, between the pads: [how wide it is there, its middle, the way from the fingers to the thumb, the way it points],
var _ends := []                       # and the same between the very ends of the fingers, for something low
var _pieces := []                # of the thing in hand: [its triangles, from the world to them, and back, the box a finger must be in to meet them]
var _based := false              # there is a face behind the pull,
var _base := Vector3.ZERO        # through here,
var _out := Vector3.ZERO         # and this way is out of it
var _pull := []                  # the pull that was found, from here, to here, and half as thick as this. Empty: nothing stands out of the thing


# For every handle that is fixed, and every tool: the engine's copy of its triangles, while the house loads.
static func prepare(tree: SceneTree) -> void:
	var began := Time.get_ticks_msec()
	var count := 0
	for thing: Holdable in tree.get_nodes_in_group(Holdable.GROUP):
		if fits(thing) or thing is Carried and _is_tool(thing):
			for mesh in _drawn(thing.looks if thing is Carried and thing.looks else thing.part, []):
				mesh.mesh.generate_triangle_mesh()
				count += 1
	print("HANDLES the triangles of %d meshes for the hands, in %d ms" % [count, Time.get_ticks_msec() - began])


static func fits(thing: Holdable) -> bool:
	return thing.locks_hand and not thing is Carried and thing.part is MeshInstance3D


static func _drawn(node: Node3D, found: Array) -> Array:
	var mesh := node as MeshInstance3D
	if mesh and mesh.mesh and mesh.mesh.get_surface_count() > 0:
		var ink := mesh.material_override as ShaderMaterial
		if ink == null or not ink.shader in INKS:
			found.append(mesh)
	for child in node.get_children():
		if child is Node3D and child.visible and not child.has_meta("carried"):
			_drawn(child, found)
	return found


# Once for each hand, as the player is made: which places of its skin to watch, and where they are as a finger shuts.
func learn(fit: GripFit) -> void:
	_fit = fit
	if fit._open.is_empty():
		return
	_rows = {"round": {}, "flat": {}, "pinch": {}}
	for finger: String in fit._digits:
		var picked := _pick(fit._digits[finger][0], fit._digits[finger][6], PICKS)
		_picks[finger] = picked[0]
		_backs[finger] = picked[1]
		var every_second := func(steps: Array) -> Array:
			return range(STEPS + 1).map(func(s: int) -> PackedVector3Array: return steps[s * 2])
		_rows["round"][finger] = every_second.call(fit._digits[finger])
		_rows["flat"][finger] = every_second.call(fit._flat_thumb) if finger == "Thumb" else _rows["round"][finger]
		_rows["pinch"][finger] = fit._pinches[finger].map(func(skin: PackedVector3Array) -> PackedVector3Array: return skin.duplicate())
		# A knob may be so low that it fits between two places on a fingertip. A pinch also watches halfway between them.
		var rows: Array = _rows["pinch"][finger]
		picked = _pick(rows[0], rows[STEPS * 5 / 8], NIP_PICKS)
		var tip := _tip(finger, picked[0])
		for i: int in tip:
			for k: int in tip:
				if i < k and rows[0][i].distance_to(rows[0][k]) < .016:
					picked[0].append(rows[0].size())
					picked[1].append(picked[1][picked[0].find(i)])
					for skin: PackedVector3Array in rows:
						skin.append((skin[i] + skin[k]) * .5)
		_nips[finger] = picked[0]
		_nip_backs[finger] = picked[1]
	# The palm: of every little square of it, the skin that is furthest forward.
	var best := {}
	for p in fit._open:
		var forward := -p.x * fit._side
		if forward < 0.030 and p.y > -0.045 and p.y < 0.035 and p.z > -0.045 and p.z < 0.065:
			var square := Vector2i(roundi(p.y / PALM), roundi(p.z / PALM))
			if not best.has(square) or forward > -(best[square] as Vector3).x * fit._side:
				best[square] = p
	_palm = PackedVector3Array(best.values())
	_spread = _palm.duplicate()
	for finger: String in ["Index", "Middle", "Ring"]:
		for i: int in _picks[finger]:
			_straight.append(_rows["flat"][finger][0][i])
	_spread.append_array(_straight)
	var coarse := {}
	for p in fit._open:
		if p.z > -.02 and p.z < .09:
			coarse[(p / .035).round()] = p.move_toward(Hands.GRIP, .010)
	_bulk = PackedVector3Array(coarse.values())
	for s in STEPS + 1:
		_measure_pinch(s)


# Of a finger that goes from one place to another, the skin that gets there first, some way apart, and for each what is
# behind it, on the other side of the finger.
func _pick(open: PackedVector3Array, later: PackedVector3Array, apart: float) -> Array:
	var inside := []     # [how squarely it faces what the finger shuts on, itself, the one behind it]
	for i in open.size():
		var way := (later[i] - open[i]).normalized()
		var middle := Vector3.ZERO
		var near := 0
		for p in open:
			if p.distance_squared_to(open[i]) < .0004:
				middle += p
				near += 1
		var off := open[i] - middle / near
		var faces := off.normalized().dot(way)
		if faces > 0.25:
			var back := i
			for k in open.size():
				if open[k].distance_squared_to(open[i] - off * 2.4) < open[back].distance_squared_to(open[i] - off * 2.4):
					back = k
			inside.append([faces, i, back])
	inside.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var picks := PackedInt32Array()
	var backs := PackedInt32Array()
	for one: Array in inside:
		var spare := true
		for i in picks:
			spare = spare and open[i].distance_to(open[one[1]]) > apart
		if spare:
			picks.append(one[1])
			backs.append(one[2])
	return [picks, backs]


# The pads of a pinch: where the skin of the thumb and of the first two fingers come nearest to each other.
func _measure_pinch(s: int) -> void:
	var rows: Dictionary = _rows["pinch"]
	var thumb: PackedVector3Array = rows["Thumb"][s]
	var at_fingers := Vector3.ZERO
	var at_thumb := Vector3.ZERO
	for finger: String in ["Index", "Middle"]:
		var skin: PackedVector3Array = rows[finger][s]
		var least := INF
		var pad := Vector3.ZERO
		var other := Vector3.ZERO
		for i in _tip(finger, _picks[finger]):       # not further back: the web of the thumb is always near
			for k in _tip("Thumb", _picks["Thumb"]):
				if skin[i].distance_squared_to(thumb[k]) < least:
					least = skin[i].distance_squared_to(thumb[k])
					pad = skin[i]
					other = thumb[k]
		at_fingers += pad * .5
		at_thumb += other * .5
	var line := (at_thumb - at_fingers).normalized()
	var ahead := ((at_thumb + at_fingers) * .5 - Vector3(0, 0, .08)).slide(line).normalized()
	for twice in 2:                    # square to all three fingertips: then none of them stands higher than another
		var index := _end(rows["Index"][s], ahead, line, .004)
		var level := (_end(rows["Middle"][s], ahead, line, .004) - index).cross(_end(thumb, ahead, -line, .004) - index).normalized()
		ahead = level if level.dot(ahead) > 0.0 else -level
	_pads.append(_between(s, ahead, line, .014))
	_ends.append(_between(s, ahead, line, .006))


func _between(s: int, ahead: Vector3, line: Vector3, margin: float) -> Array:
	var rows: Dictionary = _rows["pinch"]
	var fingers := (_end(rows["Index"][s], ahead, line, margin) + _end(rows["Middle"][s], ahead, line, margin)) * .5
	var thumb := _end(rows["Thumb"][s], ahead, -line, margin)
	return [fingers.distance_to(thumb), (fingers + thumb) * .5, (thumb - fingers).normalized(), ahead]


# Of the last few millimetres of a finger (`margin`), the skin that is nearest to the other side.
func _end(skin: PackedVector3Array, ahead: Vector3, inner: Vector3, margin: float) -> Vector3:
	var far := -INF
	for p in skin:
		far = maxf(far, p.dot(ahead))
	var best := skin[0]
	var most := -INF
	for p in skin:
		if p.dot(ahead) > far - margin and p.dot(inner) > most:
			most = p.dot(inner)
			best = p
	return best


func _tip(finger: String, picks: PackedInt32Array) -> Array:
	var open: PackedVector3Array = _fit._digits[finger][0]
	var end := open[0]
	for p in open:
		if p.distance_squared_to(Vector3(0, 0, .05)) > end.distance_squared_to(Vector3(0, 0, .05)):
			end = p
	return Array(picks).filter(func(i: int) -> bool: return open[i].distance_to(end) < .027)


# ---------- what is drawn ----------

func _look(top: Node3D, near: AABB) -> bool:
	_pieces.clear()
	for mesh: MeshInstance3D in _drawn(top, []):
		var pose := mesh.global_transform
		if near.intersects(pose * mesh.mesh.get_aabb()):
			var tris := mesh.mesh.generate_triangle_mesh()
			if tris:
				_pieces.append([tris, pose.affine_inverse(), pose, mesh.mesh.get_aabb().grow(NEAR / pose.basis.get_scale().abs()[pose.basis.get_scale().abs().min_axis_index()])])
	return not _pieces.is_empty()


# How far along the way from one point to another the drawing is met, 0 to 1. INF: not at all.
func ray(from: Vector3, to: Vector3) -> float:
	var first := INF
	for piece: Array in _pieces:
		var start: Vector3 = piece[1] * from
		var end: Vector3 = piece[1] * to
		var hit := Patch.meet(piece[0], start, end)
		if hit:
			var share := start.distance_to(hit.position) / start.distance_to(end)
			if share < first:
				first = share
				normal = ((piece[2] as Transform3D).basis * hit.normal).normalized()
	return first


func _height(p: Vector3) -> float:
	return (p - _base).dot(_out) if _based else INF


# ---------- the hold ----------

# Where the hand you see sits on the thing, given where it is now and where your `real` one is, and in `bends` how far each finger shuts.
# `bends` stays empty if there is nothing drawn to hold: then the hand stays as it is.
func hold(thing: Holdable, hand: Transform3D, real: Transform3D, bends: Dictionary) -> Transform3D:
	if _rows.is_empty() or not fits(thing):
		return hand
	var grip := hand * Hands.GRIP
	if not _look(thing.part, AABB(grip, Vector3.ZERO).grow(0.24)):
		return hand
	_pull = []
	var at := _hold(thing, hand, bends)
	var sunk := _sunk(thing, hand, hand) + SUNK
	var good := at.origin.distance_to(hand.origin) <= TOO_FAR and _turn(at, hand) <= MOST and not _walled(thing.part, hand, at) \
			and minf(_off_pull(hand * Hands.GRIP), _off_pull(real * Hands.GRIP)) < NEAREST
	if good and _sunk(thing, hand, at) <= sunk:
		return at
	var first := [bends.duplicate(), what, _fit.flat, _fit.pinch]
	bends.clear()
	var other := _as_it_is(hand, bends)
	if bends.is_empty() and real.origin.distance_to(hand.origin) < TOO_FAR:      # it was stopped short of it, by a car's grille under the hood
		other = _as_it_is(real, bends)
	# To come out from behind a counter it goes no further than it would have gone: not up a window from the lift on its sash.
	var near := not good or other.origin.distance_to(hand.origin) <= at.origin.distance_to(hand.origin)
	if not bends.is_empty() and near and _sunk(thing, hand, other) <= sunk:
		return other
	bends.clear()
	what = ""
	if not good:
		return hand
	bends.assign(first[0])       # better half behind the counter and on the handle than beside it and on nothing
	what = first[1]
	_fit.flat = first[2]
	_fit.pinch = first[3]
	return at


# Whether a wall or a frame lies between the hand and its hold: then you would see it come out on the other side of that.
func _walled(part: Node3D, hand: Transform3D, at: Transform3D) -> bool:
	var way := PhysicsRayQueryParameters3D.create(hand * Hands.GRIP, at * Hands.GRIP, Layers.WORLD)
	return not part.get_world_3d().direct_space_state.intersect_ray(way).is_empty()


# How much of the hand, 0 to 1, would be behind something else there, seen from where it is now.
func _sunk(thing: Holdable, hand: Transform3D, at: Transform3D) -> float:
	var body := thing.get("body") as CollisionObject3D
	var look := PhysicsRayQueryParameters3D.create(hand * Vector3(0, 0, .03), Vector3.ZERO, Layers.WORLD | Layers.HAND_WORLD, [body.get_rid()] if body else [])
	var space := thing.part.get_world_3d().direct_space_state
	var count := 0
	for p in at * _bulk:
		look.to = p
		if not space.intersect_ray(look).is_empty():
			count += 1
	return float(count) / _bulk.size()


func _turn(at: Transform3D, hand: Transform3D) -> float:
	return at.basis.get_rotation_quaternion().angle_to(hand.basis.get_rotation_quaternion())


# A hammer, a ladle, a racket: loose and long, and the hull its physics has is mostly air beside the shaft. There the hand
# shuts round what is drawn. Where the hull lies close to the drawing (a bottle, a glass) `bends` stays empty: grip_fit.gd
# knows how to hold those.
func hold_loose(thing: Carried, hand: Transform3D, bends: Dictionary) -> Transform3D:
	if _rows.is_empty() or not _is_tool(thing):
		return hand
	var pose := thing.body.global_transform
	var half := thing.box.size * .5
	var long := half.max_axis_index()
	var along := pose.basis[long].normalized()
	var one := (long + 1) % 3
	var two := (long + 2) % 3
	if half[one] < half[two]:
		one = two
		two = (long + 1) % 3
	var line := pose.basis[one].normalized()
	var through := pose.basis[two].normalized()
	var wide := half[one]
	var deep := half[two] + .01
	var middle := pose * thing.box.get_center()
	var grip := hand * Hands.GRIP - middle
	middle += along * clampf(grip.dot(along), .035 - half[long], half[long] - .035)
	if not _look(thing.looks if thing.looks else thing.part, AABB(middle, Vector3.ZERO).grow(.16)):
		return hand
	# Across it there, what is drawn: of two shafts side by side (pliers), the one the hand is nearer to.
	var best := Vector2(INF, INF)
	var run := Vector2(INF, INF)
	for step in ceili(wide / .003) * 2 + 3:
		var off := step * .003 - ceilf(wide / .003) * .003 - .0041      # never just at its middle: there two triangles may meet, and a ray slips through
		var here := middle + line * off
		if ray(here + through * deep, here - through * deep) < INF:
			run = Vector2(minf(run.x, off), off)
			if best.x == INF or run.x == best.x or absf((run.x + run.y) * .5 - grip.dot(line)) < absf((best.x + best.y) * .5 - grip.dot(line)):
				best = run
		else:
			run = Vector2(INF, INF)
	if best.x == INF:
		return hand
	middle += line * (best.x + best.y) * .5
	var top := deep - ray(middle + through * deep, middle - through * deep) * deep * 2.0
	var under := ray(middle - through * deep, middle + through * deep) * deep * 2.0 - deep
	middle += through * (top + under) * .5
	var size := Vector2(best.y - best.x + .003, top - under)
	var beside := [line * (size.x * .5 + AIR), -line * (size.x * .5 + AIR), through * (size.y * .5 + AIR), -through * (size.y * .5 + AIR)]
	if maxf(size.x, size.y) > THICK or not beside.any(func(off: Vector3) -> bool: return thing.touches(middle + off, .001)):
		return hand
	_based = false
	var at := _wrap(middle, along, 0.0, maxf(size.x, size.y), hand, bends)
	# Something beside the shaft may be in the way of a finger (a bunch of keys, the head of a brush): the hull it is.
	var kind := "flat" if _fit.flat else "round"
	if at.origin.distance_to(hand.origin) > TOO_FAR or _picks.keys().any(func(finger: String) -> bool: return _in_it(at, kind, finger, int(bends[finger] * STEPS))):
		bends.clear()
		return hand
	return at


static func _is_tool(thing: Carried) -> bool:
	var sizes := _sorted(thing.box.size)
	return sizes[2] > .12 and sizes[2] > sizes[1] * 1.25 and thing.body and not thing.body.has_meta(&"plate") and thing.grip_pose == Transform3D.IDENTITY


func _hold(thing: Holdable, hand: Transform3D, bends: Dictionary) -> Transform3D:
	_based = false
	var look := (-hand.basis.z - hand.basis.x * _fit._side).normalized()    # the way the open hand is turned to
	var handle: Node3D = thing.part
	if thing is Door:
		handle = null
		for knob: Node3D in thing.knobs:
			if knob.global_position.distance_to(hand * Hands.GRIP) < (NEAREST if handle == null else handle.global_position.distance_to(hand * Hands.GRIP)):
				handle = knob
	elif thing is Hinge and thing._pull:
		handle = thing._pull
	var centre: Vector3 = thing.part.global_transform * thing.part.mesh.get_aabb().get_center()
	if handle is MeshInstance3D and handle != thing.part and not _is_plain(handle):
		centre = handle.global_transform * handle.mesh.get_aabb().get_center()
	elif handle is MeshInstance3D and (handle != thing.part or _is_handle(thing)):
		var out := -look
		if handle == thing.part and _off_box(handle, hand) > .04:      # a sink's spout: a post, and the arm that you take
			var near := INF
			for piece: MeshInstance3D in _drawn(thing.part, []):
				var far := _off_box(piece, hand)
				if far < near and _size(piece)[_size(piece).max_axis_index()] > .05 and _is_plain(piece):
					near = far
					handle = piece
			if handle != thing.part:
				return _on_piece(handle, out, false, hand, bends)
		if thing is Knob:
			out = (handle.global_basis * thing.axis).normalized()
			_based = true
		elif thing is Hinge:
			out = thing.body.global_basis * thing._rest.basis.inverse() * thing._face
			_based = true
		var middle: Vector3 = handle.global_transform * handle.mesh.get_aabb().get_center()
		if _based:
			out *= -1.0 if (hand * Vector3(0, 0, .03) - middle).dot(out) < 0.0 else 1.0
		return _on_piece(handle, out, handle != thing.part, hand, bends)
	return _on_face(_front(thing, hand, look), centre, hand, bends)


# A door's knob or lever is held as a whole. A big plate with a grip on it is not: the net of rays finds the grip.
func _is_plain(handle: MeshInstance3D) -> bool:
	var sizes := _sorted(_size(handle))
	return sizes[2] < WIDEST or sizes[1] < SMALL


# How far the hand's grip is from the box round a piece.
func _off_box(piece: MeshInstance3D, hand: Transform3D) -> float:
	var grip := piece.global_transform.affine_inverse() * (hand * Hands.GRIP)
	var box := piece.mesh.get_aabb()
	return (piece.global_transform * grip.clamp(box.position, box.end)).distance_to(hand * Hands.GRIP)


# Whether the whole of it is something to take between the fingers or to shut them round: a knob, a lever, a bar.
func _is_handle(thing: Holdable) -> bool:
	if thing is Slide:
		return false
	var sizes := _sorted(_size(thing.part))
	return sizes[1] < (.05 if thing is Hinge else WIDEST) and sizes[2] < LONGEST


# A hand lets go of something fixed and glides from its hold to where your real hand is. Straight there, its open fingers
# may go through what they held. Then this is how far it swings out on the way, in the controller's frame (`real`): off
# the back of the hand, or back along its fingers. ZERO: straight on, for that is clear, or no other way is any better.
func way_out(thing: Node3D, from: Transform3D, to: Transform3D, real: Basis) -> Vector3:
	if _rows.is_empty() or not thing is MeshInstance3D or thing.has_meta("carried"):
		return Vector3.ZERO
	if from.origin.distance_to(to.origin) > .3 or not _look(thing, AABB(from.origin, Vector3.ZERO).expand(to.origin).grow(.14)):
		return Vector3.ZERO
	var side: float = _fit._side
	var best := Vector3.ZERO
	var least := 1 << 30
	for way: Vector3 in [Vector3.ZERO, Vector3(.045 * side, 0, 0), Vector3(.03 * side, 0, .045), Vector3(0, 0, .07)]:
		var through := 0
		var was := from * _straight
		for still: float in [.75, .4, 0.0]:
			var next := to.interpolate_with(from, still)
			next.origin += real * way * sin(PI * still)
			var now := next * _straight
			for i in was.size():
				if ray(was[i], now[i]) < INF:
					through += 1
			if through >= least:
				break
			was = now
		if through < least:
			least = through
			best = way
		if least == 0:
			break
	return best


static func _sorted(size: Vector3) -> Array:       # the least first
	var sizes := [size.x, size.y, size.z]
	sizes.sort()
	return sizes


func _size(mesh: MeshInstance3D) -> Vector3:
	return mesh.mesh.get_aabb().size * mesh.global_basis.get_scale()


# Which way the face of the thing looks where the hand is.
func _front(thing: Holdable, hand: Transform3D, look: Vector3) -> Vector3:
	if not thing is Hinge:
		return _outside(thing, hand)
	if thing._in_face:
		var out: Vector3 = thing.body.global_basis * thing._rest.basis.inverse() * thing._face
		if thing.body.freeze and not thing is Door:   # shut: only the side it opens to can be reached
			var swings: Vector3 = thing._axis.cross(thing.body.global_transform * thing._box.get_center() - thing._pivot) * (1.0 if thing.high + thing.low >= 0.0 else -1.0)
			return out if out.dot(swings) > 0.0 else -out
		return -out if out.dot(look) > 0.0 else out
	var best := Vector3.ZERO
	var least := INF
	var from := hand * Vector3(0, 0, .03) - look * .04
	for way: Vector3 in [look, -hand.basis.z, -hand.basis.x * _fit._side]:
		var far := ray(from, from + way * .30)
		if far < least:
			least = far
			best = normal
	return best


# A drawer comes out toward you, but a sliding door goes along the wall and a window up. So the face is the side of it
# that the hand is at, and if that is hard to say, the side a drawer comes out to.
func _outside(thing: Holdable, hand: Transform3D) -> Vector3:
	var slides: Vector3 = thing._axis if thing is Slide else Vector3.ZERO
	var pose := thing.part.global_transform
	var box: AABB = (thing.part as MeshInstance3D).mesh.get_aabb()
	var size := _size(thing.part)
	var from := pose.affine_inverse() * (hand * Hands.GRIP) - box.get_center()
	var best := slides
	var most := -INF
	for i in 3:
		var way := pose.basis[i].normalized()
		var off := absf(from[i]) * pose.basis[i].length() - size[i] * .5
		if absf(way.dot(slides)) > .9:
			off += .03
		if off > most:
			most = off
			best = way if from[i] > 0.0 else -way
	return best


# A knob, a lever, a chain's ball: its own box says how big it is, and which way it is long. `on_leaf`: it rides on a
# door, whose face is behind it.
func _on_piece(piece: MeshInstance3D, out: Vector3, on_leaf: bool, hand: Transform3D, bends: Dictionary) -> Transform3D:
	var pose := piece.global_transform
	var box := piece.mesh.get_aabb()
	var sizes := _size(piece)
	var axes: Array[Vector3] = [pose.basis.x.normalized(), pose.basis.y.normalized(), pose.basis.z.normalized()]
	var through := -1
	for i in 3:
		if not _based and i == sizes.max_axis_index():      # a lever is not taken by its end
			continue
		if through < 0 or absf(axes[i].dot(out)) > absf(axes[through].dot(out)):
			through = i
	var one := (through + 1) % 3
	var two := (through + 2) % 3
	if sizes[one] < sizes[two]:
		one = two
		two = (through + 1) % 3
	if _based:
		out = axes[through] * signf(axes[through].dot(out))
	var middle := pose * box.get_center()
	var high := sizes[through]
	_out = out
	_base = middle - out * high * .5
	if on_leaf:                       # its box may go right through the leaf
		high = _beside(middle + out * high * .5, high, axes[one], sizes[one], sizes[two])
		middle = _base + out * high * .5
	if _based:                        # it may stand on a plate of its own, and be small itself: a lock's thumb-turn
		for i: int in [one, two]:
			var ends := _across(middle, axes[i], high, high * .5, sizes[i] * .5)
			if ends.y > ends.x:
				middle += axes[i] * (ends.x + ends.y) * .5
				sizes[i] = ends.y - ends.x + .003
		if sizes[one] < sizes[two]:
			one = two
			two = 3 - through - one
	return _on_pull(middle, high, axes[one], sizes[one], sizes[two], hand, bends)


# From where to where, along a line across a pull, something stands higher over the face than `low`. INF, -INF: nothing does.
func _across(middle: Vector3, line: Vector3, high: float, low: float, reach: float) -> Vector2:
	var ends := Vector2(INF, -INF)
	var top := middle + _out * (high + .02 - _height(middle))
	for step in range(-ceili(reach / .003), ceili(reach / .003) + 1):
		var p := top + line * step * .003
		if ray(p, p - _out * (high + .02 - low)) < INF:
			ends = Vector2(minf(ends.x, step * .003), maxf(ends.y, step * .003))
	return ends


# Feels for the face close beside a pull: a door may be higher there than elsewhere (the frame round its window). Gives
# how far the top of the pull stands out of that.
func _beside(top: Vector3, high: float, along: Vector3, length: float, width: float) -> float:
	var level := []
	var across := _out.cross(along)
	for off: Vector3 in [across * (width * .5 + .012), -across * (width * .5 + .012), along * (length * .5 + .012), -along * (length * .5 + .012)]:
		var far := ray(top + off + _out * .02, top + off - _out * (high + .06))
		if far < INF:
			level.append(far * (high + .08) - .02)
	if level:
		high = maxf(_middle(level), .008)
	_base = top - _out * high
	return high


# A pull: its middle, how far it stands out, which way it is long, and how long and how wide it is.
func _on_pull(middle: Vector3, high: float, along: Vector3, length: float, width: float, hand: Transform3D, bends: Dictionary) -> Transform3D:
	var half := along * maxf(0.0, length - width) * .5
	_pull = [middle - half, middle + half, maxf(width, high) * .5]
	if length < SMALL or length < WIDEST and width > length * .75:
		return _pinch(middle, high, along if length > width * 1.35 else Vector3.ZERO, width, hand, bends)
	if width > WIDEST:
		return _lay(middle + _out * high * .5, hand, bends)
	if _based and width < .055:       # one with no room behind it for fingers is pinched across, wherever the hand is
		var across := _out.cross(along)
		var low := middle - _out * (high * .5 - minf(width * ROOM, high - .003))
		var here := along * clampf((hand * Hands.GRIP - middle).dot(along), .03 - length * .5, length * .5 - .03)
		if ray(low + here - across * .08, low + here + across * .08) < INF:
			return _pinch(middle + here, high, along, width, hand, bends)
	var at := _wrap(middle + _out * (high - minf(high, width)) * .5, along, length, minf(high, width), hand, bends)
	if _turn(at, hand) < ACROSS:
		return at
	# The bar lies across the hand. A thumb on the one side of it and the fingers on the other take less turning.
	var nip := {}
	var flat: bool = _fit.flat
	var here := along * clampf((hand * Hands.GRIP - middle).dot(along), .03 - length * .5, length * .5 - .03)
	var pinched := _pinch(middle + here, high, along, width, hand, nip)
	if _turn(pinched, hand) < _turn(at, hand) - .2:
		bends.assign(nip)
		return pinched
	_fit.flat = flat
	_fit.pinch = false
	what = "wrap"
	return at


# A net of rays into the face, round the place the hand is at.
func _on_face(out: Vector3, centre: Vector3, hand: Transform3D, bends: Dictionary) -> Transform3D:
	if out == Vector3.ZERO:
		return hand
	var aim := hand * Vector3(0, 0, -.045)
	var right := out.cross(Vector3.UP if absf(out.y) < .9 else Vector3.RIGHT).normalized()
	var up := right.cross(out).normalized()
	var span := NET * 2 + 1
	# First how high the thing is under the hand: it may be an open lid, or a face that is bent.
	var top := INF
	for shift: float in [0.0, .03, .06, .09, .12]:       # the hand may be held up in front of its edge
		aim += (centre - aim).slide(out).normalized() * (.03 if shift > 0.0 else 0.0)
		top = ray(aim + out * .20, aim - out * .20)
		if top < INF:
			break
	if top == INF:
		return hand
	aim += out * (.20 - top * .40)
	var heights := PackedFloat32Array()
	heights.resize(span * span)
	for i in span:
		for k in span:
			var p := aim + right * (i - NET) * MESH + up * (k - NET) * MESH
			var far := ray(p + out * ABOVE, p - out * UNDER)
			heights[i * span + k] = ABOVE - far * (ABOVE + UNDER) if far < INF else -INF
	# The face may slope or bow: lay a plane along it. Most steps between neighbours are on the face itself.
	var slopes := [[], []]
	for i in span - 1:
		for k in span - 1:
			var h := heights[i * span + k]
			if h > -INF:
				if heights[(i + 1) * span + k] > -INF:
					slopes[0].append(heights[(i + 1) * span + k] - h)
				if heights[i * span + k + 1] > -INF:
					slopes[1].append(heights[i * span + k + 1] - h)
	var tilt := Vector2(_middle(slopes[0]), _middle(slopes[1])) / MESH
	var level := []
	for i in span:
		for k in span:
			var c := i * span + k
			if heights[c] > -INF:
				heights[c] -= tilt.dot(Vector2(i - NET, k - NET)) * MESH
				level.append(heights[c])
	var face := _middle(level)
	_out = (out - right * tilt.x - up * tilt.y).normalized()
	_base = aim + out * face
	_based = true
	# What stands out of it, in pieces that hang together. The piece nearest to the hand is its pull.
	var seen := {}
	var pull := []
	var near := INF
	for c in heights.size():
		if heights[c] < face + OUT or seen.has(c):
			continue
		var piece := [c]
		seen[c] = true
		var at := 0
		var least := INF
		while at < piece.size():
			var i: int = piece[at] / span
			var k: int = piece[at] % span
			at += 1
			least = minf(least, Vector2(i - NET, k - NET).length())
			for next: Vector2i in [Vector2i(i + 1, k), Vector2i(i - 1, k), Vector2i(i, k + 1), Vector2i(i, k - 1)]:
				var n := next.x * span + next.y
				if next.x >= 0 and next.y >= 0 and next.x < span and next.y < span and not seen.has(n) and heights[n] >= face + OUT:
					seen[n] = true
					piece.append(n)
		if least < near and piece.size() < span * span * .5 and _is_sheer(piece, heights, span, face + OUT):
			near = least
			pull = piece
	if pull:
		# It may be a pull on something that itself stands out, and is flat: the frame round a window, a plate.
		var tall := pull.map(func(c: int) -> float: return heights[c])
		var plate := _middle(tall)
		var more := pull.filter(func(c: int) -> bool: return heights[c] > plate + OUT)
		if more and more.size() < pull.size() * .5 and tall.filter(func(h: float) -> bool: return absf(h - plate) < .004).size() > pull.size() * .5:
			pull = more
			face = plate
			_base = aim + out * face
		return _found(pull, heights, face, span, aim + out * face, right, up, hand, bends)
	# No pull. The lip, if the face ends near the hand: from the face to the air beyond it.
	var beyond := Vector2.ZERO
	var edge := Vector2.ZERO
	var count := 0
	var closest := INF
	for pass_ in 2:
		for i in range(1, span - 1):
			for k in range(1, span - 1):
				var h := heights[i * span + k]
				if h < face - .03:
					continue
				for way: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if heights[(i + way.x) * span + k + way.y] < h - .03:
						var here := Vector2(i - NET, k - NET) + Vector2(way) * .5
						if pass_ == 0:
							closest = minf(closest, here.length())
						elif here.length() < closest + 2.5:
							beyond += Vector2(way)
							edge += here
							count += 1
	if count > 0 and closest < 6.5 and beyond.length() > count * .4:
		edge = edge / count * MESH
		beyond = beyond.normalized()
		return _on_lip(aim + out * face + right * edge.x + up * edge.y, (right * beyond.x + up * beyond.y).slide(_out).normalized(), hand, bends)
	return _lay(aim + out * face, hand, bends)


# A pull stands out with steep sides. The bow of a car's hood is high in the middle too, but rises by and by.
func _is_sheer(piece: Array, heights: PackedFloat32Array, span: int, low: float) -> bool:
	var drop := 0.0
	var count := 0
	for c: int in piece:
		for way: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var i := c / span + way.x
			var k := c % span + way.y
			if i >= 0 and k >= 0 and i < span and k < span and heights[i * span + k] < low and heights[i * span + k] > -INF:
				drop += heights[c] - heights[i * span + k]
				count += 1
	return count == 0 or drop > OUT * count


func _middle(values: Array) -> float:
	if values.is_empty():
		return 0.0
	values.sort()
	return values[values.size() / 2]


# The net has found a pull: which way it lies, and then, with finer rays across it, how big it is.
func _found(cells: Array, heights: PackedFloat32Array, face: float, span: int, zero: Vector3, right: Vector3, up: Vector3, hand: Transform3D, bends: Dictionary) -> Transform3D:
	var middle := Vector2.ZERO
	var high := 0.0
	for c: int in cells:
		middle += Vector2(c / span - NET, c % span - NET)
		high = maxf(high, heights[c] - face)
	middle /= cells.size()
	var xx := 0.0
	var yy := 0.0
	var xy := 0.0
	for c: int in cells:
		var d := Vector2(c / span - NET, c % span - NET) - middle
		xx += d.x * d.x
		yy += d.y * d.y
		xy += d.x * d.y
	var angle := .5 * atan2(2.0 * xy, xx - yy)
	var along2 := Vector2(cos(angle), sin(angle))
	var ends := Vector2(INF, -INF)
	for c: int in cells:
		var d := (Vector2(c / span - NET, c % span - NET) - middle).dot(along2)
		ends = Vector2(minf(ends.x, d), maxf(ends.y, d))
	var along := (right * along2.x + up * along2.y).slide(_out).normalized()
	var across := _out.cross(along)
	var on := func(v: Vector2) -> Vector3: return zero + (right * v.x + up * v.y) * MESH
	var centre: Vector3 = on.call(middle)
	centre -= _out * _height(centre)
	var length := (ends.y - ends.x + 1.0) * MESH
	if length > WIDEST:     # a long one is held where the hand is, not at its middle
		var here := (zero - centre).dot(along)
		var room := maxf(length * .5 - .04, 0.0)
		centre += along * clampf(here, ends.x * MESH + minf(room, .04), ends.y * MESH - minf(room, .04))
	for line: Vector3 in ([across, along, across] if length < WIDEST else [across]):
		var found := _across(centre, line, high, maxf(OUT * .7, high * .4), WIDEST * .5 + .005)      # what is lower is a plate it stands on
		if found.y >= found.x:
			centre += line * (found.x + found.y) * .5
			if line == across:
				ends.x = found.y - found.x + .003
			else:
				length = found.y - found.x + .003
	var width := minf(ends.x, length) if ends.x > 0.0 else MESH
	if ends.x > length:
		along = across
		length = ends.x
	high = _beside(centre + _out * high, high, along, length, width)
	return _on_pull(_base + _out * high * .5, high, along, length, width, hand, bends)


# ---------- the four holds ----------

# Between the thumb and the first fingers. `along`: the way it is long, if it is. `flat`: there is no pull at all, and
# the fingertips stand on the face.
func _pinch(middle: Vector3, high: float, along: Vector3, width: float, hand: Transform3D, bends: Dictionary, flat := false) -> Transform3D:
	var table := _ends if _based and high < .028 else _pads
	var s := 0
	while s < STEPS - 1 and table[s + 1][0] > width + .002:
		s += 1
	var part := clampf((table[s][0] - width - .002) / maxf(table[s][0] - table[s + 1][0], .0001), 0.0, 1.0)
	var pads: Vector3 = (table[s][1] as Vector3).lerp(table[s + 1][1], part)
	var own_line := (table[s][2] as Vector3).slerp(table[s + 1][2], part).normalized()
	var own_ahead := (table[s][3] as Vector3).slerp(table[s + 1][3], part).slide(own_line).normalized()
	var own := Basis(own_line, own_ahead, own_line.cross(own_ahead)).transposed()
	var line := hand.basis * own_line
	if along != Vector3.ZERO:
		line = line.slide(along)
	if line.length() < .05:
		line = _out.cross(along) if along != Vector3.ZERO else hand.basis.y
	line = line.normalized()
	var ahead := hand.basis * own_ahead
	var basis := Basis()
	var slants := [0.0]                              # how much of its slant the hand may keep: the most first
	var turned := 0.0
	if not _based:
		ahead = ahead.slide(line).normalized()
		basis = Basis(line, ahead, line.cross(ahead)) * own
	else:
		# Something low is out of reach of one finger if the hand slants, and something wide is in the way of all.
		var steep := .1 if flat else clampf(1.0 - width * 10.0, .1, minf(STEEP, high * 16.0))
		var lean := minf(LEAN, atan2(high, width) * .4)
		basis = _level(line, ahead, lean, steep) * own
		if flat:
			return _on_tips(Transform3D(basis, middle - basis * pads), s, bends)
		turned = _turn(Transform3D(basis, Vector3.ZERO), hand)
		if turned > EASY:                             # its thumb goes to whatever side of the pull turns it the least
			var side := _out.cross(along if along != Vector3.ZERO else Vector3.UP if absf(_out.y) < .8 else Vector3.RIGHT).normalized()
			var sides := 2 if along != Vector3.ZERO else 12
			for n in sides:
				var way := (side.rotated(_out, TAU * n / sides) * cos(lean) + _out * sin(lean) * signf(line.dot(_out))).normalized()
				var other := _level(way, ahead, lean, steep) * own
				var turns := _turn(Transform3D(other, Vector3.ZERO), hand)
				if turns < turned:
					turned = turns
					basis = other
			if turned > EASY:
				slants = [SLANT, SLANT * .5, maxf(0.0, turned - MOST + .03)]      # the last one turns as far as it may
	var square := basis.get_rotation_quaternion()
	var at := Transform3D()
	var held := s + part
	for kept: float in slants:
		if kept > 0.0:
			basis = Basis(square.slerp(hand.basis.get_rotation_quaternion(), clampf(turned - EASY, 0.0, kept) / turned))
		elif slants.size() > 1:
			basis = Basis(square)
		var deep := middle
		if _based:                                      # the pads halfway up it, the fingertips just off the face
			var room := _tips_under(basis, pads, s) + LOW + SKIN
			if kept != slants.back() and (room > high * 1.1 or turned - kept > MOST):
				continue
			deep += _out * (clampf(room, high * .5, high * (.85 if kept == slants.back() else 1.1)) - high * .5)
		at = Transform3D(basis, deep - basis * pads)
		bends.clear()
		_shut("pinch", at, s, bends)
		if bends.has("Thumb") and (bends.has("Index") or bends.has("Middle")):      # else it holds nothing between them
			break
	var both := (float(bends.get("Index", held)) + float(bends.get("Middle", held))) * .5
	for finger: String in _picks:
		if not bends.has(finger):
			bends[finger] = both if finger != "Thumb" else held
			while _based and finger != "Thumb" and bends[finger] < STEPS and _under(at, "pinch", finger, roundi(bends[finger])) > .003:
				bends[finger] += 1.0                # it is beside the knob: it curls up rather than go into the face
		bends[finger] = _fit.pinch_curl(minf(bends[finger], STEPS) / STEPS)
	_fit.flat = false
	_fit.pinch = true
	what = "pinch"
	return at


# How a pinch lies on the face: the way from the fingers to the thumb, `line`, level with it, or one of them would be in
# it, and the way they point, `ahead`, no more than `steep` from straight in.
func _level(line: Vector3, ahead: Vector3, lean: float, steep: float) -> Basis:
	var off := asin(clampf(line.dot(_out), -1, 1))
	if absf(off) > lean:
		line = line.slide(_out).normalized() * cos(lean) + _out * sin(lean) * signf(off)
	ahead = ahead.slide(line).normalized()
	var straight := (-_out).slide(line).normalized()
	var turned := ahead.angle_to(straight)
	if turned > steep:
		ahead = straight.slerp(ahead, steep / turned)
	return Basis(line, ahead, line.cross(ahead))


# How much nearer to the face the tips of a pinch are than its pads.
func _tips_under(basis: Basis, pads: Vector3, s: int) -> float:
	var under := 0.0
	var down := basis.inverse() * _out
	for finger: String in ["Thumb", "Index", "Middle"]:
		for p: Vector3 in _rows["pinch"][finger][s]:
			under = maxf(under, (pads - p).dot(down))
	return under


# The fingertips stand on the face, each as far open as it takes to get there.
func _on_tips(at: Transform3D, s: int, bends: Dictionary) -> Transform3D:
	var reach := {}
	var least := INF
	for finger: String in _picks:
		reach[finger] = range(STEPS + 1).map(func(i: int) -> float: return _under(at, "pinch", finger, i))
		least = minf(least, reach[finger].max())
	for finger: String in _picks:
		var best := s
		for i: int in reach[finger].size():
			if absf(reach[finger][i] - least) + absi(i - s) * .0003 < absf(reach[finger][best] - least) + absi(best - s) * .0003:
				best = i
		bends[finger] = _fit.pinch_curl(float(best) / STEPS)
	_fit.flat = false
	_fit.pinch = true
	what = "tips"
	return at.translated(_out * (least + SKIN))


# Round a bar: the palm on the side of it the hand is at, the fingers round the back.
func _wrap(middle: Vector3, along: Vector3, length: float, thick: float, hand: Transform3D, bends: Dictionary) -> Transform3D:
	var side: float = _fit._side
	var back := hand.basis.x * side                 # out of the back of the hand
	var toward := _out if _based else (hand * Hands.GRIP - middle).slide(along).normalized()
	if toward.is_zero_approx():
		toward = back.slide(along).normalized()
	var at := Transform3D()
	var least := INF
	var palm := Vector3.ZERO
	for sign_: float in [1.0, -1.0]:                # the thumb to the one end of it, or to the other,
		var axis := along * sign_
		for lean: float in ([0.0, .4, -.4, .8, -.8] if _based else [0.0, .5, -.5, 1.0, -1.0, 1.6, -1.6]):   # the palm square to the face, or more over the bar or under it
			var off := toward.rotated(axis, lean)
			var basis := Basis(off * side, axis, off.cross(axis) * side)
			var turned := basis.get_rotation_quaternion().angle_to(hand.basis.get_rotation_quaternion()) + absf(lean) * .1
			if (-basis.z).y > .3:
				turned += .25                       # rather over it than up from below
			if turned < least:
				least = turned
				at.basis = basis
				palm = off
	var square := at.basis
	for slant: float in ([.2, -.2, .4, -.4] if _based else []):       # square across the bar would turn it too far: then a little aslant
		var askew := Transform3D(Basis(palm, slant) * square, Vector3.ZERO)
		if _turn(at, hand) > MOST - .1 and _turn(askew, hand) < _turn(at, hand):
			at.basis = askew.basis
	var here := clampf((hand * Hands.GRIP - middle).dot(along), -maxf(0.0, length * .5 - .035), maxf(0.0, length * .5 - .035))
	at.origin = middle + along * here + palm * (thick * .5 + .02) + at.basis.z * GripFit.SEAT
	at = _seat(at, palm, _palm)
	_curl(at, "round", bends)
	what = "wrap"
	return at


# The lip of a lid or the edge of a door: the fingers on one side of it, the thumb on the other. `beyond`: into the air.
func _on_lip(edge: Vector3, beyond: Vector3, hand: Transform3D, bends: Dictionary) -> Transform3D:
	var side: float = _fit._side
	if (-hand.basis.z).dot(beyond) > .45:           # it comes from over the face: it lies on it, and the fingers go round the lip
		return _lay(edge - beyond * .05, hand, bends)
	var below := edge - _out * GRASP
	if ray(below + beyond * .04, below - beyond * .04) < INF:       # no lip but the edge of a box, too thick to reach round
		return _lay(edge - beyond * .05, hand, bends)
	_based = false                                  # both sides of it are held
	var at := Transform3D()
	var thumb := _out                               # the side the thumb takes, and how the hand slants across the edge:
	var least := INF                                # whatever turns it the least
	for way: Vector3 in [_out, -_out]:
		var square := Basis(way.cross(beyond), way, beyond) * Basis.from_euler(Vector3(-0.74, -0.69 * side, -0.84 * side))
		for slant: float in [0.0, .3, -.3, .6, -.6]:
			var turned := _turn(Transform3D(Basis(way, slant) * square, Vector3.ZERO), hand) + absf(slant) * .2
			if turned < least:
				least = turned
				thumb = way
				at.basis = Basis(way, slant) * square
	var along := thumb.cross(beyond)
	var here := (hand * Hands.GRIP - edge).dot(along)
	at.origin = edge + along * clampf(here, -.05, .05) - thumb * .004
	at = _seat(at, beyond, _spread)
	var stuck := 9                                  # a thick one needs more room between the thumb and the fingers:
	var seated := at                                # wherever the fewest of them start in it, the thumb least of all
	for down: float in [0.0, .006, .012, .018]:
		var lower := seated.translated(-thumb * down)
		var count := 0
		for finger: String in _picks:
			if _in_it(lower, "flat", finger, 0):
				count += 1 if finger == "Thumb" else 2
		if count < stuck:
			stuck = count
			at = lower
		if count == 0:
			break
	_curl(at, "flat", bends, false)
	for finger: String in _picks:                   # a fingertip may be out on the other side before the inside of the finger meets it
		while bends[finger] > 0.0 and _is_through(at, finger, roundi(bends[finger] * STEPS), thumb if finger == "Thumb" else -thumb):
			bends[finger] = maxf(0.0, roundi(bends[finger] * STEPS) - 1.0) / STEPS
	what = "lip"
	return at


# Whether a finger has come out on the wrong side of a lid. `back`: from there back to its own side.
func _is_through(at: Transform3D, finger: String, step: int, back: Vector3) -> bool:
	var skin: PackedVector3Array = _rows["flat"][finger][step]
	var count := 0
	for i in range(0, skin.size(), 3):
		var p := at * skin[i]
		if ray(p, p + back * GRASP) < INF and normal.dot(back) < -.3:
			count += 1
	return count > 1


# On a flat face: the palm on it if the hand is turned that way, or else only the fingertips.
func _lay(place: Vector3, hand: Transform3D, bends: Dictionary) -> Transform3D:
	var palm := -hand.basis.x * _fit._side
	var turned := palm.angle_to(-_out)
	if turned > .95:
		return _pinch(place, .03, Vector3.ZERO, .04, hand, bends, true)
	var about := palm.cross(-_out)
	var basis := (Basis(about.normalized(), turned) if about.length() > .001 else Basis()) * hand.basis
	var at := Transform3D(basis, place + _out * .03 - basis * Vector3(0, 0, -.045))
	_based = false
	at = _seat(at, _out, _spread)
	_curl(at, "flat", bends)
	what = "palm"
	return at


# As you hold it: none of the holds fits without turning it over. It is only moved until its skin lies on the thing, and
# the fingers shut on what they find. If there is a pull, that has to be what they find: they never leave it for the edge
# of the drawer above it.
func _as_it_is(hand: Transform3D, bends: Dictionary) -> Transform3D:
	_based = false
	var palm := hand.basis.x * _fit._side
	for back: Vector3 in [(hand.basis.z + palm).normalized(), palm, hand.basis.z]:
		var was := hand
		var at := _seat(hand, back, _spread)
		if (at.origin - was.origin).dot(back) > FAR * .8:      # it is deep in something big, a globe: once more from there
			was = at
			at = _seat(at, back, _spread)
		if at != was and (at.origin - was.origin).dot(back) < FAR * .8 and _curl(at, "flat", bends) and _is_at_pull(at, bends):
			what = "as it is"
			return at
		bends.clear()
	what = ""
	return hand


# Whether a finger of a hand that has curled is at the pull. Yes if there is none: a lid or a globe is held anywhere.
func _is_at_pull(at: Transform3D, bends: Dictionary) -> bool:
	for finger: String in _picks:
		var skin: PackedVector3Array = _rows["flat"][finger][roundi(bends[finger] * STEPS)]
		for i: int in _picks[finger]:
			if _off_pull(at * skin[i]) < BESIDE:
				return true
	return false


func _off_pull(p: Vector3) -> float:
	return p.distance_to(Geometry3D.get_closest_point_to_segment(p, _pull[0], _pull[1])) - _pull[2] if _pull else 0.0


# ---------- the skin on the drawing ----------

# Moves the hand along `out` until this skin of it lies on the drawing.
func _seat(at: Transform3D, out: Vector3, skin: PackedVector3Array) -> Transform3D:
	var most := -INF
	for p in at * skin:
		var far := ray(p + out * FAR, p - out * FAR)
		if far < INF:
			var up := FAR - far * 2.0 * FAR
			if up > most and _height(p + out * up) > LOW:
				most = up
	return at.translated(out * (most + SKIN)) if most > -INF else at


# Shuts the fingers of a hand that is seated. The thumb goes the usual way round, or wide of the thing if it starts in it.
# Says whether a finger found something.
func _curl(at: Transform3D, kind: String, bends: Dictionary, past := true) -> bool:
	if kind == "round" and _in_it(at, "round", "Thumb", 0) and not _in_it(at, "flat", "Thumb", 0):
		kind = "flat"
	_shut(kind, at, 0, bends, past)
	var mean := 0.0
	var on := 0
	for finger: String in ["Index", "Middle", "Ring"]:
		if bends.has(finger):
			mean += bends[finger]
			on += 1
	for finger: String in _picks:       # a finger past the end of the thing goes with the others
		if not bends.has(finger):
			bends[finger] = STEPS * .56 if finger == "Thumb" else (mean / on if on else STEPS * .3)
			bends[finger] = _off_face(at, kind, finger, 0, bends[finger])
		bends[finger] = float(bends[finger]) / STEPS
	_fit.flat = kind == "flat"
	_fit.pinch = false
	return on > 0


# How far each finger gets before its skin meets the drawing, in steps. One that meets nothing is left out. `past`: one
# that starts in it goes on through it, to the other side of a bar. Through a lid it would show on top: it stays open.
func _shut(kind: String, at: Transform3D, from: int, bends: Dictionary, past := true) -> void:
	for finger: String in _picks:
		var start := from
		if kind == "pinch":                        # a pinch opens further if it is not wide enough,
			while start > 0 and _in_it(at, kind, finger, start):
				start -= 1
			if start == 0 and _in_it(at, kind, finger, 0):
				bends[finger] = 0.0
				continue
			var first := maxi(0, start - 3)        # and begins a little before it touches,
			if first < start and not _in_it(at, kind, finger, first):
				start = first
		elif not past:
			if _in_it(at, kind, finger, start):
				bends[finger] = 0.0
				continue
		else:                                      # and round a bar a finger begins past what it is in
			while start < STEPS / 2 and _in_it(at, kind, finger, start):
				start += 1
		var met := _meets(at, kind, finger, start)
		if met < INF:
			bends[finger] = met


func _meets(at: Transform3D, kind: String, finger: String, start: int) -> float:
	var rows: Array = _rows[kind][finger]
	var picks := _watched(kind, finger)
	var were := []
	for piece: Array in _pieces:
		were.append((piece[1] * at) * (rows[start] as PackedVector3Array))
	var hop := 2 if kind == "pinch" else 1         # in a pinch it goes slowly, and nearly straight
	for s in range(start, rows.size() - 1, hop):
		var next := mini(s + hop, rows.size() - 1)
		var first := INF
		for n in _pieces.size():
			var piece: Array = _pieces[n]
			var tris: TriangleMesh = piece[0]
			var box: AABB = piece[3]
			var was: PackedVector3Array = were[n]
			var now: PackedVector3Array = (piece[1] * at) * (rows[next] as PackedVector3Array)
			for i in picks:
				if not box.has_point(was[i]):
					continue
				var hit := Patch.meet(tris, was[i], now[i])
				if hit and (not _based or _height(piece[2] * (hit.position as Vector3)) > LOW):
					var way := was[i].distance_to(now[i])
					first = minf(first, (was[i].distance_to(hit.position) - SKIN) / maxf(way, .0001))
			were[n] = now
		if first < INF:
			return _off_face(at, kind, finger, start, maxf(0.0, s + first * (next - s)))
	return INF


# There may be too little room for a finger between a pull and the face behind it. Then it shuts only as far as keeps
# it the most out of that face.
func _off_face(at: Transform3D, kind: String, finger: String, start: int, met: float) -> float:
	if not _based:
		return met
	var best := met
	var least := _under(at, kind, finger, roundi(met))
	for s in range(int(met), start - 1, -1):
		if least < .003:
			break
		var under := _under(at, kind, finger, s)
		if under < least - .001:
			least = under
			best = s
	return best


func _under(at: Transform3D, kind: String, finger: String, step: int) -> float:   # how deep in the face it is, front or back
	var skin: PackedVector3Array = _rows[kind][finger][step]
	var least := INF
	var down := at.basis.inverse() * _out
	for i in _watched(kind, finger):
		least = minf(least, skin[i].dot(down))
	for i in _behind(kind, finger):
		least = minf(least, skin[i].dot(down))
	return (_base - at.origin).dot(_out) - least


func _watched(kind: String, finger: String) -> PackedInt32Array:
	return _nips[finger] if kind == "pinch" else _picks[finger]


func _behind(kind: String, finger: String) -> PackedInt32Array:
	return _nip_backs[finger] if kind == "pinch" else _backs[finger]


# Whether the drawing goes through a finger as it is at that step.
func _in_it(at: Transform3D, kind: String, finger: String, step: int) -> bool:
	var picks := _watched(kind, finger)
	var backs := _behind(kind, finger)
	for piece: Array in _pieces:
		var skin: PackedVector3Array = (piece[1] * at) * (_rows[kind][finger][step] as PackedVector3Array)
		var box: AABB = piece[3]
		for i in picks.size():
			if not box.has_point(skin[picks[i]]):
				continue
			var hit := Patch.meet(piece[0], skin[backs[i]], skin[picks[i]])
			if hit and (not _based or _height(piece[2] * (hit.position as Vector3)) > LOW):
				return true
	return false
