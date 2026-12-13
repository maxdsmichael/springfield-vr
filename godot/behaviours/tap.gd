# Behaviour "tap": turn a handle and water runs from the spout, into whatever is under it: a cup, the
# basin, the floor. The basin drains by itself. For a sink, a bath, a garden tap.
#
# The prop needs, in the room spec (rooms/kitchen/spec.json has one):
#   "tap": {"spout": [x,y,z], "basins": [[[x,y,z],[x,y,z]], ...]}   where the water comes out, and the hollows that catch it
#                                                                   ("round": true as well, and the hollows are oval: a washbasin;
#                                                                   "fills": seconds, and they have a plug in: a bath)
#   one or more parts named "moving tap ..." with a "knob" that has "turns": [0, degrees]: the handles
#   optionally a part named "moving spout" with a "hinge": the water comes from wherever it is swung to
# A bath may also have a drain lever (rooms/parents-bathroom/spec.json): a part named "moving drain ..."
# with a "knob" that has "turns". Shut, as it starts, the plug is in; turned past halfway, the plug is
# out and the basins drain, a "drain" share of their water each second (1 if the spec leaves it out).
# The water itself is lib/water.gd, the basins are lib/vessel.gd.
extends Node3D

const DRAINS := 1.0   # the share of a basin's water that runs away each second, with no plug in
const BRIM := 0.85    # a bath full on settles at this share of full: its overflow keeps it from spilling
const NEARLY := 0.75  # ...and is this full after its "fills" seconds
const SEEPS := 0.001  # with its taps shut, a bath's plug lets this share of its water away each second: half in about 12 minutes
const SHOWER_JETS := 4

var water: Water
var handles: Array[Knob] = []
var basins: Array[Vessel] = []
var overflows := 0.0   # a bath full on: the share of its water its overflow takes away each second. 0: no plug
var drain: Knob        # a bath's drain lever, or null
var diverter: Slide    # a tub spout's pull-up shower diverter pin, or null
var _drains := DRAINS  # how fast its basins drain with the plug out
var _open := false     # the drain lever was last past halfway
var _spout_pos := Vector3.ZERO
var _shower_pos := Vector3.ZERO
var _has_shower := false
var _diverted := false
var _shower_spray: Node3D
var _shower_jets: Array[MeshInstance3D] = []


func setup(prop: Node3D, _main: Node) -> void:
	var info: Dictionary = House.extras(prop)
	var t: Array = info.tap   # the spout, then each basin's two corners: the prop's frame, Blender's axes (z up)
	water = Water.new()
	_drains = info.get("tap_drain", DRAINS)
	prop.add_child(water)
	_spout_pos = Vector3(t[0], t[2], -t[1])
	water.position = _spout_pos
	var spout := prop.find_child("moving spout*", true, false) as Node3D
	if spout:   # a spout that swings takes the water with it. It has no "shut", and it moves only in a hand: a knock doesn't swing it
		var hinge: Hinge = spout.find_children("*", "Hinge", false, false)[0]
		hinge.shut_within = 0.0
		hinge.stays = true
		if hinge.body:
			water.past.append(hinge.body.get_rid())
		# A hand takes it by any of it: the pipe, or the arm and nozzle that ride on the pipe. (The hinge's
		# own reach is the pipe alone, a hand's width from where a spout is held.)
		var pieces: Array[MeshInstance3D] = [spout as MeshInstance3D]
		for piece: MeshInstance3D in spout.find_children("*", "MeshInstance3D", true, false):
			if piece.mesh != null and piece.mesh.get_surface_count() > 0 and not piece.material_override is ShaderMaterial:   # not its outlines
				pieces.append(piece)
		hinge.measure = func(point: Vector3) -> float:
			var nearest := INF
			for piece in pieces:
				var local := piece.global_transform.affine_inverse() * point
				var box := piece.mesh.get_aabb()
				nearest = minf(nearest, local.distance_to(local.clamp(box.position, box.end)))
			return nearest
		water.reparent(spout)   # after its pieces are counted: a hand in the falling stream takes nothing
	for i in range(3, t.size(), 6):
		var low := Vector3(t[i], t[i + 2], -t[i + 4])
		basins.append(Vessel.basin(prop, AABB(low, Vector3(t[i + 3], t[i + 5], -t[i + 1]) - low), info.get("tap_round", false)))
	var fills: float = info.get("tap_fills", 0.0)
	if fills > 0.0:
		for basin in basins:
			_plug(basin, fills)
	else:
		for basin in basins:
			basin.drains = _drains
			basin.fit_strainer()
	for part in prop.find_children("moving tap*", "", true, false):
		var knob: Knob = part.find_children("*", "Knob", false, false)[0]
		handles.append(knob)
		knob.turned.connect(func(_steps: int): _set_flow())
	var lever := prop.find_child("moving drain*", true, false)
	if lever:
		drain = lever.find_children("*", "Knob", false, false)[0]
		drain.turned.connect(func(_steps: int): _set_drain(true))
	var div_part := prop.find_child("moving shower diverter*", true, false)
	if div_part and info.has("tap_shower"):
		var sh: Array = info.tap_shower
		_shower_pos = Vector3(sh[0], sh[2], -sh[1])
		_has_shower = true
		diverter = div_part.find_children("*", "Slide", false, false)[0]
		diverter.shut_within = 0.005   # stays pulled up until pushed back down or water pressure drops
		if diverter.body:
			water.past.append(diverter.body.get_rid())
		_build_shower_spray(prop)
		diverter.opened.connect(func(): set_process(true); _sync_shower(true))
		diverter.shut.connect(func(): _sync_shower(true))
		diverter.taken.connect(func(_c): set_process(true))
	set_process(false)


