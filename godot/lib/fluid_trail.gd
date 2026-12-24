# Lighter fluid poured on the ground (`FluidTrail`):
# - Bounded ring/node buffer (<= 84 nodes) shared across the house.
# - 1 draw call for the wet fluid: a thin dark stain where it soaks in, with an oily sheen down its middle.
#   Burning fluid is drawn only as flame, never as wet fluid under it.
# - It lies on floors, walls and logs alike, and catches and burns along them in any direction. It catches
#   from any flame that licks at it (kindle), from a lit fire's bed or from its own burning fluid nearby.
# - A spot laid on something that moves (the grill, a door, a lid: deposit's `host`) is kept in that
#   thing's own frame and goes with it, as a scorch mark does (Fire.scorch_mark).
# - Each burning spot is a flame like any other (lib/flame.gd): it lights a curtain it licks at, and logs or
#   coals with fluid on them. What it lies on is heated too: a page burns, a floor is only scorched.
# - 1 pre-allocated shadowless OmniLight3D + throttled House.set_glow() for reactive night firelight.
class_name FluidTrail
extends Node3D

const GROUP := &"fluid_trail_singleton"
const MAX_NODES := 84
const SPACING := 0.088
const MERGE_DIST := 0.062
const LINK_DIST := 0.21
const SPREAD_DIST := 0.18
const BURN_DURATION := 5.0
const EVAP_SECONDS := 34.0
const TRAIL_HALF_W := 0.012   # a squirted line of fluid is a couple of centimetres wide, not a band
const PUDDLE_HALF_W := 0.022   # where it is squirted on one spot a while, it spreads a little
const FLAME_H := 0.21   # metres: a burning spot's flame stands this tall
const FLAME_W := 0.042  # and licks this far to each side
const CATCHES := 0.14   # metres from a flame to a spot it lights
const LIES_ON := Layers.HAND_WORLD | Layers.ITEMS | Layers.HINGED | Layers.MOVING
const WARMS := 18.0     # kilowatts a square metre from burning fluid to what it lies on

# Lighter fluid soaks into what it lands on: a darker, faintly amber stain with a thin pale sheen down its
# middle, fading as it evaporates (COLOR.a). Not a light-blue band of water, and nothing that moves.
const WET_TRAIL_SHADER := """
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, shadows_disabled, depth_draw_never;

void fragment() {
	float edge = abs(UV.x);
	float sheen = 1.0 - smoothstep(0.0, 0.4, edge);
	ALBEDO = mix(vec3(0.16, 0.10, 0.03), vec3(1.0, 0.93, 0.72), sheen * 0.45);
	ALPHA = (0.38 + 0.22 * sheen) * COLOR.a * (1.0 - smoothstep(0.75, 1.0, edge));
}
"""

const Fuel := preload("res://lib/fuel.gd")

var app: Node
var nodes: Array[Dictionary] = []

var _wet_mi: MeshInstance3D
var _wet_mesh: ArrayMesh
var _wet_mat: ShaderMaterial
var _fire_light: OmniLight3D
var _crackle: AudioStreamPlayer3D

var _dirty_mesh := false
var _mesh_cd := 0.0
var _glow_cd := 0.0
var _ignite_sfx_cd := 0.0
var _smoke_cd := 0.0
var _flicker_t := 0.0
var _glow_rooms := {}
var _wet := AABB()      # round the spots that could still catch
var _next_warm := 0


static func for_house(house: Node, main: Node = null) -> FluidTrail:
	if house == null:
		return null
	var existing := house.get_node_or_null("FluidTrail") as FluidTrail
	if existing != null:
		if existing.app == null and main != null:
			existing.app = main
		return existing
	var ft := FluidTrail.new()
	ft.name = "FluidTrail"
	ft.app = main
	house.add_child(ft)
	return ft


