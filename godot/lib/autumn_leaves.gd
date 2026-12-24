# One slot per leaf, from the crown to the ground. The tools and the
# wind move the same leaves. Only airborne leaves need a frame update.
extends Node3D

const Art := preload("res://lib/leaf_art.gd")
const Ground := preload("res://lib/leaf_ground.gd")
const Cover := preload("res://lib/rain_cover.gd")
const CELL := 0.24
const AIR_LIMIT := 40
const STEP := 0.16
const SEED := 1028
const CAN_CAPACITY := 96
const RIM := .56


class LeafTree:
	var crown: AABB
	var first: int
	var room_key: String
	var batch: MultiMesh
	var palette: int
	var capacity: int
	var initial_count: int
	var drifts := PackedVector3Array()
	var reach: AABB   # the batch's fixed bounds (custom_aabb): everywhere its leaves have been, with room to spare


class Leaf:
	var tree: LeafTree
	var batch: MultiMesh
	var slot: int
	var point: Vector3
	var yaw: float
	var size: float
	var weight: float
	var velocity: Vector3
	var phase: float
	var layer := 0
	var floor_y: float
	var home: Vector3
	var initial_yaw: float
	var initial_phase: float
	var initial_layer: int
	var initial_pose: Transform3D
	var fuel := 0.0
	var spent := false
	var stored := false
	var alight := false   # taken out of a pile that burns: it carries the fire along
	var tint: Color


var ground := Ground.new()
var fires := preload("res://lib/leaf_fire.gd").new()
var art := Art.new()
var amount := 0
var can: RigidBody3D
var contents: Array[Leaf] = []
var _fill: MultiMesh
var _can_draw: MultiMeshInstance3D
var flying: Array[Leaf] = []
var _trees: Array[LeafTree] = []
var _leaves: Array[Leaf] = []
var _bins := {}  # 24 cm squares. The last leaf in each is on top.
var _initial_bins := {}
var _spare_bins: Array[Array] = []
var _changed_bins := {}
var _moved := {}
var _picked: Array[Leaf] = []
var _timer := Timer.new()
var _rng := RandomNumberGenerator.new()
var _weather: Node
var _house: House
var _player: Node
var _feet := Vector3.INF
var _wind := Vector3.ZERO
var _rain := false
var _damp := 0.0
var _until_drop := .25
var _until_gust := 2.4
var _quiet_until := 0
var _voices: Array[AudioStreamPlayer3D] = []
var _takes: Array[AudioStream]
var _last := -1


func setup(app: Node, weather: Node, _cover: Cover) -> void:
	hide()
	set_process(false)
	add_to_group("autumn_leaves")
	_weather = weather
	_house = app.house
	_player = app.player
	add_child(_timer)
	# Standalone indoor rooms still own the idle fire node on exit.
	add_child(fires)
	fires.set_process(false)
	var yards: Dictionary = _house.layout.get("leaf_yards", {})
	if yards.is_empty():
		# A house built before the leaves: its yards have no leaf ground. Say so, rather than an autumn
		# with no leaves and nothing to explain why.
		if not _house.layout.get("yards", {}).is_empty():
			push_warning("No leaf_yards in the house layout, so autumn has no leaves. Run: python tools/build.py")
		return
	ground.bake(_house.layout)
	art.setup(_house)
	var garage := _house.get_node_or_null("garage")
	var bin := garage.find_child("trash can", true, false) if garage else null
	if bin and bin.has_meta("carried"):
		can = bin.get_meta("carried").body
		# The contents travel as one batch, even when the can leaves the yard.
		_can_draw = MultiMeshInstance3D.new()
		_fill = MultiMesh.new()
		_fill.transform_format = MultiMesh.TRANSFORM_3D
		_fill.use_custom_data = true
		_fill.mesh = art.mesh
		_fill.instance_count = CAN_CAPACITY
		_fill.visible_instance_count = 0
		_can_draw.multimesh = _fill
		_can_draw.material_override = art.paint
		_can_draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		can.add_child(_can_draw)
		_can_draw.hide()
	for room: String in yards:
		for source: Dictionary in yards[room].trees:
			var tree := LeafTree.new()
			tree.first = _leaves.size()
			tree.room_key = "room " + room
			tree.crown = Cover.bounds(source.crown)
			tree.palette = _trees.size() % Art.PALETTE.size()
			# More litter per draw. Keep the same cap on the costly airborne set.
			tree.capacity = roundi(245.0 + 10.0 * tree.crown.size.x * tree.crown.size.z)
			tree.batch = art.batch(self, tree.capacity)
			art.crown(room, source.name, tree.palette)
			_trees.append(tree)
			for i in tree.capacity:
				var leaf := Leaf.new()
				leaf.tree = tree
				leaf.batch = tree.batch
				leaf.slot = i
				_leaves.append(leaf)
	_takes = Sounds.takes("leaf_rustle")
	for i in 2:
		var rustle := AudioStreamPlayer3D.new()
		rustle.unit_size = 1.9
		rustle.max_db = 0.0
		# The default distance filter strips the high swish out of a
		# footstep by the time it reaches a standing listener's ears.
		rustle.attenuation_filter_db = -3.0
		add_child(rustle)
		_voices.append(rustle)
	_timer.wait_time = STEP
	_timer.timeout.connect(_pulse)
	_house.daylight_changed.connect(art.sunlight)
	fires.setup(self, _house)
	_scatter_all()


