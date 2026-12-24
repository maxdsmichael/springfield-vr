# Behaviour "lamp": a lamp switched on and off by a push button or a pull chain.
# Supports per-surface transmitted-light glow (preserving dark brass/outer rims), subtle warm halos,
# reactive room glow (House.set_glow) so turning a lamp on in a dark/night room illuminates the room,
# detachable PowerCord plugs to wall outlets, and mounted swing-arm melee swings on grabbable lamps.
# On the PC a cloth shade sits loose on its top fitting: it lags when the lamp or its arm moves, wobbles
# when it is knocked or its chain is pulled, and stops working once it hangs still.
extends Node3D

const QUIET := 0.4    # seconds after a thrown thing works it, before another can: one throw is one pull
const PULLED := 0.3   # seconds a chain stays down when a thrown thing pulls it
const SWING_HIT_SPEED := 1.25
const SWING_COOLDOWN_MS := 140
const LAMPLIGHT := Color(1.0, 0.93, 0.62)   # an ordinary bulb's warm light
const BULB_SHOWS := 0.2                     # how much of the bulb's own light comes through the weave unchanged
# A soft glow round a lit bulb, always facing you. It is the same for every lamp, so every halo shares
# one material (halo_paint): one shader to compile, which the house's warm-up can draw.
const HALO_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	float r = length(UV - vec2(0.5)) * 2.0;
	float a = pow(clamp(1.0 - r, 0.0, 1.0), 2.4) * 0.22;
	ALBEDO = vec3(1.0, 0.90, 0.56);
	ALPHA = a;
}
"""

const SHADE_MOST := 0.13                    # radians: the bulb's frame stops a shade tipping further
const SHADE_LAGS := 0.42                    # radians a second of tip for each metre a second its fitting changes by
const SHADE_SPRING := 420.0                 # per second squared, back to hanging straight
const SHADE_CALMS := 5.5                    # per second

static var _halo_paint: ShaderMaterial

var app: Node
var prop: Node3D
var room: Node3D
var on := false
var lights_room := false   # a ceiling lamp: it is the room's light
var plugged := true
var switches: Array[PushButton] = []
var glows: Array[MeshInstance3D] = []
var _pulls: Array[Node3D] = []

var _glow_mats: Array[Array] = []   # per-glow-mesh array of ShaderMaterial/null (by surface)
var _off_mats: Array[Array] = []    # per-glow-mesh array of original override Material
var _halos: Array[MeshInstance3D] = []
var _starts_on := false
var _quiet_until := 0.0
var _power_cord: PowerCord
var _carried: Carried
var _arms: Array[Hinge] = []
var _tip_host: Node3D
var _tip_local := Vector3.ZERO
var _last_tip := Vector3.ZERO
var _tip_vel := Vector3.ZERO
var _last_hit_ms := -999
var _sweep_query: PhysicsShapeQueryParameters3D
var _shade: MeshInstance3D
var _shade_home: Transform3D
var _fitting := Vector3.ZERO    # the middle of the shade's top, in its own frame
var _tip := Vector3.ZERO        # how far its foot has swung, as a level direction in the world
var _tip_speed := Vector3.ZERO
var _fitting_at := Vector3.ZERO
var _fitting_speed := Vector3.ZERO


func setup(the_prop: Node3D, main: Node) -> void:
	prop = the_prop
	app = main
	room = get_meta("room")
	var prop_low := String(prop.name).to_lower()
	var info := House.extras(prop)
	lights_room = "ceiling" in prop_low or bool(info.get("lights_room", false)) or ("hanging lamp" in prop_low and "kitchen" in String(room.name if room != null else ""))
	if room != null and app.house._yards.has(String(room.name)):
		lights_room = true   # a lamp outdoors (the porch light) is its yard's light: House._refresh_room_light

	for mi: MeshInstance3D in prop.find_children("*", "MeshInstance3D", true, false):
		var part_name := String(mi.name)
		if not part_name.begins_with("Ink") and ("shade" in part_name or "bulb" in part_name):
			glows.append(mi)
	if glows.is_empty() and prop is MeshInstance3D:
		glows.append(prop as MeshInstance3D)

	var bulb_on: MeshInstance3D = null   # the bulb's mesh, and where in it the bulb is
	var bulb_box := AABB()
	var bulb_surface := -1
	for mi in glows:
		if "bulb" in String(mi.name).to_lower() and mi.mesh != null:
			bulb_on = mi
			bulb_box = mi.mesh.get_aabb()
			break
	# The build joins a plain added part into a carried lamp's own mesh, so it is carried as one thing: a
	# bulb there is one surface of the lamp, its paint still named for the bulb (part lamp bulb). It glows alone.
	if bulb_on == null and prop is MeshInstance3D and (prop as MeshInstance3D).mesh != null and not glows.has(prop):
		var whole := (prop as MeshInstance3D).mesh
		for s in whole.get_surface_count():
			var paint := whole.surface_get_material(s)
			if paint != null and "bulb" in paint.resource_name:
				bulb_on = prop as MeshInstance3D
				bulb_surface = s
				var corners: PackedVector3Array = whole.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
				bulb_box = AABB(corners[0], Vector3.ZERO)
				for corner in corners:
					bulb_box = bulb_box.expand(corner)
				glows.append(bulb_on)
				break
	var bulb_center_world := bulb_on.global_transform * bulb_box.get_center() if bulb_on != null else Vector3.INF

	for mi in glows:
		var built := _build_surface_glows(mi, bulb_center_world, bulb_surface if mi == bulb_on else -1)
		_off_mats.append(built[0])
		_glow_mats.append(built[1])

	if bulb_on != null:
		_add_halo(bulb_on, bulb_box)
		if prop_low == "bench lamp":
			_add_work_light(bulb_center_world)
	elif not glows.is_empty() and glows[0].mesh != null:
		_add_halo(glows[0], glows[0].mesh.get_aabb())

	for button: PushButton in prop.find_children("*", "PushButton", true, false):
		switches.append(button)
		button.by_grab = button.grip != null   # a long-travel button is the chain: taken and pulled, never pushed
		button.pressed.connect(func(_hand): switch())
		var cord := button.part.get_parent().find_child(String(button.part.name) + " cord", false, false)
		if cord:   # the chain rides on its ball
			cord.reparent(button.part)
			if Settings.pc_detail and button.by_grab and cord is MeshInstance3D:
				var pull := preload("res://lib/pull_chain.gd").new()
				pull.attach(button, cord)
				_pulls.append(pull)

	_carried = prop.get_meta("carried") as Carried if prop.has_meta("carried") else null
	for h: Hinge in prop.find_children("*", "Hinge", true, false):
		_arms.append(h)
		h.priority = 1
		if _carried != null:
			h.mount_on(_carried.body)
			h.stays = true
			h.shut_within = 0.0

	if _carried != null:
		_tip_host = glows[0] if not glows.is_empty() else _carried.body
		if _tip_host is MeshInstance3D and (_tip_host as MeshInstance3D).mesh != null:
			_tip_local = (_tip_host as MeshInstance3D).mesh.get_aabb().get_center()
		var sweep_sphere := SphereShape3D.new()
		sweep_sphere.radius = 0.14
		_sweep_query = PhysicsShapeQueryParameters3D.new()
		_sweep_query.shape = sweep_sphere
		_sweep_query.collision_mask = Layers.ITEMS
		_sweep_query.exclude = [_carried.body.get_rid()]
		_carried.taken.connect(func(_c: XRController3D):
			_last_tip = _tip_host.to_global(_tip_local)
			_tip_vel = Vector3.ZERO
			set_physics_process(true))
		_carried.released.connect(func(_c: XRController3D):
			_tip_vel = Vector3.ZERO)

	if Settings.pc_detail and not lights_room:
		for mi in glows:
			if mi != prop and "lamp shade" in String(mi.name) and mi.mesh != null:
				var box := mi.mesh.get_aabb()
				_shade = mi
				_shade_home = mi.transform
				_fitting = box.get_center() + Vector3.UP * box.size.y * 0.5
				_fitting_at = mi.to_global(_fitting)
				break
	# Attach detachable power cord for freestanding / tabletop lamps when a wall outlet is within reach:
	if not lights_room and not bool(info.get("swings", false)) and "ceiling" not in prop_low:
		var base_box := (prop as MeshInstance3D).mesh.get_aabb() if prop is MeshInstance3D and (prop as MeshInstance3D).mesh != null else AABB(Vector3(-0.15, 0, -0.15), Vector3(0.3, 0.4, 0.3))
		var jack := Vector3(base_box.get_center().x, base_box.position.y + minf(0.08, base_box.size.y * 0.4), base_box.get_center().z)
		_power_cord = PowerCord.new()
		_power_cord.name = "LampPowerCord"
		add_child(_power_cord)
		if _power_cord.setup_to_nearest_outlet(prop, app, jack, 2.2, Color(0.18, 0.14, 0.22)):
			plugged = _power_cord.plugged
			_power_cord.unplugged.connect(func():
				plugged = false
				if on:
					_show(false))
			_power_cord.replugged.connect(func():
				plugged = true)
		else:
			_power_cord.queue_free()
			_power_cord = null

	_starts_on = lights_room
	_show(_starts_on, false)
	if Settings.pc_detail:
		app.house.mains_changed.connect(func(_powered: bool):
			if on:
				_show(true, false))
	if lights_room:   # the room's light switch switches it too: off with the room, on with it
		app.house.lit.connect(func(where: Node3D, lights_on: bool):
			if where == room and lights_on != on:
				_show(lights_on, false))

	if _carried != null:   # a lamp that is carried: its cord and arms follow it only while it or its plug moves
		for thing: Carried in [_carried] + ([_power_cord.plug] if _power_cord != null else []):
			thing.taken.connect(_stir.unbind(1))
			thing.hit.connect(_stir.unbind(3))
			thing.body.sleeping_state_changed.connect(_stir)
	if _shade != null:
		for arm in _arms:   # pushed or pulled while the lamp itself stands still
			arm.taken.connect(_stir.unbind(1))
			arm.body.sleeping_state_changed.connect(_stir)
	set_physics_process(_power_cord != null or not _arms.is_empty())
	if _carried == null:   # it stays in its room, and its cord's plug can't go far from it
		app.house.finished_loading.connect(_rest_with_room, CONNECT_ONE_SHOT)
	print("LAMP %s: %d switches, %d parts glow%s" % [prop.name, switches.size(), glows.size(), ", lights the room" if lights_room else ""])


# A lamp that stays put rests with its room, as the room's buttons and loose things do (RoomView,
# "Rooms that rest"): its cord is only worked from in or next to the room, which is then awake.
# Its chain and button still work it, and so does the room's light switch (house.lit).
func _rest_with_room() -> void:
	var workers: Variant = app.house.view._workers.get(String(room.name))
	if workers is Array:
		workers.append(self)


# `only`: the one surface that glows (a bulb joined into the lamp's mesh), or -1 for any that should.
func _build_surface_glows(mi: MeshInstance3D, bulb_center_world: Vector3, only := -1) -> Array:
	var count := mi.mesh.get_surface_count() if mi.mesh != null else 0
	var offs: Array = []
	var mats: Array = []
	if count == 0:
		return [offs, mats]
	var max_lum := 0.0
	var base_mats: Array = []
	var lums: Array[float] = []
	for s in count:
		var own := (mi.material_override if (count == 1 and mi.material_override != null) else (mi.get_surface_override_material(s) if s < mi.get_surface_override_material_count() else null)) as BaseMaterial3D
		if own == null:
			own = mi.mesh.surface_get_material(s) as BaseMaterial3D
		base_mats.append(own)
		var c := own.get_meta("lit", own.albedo_color) as Color if own != null else Color.WHITE
		var lum := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
		lums.append(lum)
		max_lum = maxf(max_lum, lum)

	var mi_low := String(mi.name).to_lower()
	var is_bulb := "bulb" in mi_low or "dome" in mi_low or only >= 0
	var bulb_loc := mi.mesh.get_aabb().get_center()
	if bulb_center_world != Vector3.INF:
		bulb_loc = mi.to_local(bulb_center_world)
	var b_rad := maxf(mi.mesh.get_aabb().size.length() * 0.55, 0.12)

	for s in count:
		var own := base_mats[s] as BaseMaterial3D
		offs.append(mi.material_override if count == 1 else (mi.get_surface_override_material(s) if s < mi.get_surface_override_material_count() else null))
		if only >= 0 and s != only:
			mats.append(null)
			continue
		# Keep dark outer metal / charcoal trim surfaces unlit on multi-surface shades & domes:
		if count > 1 and not is_bulb and max_lum > 0.45 and lums[s] < 0.24:
			mats.append(null)
			continue
		if count > 1 and max_lum > 0.72 and lums[s] < 0.60 and own != null and own.albedo_texture == null:
			# Preserve metallic/brass ceiling rims while lighting the bright dome/liner surface:
			var col := own.get_meta("lit", own.albedo_color) as Color
			if col.g > 0.45 and col.b < 0.38:   # gold/brass rim
				mats.append(null)
				continue
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://shaders/glow.gdshader")
		paint.set_shader_parameter("glow", 0.88 if is_bulb else 0.58)
		paint.set_shader_parameter("bulb_local", bulb_loc)
		paint.set_shader_parameter("bulb_radius", b_rad)
		paint.set_shader_parameter("tint", Color.WHITE)   # set, so House._paint gives it the room's light
		var cloth := Color.WHITE
		if own != null:
			cloth = own.get_meta("lit", own.albedo_color)
			paint.set_shader_parameter("colour", cloth)
			if own.albedo_texture != null:
				paint.set_shader_parameter("picture", own.albedo_texture)
				cloth *= Matter.colour_of(mi)   # a palette picture: its colour is in the picture (read once, loading)
		paint.set_shader_parameter("light", through(cloth))
		mats.append(paint)
	return [offs, mats]


# Lamplight as it comes through cloth of this colour: the cloth's colour at full strength, with a little of
# the bulb's own light. A red shade glows a warm red, a cream one cream, a white bulb the bulb's own light.
static func through(cloth: Color) -> Color:
	var top := maxf(maxf(cloth.r, cloth.g), maxf(cloth.b, 0.1))
	var hue := Color(cloth.r / top, cloth.g / top, cloth.b / top)
	return (hue * LAMPLIGHT).lerp(LAMPLIGHT, BULB_SHOWS)


# `box`: where the bulb is in `target`'s frame.
func _add_halo(target: MeshInstance3D, box: AABB) -> void:
	var halo := MeshInstance3D.new()
	halo.name = "LampHalo"
	halo.set_meta("no_ink", true)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var qm := QuadMesh.new()
	var sz := maxf(box.size.length() * 1.15, 0.28)
	qm.size = Vector2(sz, sz)
	halo.mesh = qm
	halo.material_override = halo_paint()
	halo.position = box.get_center()
	halo.visible = false
	target.add_child(halo)
	_halos.append(halo)


# The desk lamp stays put. Its foot sits on the worktop and its reflector points
# straight down. One soft patch under the bulb costs no shadow map or per-frame work.
func _add_work_light(bulb_world: Vector3) -> void:
	var foot := prop.to_local(bulb_world)
	var radius := foot.y * 1.1
	foot.y = 0.0
	var fade := GradientTexture2D.new()
	fade.width = 128
	fade.height = 128
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(0.5, 0.5)
	fade.fill_to = Vector2(1.0, 0.5)
	fade.gradient = Gradient.new()
	fade.gradient.offsets = PackedFloat32Array([0.0, 0.4, 0.73, 1.0])
	fade.gradient.colors = PackedColorArray([Color(1, 0.74, 0.35, 0.42), Color(1, 0.68, 0.28, 0.32),
			Color(1, 0.61, 0.23, 0.1), Color(1, 0.56, 0.18, 0)])
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	paint.albedo_texture = fade
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0 * radius
	var pool := MeshInstance3D.new()
	pool.name = "WorktopLight"
	pool.set_meta("no_ink", true)
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool.mesh = plane
	pool.material_override = paint
	pool.position = foot
	prop.add_child(pool)
	_halos.append(pool)


static func halo_paint() -> ShaderMaterial:
	if _halo_paint == null:
		_halo_paint = ShaderMaterial.new()
		_halo_paint.shader = Shader.new()
		_halo_paint.shader.code = HALO_SHADER
	return _halo_paint


# A PC drawing combines the shade, lining and dark rim into one surface.
# Keep the switch, power cable and room dimmer on the same path as before.
func replace_finish(part: MeshInstance3D, off: Material, lit: Material) -> void:
	var i := glows.find(part)
	if i >= 0:
		_off_mats[i] = [off]
		_glow_mats[i] = [lit]
		part.material_override = lit if on else off


func _show(lit: bool, refresh_room := true) -> void:
	on = lit   # the switch stays where the player left it during an outage
	if Settings.pc_detail:
		lit = lit and app.house.mains_on
	for i in glows.size():
		var mi := glows[i]
		if not is_instance_valid(mi) or mi.mesh == null:
			continue
		var mats: Array = _glow_mats[i]
		var offs: Array = _off_mats[i]
		if mats.size() == 1:
			if mats[0] != null:
				mi.material_override = mats[0] if lit else offs[0]
		else:
			for s in mats.size():
				if mats[s] != null:
					mi.set_surface_override_material(s, mats[s] if lit else offs[s])
	for h: MeshInstance3D in _halos:
		if is_instance_valid(h):
			h.visible = lit
	if not lights_room and app != null and "house" in app and app.house != null and room != null:
		var glow_col := Color(0.22, 0.16, 0.07) if "floor" in String(prop.name).to_lower() else Color(0.16, 0.12, 0.05)
		app.house.set_glow(room, "lamp_" + String(prop.name), glow_col if lit else Color.BLACK)
	elif not lit and refresh_room and app != null and "house" in app and app.house != null and room != null:
		app.house._refresh_room_light(room)


func switch() -> void:
	Sounds.play("lamp_off" if on else "lamp_click", switches[0].part.global_position if not switches.is_empty() else prop.global_position, -11.0)
	set_lights(not on)
	if _shade != null:   # a tug on the chain is felt at the top
		_knock_shade(((switches[0].part.global_position - _shade.to_global(_fitting)) * Vector3(1, 0, 1)).limit_length(1.0) + _shade.global_basis.x * 0.9)


# The lamp off or on. switch() clicks first; "Lights: all off / all on" in the settings (main.gd) comes
# straight here, quietly. An unplugged lamp stays dark: with no power it has no "on" to go to.
func set_lights(want: bool) -> void:
	if on == want or (want and _power_cord != null and not _power_cord.plugged):
		return
	_show(want, not lights_room)   # a ceiling lamp lights the room through house.light below: one repaint, not two
	if lights_room:
		app.house.light(room, on)
	print("LAMP %s %s" % [prop.name, "on" if on else "off"])


func _physics_process(dt: float) -> void:
	if _power_cord != null:
		_power_cord.step()
		plugged = _power_cord.plugged
	for arm in _arms:
		arm.sync_mount()
	var calm := _shade == null or _swing_shade(dt)
	if _shade != null:   # a held arm can move at any moment, though the lamp under it lies still
		for arm in _arms:
			calm = calm and arm.holder == null and (arm.body.freeze or arm.body.sleeping)
	if _carried == null and _power_cord == null and _arms.is_empty():   # nothing else to follow
		set_physics_process(not calm)
		return
	if calm and _carried != null and _carried.lies_still() and (_power_cord == null or _power_cord.plug.lies_still()):
		set_physics_process(false)   # at rest: nothing to follow until a hand, a knock or a push wakes it (_stir)
		return
	if _carried != null and _carried.holder != null and _tip_host != null and _sweep_query != null:
		var tip_now := _tip_host.to_global(_tip_local)
		if dt > 0.0001:
			_tip_vel = _tip_vel.lerp((tip_now - _last_tip) / dt, 0.65)
		_last_tip = tip_now
		var speed := _tip_vel.length()
		if speed >= SWING_HIT_SPEED:
			var now_ms := Time.get_ticks_msec()
			if now_ms - _last_hit_ms >= SWING_COOLDOWN_MS:
				_sweep_query.transform = Transform3D(Basis.IDENTITY, tip_now)
				for hit_info: Dictionary in get_world_3d().direct_space_state.intersect_shape(_sweep_query, 4):
					var col := hit_info.get("collider", null) as Node
					if col == null:
						continue
					var target := Holdable.of(col) as Carried
					if target != null and target != _carried and target.holder == null and not target.broken:
						_last_hit_ms = now_ms
						var hit_pt: Vector3 = (col as Node3D).global_transform * target.box.get_center() if col is Node3D else tip_now
						_carried.sound_impact(col, hit_pt, speed)
						Holdable.strike(col, _carried.body, hit_pt, speed * 1.3)
						Haptics.hard_stop(_carried.holder, clampf(speed / 6.0, 0.45, 0.95))
						break


# The shade hangs from its fitting: whatever moves that leaves the rest of it behind for a moment.
# True once it hangs still over a still lamp.
func _swing_shade(dt: float) -> bool:
	var at := _shade.get_parent_node_3d().to_global(_shade_home * _fitting)
	var speed := (at - _fitting_at) / maxf(dt, 0.0001)
	if speed.length() > 12.0:   # put somewhere else, not moved there
		speed = Vector3.ZERO
	var jerk := speed - _fitting_speed
	_fitting_at = at
	_fitting_speed = speed
	_tip_speed -= Vector3(jerk.x, 0.0, jerk.z) * (SHADE_LAGS / maxf(_shade.mesh.get_aabb().size.y, 0.1))
	_tip_speed -= (_tip * SHADE_SPRING + _tip_speed * SHADE_CALMS) * dt
	_tip = (_tip + _tip_speed * dt).limit_length(SHADE_MOST)
	if _tip.length() < 0.0015 and _tip_speed.length() < 0.03 and speed.length() < 0.002:
		_tip_speed = Vector3.ZERO
		if _tip != Vector3.ZERO:
			_tip = Vector3.ZERO
			tip_shade(_tip)
		return true
	tip_shade(_tip)
	return false


# Tip the shade about its fitting, its foot going `way` (level, in the world; its length in radians).
# The film poses it from the clock with this (town/opening/parlour.gd).
func tip_shade(way: Vector3) -> void:
	if _shade == null:
		return
	if way.is_zero_approx():
		_shade.transform = _shade_home
		return
	var axis := (_shade.get_parent_node_3d().global_basis.inverse() * way.cross(Vector3.UP)).normalized()
	var fitting := _shade_home * _fitting
	_shade.transform = Transform3D(Basis(axis, -way.length()), fitting) * Transform3D(Basis.IDENTITY, -fitting) * _shade_home


func _knock_shade(way: Vector3) -> void:
	if _shade != null:
		_tip_speed += way
		set_physics_process(true)


# Something thrown struck the lamp. On a button or its chain, it works it; on the shade, it sets it swinging.
func hit(by: Node3D, at: Vector3, speed: float) -> void:
	if _shade != null:
		var from := (_shade.to_global(_fitting) - at) * Vector3(1, 0, 1)
		_knock_shade((from if from.length() > 0.01 else at - by.global_position).normalized() * Vector3(1, 0, 1) * clampf(speed, 0.5, 3.0))
	var now := Time.get_ticks_msec() / 1000.0
	if now < _quiet_until:
		return
	for button in switches:
		if button.down or not _near(button.part, at):   # down: pulled already
			continue
		_quiet_until = now + QUIET
		button.stays = true   # the chain is seen to go down, and comes back up
		button.press()
		await get_tree().create_timer(PULLED).timeout
		button.stays = false
		return


# Whether a point is on a part or anything riding on it (a chain's cord), give or take 3 cm.
func _near(part: Node3D, at: Vector3) -> bool:
	for mi: MeshInstance3D in [part] + part.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh and (mi.global_transform * mi.mesh.get_aabb()).grow(0.03).has_point(at):
			return true
	return false


# Something took, struck or woke a carried lamp or its plug: its cord and arms follow it again.
func _stir() -> void:
	set_physics_process(true)


# "Tidy the room": back as it started, and the chain or button out.
func tidy() -> void:
	for button in switches:
		button.stays = false
	for pull in _pulls:
		pull.reset()
	if _shade != null:
		_tip = Vector3.ZERO
		_tip_speed = Vector3.ZERO
		_fitting_speed = Vector3.ZERO
		tip_shade(Vector3.ZERO)
	if _carried != null:   # its body was put back where it started: its arms and cord go with it
		_carried.looks.global_transform = _carried.body.global_transform   # now, not when the body's follower catches up: the cord measures from it
		_stir()
	if _power_cord != null:
		_power_cord.tidy()
		plugged = _power_cord.plugged
	if on != _starts_on:
		_show(_starts_on)
		if lights_room:
			app.house.light(room, on)