func _ready() -> void:
	top_level = true
	add_to_group(GROUP)
	add_to_group(Fire.GROUP)

	_wet_mesh = ArrayMesh.new()
	var sh := Shader.new()
	sh.code = WET_TRAIL_SHADER
	_wet_mat = ShaderMaterial.new()
	_wet_mat.shader = sh

	_wet_mi = MeshInstance3D.new()
	_wet_mi.name = "WetFluidRibbon"
	_wet_mi.set_meta("no_ink", true)
	_wet_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wet_mi.mesh = _wet_mesh
	_wet_mi.material_override = _wet_mat
	_wet_mi.top_level = true
	_wet_mi.visible = false
	add_child(_wet_mi)

	_fire_light = OmniLight3D.new()
	_fire_light.name = "TrailFireLight"
	_fire_light.shadow_enabled = false
	_fire_light.light_color = Color(1.0, 0.54, 0.14)
	_fire_light.omni_range = 3.6
	_fire_light.omni_attenuation = 1.35
	_fire_light.light_energy = 0.0
	_fire_light.top_level = true
	_fire_light.visible = false
	add_child(_fire_light)

	_crackle = AudioStreamPlayer3D.new()
	_crackle.stream = Sounds.looping("fire_crackle")
	_crackle.unit_size = 1.3
	_crackle.max_distance = 9.0
	_crackle.volume_db = -7.0
	add_child(_crackle)

	set_physics_process(false)


func _resolve_room(pos: Vector3) -> Node3D:
	var house := get_parent() as House
	if house == null:
		return null
	if house.walls != null:
		var rname := house.walls.room_of(pos)
		if rname != "":
			var rnode := house.get_node_or_null(rname) as Node3D
			if rnode != null:
				return rnode
	if house.view != null:
		for rname: String in house.view.rooms:
			var rb: AABB = house.view.rooms[rname]
			if rb.grow(0.15).has_point(pos):
				return house.get_node_or_null(rname) as Node3D
	return null


# `litres` of fluid landing at `pos` on a face looking along `normal`. `host` is the thing it lands on if
# that can move (a door, a lid, the grill: lighter_fluid.gd says which): the spot then keeps its place on
# that thing (_follow), and never runs together with fluid on anything else.
func deposit(pos: Vector3, normal: Vector3, litres: float, ignite_immediately := false, host: Node3D = null) -> void:
	if litres <= 0.0:
		return
	var nrm := normal.normalized() if normal.length_squared() > 0.01 else Vector3.UP
	var existing_idx := -1
	var best_d := MERGE_DIST
	for i in nodes.size():
		var nd: Dictionary = nodes[i]
		if nd.host != host:
			continue
		var d := (nd.pos as Vector3).distance_to(pos)
		if d < best_d:
			best_d = d
			existing_idx = i

	var near_flame := ignite_immediately
	if not near_flame and is_inside_tree():
		near_flame = Fire.burning_at(get_tree(), pos + nrm * 0.025, 0.14, self)
	if not near_flame:
		for nd: Dictionary in nodes:
			if nd.burning and (nd.pos as Vector3).distance_to(pos) <= SPREAD_DIST:
				near_flame = true
				break

	if existing_idx >= 0:
		var ex: Dictionary = nodes[existing_idx]
		ex.fuel = float(ex.fuel) + litres
		ex.life = 1.0
		ex.wet_r = minf(float(ex.wet_r) + TRAIL_HALF_W * 0.15, PUDDLE_HALF_W)
		if near_flame and not ex.burning:
			_ignite_node(ex)
		_dirty_mesh = true
		set_physics_process(true)
		return

	if not nodes.is_empty() and nodes[nodes.size() - 1].host == host:
		var last_p: Vector3 = nodes[nodes.size() - 1].pos
		if last_p.distance_to(pos) < SPACING * 0.55 and existing_idx < 0:
			var tail: Dictionary = nodes[nodes.size() - 1]
			tail.fuel = float(tail.fuel) + litres
			tail.life = 1.0
			if near_flame and not tail.burning:
				_ignite_node(tail)
			_dirty_mesh = true
			set_physics_process(true)
			return

	if nodes.size() >= MAX_NODES:
		var drop_idx := 0
		for i in nodes.size():
			if not nodes[i].burning:
				drop_idx = i
				break
		_drop(drop_idx)

	var entry := {
		"pos": pos + nrm * 0.004,
		"normal": nrm,
		"room": _resolve_room(pos),
		"fuel": litres,   # the litres that lie here, as poured: none made up, none dropped
		"life": 1.0,
		"burning": false,
		"burn_t": BURN_DURATION,
		"age": 0.0,
		"wet_r": TRAIL_HALF_W,
		"spread_cd": 0.05,
		"host": host,
	}
	if host != null:   # where it lies on the thing, in the thing's own frame
		var xf := host.global_transform
		entry.host_xf = xf
		entry.local = xf.affine_inverse() * (entry.pos as Vector3)
		entry.local_n = (xf.basis.inverse() * nrm).normalized()
	nodes.append(entry)
	if near_flame:
		_ignite_node(entry)
	else:
		_wet = _wet.expand(entry.pos) if Fire.waiting(self) else AABB(entry.pos, Vector3.ZERO)
		Fire.waits(self, true)
	_dirty_mesh = true
	set_physics_process(true)