func change(autumn: bool, raining: bool) -> void:
	if _trees.is_empty():
		return
	_rain = raining
	art.season(_weather.season)
	if autumn == visible:
		return
	visible = autumn
	if can:
		_can_draw.visible = autumn
	fires.season(autumn)
	_feet = Vector3.INF
	if autumn:
		_timer.start()
		_pulse()
	else:
		_timer.stop()
		for voice in _voices:
			voice.stop()
		set_process(false)


# Tidy restores the original scatter. Changing weather or visiting a
# different season keeps the work the player has already done.
func tidy() -> void:
	fires.tidy()
	if _moved.is_empty():
		return
	# Empty every disturbed patch first. That returns enough free cells
	# even if the player has swept the whole lawn into one pile.
	for key: Vector2i in _changed_bins:
		if _bins.has(key):
			_recycle(key)
	for key: Vector2i in _changed_bins:
		if _initial_bins.has(key):
			var pile: Array = _spare_bins.pop_back()
			pile.append_array(_initial_bins[key])
			_bins[key] = pile
	_changed_bins.clear()
	contents.clear()
	if can:
		_fill.visible_instance_count = 0
	flying.clear()
	_picked.clear()
	amount = 0
	# Keep the original poses. Only send the changed ones to the renderer.
	for tree in _trees:
		tree.batch.visible_instance_count = tree.initial_count
		amount += tree.initial_count
	for leaf: Leaf in _moved:
		if leaf.fuel > 0.0:
			leaf.batch.set_instance_custom_data(leaf.slot, leaf.tint)
		if leaf.slot < leaf.batch.visible_instance_count:
			leaf.batch.set_instance_transform(leaf.slot, leaf.initial_pose)
		leaf.point = leaf.home
		leaf.yaw = leaf.initial_yaw
		leaf.phase = leaf.initial_phase
		leaf.layer = leaf.initial_layer
		leaf.stored = false
		leaf.spent = false
		leaf.alight = false
		leaf.fuel = 0.0
	_moved.clear()
	_feet = Vector3.INF
	_until_drop = .25
	_until_gust = 2.4
	_quiet_until = 0
	for voice in _voices:
		voice.stop()
	set_process(false)