# A bath has a plug in, but a real tap would take half an hour to fill one. So the water that falls in
# counts for more, enough that a full stream brings it NEARLY full in `fills` seconds. While the taps
# run, its overflow takes away more the more there is, so it settles just under the brim instead of
# spilling: full on or half on, half on only fills it slower. Once the taps are shut the water stays,
# and the plug lets it away only very slowly (SEEPS), until a drain lever pulls it out.
func _plug(basin: Vessel, fills: float) -> void:
	overflows = -log(1.0 - NEARLY / BRIM) / fills
	basin.gain = BRIM * basin.holds * overflows / Water.FULL
	basin.drains = SEEPS


# Each handle full on gives a full stream; two half on, the same.
func _set_flow() -> void:
	var open := 0.0
	for knob in handles:
		open += knob.angle / knob.high
	if (water.flow > 0.001) != (open > 0.001):
		PerfHud.mark_event("tap_on" if open > 0.001 else "tap_off")
	water.flow = clampf(open, 0.0, 1.0)
	if diverter != null and water.flow <= 0.001 and diverter.holder == null and diverter.offset() > diverter.shut_within:
		diverter.set_offset(0.0)   # water pressure drops when both taps shut: the spout diverter pin falls back down
	_sync_shower(true)
	_set_drains()


func showering() -> bool:
	return _has_shower and diverter != null and diverter.offset() > diverter.high * 0.45


func _build_shower_spray(prop: Node3D) -> void:
	_shower_spray = Node3D.new()
	_shower_spray.name = "ShowerSpray"
	_shower_spray.visible = false
	prop.add_child(_shower_spray)
	_shower_spray.position = _shower_pos
	var tub_mid := basins[0].position if not basins.is_empty() else _spout_pos
	var spray_len := maxf(_shower_pos.y - (tub_mid.y + 0.14), 0.75)
	var aim := Vector3(clampf((tub_mid.x - _shower_pos.x) * 0.42, -0.34, 0.34), -1.0, clampf((tub_mid.z - _shower_pos.z) * 0.35, -0.18, 0.18)).normalized()
	var side := aim.cross(Vector3.FORWARD if absf(aim.z) < 0.85 else Vector3.RIGHT).normalized()
	var perp := side.cross(aim).normalized()
	var jet_mesh := CylinderMesh.new()
	jet_mesh.top_radius = 0.0016
	jet_mesh.bottom_radius = 0.0034
	jet_mesh.height = 1.0
	jet_mesh.radial_segments = 6
	jet_mesh.rings = 0
	var jet_mat := ShaderMaterial.new()
	jet_mat.shader = Shader.new()
	jet_mat.shader.code = Water.STREAKS
	jet_mat.set_shader_parameter("water", Water.COLOUR)
	for i in SHOWER_JETS:
		var ang := TAU * float(i) / float(SHOWER_JETS)
		var ring_off := (side * cos(ang) + perp * sin(ang))
		var start := ring_off * 0.022
		var dir := (aim + ring_off * 0.135).normalized()
		var finish := start + dir * spray_len
		var mi := MeshInstance3D.new()
		mi.set_meta("no_ink", true)
		mi.mesh = jet_mesh
		mi.material_override = jet_mat
		var seg := finish - start
		mi.transform = Transform3D(Basis(Quaternion(Vector3.UP, seg.normalized())).scaled_local(Vector3(1.0, seg.length(), 1.0)), (start + finish) * 0.5)
		_shower_spray.add_child(mi)
		_shower_jets.append(mi)