func _ignite_node(nd: Dictionary) -> void:
	if nd.burning:
		return
	nd.burning = true
	nd.scorch_stage = 0
	_dirty_mesh = true   # drawn as flame from now on, not as wet fluid
	# More fluid burns a little longer: 0.08 s more for a drop, up to 1.6 s for a puddle of 40 ml or more.
	nd.burn_t = BURN_DURATION + clampf(float(nd.fuel) * 40.0, 0.08, 1.6)
	nd.spread_cd = 0.055
	nd.age = 0.0
	var under := _under(nd)
	var flame := Fire.Flame.new()
	flame.feed = self
	flame.fluid = true
	flame.on = nd.host
	flame.at = nd.local if nd.host else nd.pos
	flame.tall = FLAME_H
	flame.wide = FLAME_W * 2.0
	flame.power = 5.0
	flame.fierce = 0.6
	if not under.is_empty():
		flame.own.append(under.rid)
	nd.flame = flame
	nd.under = under if not under.is_empty() and Fuel.on(under.collider, under.shape, under.position).burns else {}
	Fire.light(flame)   # and so it lights the logs, the coals or the wick it licks at
	if _ignite_sfx_cd <= 0.0:
		_ignite_sfx_cd = 0.18
		Sounds.play("fluid_ignite", nd.pos, -4.0, randf_range(0.96, 1.12))


# A flame has come near (lib/blaze.gd): the spots it licks at catch.
func kindle(by: Fire.Flame) -> bool:
	if not by.moves and not Fire.room_of(by).grow(CATCHES).intersects(_wet):
		return false
	var met := false
	for nd in nodes:
		if not nd.burning and Fire.licks(by, (nd.pos as Vector3) + (nd.normal as Vector3) * 0.02, CATCHES):
			_ignite_node(nd)
			met = true
	return met


func _drop(i: int) -> void:
	if nodes[i].burning:
		Fire.put_out(nodes[i].flame)
	nodes.remove_at(i)


# What a spot lies on, by the physics. Empty if that is no longer under it.
func _under(nd: Dictionary) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create((nd.pos as Vector3) + (nd.normal as Vector3) * 0.012, (nd.pos as Vector3) - (nd.normal as Vector3) * 0.03, LIES_ON)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return {} if not hit.is_empty() and nd.host is CollisionObject3D and nd.host != hit.collider else hit