func _scatter_all() -> void:
	_rng.seed = SEED
	# In the sparsest possible scatter every leaf occupies its own cell.
	for i in _leaves.size():
		_spare_bins.append([])
	var first := 0
	for tree in _trees:
		for i in 3:
			var angle := TAU * (i + _rng.randf()) / 3
			var span := maxf(tree.crown.size.x, tree.crown.size.z)
			tree.drifts.append(tree.crown.get_center() + Vector3(cos(angle), 0, sin(angle)) * span * .49)
		tree.batch.visible_instance_count = 0
		for i in tree.capacity:
			var leaf := _leaves[first + i]
			leaf.phase = _rng.randf() * TAU
			leaf.yaw = _rng.randf() * TAU
			leaf.size = _rng.randf_range(.105, .183)
			leaf.weight = remap(leaf.size, .105, .183, .84, 1.24)
			var tint: Color = Art.PALETTE[tree.palette][_rng.randi_range(0, 2)]
			tint = tint.lerp(Color("#FFCC45"), _rng.randf_range(0.0, .32))
			tint.a = _rng.randf_range(.7, 1.0) if i % 3 == 0 else _rng.randf_range(0.0, .14)
			tree.batch.set_instance_custom_data(i, tint)
			leaf.tint = tint
		# Leave part of each tree's supply in the branches.
		for i in int(tree.capacity * .76):
			var place := _scatter(tree, i)
			if place == Vector3.INF:
				break
			_settle(_leaves[first + i], place)
			tree.initial_count += 1
			amount += 1
		tree.batch.visible_instance_count = tree.initial_count
		# Fixed bounds for the batch (custom_aabb): the crown and the first scatter, half a metre wider. Without
		# them, every frame a leaf of this tree flies the renderer measures all its copies again and redoes
		# its culling. _pose widens them if a leaf ever goes further.
		var reach := tree.crown
		for i in tree.initial_count:
			reach = reach.expand(_leaves[first + i].point)
		tree.reach = reach.grow(.5)
		tree.batch.custom_aabb = tree.reach
		first += tree.capacity
	_initial_bins = _bins.duplicate(true)
	for leaf in _leaves:
		leaf.home = leaf.point
		leaf.initial_yaw = leaf.yaw
		leaf.initial_phase = leaf.phase
		leaf.initial_layer = leaf.layer


func _scatter(tree: LeafTree, i: int) -> Vector3:
	var centre := tree.crown.get_center()
	for attempt in 18:
		var angle := _rng.randf() * TAU
		var ray := Vector3(cos(angle), 0, sin(angle))
		var p := centre
		if i % 3 == 0 and attempt < 2:
			p = tree.drifts[floori(i / 3.0) % 3] + ray * _rng.randf_range(.03, .56)
		else:
			var width := tree.crown.size.x
			p += ray * _rng.randf_range(width * .09, width * .70 + (2.4 if i % 5 == 1 else .55))
		p.y = ground.height(p)
		if p.y != Ground.OUT:
			return p
	return Vector3.INF


static func _key(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))


static func _depth(layer: int) -> float:
	return minf(.36, layer * .012 / (1.0 + layer * .016))


func _rest(leaf: Leaf, layer: int) -> void:
	var p := leaf.point
	leaf.layer = layer
	# Loose leaves prop one another up. A deep pile compresses under its weight.
	var depth := _depth(layer)
	var curl := sin(leaf.phase)
	p.y += .006 + depth + absf(curl) * .003
	var up := ground.normal(p)
	var rotation := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, leaf.yaw)
	rotation = rotation * Basis(Vector3.RIGHT, curl * (.06 + minf(.35, depth * 3.0)))
	var pose := Transform3D(rotation.scaled(Vector3.ONE * leaf.size), p)
	if _moved.is_empty():
		leaf.initial_pose = pose
	_pose(leaf, pose)


# Moves one copy. A leaf that comes near the edge of its batch's fixed bounds widens them, a metre past
# where it is, so the next frames of the same flight leave them alone; otherwise the renderer could cull
# the whole batch while that leaf is in view. (Before the first scatter has set them, there are none.)
func _pose(leaf: Leaf, pose: Transform3D) -> void:
	leaf.batch.set_instance_transform(leaf.slot, pose)
	var reach := leaf.tree.reach
	if reach.has_volume() and not reach.grow(-.25).has_point(pose.origin):
		leaf.tree.reach = reach.expand(pose.origin).grow(1.0)
		leaf.batch.custom_aabb = leaf.tree.reach