func _sync_shower(sound: bool) -> void:
	if not _has_shower:
		return
	var now := showering()
	if now != _diverted:
		_diverted = now
		if sound:
			Sounds.play("drain_lever", diverter.part.global_position, -7.0, 1.38 if now else 1.12)
			if diverter.holder:
				Haptics.thump(diverter.holder, 0.48)
	if water.get_parent() == _shower_spray.get_parent():
		if now:
			var tub_mid := basins[0].position if not basins.is_empty() else _spout_pos
			water.position = Vector3(lerpf(_shower_pos.x, tub_mid.x, 0.24), _shower_pos.y - 0.02, lerpf(_shower_pos.z, tub_mid.z, 0.15))
		else:
			water.position = _spout_pos
	_shower_spray.visible = now and water.flow > 0.001
	if _shower_spray.visible:
		var jet_w := lerpf(0.55, 1.15, clampf(water.flow, 0.0, 1.0))
		for mi in _shower_jets:
			var len_y := mi.transform.basis.y.length()
			var y_dir := mi.transform.basis.y / maxf(len_y, 0.001)
			mi.transform.basis = Basis(Quaternion(Vector3.UP, y_dir)).scaled_local(Vector3(jet_w, len_y, jet_w))


func _process(_dt: float) -> void:
	if diverter == null:
		set_process(false)
		return
	_sync_shower(true)
	if diverter.holder == null and diverter.body.freeze:
		set_process(false)


# How fast the basins drain: always, with no plug (a sink); with the plug out, at the spec's `drain`;
# with it in, by the overflow while the taps run (it takes as much as runs in once near the brim), else
# a slow seep.
func _set_drains() -> void:
	if overflows == 0.0:
		return   # a basin with no plug: Vessel.basin() set it draining
	for basin in basins:
		basin.drains = _drains if draining() else maxf(SEEPS, overflows * water.flow)


# Whether its basins are draining freely: a basin with no plug always is; a bath, only with its drain
# lever turned over.
func draining() -> bool:
	return overflows == 0.0 or (drain != null and drain.angle > drain.high / 2.0)


# The drain lever turned by a hand: the plug comes out or goes in. Turned over: a clunk, and a gurgle if
# there is water to go.
func _set_drain(sound: bool) -> void:
	var now := drain != null and drain.angle > drain.high / 2.0
	if sound and now != _open:
		Sounds.play("drain_lever", drain.part.global_position)
		if now and basins.size() > 0 and basins[0].water > 1.0:
			Sounds.play("drain_gurgle", basins[0].global_position)
	_open = now
	_set_drains()


# Without a hand: the first handle full on, or every handle shut. For tests and dev shots.
func run(on: bool) -> void:
	for knob in handles:
		knob.turn_to(knob.high if on and knob == handles[0] else 0.0)
	_set_flow()


# "Tidy the room": the tap is shut, and so is a bath's drain lever (its water is gone: every vessel empties).
func tidy() -> void:
	if drain:
		drain.turn_to(0.0)
	if diverter:
		diverter.tidy()
	_set_drain(false)
	run(false)
	_sync_shower(false)