# A spot on something that moves keeps its place on it: moved with it, turned with it. True if it moved.
# A thing that is gone (freed) leaves the spot where it last was, on the house.
func _follow(nd: Dictionary) -> bool:
	if not is_instance_valid(nd.host):
		nd.host = null
		if nd.burning:
			Fire.put_out(nd.flame)
			nd.flame.on = null
			nd.flame.at = nd.pos
			Fire.light(nd.flame)
		return false
	var xf: Transform3D = (nd.host as Node3D).global_transform
	if xf.is_equal_approx(nd.host_xf):
		return false
	nd.host_xf = xf
	nd.pos = xf * (nd.local as Vector3)
	nd.normal = (xf.basis * (nd.local_n as Vector3)).normalized()
	return true


# A burning spot leaves a singe, then a deeper burn if it survives.
# Limit work when a whole puddle ignites on the same tick.
func _scorch(nd: Dictionary) -> void:
	Fire.mark_looks += 1
	var hit := _under(nd)
	if not hit.is_empty():
		var radius := FLAME_W + minf(0.035, float(nd.fuel) * 2.0)
		var n: Vector3 = nd.normal
		Fire.scorch_hit(hit, nd.pos + n * 0.012, nd.pos - n * 0.03, radius, 0.18 if nd.scorch_stage == 0 else 0.85, 1.0)
	nd.scorch_stage += 1


# Burning fluid heats what it lies on. A few spots at a time, each with what is due to it.
func _warm_under(burning: Array[int], dt: float) -> void:
	var some := mini(burning.size(), 4)
	for k in some:
		_next_warm = (_next_warm + 1) % burning.size()
		var nd: Dictionary = nodes[burning[_next_warm]]
		if not nd.under.is_empty():
			nd.under.position = nd.pos
			nd.under.normal = nd.normal
			Fire.heat(nd.under, WARMS, dt * burning.size() / some, 0.05)


func _physics_process(dt: float) -> void:
	if nodes.is_empty():
		_stop_all()
		return

	_flicker_t += dt * 9.5
	_ignite_sfx_cd = maxf(0.0, _ignite_sfx_cd - dt)
	_mesh_cd = maxf(0.0, _mesh_cd - dt)
	_glow_cd -= dt
	_smoke_cd -= dt

	var burning_indices: Array[int] = []
	var scorch_budget := 2
	var carried_off := false   # a spot on something that moved this tick: drawn there now, not up to 66 ms later

	for i in nodes.size():
		var nd: Dictionary = nodes[i]
		if nd.host != null and _follow(nd):
			carried_off = true
		nd.age = float(nd.age) + dt
		if nd.burning:
			nd.burn_t = float(nd.burn_t) - dt
			nd.spread_cd = maxf(0.0, float(nd.spread_cd) - dt)
			nd.life = clampf(float(nd.burn_t) / 0.85, 0.0, 1.0)
			if float(nd.burn_t) <= 0.0:
				nd.life = 0.0
			else:
				burning_indices.append(i)
				if scorch_budget > 0 and nd.scorch_stage < 2 and nd.age >= (0.15 if nd.scorch_stage == 0 else 1.0):
					_scorch(nd)
					scorch_budget -= 1
		else:
			nd.life = float(nd.life) - dt / EVAP_SECONDS

	# Propagate flame wave seamlessly around corners and through arches:
	if not burning_indices.is_empty():
		# What could still catch, found once a tick rather than once for each burning node. Once the
		# flame has run along the whole trail there is none, and the rest of its burning costs nothing here.
		var unlit: Array[Dictionary] = []
		for nd: Dictionary in nodes:
			if not nd.burning and float(nd.life) > 0.02:
				unlit.append(nd)
		var newly_lit: Array[Dictionary] = []
		for bi in burning_indices:
			var bnd: Dictionary = nodes[bi]
			if float(bnd.spread_cd) > 0.0:
				continue
			var bp: Vector3 = bnd.pos
			for nd: Dictionary in unlit:
				if (nd.pos as Vector3).distance_to(bp) <= SPREAD_DIST:   # in any direction: up a wall, onto the logs
					newly_lit.append(nd)
		for nd in newly_lit:
			_ignite_node(nd)
		_warm_under(burning_indices, dt)

	# Remove expired nodes:
	for j in range(nodes.size() - 1, -1, -1):
		if float(nodes[j].life) <= 0.0:
			_drop(j)
			_dirty_mesh = true

	if nodes.is_empty():
		_stop_all()
		return

	if carried_off:
		_dirty_mesh = true

	if _dirty_mesh and (_mesh_cd <= 0.0 or carried_off):
		_rebuild_wet_mesh()
		_dirty_mesh = false
		_mesh_cd = 0.066

	_update_burning_fx()