func _settle(leaf: Leaf, point: Vector3) -> void:
	var cell := _key(point)
	if not _moved.is_empty():
		_changed_bins[cell] = true
	if not _bins.has(cell):
		_bins[cell] = _spare_bins.pop_back()
	var pile: Array = _bins[cell]
	leaf.point = point
	_rest(leaf, pile.size())
	pile.append(leaf)
	if leaf.alight:
		fires.brings(leaf)


func _recycle(key: Vector2i) -> void:
	var pile: Array = _bins[key]
	pile.clear()
	_spare_bins.append(pile)
	_bins.erase(key)


func can_surface() -> Vector3:
	return can.to_global(Vector3.UP * (.055 + contents.size() * .0051))


# A leaf must cross the open end. It can't be blown through the steel wall.
func _enter_can(a: Vector3, b: Vector3) -> bool:
	if not can or contents.size() >= CAN_CAPACITY or b.distance_squared_to(can.global_position) > .64:
		return false
	var start := can.to_local(a)
	var end := can.to_local(b)
	if start.y < RIM or end.y >= RIM:
		return false
	var at := start.lerp(end, (RIM - start.y) / (end.y - start.y))
	return Vector2(at.x, at.z).length_squared() <= .19 * .19


# A glancing stroke can skirt the curved side. Never trap a leaf
# the player has already covered by putting the can down on top.
func _brush_can(a: Vector3, b: Vector3) -> Vector3:
	var end := can.to_local(b)
	if end.y < -.01 or end.y >= RIM or end.x * end.x + end.z * end.z > .20 * .20:
		return b
	var start := can.to_local(a)
	if start.y < -.01:
		return b - can.global_basis.y * (end.y + .01)
	var normal := Vector3(start.x, 0, start.z)
	if normal.length_squared() < .20 * .20:
		return b
	return can.to_global(start + (end - start).slide(normal.normalized()))


func _store(leaf: Leaf) -> void:
	var slot := contents.size()
	contents.append(leaf)
	leaf.stored = true
	leaf.batch.set_instance_transform(leaf.slot, Transform3D().scaled(Vector3.ZERO))
	var theta := slot * 2.39996
	var r := sqrt(fmod(slot * .73, 1.0)) * .105
	var p := Vector3(r * cos(theta), .05 + .0051 * slot, r * sin(theta))
	var pose := Basis(Vector3.UP, leaf.yaw) * Basis(Vector3.RIGHT, .26 * sin(leaf.phase))
	_fill.set_instance_transform(slot, Transform3D(pose.scaled(Vector3.ONE * leaf.size), p))
	_fill.set_instance_custom_data(slot, leaf.tint.darkened(.36) if leaf.fuel > 0.0 else leaf.tint)
	_fill.visible_instance_count = contents.size()
	if leaf.alight:
		fires.brings(leaf)


func take_from_can() -> Leaf:
	contents.back().alight = not contents.back().spent and fires.burns(contents.back())
	var leaf: Leaf = contents.pop_back()
	leaf.stored = false
	_fill.visible_instance_count = contents.size()
	return leaf


func _scoop() -> void:
	var axis := can.global_basis.y
	if axis.y > .34:
		return
	var lip := can.to_global(Vector3.UP * RIM)
	if axis.y < -.38:
		var exit := lip + axis * .13
		var floor_y := ground.height(exit)
		if contents.is_empty() or floor_y == Ground.OUT:
			return
		exit.y = maxf(exit.y, floor_y + .045)
		var n := mini(8, mini(contents.size(), AIR_LIMIT - flying.size()))
		for i in n:
			var leaf := take_from_can()
			_launch(leaf, exit, axis * .72 + Vector3.RIGHT.rotated(Vector3.UP, leaf.phase) * .55)
		if n > 0:
			_rustle(exit, n)
		return
	# Lay the can on its side and push the lip into a pile, or rake in
	# from the open side. The bottom of the rim is just above the lawn.
	if contents.size() == CAN_CAPACITY:
		return
	var moved := 0
	_pick(lip, lip, .32)
	for leaf in _picked:
		var p := can.to_local(leaf.point + Vector3.UP * _depth(leaf.layer))
		if p.y < .49 or p.y > RIM + .05 or p.x * p.x + p.z * p.z > .225 * .225:
			continue
		_lift(leaf)
		_store(leaf)
		moved += 1
		if moved == 10 or contents.size() == CAN_CAPACITY:
			break
	if moved:
		_rustle(lip, moved)