func _rebuild_wet_mesh() -> void:
	_wet_mesh.clear_surfaces()
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var n := nodes.size()
	for i in n:
		var nd: Dictionary = nodes[i]
		if nd.burning:   # drawn as flame, not as wet fluid
			continue
		var p: Vector3 = nd.pos
		_wet = _wet.expand(p) if not verts.is_empty() else AABB(p, Vector3.ZERO)
		var nrm: Vector3 = nd.normal
		var r: float = float(nd.wet_r)
		var col := Color(1.0, 1.0, 1.0, clampf(float(nd.life), 0.0, 1.0))

		# Check link to next close node to form continuous ribbon across corners:
		var linked := false
		if i + 1 < n and not nodes[i + 1].burning:
			var next_nd: Dictionary = nodes[i + 1]
			var np: Vector3 = next_nd.pos
			var seg := np - p
			var d := seg.length()
			if d > 0.01 and d <= LINK_DIST:
				linked = true
				var fwd := seg / d
				var side := nrm.cross(fwd)
				if side.length_squared() < 0.001:
					side = Vector3.RIGHT.cross(fwd)
				side = side.normalized() * r
				var nside := (next_nd.normal as Vector3).cross(fwd)
				if nside.length_squared() < 0.001:
					nside = side / maxf(r, 0.001)
				nside = nside.normalized() * float(next_nd.wet_r)
				var ncol := Color(1.0, 1.0, 1.0, clampf(float(next_nd.life), 0.0, 1.0))

				var a0 := p - side
				var a1 := p + side
				var b0 := np - nside
				var b1 := np + nside
				var v_i := float(i) * 0.25
				var v_n := float(i + 1) * 0.25
				verts.append_array([a0, b0, a1, a1, b0, b1])
				uvs.append_array([Vector2(-1.0, v_i), Vector2(-1.0, v_n), Vector2(1.0, v_i), Vector2(1.0, v_i), Vector2(-1.0, v_n), Vector2(1.0, v_n)])
				cols.append_array([col, ncol, col, col, ncol, ncol])

		if not linked or i == 0:
			# End cap / puddle blob oct-fan:
			var t1 := nrm.cross(Vector3.FORWARD if absf(nrm.z) < 0.85 else Vector3.RIGHT).normalized() * r
			var t2 := nrm.cross(t1).normalized() * r
			var ring := [t1, (t1 + t2) * 0.707, t2, (-t1 + t2) * 0.707, -t1, (-t1 - t2) * 0.707, -t2, (t1 - t2) * 0.707]
			for k in 8:
				var p1: Vector3 = p + ring[k]
				var p2: Vector3 = p + ring[(k + 1) % 8]
				verts.append_array([p, p1, p2])
				uvs.append_array([Vector2(0.0, float(i)), Vector2(1.0, float(i)), Vector2(1.0, float(i))])
				cols.append_array([col, col, col])

	Fire.waits(self, not verts.is_empty())
	if verts.is_empty():
		_wet_mi.visible = false
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_COLOR] = cols
	_wet_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_wet_mi.visible = true