# Fire and fluid ask about the visible surface, including the upper
# layers of a raked pile. The mouth of the can is open to a lighter.
func at_can(point: Vector3) -> bool:
	if contents.is_empty():
		return false
	var local := can.to_local(point)
	return local.y >= .025 and local.y < RIM + .085 and Vector2(local.x, local.z).length_squared() < .037


func nearest(point: Vector3, radius: float) -> Leaf:
	var best: Leaf
	var closest := radius * radius
	_pick(point, point, radius)
	for leaf in _picked:
		var delta := point - leaf.point
		delta.y -= clampf(delta.y, 0, _depth(leaf.layer))
		var d := delta.length_squared()
		if d < closest:
			best = leaf
			closest = d
	return best


func soak(point: Vector3, litres: float) -> bool:
	var in_can := at_can(point)
	var leaf := contents.back() as Leaf if in_can else nearest(point, .116)
	if leaf == null:
		return false
	_moved[leaf] = true
	leaf.fuel += litres
	if in_can:
		_fill.set_instance_custom_data(contents.size() - 1, leaf.tint.darkened(.36))
	else:
		leaf.batch.set_instance_custom_data(leaf.slot, leaf.tint.darkened(.36))
	return true


func consume(leaf: Leaf) -> void:
	leaf.spent = true
	if leaf.stored:
		take_from_can()
	else:
		_lift(leaf)
	amount -= 1
	leaf.batch.set_instance_transform(leaf.slot, Transform3D().scaled(Vector3.ZERO))


func _lift(leaf: Leaf) -> void:
	leaf.alight = not leaf.spent and fires.burns(leaf)
	_moved[leaf] = true
	var key := _key(leaf.point)
	_changed_bins[key] = true
	var pile: Array = _bins[key]
	# Drop one top leaf into the gap. A stroke through a dense mound
	# should not have to re-stack the entire pile for every leaf it moves.
	var top: Leaf = pile.pop_back()
	if top != leaf:
		_moved[top] = true
		pile[leaf.layer] = top
		_rest(top, leaf.layer)
	if pile.is_empty():
		_recycle(key)


# Nearby cells only. Select first so a leaf crossing a cell boundary
# cannot receive a single stroke twice. Start at the top of the pile.
func _pick(a: Vector3, b: Vector3, radius: float) -> void:
	_picked.clear()
	var low := _key(a.min(b) - Vector3.ONE * radius)
	var high := _key(a.max(b) + Vector3.ONE * radius)
	for z in range(low.y, high.y + 1):
		for x in range(low.x, high.x + 1):
			var cell := Vector2i(x, z)
			if _bins.has(cell):
				var pile: Array = _bins[cell]
				for i in range(pile.size() - 1, -1, -1):
					_picked.append(pile[i])


func count_near(point: Vector3, radius: float) -> int:
	if not visible or radius <= 0 or not point.is_finite():
		return 0
	radius = minf(radius, 6.0)
	_pick(point, point, radius)
	var count := 0
	for leaf in _picked:
		if leaf.point.distance_squared_to(point) <= radius * radius:
			count += 1
	return count


# Public tool interface. A sweep moves the ground contact along a segment.
# Push to the leading edge and leave a low ridge there when the stroke ends.
func sweep(from: Vector3, to: Vector3, radius: float) -> int:
	if not visible or radius <= 0.0 or not from.is_finite() or not to.is_finite():
		return 0
	var travel := to - from
	travel.y = 0
	var length := travel.length()
	if length < .001 or length > 2.0:
		return 0
	radius = minf(radius, 1.0)
	var axis := travel / length
	_pick(from, to, radius)
	var moved := 0
	for leaf in _picked:
		var at := leaf.point
		var along := (at - from).dot(axis)
		var closest := from.lerp(to, clampf(along / length, 0.0, 1.0))
		var top := at + Vector3.UP * _depth(leaf.layer)
		if closest.y < at.y - .12 or closest.y > top.y + .15:
			continue
		var across := at - closest
		across.y = 0
		if across.length_squared() > radius * radius:
			continue
		var side := at - from - axis * along
		side.y = 0
		var front := sqrt(maxf(0.0, radius * radius - side.length_squared()))
		var reach := minf(length + .035, length - along + front + .003)
		var goal := ground.slide(at, axis * reach)
		var enters := _enter_can(at, goal)
		if can and not enters and goal.distance_squared_to(can.global_position) < .64:
			var side_step := _brush_can(at, goal) - at
			goal = ground.slide(at, Vector3(side_step.x, 0, side_step.z))
		if at.distance_squared_to(goal) < .000001:
			continue
		_lift(leaf)
		leaf.yaw += sin(leaf.phase) * reach * 2.5
		if enters:
			_store(leaf)
		else:
			_settle(leaf, goal)
		moved += 1
	if moved > 0:
		_rustle(to, moved)
	return moved


# World-space nozzle and axis, reach in metres, normalised power, seconds.
# A widening stream can catch leaves in flight as well as those at rest.
func blow(origin: Vector3, direction: Vector3, reach: float, strength: float, delta: float) -> int:
	if not visible or reach <= 0 or strength <= 0 or delta <= 0 or direction.is_zero_approx():
		return 0
	if not origin.is_finite() or not direction.is_finite():
		return 0
	reach = minf(reach, 5.0)
	var axis := direction.normalized()
	# Clip the stream once, so air on one side of a fence, hedge or
	# house wall cannot stir a patch on the far side.
	var distance := 0.0
	while distance < reach:
		if ground.height(origin + axis * distance, true) == Ground.OUT:
			reach = distance
			break
		distance += .14
	if reach == 0.0:
		return 0
	var speed := minf(strength, 1.0) * (1.0 - .50 * _damp)
	var force := speed * minf(delta, .08) * 18.0
	var touched := 0
	var centre := Vector3.ZERO
	for leaf in flying:
		var air := _pressure(leaf.point - origin, axis, reach)
		if air > 0.0:
			var flow := axis
			# Air striking the ground fans out and lifts the blade.
			if leaf.point.y < leaf.floor_y + .26:
				flow.y = maxf(.37, flow.y)
			leaf.velocity += flow * air * force / leaf.weight
			leaf.velocity = leaf.velocity.limit_length(5.0)
	if flying.size() == AIR_LIMIT:
		return 0
	_pick(origin, origin + axis * reach, .16 + .23 * reach)
	for leaf in _picked:
		var p := leaf.point
		var start := p + Vector3.UP * _depth(leaf.layer)
		var pressure := _pressure(start - origin, axis, reach) / leaf.weight
		if pressure * speed < .074:
			continue
		_lift(leaf)
		var spread := Vector3(-axis.z, 0, axis.x) * (.32 * sin(leaf.phase))
		var push := Vector3(axis.x, .59 + maxf(axis.y, 0.0), axis.z) + spread
		_launch(leaf, start, push * pressure * (speed * 3.25 + force))
		touched += 1
		centre += p
		if flying.size() >= AIR_LIMIT:
			break
	if touched > 0:
		_rustle(centre / touched, touched)
	return touched


static func _pressure(relative: Vector3, axis: Vector3, reach: float) -> float:
	var along := relative.dot(axis)
	if along <= 0 or along > reach:
		return 0.0
	var radius := .16 + .23 * along
	var side := (relative - axis * along).length_squared() / (radius * radius)
	return maxf(0, 1.0 - side) * (1.0 - .70 * along / reach)