func _update_burning_fx() -> void:
	var vis := 0
	var centroid := Vector3.ZERO
	var active_rooms := {}
	for i in nodes.size():
		var nd: Dictionary = nodes[i]
		if not nd.burning:
			continue
		var bt := float(nd.burn_t)
		if bt <= 0.0:
			continue
		var ramp_in := clampf(float(nd.age) / 0.16, 0.15, 1.0)
		var ramp_out := clampf(bt / 0.85, 0.0, 1.0)
		nd.flame.strength = minf(ramp_in, ramp_out)
		centroid += nd.pos as Vector3
		vis += 1
		if nd.room != null and is_instance_valid(nd.room):
			active_rooms[nd.room] = true

	if vis == 0:
		_fire_light.visible = false
		if _crackle.playing:
			_crackle.stop()
		_clear_room_glows()
		return

	centroid /= float(vis)
	_crackle.global_position = centroid
	if not _crackle.playing:
		_crackle.play()

	var night_boost := 1.0
	var house := get_parent() as House
	if house != null and house.time_of_day in ["night", "twilight"]:
		night_boost = 1.65
	_fire_light.global_position = centroid + Vector3(0.0, 0.24, 0.0)
	_fire_light.light_energy = (0.78 + 0.22 * sin(_flicker_t * 1.3)) * clampf(float(vis) / 4.0, 0.45, 1.35) * night_boost
	_fire_light.visible = true

	if _smoke_cd <= 0.0 and is_inside_tree():
		_smoke_cd = 0.34 * randf_range(0.6, 1.4)
		var sample_idx := randi() % nodes.size()
		if nodes[sample_idx].burning:
			Fire.spawn_puff(self, (nodes[sample_idx].pos as Vector3) + Vector3(0.0, 0.18, 0.0), Color(0.30, 0.28, 0.31), 0.042, 0.42, 0.85, false)

	if _glow_cd <= 0.0 and house != null:
		_glow_cd = 0.25
		for r: Node3D in _glow_rooms.keys():
			if not active_rooms.has(r) and is_instance_valid(r):
				house.set_glow(r, "fluid_trail", Color.BLACK)
				_glow_rooms.erase(r)
		for r: Node3D in active_rooms.keys():
			if not _glow_rooms.has(r) and is_instance_valid(r):
				house.set_glow(r, "fluid_trail", Color(0.16, 0.08, 0.02))
				_glow_rooms[r] = true


func _clear_room_glows() -> void:
	if _glow_rooms.is_empty():
		return
	var house := get_parent() as House
	if house != null:
		for r: Node3D in _glow_rooms.keys():
			if is_instance_valid(r):
				house.set_glow(r, "fluid_trail", Color.BLACK)
	_glow_rooms.clear()


func _stop_all() -> void:
	if _wet_mi != null:
		_wet_mi.visible = false
	if _fire_light != null:
		_fire_light.visible = false
	if _crackle != null and _crackle.playing:
		_crackle.stop()
	_clear_room_glows()
	Fire.waits(self, false)
	set_physics_process(false)


func flame_points() -> Array[Vector3]:
	var pts: Array[Vector3] = []
	var burning: Array[Vector3] = []
	for nd: Dictionary in nodes:
		if nd.burning and float(nd.burn_t) > 0.0:
			burning.append((nd.pos as Vector3) + Vector3.UP * 0.04)
	if burning.is_empty():
		return pts
	var stride := maxi(1, ceili(float(burning.size()) / 16.0))
	for i in range(0, burning.size(), stride):
		pts.append(burning[i])
	return pts


# Water washes away the spots it covers. A burning one takes two millilitres, and there is always enough for
# one of them. Returns how much they took.
func douse_at(at: Vector3, radius: float, litres: float) -> float:
	var took := 0.0
	for i in range(nodes.size() - 1, -1, -1):
		var nd: Dictionary = nodes[i]
		if (nd.pos as Vector3).distance_to(at) > radius + 0.14:
			continue
		if nd.burning:
			if took >= litres:
				continue
			took = minf(litres, took + 0.002)
			Fire.spawn_steam_burst(self, (nd.pos as Vector3) + Vector3.UP * 0.05, 0.45)
		_drop(i)
		_dirty_mesh = true
	return took


func tidy() -> void:
	while not nodes.is_empty():
		_drop(nodes.size() - 1)
	_stop_all()