func _rustle(point: Vector3, count: int) -> void:
	var now := Time.get_ticks_msec()
	if _takes.is_empty() or now < _quiet_until:
		return
	for voice in _voices:
		if voice.playing:
			continue
		var take := _rng.randi_range(0, _takes.size() - 1)
		if take == _last:
			take = (take + 1) % _takes.size()
		_last = take
		_quiet_until = now + _rng.randi_range(260, 380)
		voice.global_position = point + Vector3.UP * .08
		_house.walls.place(voice)
		voice.volume_db = -10.5 + minf(6.5, sqrt(count) * 2.0) - 7.0 * _damp
		voice.stream = Sounds.decoded(_takes[take])
		voice.play()
		return


func _launch(leaf: Leaf, point: Vector3, velocity: Vector3) -> void:
	_moved[leaf] = true
	leaf.point = point
	leaf.floor_y = ground.height(point)
	leaf.velocity = velocity
	flying.append(leaf)
	_draw_flight(leaf, 1.0)
	set_process(true)


func _draw_flight(leaf: Leaf, flutter: float) -> void:
	var spin := Basis(Vector3.UP, leaf.yaw) * Basis(Vector3.RIGHT, sin(leaf.phase) * 1.22 * flutter)
	var tilt := Basis(Vector3.BACK, cos(leaf.phase * .68) * .82 * flutter)
	var pose := Transform3D((spin * tilt).scaled(Vector3.ONE * leaf.size), leaf.point)
	pose.origin.y += .006
	_pose(leaf, pose)


func _process(dt: float) -> void:
	dt = minf(dt, .05)
	for i in range(flying.size() - 1, -1, -1):
		var leaf := flying[i]
		var p := leaf.point
		var floor_y := leaf.floor_y
		var hover := smoothstep(0, .19, p.y - floor_y)
		leaf.phase += dt * (6.8 + 1.9 * cos(leaf.yaw))
		leaf.yaw += dt * (sin(leaf.phase) * 2.3 + 1.0)
		# Side-to-side stall and recovery. Air drag limits the descent
		# and flattens the blade as it settles. Wet leaves fall faster.
		var sail := Vector3(cos(leaf.phase), 0, sin(leaf.phase * .65))
		var target := (_wind * .28 + sail * (.57 * hover)) / leaf.weight
		target.y = -1.14 * leaf.weight - _damp * .63 + .21 * sin(2.0 * leaf.phase)
		leaf.velocity = leaf.velocity.lerp(target, 1.0 - exp(-dt * 3.1))
		var step := leaf.velocity * dt
		var surface := ground.slide(Vector3(p.x, floor_y, p.z), Vector3(step.x, 0, step.z))
		var next := Vector3(surface.x, p.y + step.y, surface.z)
		if can and next.distance_squared_to(can.global_position) < .64:
			if _enter_can(p, next):
				flying.remove_at(i)
				_store(leaf)
				_rustle(next, 1)
				continue
			var skim := _brush_can(p, next)
			if skim != next:
				surface = ground.slide(Vector3(p.x, floor_y, p.z), Vector3(skim.x - p.x, 0, skim.z - p.z))
				next.y = skim.y
		# Lose only the motion into the obstacle. A glancing blow keeps
		# carrying the leaf along a hedge instead of reversing both axes.
		var lost := Vector3(p.x + step.x - surface.x, 0, p.z + step.z - surface.z)
		if lost.length_squared() > .000001 and dt > 0:
			leaf.velocity -= lost * (1.12 / dt)
		p = Vector3(surface.x, next.y, surface.z)
		if p.y <= surface.y and leaf.velocity.y <= 0:
			# A fast blade skitters once or twice before it folds flat.
			var slide := Vector3(leaf.velocity.x, 0, leaf.velocity.z)
			if slide.length_squared() > .64 and _damp < .72:
				leaf.point = surface
				leaf.floor_y = surface.y
				leaf.velocity = slide * .57 + Vector3.UP * .21
				_draw_flight(leaf, .12)
			else:
				flying.remove_at(i)
				_settle(leaf, surface)
		else:
			leaf.point = p
			leaf.floor_y = surface.y
			_draw_flight(leaf, hover)
	if flying.is_empty():
		set_process(false)


# A slow check can wake the short flight update. In the other seasons
# both stop, and an undisturbed pile costs no script work per leaf.
func _pulse() -> void:
	var damp := move_toward(_damp, 1.0 if _rain else 0.0, STEP / (8.0 if _rain else 32.0))
	if damp != _damp:
		_damp = damp
		art.paint.set_shader_parameter("damp", damp)
	if not _rain:
		_weather.breeze(STEP)
	_wind = Vector3(_weather.wind.x, 0, _weather.wind.y)
	if can:
		_scoop()
	var yard_seen := false
	for tree in _trees:
		if _house.view.drawn.has(tree.room_key):
			yard_seen = true
			break
	if not yard_seen:
		_feet = Vector3.INF
		set_process(false)
		return
	if not flying.is_empty():
		set_process(true)
	_walk()
	_until_drop -= STEP
	_until_gust -= STEP
	if _until_drop <= 0 and flying.size() < 12:
		var start := _rng.randi_range(0, _trees.size() - 1)
		for i in _trees.size():
			var source := _trees[(i + start) % _trees.size()]
			if _house.view.drawn.has(source.room_key) and _shed(source):
				break
		_until_drop = _rng.randf_range(.5, 2.1) * (1.0 - .52 * _weather.gust)
	if _until_gust <= 0 and _weather.gust > .56:
		_until_gust = _rng.randf_range(3.0, 8.0)
		if _damp < .6:
			_gust()


func _shed(tree: LeafTree) -> bool:
	var slot := tree.batch.visible_instance_count
	if slot >= tree.capacity:
		return false
	for i in 10:
		var a := _rng.randf() * TAU
		var extent := _rng.randf_range(.24, .48)
		var at := tree.crown.get_center()
		at += Vector3(cos(a) * tree.crown.size.x, 0, sin(a) * tree.crown.size.z) * extent
		at.y = tree.crown.position.y + tree.crown.size.y * _rng.randf_range(.17, .42)
		if ground.height(at) != Ground.OUT:
			tree.batch.visible_instance_count += 1
			amount += 1
			_launch(_leaves[tree.first + slot], at, Vector3.DOWN * .35 + _wind * .25)
			return true
	return false


func _gust() -> void:
	# Pick a patch, never a whole yard. A raked pile holds together.
	for i in 8:
		var leaf := _leaves[_rng.randi_range(0, _leaves.size() - 1)]
		if leaf.spent or leaf.stored or leaf.slot >= leaf.batch.visible_instance_count or leaf in flying:
			continue
		var cell := _key(leaf.point)
		if not _bins.has(cell) or _bins[cell].size() > 3:
			continue
		var at := leaf.point
		if at.distance_squared_to(_player.head.global_position) > 81.0:
			continue
		_kick(at, _wind, .38, 4)
		break


func _walk() -> void:
	if not _player.body.enabled or not _player.body.is_on_floor():
		_feet = Vector3.INF
		return
	_step_at(_player.body.global_position)


func _step_at(step: Vector3) -> void:
	var d := step - _feet
	d.y = 0.0
	if d.length_squared() < .025:
		return
	if d.length_squared() < .9 and absf(step.y - ground.height(step)) < .16:
		_kick(step, d.normalized() * .96, .21, 6)
	_feet = step


func _kick(at: Vector3, push: Vector3, radius: float, limit: int) -> void:
	_pick(at, at, radius)
	var moved := 0
	for leaf in _picked:
		if moved >= limit or flying.size() >= AIR_LIMIT:
			break
		if leaf.point.distance_squared_to(at) > radius * radius:
			continue
		var start := leaf.point + Vector3.UP * _depth(leaf.layer)
		_lift(leaf)
		var up := _rng.randf_range(.44, 1.02) / leaf.weight
		var kick := push.rotated(Vector3.UP, _rng.randf_range(-.8, .8)) + Vector3.UP * up
		_launch(leaf, start, kick * (1.0 - _damp * .59))
		moved += 1
	if moved > 0:
		_rustle(at, moved)
